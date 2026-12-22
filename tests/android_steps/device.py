"""A phone behind adb: real touches out, answers of the test build's probe in."""
import json, re, socket, subprocess, time

PACKAGE = "org.afterhours.world"
ACTIVITY = PACKAGE + "/com.godot.game.GodotAppLauncher"
PORT = 8765


class Failed(Exception):
    pass


class Device:
    def __init__(self, serial=None):
        self.base = ["adb"] + (["-s", serial] if serial else [])
        self.link = None
        self.rooted = False
        self.hang = ""
        self.api = int(self.shell("getprop ro.build.version.sdk") or 0)

    # adb
    def adb(self, *args, timeout=90, binary=False):
        done = subprocess.run(self.base + list(args), capture_output=True, timeout=timeout)
        return done.stdout if binary else done.stdout.decode(errors="replace").strip()

    def shell(self, command, timeout=90):
        return self.adb("shell", command, timeout=timeout)

    def picture(self, path):
        data = self.adb("exec-out", "screencap", "-p", binary=True)
        path.write_bytes(data)
        return len(data) > 1000

    def last_words(self):
        """What the phone wrote about a crash, and the last lines of the game."""
        return self.shell("logcat -b crash -d | tail -70") + "\n-- game --\n" + self.shell("logcat -d | grep -E ' godot|PROBE|Godot|ActivityManager.*afterhours|lowmemorykiller' | tail -50")

    def stacks(self):
        """Where every thread of the game stands, for a game that does not answer."""
        pid = self.pid()
        if not pid:
            return "no process"
        return self.shell("dumpsys activity activities | grep -E 'ResumedActivity|afterhours' | head -8") + "\n" + self.shell("debuggerd -b %s" % pid, timeout=120)

    def pid(self):
        return self.shell("pidof " + PACKAGE)

    # touches, in pixels of the screen
    def tap(self, at):
        self.shell("input tap %d %d" % tuple(at))

    def swipe(self, a, b, ms=500):
        self.shell("input swipe %d %d %d %d %d" % (*a, *b, ms))

    def drag(self, points, pause=0.15):
        """One finger along several points, held still for a moment at the start."""
        steps = ["input motionevent DOWN %d %d" % tuple(points[0]), "sleep .3"]
        for p in points[1:]:
            steps += ["input motionevent MOVE %d %d" % tuple(p), "sleep %s" % pause]
        steps.append("input motionevent UP %d %d" % tuple(points[-1]))
        self.shell("; ".join(steps))

    def finger(self, what, at):
        self.shell("input motionevent %s %d %d" % (what, *at))

    def key(self, name):
        self.shell("input keyevent " + name)

    def text(self, value):
        self.shell("input text '%s'" % value)

    # probe
    def connect(self, wait=120):
        self.adb("forward", "tcp:%d" % PORT, "tcp:%d" % PORT)
        end = time.time() + wait
        alone = 0
        while time.time() < end:
            alone = 0 if self.pid() else alone + 1
            if alone > 8:
                raise Failed("the game ended while starting")
            try:
                self.link = socket.create_connection(("127.0.0.1", PORT), 5)
                self.link.settimeout(60)
                self.pending = b""
                return self.ask("state")
            except (OSError, ValueError, Failed):
                time.sleep(.5)
        raise Failed("the game did not answer within %d s" % wait)

    def ask(self, question):
        self.link.sendall((question + "\n").encode())
        while b"\n" not in self.pending:
            part = self.link.recv(65536)
            if not part:
                raise Failed("the game closed the connection")
            self.pending += part
        line, self.pending = self.pending.split(b"\n", 1)
        return json.loads(line)

    def state(self):
        try:
            return self.ask("state")
        except (OSError, Failed):
            if not self.pid():
                raise Failed("the game is not running any more")
            try:
                return self.connect(60)
            except Failed:
                self.hang = self.stacks()
                raise

    def until(self, test, what, wait=30):
        end = time.time() + wait
        while True:
            now = self.state()
            if test(now):
                return now
            if time.time() > end:
                raise Failed("waited %d s for %s (screen %s, %s)" % (wait, what, now["screen"], now["district"]))
            time.sleep(.2)

    # two real fingers, through the touch screen driver (needs a rooted emulator)
    def screen_driver(self):
        self.adb("root")
        self.adb("wait-for-device")
        time.sleep(1)
        # An emulator has one touch device per possible display; number 1 is the phone's glass.
        parts = self.shell("getevent -lp").split("add device")[1:]
        for part in sorted(parts, key=lambda text: 'multi_touch_1"' not in text):
            wide = re.search(r"ABS_MT_POSITION_X.*?max (\d+)", part)
            high = re.search(r"ABS_MT_POSITION_Y.*?max (\d+)", part)
            if wide and high:
                self.driver = re.search(r"(/dev/input/event\d+)", part).group(1)
                self.reach = int(wide.group(1)), int(high.group(1))
                size = re.findall(r"(\d+)x(\d+)", self.shell("wm size"))[-1]
                self.size = int(size[0]), int(size[1])
                self.turned = int(re.search(r"(?:mCurrentRotation|mRotation|rotation)=(?:ROTATION_)?(\d+)", self.shell("dumpsys window displays")).group(1)) % 360
                if self.turned in (1, 2, 3):
                    self.turned *= 90
                self.rooted = "uid=0" in self.shell("id")
                self.adb("forward", "tcp:%d" % PORT, "tcp:%d" % PORT)
                return self.rooted
        return False

    def unplug_keyboard(self):
        """The emulator pretends to have a real keyboard, and then Godot shows none on the glass."""
        text = self.shell("dumpsys input").split("Event Hub State")[-1].split("Input Reader State")[0]
        gone = []
        for part in re.split(r"\n\s+-?\d+: ", text)[1:]:
            kind, path = re.search(r"Classes: (.*)", part), re.search(r"Path: (/dev/input/event\d+)", part)
            if kind and path and ("ALPHAKEY" in kind.group(1) or re.match(r"0x[0-9a-f]+$", kind.group(1).strip()) and int(kind.group(1), 16) & 2):
                self.shell("rm " + path.group(1))
                gone.append(part.split("\n")[0].strip())
        time.sleep(3)
        return gone

    def raw(self, slot, at=None):
        """Events for one finger: down or moved at a pixel, or lifted."""
        send = lambda *e: "sendevent %s %d %d %d" % (self.driver, *e)
        if at is None:
            return [send(3, 47, slot), send(3, 57, -1), send(0, 0, 0)]
        w, h = self.size
        x, y = at
        if self.turned == 90:
            x, y = w - y, x
        elif self.turned == 270:
            x, y = y, h - x
        x, y = int(x / w * self.reach[0]), int(y / h * self.reach[1])
        return [send(3, 47, slot), send(3, 57, 100 + slot), send(3, 53, x), send(3, 54, y), send(3, 58, 40), send(1, 330, 1), send(0, 0, 0)]

    # measuring
    def memory(self):
        text = self.shell("dumpsys meminfo " + PACKAGE)
        found = {}
        for key, name in [("TOTAL PSS", "pss"), ("Native Heap", "native"), ("Graphics", "graphics"), ("Java Heap", "java")]:
            hit = re.search(key + r":\s+(\d+)", text)
            if hit:
                found[name + "_mb"] = round(int(hit.group(1)) / 1024, 1)
        return found, text

    def cpu(self, seconds=6):
        """Processor time of the game in percent of one core."""
        def used():
            parts = self.shell("cat /proc/%s/stat" % self.pid()).rsplit(")", 1)[1].split()
            return int(parts[11]) + int(parts[12])
        a, t = used(), time.time()
        time.sleep(seconds)
        return round((used() - a) / (time.time() - t), 1)
