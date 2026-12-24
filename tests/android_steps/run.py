#!/usr/bin/env python3
"""Plays AFTERHOURS on an Android device or emulator with real touches.

    python3 tests/android_steps/run.py --apk build/test.apk --out out [--only menu,walk]

Needs adb and the "Android test" export (docs/android.md). Every step saves a
screenshot; a failed step is noted and the next one starts again from the world.
Exit code 1 when a step failed, the game crashed or Godot reported an error.
"""
import argparse, json, math, re, subprocess, sys, time, traceback
from pathlib import Path
from device import ACTIVITY, PACKAGE, Device, Failed

STEPS = []
SAVE = "files/life.json"


def step(fn):
    STEPS.append(fn)
    return fn


class Play:
    def __init__(self, phone, out):
        self.d, self.out, self.count, self.full = phone, out, 0, None
        self.report = {"steps": [], "perf": {}, "memory": {}, "times": {}, "notes": []}

    def shot(self, name):
        self.count += 1
        self.sharp()
        self.d.picture(self.out / ("%02d_%s.png" % (self.count, name)))

    # A software graphics chip needs half a second for a full picture. The course walks with
    # fewer pixels; pictures and measurements use what the game itself chose.
    def fast(self):
        if self.full is None and self.d.link:
            self.full = self.d.ask("scale 0.25")["was"]

    def sharp(self):
        try:
            if self.full is not None:
                self.d.ask("scale %f" % self.full)
                self.full = None
                time.sleep(2)
        except (OSError, Failed):
            pass

    def note(self, text):
        print("   ", text, flush=True)
        self.report["notes"].append(text)

    def need(self, ok, what):
        if not ok:
            raise Failed(what)

    # finding things on the screen
    def find(self, words, now=None, kind="buttons"):
        now = now or self.d.state()
        words = words.lower()
        hits = [b for b in now[kind] if b["shown"] > .5 and (words == b["name"].lower() or words in (b.get("text", "") or b.get("hint", "")).lower())]
        exact = [b for b in hits if words in (b["name"].lower(), b.get("text", "").lower())]
        return max(exact or hits, key=lambda b: b["layer"], default=None)

    def press(self, words, until=None, what="", wait=30):
        """Taps the button with these words. A tap that does nothing is a failure, not a retry."""
        self.fast()
        for _ in range(40):
            now = self.d.state()
            button = None if now["covered"] else self.find(words, now)
            # Buttons beside each other move when one appears; wait until it stands still.
            if button and not button.get("off") and button["at"] == (self.find(words) or button)["at"]:
                break
            time.sleep(.25)
        else:
            raise Failed("no button '%s'" % words)
        self.d.ask("touches")
        self.d.tap(button["at"])
        if until:
            try:
                return self.d.until(until, what or "'%s' to work" % words, wait)
            except Failed:
                after = self.find(words) or {}
                self.note("'%s' at %s did nothing; the game saw %s; button held %s" % (words, button["at"], self.d.ask("touches"), after.get("held")))
                self.d.tap(button["at"])
                time.sleep(4)
                self.note("a second tap: %s, %s" % ("works" if until(self.d.state()) else "nothing", self.d.ask("touches")))
                raise
        time.sleep(.6)
        return self.d.state()

    def world(self):
        """Back to the walking screen, whatever is open."""
        for _ in range(6):
            now = self.d.state()
            if now["screen"] == "game" and not self.find("Close", now):
                return now
            if now["screen"] == "menu":
                self.press("play")
            else:
                self.d.key("BACK")
            time.sleep(1)
        raise Failed("cannot get back to the world from " + now["screen"])

    def travel(self, title, district):
        self.world()
        self.press("map", lambda s: s["screen"] == "map")
        start = time.time()
        now = self.press(title, lambda s: s["screen"] == "game" and s["district"] == district and not s["covered"], wait=90)
        self.report["times"]["travel_" + district] = round(time.time() - start, 2)
        return now

    # walking
    def steer(self, x, z, near=1.0, limit=90, running=True):
        """Holds the stick and walks to a place the way a thumb does, looking at the picture."""
        self.fast()
        end, down, stuck, last = time.time() + limit, False, 0, None
        route = [p for p in self.d.ask("route %f %f" % (x, z))[1:]] or [[x, z]]
        try:
            while True:
                s = self.d.state()
                px, _, pz = s["player"]
                while len(route) > 1 and math.dist((px, pz), route[0]) < .55:
                    route.pop(0)
                if math.dist((px, pz), route[0]) < (near if len(route) == 1 else .55):
                    return s
                if time.time() > end:
                    raise Failed("did not reach %.1f, %.1f; stopped at %.1f, %.1f" % (x, z, px, pz))
                if last and math.dist(last, (px, pz)) < .03:
                    stuck += 1
                    if stuck == 12:
                        route = [p for p in self.d.ask("route %f %f" % (x, z))[1:]] or [[x, z]]
                        stuck = 0
                last = (px, pz)
                dx, dz = route[0][0] - px, route[0][1] - pz
                size, yaw = math.hypot(dx, dz), -s["yaw"]
                dx, dz = dx / size, dz / size
                sx, sz = dx * math.cos(yaw) + dz * math.sin(yaw), -dx * math.sin(yaw) + dz * math.cos(yaw)
                push = s["stick_reach"] * (.95 if running and size > 2.2 else .6)
                if not down:
                    self.d.finger("DOWN", s["stick_at"])
                    down = True
                self.d.finger("MOVE", (s["stick_at"][0] + sx * push, s["stick_at"][1] + sz * push))
        finally:
            if down:
                self.d.finger("UP", self.d.state()["stick_at"])

    # measuring
    def measure(self, name, seconds=8):
        self.sharp()
        self.d.ask("reset")
        cpu = self.d.cpu(seconds)
        perf = self.d.ask("perf")
        perf["cpu_percent"] = cpu
        self.report["perf"][name] = perf
        memory, text = self.d.memory()
        self.report["memory"][name] = memory
        (self.out / ("meminfo_%s.txt" % name)).write_text(text)


# ------------------------------------------------------------------ the course
def launch(p, name, creator=False):
    d = p.d
    d.shell("am force-stop " + PACKAGE)
    p.full = None
    time.sleep(1)
    start = time.time()
    said = d.shell("am start -W -n " + ACTIVITY)
    d.connect(240)
    first = d.until(lambda s: (s["screen"] == "menu" or s["creator"]) and not s["covered"], "the menu", 120)
    p.need(first["creator"] == creator, "the creator should %s open" % ("" if creator else "not"))
    p.report["times"][name] = round(time.time() - start, 2)
    took = re.search(r"TotalTime: (\d+)", said)
    if took:
        p.report["times"][name + "_activity"] = int(took.group(1)) / 1000


@step
def first_start(p):
    launch(p, "cold_start_empty_profile", True)
    time.sleep(3)
    p.shot("creator")
    p.measure("creator", 6)
    s = p.d.state()
    p.report["screen"] = {k: s[k] for k in ("view", "window", "screen_px", "scale", "safe", "cutouts", "max_fps", "scale_3d")}


@step
def creator(p):
    """The very first screen: a person of one's own, by touch, with a typed name."""
    d = p.d
    if not d.state()["creator"]:
        p.world()
        p.press("wardrobe", lambda s: s["screen"] == "wardrobe", wait=60)
        p.press("Me", lambda s: s["creator"], wait=60)
    p.press("Man")
    p.press("Woman")
    for tab in ("Face", "Skin", "Eyes", "Hair", "Make-up"):
        p.press(tab)
        time.sleep(3)
        p.shot("creator_" + tab.lower())
        small_targets(p, d.state(), "creator " + tab)
    p.press("Red" if p.find("Red") else "Smoky")
    p.press("Random")
    p.press("Body")
    p.press("Athletic")
    s = d.state()
    slider = max((b for b in s["buttons"] if "value" in b and b["shown"] > .9), key=lambda b: b["at"][1], default=None)
    if slider:
        d.drag([slider["at"], (slider["at"][0] + 60, slider["at"][1])])
    p.shot("creator_body")
    p.press("Name")
    if d.rooted:
        p.note("unplugged: " + ", ".join(d.unplug_keyboard()))
    d.tap(d.state()["fields"][0]["at"])
    s = d.until(lambda s: s["keyboard"] > 0, "the keyboard", 20)
    time.sleep(2)
    d.text("Nova")
    s = d.until(lambda s: "Nova" in s["fields"][0]["text"], "the typed name", 15)
    p.shot("creator_name")
    f = s["fields"][0]
    p.need(f["at"][1] + f["rect"][3] * s["scale"] / 2 <= s["window"][1] - s["keyboard"] + 2, "the keyboard covers the name")
    d.key("BACK")
    s = d.until(lambda s: s["keyboard"] == 0, "the keyboard to close", 15)
    p.need(s["creator"], "closing the keyboard also closed the creator")
    p.press("Done", lambda s: s["screen"] == "menu" and not s["creator"], wait=60)
    p.need(d.state()["title"] == "Nova", "the name was not kept")
    time.sleep(2)
    p.shot("menu")
    p.measure("menu")


@step
def settings(p):
    p.press("settings", lambda s: s["screen"] == "settings")
    p.shot("settings")
    slider = p.find("music")
    p.d.drag([slider["at"], (slider["at"][0] - 80, slider["at"][1])])
    p.need(p.find("music")["value"] < slider["value"], "the music slider did not move")
    before = p.find("Sound")["text"]
    p.press("Sound")
    p.need(p.find("Sound")["text"] != before, "sound switch")
    p.press("Sound")
    p.shot("settings_changed")
    p.press("Done", lambda s: s["screen"] == "menu")


@step
def first_steps(p):
    p.press("play", lambda s: s["screen"] == "game")
    time.sleep(2)
    p.shot("world")
    s = p.d.state()
    p.need(any("First steps" in t for t in s["labels"]), "no first steps card")
    x, y = s["stick_at"]
    r = s["stick_reach"]
    start = s["player"]
    p.d.drag([(x, y)] + [(x, y - r * .95)] * 14)
    s = p.d.state()
    p.need(math.dist(start, s["player"]) > 1.0, "the stick did not move the player")
    p.need(s["stick"] == [0, 0], "the stick stayed pushed after the finger was lifted")
    yaw = s["yaw"]
    w, h = s["window"]
    p.d.swipe((w * .7, h * .45), (w * .45, h * .47), 700)
    time.sleep(1)
    p.need(abs(p.d.state()["yaw"] - yaw) > .15, "dragging did not turn the camera")
    p.shot("walked")


@step
def two_fingers(p):
    """Stick held with the left thumb: the right one turns the view and presses buttons."""
    p.world()
    if not p.d.rooted:
        p.note("two real fingers skipped: no root")
        return
    d, s = p.d, p.d.state()
    x, y = s["stick_at"]
    w, h = s["window"]
    look = [(w * .66 - i * 12, h * .4) for i in range(12)]
    events = d.raw(0, (x, y)) + d.raw(0, (x, y - s["stick_reach"] * .9))
    for q in look:
        events += d.raw(1, q)
    try:
        thumbs(p, d, s, events)
    finally:
        d.shell("; ".join(d.raw(1) + d.raw(0)))
    p.need(d.state()["stick"] == [0, 0], "stick stayed pushed")
    p.world()


def thumbs(p, d, s, events):
    d.shell("; ".join(events))
    time.sleep(.5)
    held = d.state()
    p.report["touches"] = d.ask("touches")
    p.need(abs(held["yaw"] - s["yaw"]) > .1, "second finger did not turn the camera")
    p.need(held["stick"][1] < -.5, "stick was lost while the second finger turned the camera")
    d.shell("; ".join(d.raw(1)))
    button = p.find("emotes")
    d.shell("; ".join(d.raw(1, button["at"]) + ["sleep .1"] + d.raw(1)))
    time.sleep(1)
    after = d.state()
    p.shot("two_fingers")
    p.need(bool(p.find("dance", after)) and len(after["buttons"]) > len(held["buttons"]), "a button pressed while walking did nothing")


@step
def look_round(p):
    """The first look around a new place: how long is the longest pause?"""
    p.travel("Coastline", "coast")
    p.fast()
    time.sleep(1)
    p.d.ask("reset")
    s = p.d.state()
    w, h = s["window"]
    for _ in range(7):
        p.d.swipe((w * .75, h * .4), (w * .4, h * .4), 500)
        time.sleep(.6)
    p.report["look_round"] = p.d.ask("perf")
    p.travel("Downtown", "downtown")


@step
def walk_to_cafe(p):
    p.world()
    p.steer(-9, -9.6)
    time.sleep(1)
    p.shot("cafe")
    p.need(p.find("Start a shift"), "no shift offer in the cafe")


def comeback(p):
    """Not part of the course (--only comeback): away and back again and again."""
    d, stuck = p.d, []
    p.world()
    for i in range(16):
        kind = ("home", "sleep")[i % 2]
        if i % 4 > 1:
            p.fast()
        else:
            p.sharp()
        d.key("HOME" if kind == "home" else "SLEEP")
        time.sleep(1 + i % 3)
        if kind == "sleep":
            d.key("WAKEUP")
            d.shell("wm dismiss-keyguard")
        d.shell("am start -n " + ACTIVITY)
        time.sleep(3)
        d.adb("logcat", "-t", "1")
        try:
            d.link.settimeout(25)
            d.ask("state")
        except (OSError, Failed):
            stuck.append("%d %s" % (i, kind))
            (p.out / ("stacks_comeback_%d.txt" % i)).write_text(d.stacks())
            d.key("HOME")
            time.sleep(3)
            d.shell("am start -n " + ACTIVITY)
            try:
                d.connect(40)
                stuck.append("  leaving once more helped")
            except Failed:
                stuck.append("  leaving once more did not help")
                launch(p, "again_%d" % i)
                p.world()
        d.link.settimeout(60)
    p.note("%d of 16 returns got stuck: %s" % (len([s for s in stuck if s[0] != " "]), stuck))


def edges(p):
    """Not part of the course (--only edges): what Android does to taps at the bottom edge and to Back."""
    d = p.d
    p.world()
    p.note("navigation mode " + d.shell("settings get secure navigation_mode"))
    p.note(d.shell("dumpsys window displays | grep -iE 'gesture' | head -5"))
    w, h = d.state()["window"]
    for y in (.80, .88, .905, .92, .95, .98):
        d.ask("touches")
        d.tap((w * .5, h * y))
        time.sleep(2)
        p.note("tap at y=%d: %s" % (h * y, d.ask("touches")))
        d.shell("input swipe %d %d %d %d 120" % (w * .5, h * y, w * .5, h * y))
        time.sleep(2)
        p.note("120 ms at y=%d: %s" % (h * y, d.ask("touches")))
    p.press("map", lambda s: s["screen"] == "map")
    d.ask("touches")
    d.key("BACK")
    time.sleep(3)
    p.note("one Back: %s, now %s" % (d.ask("touches"), d.state()["screen"]))


@step
def barista(p):
    d = p.d
    p.press("Start a shift", lambda s: s["screen"] == "job")
    s = d.until(lambda s: s.get("shift", {}).get("step"), "the first guest", 40)
    p.shot("shift")
    done = set()
    end = time.time() + 45
    while time.time() < end and len(done) < 3:
        s = d.state()
        if "shift" not in s:
            break
        act, kind = p.find("hold to", s) or p.find("tap to", s), s["shift"]["step"]
        if not act or not kind:
            time.sleep(.2)
            continue
        if kind in ("grind", "pour"):
            d.finger("DOWN", act["at"])
            while time.time() < end:
                t = d.state().get("shift", {})
                if t.get("step") != kind or t["value"] > t["target"] - .16:
                    break
            d.finger("UP", act["at"])
        else:
            d.tap(act["at"])
        time.sleep(.8)
        if d.state().get("shift", {}).get("step") != kind:
            done.add(kind)
    p.shot("shift_working")
    p.need("grind" in done, "holding the button did not grind")
    p.press("Leave shift", lambda s: s["screen"] == "result")
    p.shot("shift_result")
    p.press("Done", lambda s: s["screen"] == "game")


@step
def delivery(p):
    p.world()
    p.steer(9.0, 3, 1.6)
    s = p.press("Delivery run", lambda s: "parcel" in s)
    time.sleep(1)
    p.shot("delivery")
    first = s["parcel"]["index"]
    try:
        p.steer(*s["parcel"]["goal"], near=1.1, limit=70)
    except Failed as e:
        p.note("delivery: %s" % e)
    s = d_state = p.d.state()
    p.need("parcel" not in s or s["parcel"]["index"] > first or s["parcel"]["left"] <= 0, "arriving did not hand over the parcel")
    p.shot("delivered")
    if p.find("End run", d_state):
        p.press("End run", lambda s: "parcel" not in s)


@step
def shop(p):
    p.world()
    p.press("shop", lambda s: s["screen"] == "shop", wait=60)
    time.sleep(4)
    p.shot("shop")
    p.measure("shop", 4)
    s = p.d.state()
    p.report["shop_buttons"] = [b["text"] for b in s["buttons"]][:40]
    p.d.key("BACK")
    p.d.until(lambda s: s["screen"] == "game", "back from the shop")


@step
def wardrobe(p):
    p.world()
    p.press("wardrobe", lambda s: s["screen"] == "wardrobe", wait=60)
    time.sleep(4)
    p.shot("wardrobe")
    s = p.d.state()
    w, h = s["window"]
    for tab in ("Tops", "Bottoms", "Shoes", "Headwear", "Bags", "Outfits"):
        if p.find(tab):
            p.press(tab)
            time.sleep(2)
            p.shot("wardrobe_" + tab.lower())
    p.measure("wardrobe", 4)
    p.world()


@step
def emotes(p):
    p.world()
    p.press("dance", lambda s: s["action"].startswith("dance"))
    time.sleep(2)
    p.shot("dance")
    p.press("emotes")
    time.sleep(1.5)
    p.shot("emotes")
    p.press("wave", lambda s: s["action"] == "wave")
    p.world()


@step
def dance_game(p):
    p.world()
    p.steer(0, -12.6, 1.2)
    time.sleep(1)
    p.shot("club")
    p.press("Dance challenge", lambda s: s["screen"] == "rhythm")
    time.sleep(3)
    p.shot("dance_challenge")
    p.measure("club", 4)
    p.press("Exit", lambda s: s["screen"] == "game")


def meet(p):
    """Walks to somebody until the button to talk appears."""
    p.world()
    for _ in range(5):
        s = p.d.state()
        px, _, pz = s["player"]
        someone = min((q for q in s["people"] if q["state"] in ("stay", "sitting")), key=lambda q: math.dist(q["pos"], (px, pz)), default=None)
        if someone:
            try:
                p.steer(*someone["pos"], near=1.7, limit=45)
            except Failed as e:
                p.note(str(e))
        time.sleep(.5)
        if p.find("Talk to"):
            break


@step
def talk(p):
    meet(p)
    p.press("Talk to", lambda s: s["screen"] == "talk")
    time.sleep(1.5)
    p.shot("talk")
    if p.find("Ask:"):
        p.press("Ask:")
        p.shot("talk_topic")
    p.press("I have to go" if p.find("I have to go") else "Just saying hi")
    p.world()


@step
def duet(p):
    """An emote with a resident. They offer it only to people they know, so this starts
    from the player's own save with one talk's worth of friendship for everybody."""
    d = p.d
    people = [q["id"] for q in p.world()["people"]]
    d.key("HOME")
    time.sleep(3)
    d.shell("am force-stop " + PACKAGE)
    save = json.loads(d.shell("run-as %s cat %s" % (PACKAGE, SAVE)))
    for one in people:
        save["life"]["stats"]["friend_" + one] = 4
    d.shell("run-as %s sh -c 'cat > %s' <<'X'\n%s\nX" % (PACKAGE, SAVE, json.dumps(save, ensure_ascii=False)))
    launch(p, "cold_start_with_friends")
    meet(p)
    p.press("Talk to", lambda s: s["screen"] == "talk")
    p.need(p.find("Do something"), "nothing to do together")
    p.press("Do something")
    p.press("Hug, hold hands")
    time.sleep(1)
    p.shot("together")
    p.press("Fist bump", lambda s: s["duet"] == "fist_bump", "the fist bump to begin", 40)
    p.sharp()
    p.shot("fist_bump")
    d.until(lambda s: not s["duet"], "the fist bump to end", 60)


@step
def sit(p):
    p.world()
    s = p.d.state()
    px, _, pz = s["player"]
    for seat in sorted(s["seats"], key=lambda q: math.dist(q, (px, pz)))[:6]:
        try:
            p.steer(*seat, near=1.0, limit=30)
        except Failed:
            pass
        if p.find("Sit down"):
            break
    p.press("Sit down", lambda s: s["screen"] == "sit")
    time.sleep(1.5)
    p.shot("sitting")
    p.press("Stand up", lambda s: s["screen"] == "game")


@step
def measure_downtown(p):
    p.world()
    time.sleep(3)
    p.measure("downtown", 10)


@step
def people_in_view(p):
    """As many own people as a place shows, looked at from the middle of the crowd."""
    p.world()
    graphics(p, "High")
    s = p.d.state()
    near = lambda q: sum(math.dist(q["pos"], o["pos"]) < 7 for o in s["people"])
    p.steer(*max(s["people"], key=near)["pos"], near=2.6, limit=150)
    most = 0
    for _ in range(8):
        shown = sum(q["shown"] for q in p.d.state()["people"])
        if shown > most:
            most = shown
            p.shot("people_%d" % shown)
            p.measure("people", 6)
        if most >= 5:
            break
        w, h = s["window"]
        p.d.swipe((w * .7, h * .4), (w * .5, h * .4), 500)
        time.sleep(2)
    p.report["people_shown"] = most
    graphics(p, "Auto")


def graphics(p, wanted):
    p.world()
    p.press("menu", lambda s: s["screen"] == "menu")
    p.press("settings", lambda s: s["screen"] == "settings")
    for _ in range(5):
        now = p.find("Graphics")["text"]
        if "Auto" in now if wanted == "Auto" else now.endswith("/   " + wanted):
            break
        p.press("Graphics")
    p.need(wanted in p.find("Graphics")["text"], "graphics " + wanted)
    p.full = None
    p.press("Done", lambda s: s["screen"] == "menu")
    p.world()


@step
def home(p):
    p.travel("Atelier", "home")
    time.sleep(2)
    p.shot("home")
    p.measure("home", 8)
    p.press("quests", lambda s: s["screen"] == "quests")
    p.shot("journal")
    if p.find("Home") and not p.find("Decorate"):
        p.press("Home")
    p.press("Decorate", lambda s: s["screen"] == "edit")
    time.sleep(2)
    p.shot("decorate")
    s = p.d.state()
    w, h = s["window"]
    moved = False
    for i, piece in enumerate(s["pieces"]):
        at = piece[1]
        if not at or not (w * .1 < at[0] < w * .9 and h * .2 < at[1] < h * .6):
            continue
        for dx, dy in ((w * .08, 0), (-w * .08, 0), (0, h * .08)):
            p.d.drag([at, (at[0] + dx / 2, at[1] + dy / 2), (at[0] + dx, at[1] + dy), (at[0] + dx, at[1] + dy)])
            time.sleep(.6)
            if p.d.state()["pieces"][i][2] != piece[2]:
                moved = True
                break
        if moved:
            break
    p.shot("decorate_moved")
    p.need(moved, "no piece of furniture followed the finger")
    p.press("Undo")
    p.need(p.d.state()["pieces"][i][2] == piece[2], "undo")
    p.press("Done", lambda s: s["screen"] == "game")


@step
def coast(p):
    p.travel("Coastline", "coast")
    time.sleep(3)
    p.shot("coast")
    p.measure("coast", 8)


@step
def roof(p):
    p.travel("Halcyon", "roof")
    time.sleep(3)
    p.shot("roof")
    p.measure("roof", 8)


@step
def photo(p):
    p.travel("Downtown", "downtown")
    p.press("photo", lambda s: any("Photo saved" in t for t in s["labels"]), "the photo to be saved")
    p.press("quests", lambda s: s["screen"] == "quests")
    p.press("Passport")
    p.press("Photo album", lambda s: s["screen"] == "album")
    time.sleep(1)
    p.shot("album")
    p.world()


@step
def online(p, server="10.0.2.2:8080"):
    d = p.d
    if d.rooted:
        p.note("unplugged: " + ", ".join(d.unplug_keyboard()))
    p.world()
    p.press("online", lambda s: s["screen"] == "online")
    p.shot("online")
    field = p.d.state()["fields"][0]
    d.tap(field["at"])
    s = d.until(lambda s: s["keyboard"] > 0, "the keyboard", 20)
    time.sleep(1.5)
    p.shot("keyboard_name")
    d.text("Emulator")
    for index in range(len(s["fields"])):
        if index:
            # The open keyboard hides the next field: close it first, as a person would.
            d.key("BACK")
            d.until(lambda s: s["keyboard"] == 0, "the keyboard to close")
            time.sleep(1.5)
        s = d.state()
        field = s["fields"][index]
        d.tap(field["at"])
        s = d.until(lambda s: s["keyboard"] > 0, "the keyboard for field %d" % index, 20)
        time.sleep(3)
        s = d.state()
        field = s["fields"][index]
        p.shot("keyboard_field_%d" % index)
        bottom = field["at"][1] + field["rect"][3] * s["scale"] / 2
        p.need(field["focus"], "field %d lost the finger" % index)
        p.need(field["shown"] > .95 and bottom <= s["window"][1] - s["keyboard"] + 2, "the keyboard covers field %d" % index)
    p.need("Emulator" in d.state()["fields"][0]["text"], "typed name missing: " + d.state()["fields"][0]["text"])
    if len(s["fields"]) > 1:
        d.text("ws://" + server)
    d.key("BACK")
    time.sleep(2.5)
    s = d.state()
    p.need(s["keyboard"] == 0, "back did not close the keyboard")
    p.need(s["screen"] == "online", "closing the keyboard also closed the page")
    if p.find("Tap to confirm"):
        p.press("Tap to confirm")
    p.shot("online_ready")
    if p.server:
        p.press("Join", lambda s: s["connected"], "the connection to the test server", 40)
        time.sleep(2)
        p.shot("online_chat")
        chat = d.state()["fields"][0]
        d.tap(chat["at"])
        d.until(lambda s: s["keyboard"] > 0, "the chat keyboard")
        time.sleep(1.5)
        d.text("Hello%sfrom%sAndroid")
        time.sleep(1)
        p.shot("online_typing")
        # The tick of the keyboard, bottom right; then the button beside the field.
        w, h = d.state()["window"]
        d.tap((w * .925, h * (.945 if d.api < 35 else .886)))   # newer phones keep a bar below it
        try:
            d.until(lambda s: s["fields"][0]["text"] == "", "", 10)
        except Failed:
            p.note("the keyboard's tick did not send")
            p.press("Send", lambda s: s["fields"][0]["text"] == "", "the message to be sent")
        time.sleep(1)
        if d.state()["keyboard"]:
            d.key("BACK")
            d.until(lambda s: s["keyboard"] == 0, "the keyboard to close")
        time.sleep(1)
        p.press("Profile")
        p.press("Go offline", lambda s: not s["connected"])
    p.world()


@step
def phone_call(p):
    d = p.d
    if not d.shell("getprop ro.kernel.qemu") and not d.shell("getprop ro.boot.qemu"):
        p.note("no call without an emulator")
        return
    p.world()
    d.adb("emu", "gsm", "call", "5551234")
    try:
        d.until(lambda s: s["muted"], "silence while the phone rings", 15)
        time.sleep(1)
        p.shot("call")
    finally:
        d.adb("emu", "gsm", "cancel", "5551234")
    d.until(lambda s: not s["muted"], "the sound after the call", 20)
    p.world()


@step
def lifecycle(p):
    d = p.d
    now = p.world()
    before = now["player"]
    d.key("HOME")
    time.sleep(3)
    p.report["cpu_background"] = d.cpu(5)
    p.need(p.report["cpu_background"] < 25, "the game keeps working in the background (%s %%)" % p.report["cpu_background"])
    saved = d.shell("run-as %s cat %s" % (PACKAGE, SAVE))
    p.need('"schema"' in saved, "nothing saved when leaving")
    d.shell("am start -n " + ACTIVITY)
    s = d.until(lambda s: s["screen"] == "game", "the return", 40)
    time.sleep(2)
    p.shot("after_home_button")
    p.need(math.dist(s["player"], before) < .5, "the player moved while away")
    p.need(not s["muted"], "sound stays off after the return")
    d.key("SLEEP")
    time.sleep(3)
    d.key("WAKEUP")
    d.shell("wm dismiss-keyguard")
    time.sleep(3)
    d.shell("am start -n " + ACTIVITY)
    s = d.until(lambda s: s["screen"] == "game", "the screen to come back", 40)
    time.sleep(1.5)
    p.shot("after_screen_off")
    p.need(not s["muted"], "sound stays off after the screen was off")
    # A phone turned around: both landscape directions.
    d.shell("settings put system accelerometer_rotation 0")
    for turn in (3, 1):
        d.shell("settings put system user_rotation %d" % turn)
        time.sleep(3)
        s = d.state()
        p.need(s["window"][0] > s["window"][1], "not landscape")
        p.shot("rotation_%d" % turn)
    p.world()


@step
def back_button(p):
    d = p.d
    p.world()
    d.key("BACK")
    d.until(lambda s: s["screen"] == "menu", "the menu after back")
    d.key("BACK")
    time.sleep(3)
    front = d.shell("dumpsys activity activities | grep -m1 -E 'mResumedActivity|topResumedActivity'")
    p.shot("after_back")
    p.need(PACKAGE not in front, "back in the menu does not leave the game")
    d.shell("am start -n " + ACTIVITY)
    d.until(lambda s: s["screen"] == "menu", "the menu after coming back")


@step
def restart(p):
    credits = json.loads(p.d.shell("run-as %s cat %s" % (PACKAGE, SAVE)))["life"]["credits"]
    launch(p, "cold_start_with_save")
    p.need(p.d.state()["credits"] == credits, "Credits changed over a restart")
    p.press("play", lambda s: s["screen"] == "game")
    p.need(not any("no such" in t for t in p.d.state()["labels"]), "labels")


@step
def old_save(p):
    """A save written by version 0.3: must be read, kept and written again."""
    d = p.d
    d.shell("am force-stop " + PACKAGE)
    old = {"schema": 1, "look": {"skin": 2, "hair": 3, "style": 1, "top": 2, "bottom": 0}, "outfits": [], "stamps": ["Luma"], "best": 900, "low": False, "street": True}
    d.shell("run-as %s sh -c 'rm -f files/life.json.old; cat > %s' <<'X'\n%s\nX" % (PACKAGE, SAVE, json.dumps(old)))
    launch(p, "cold_start_old_save")
    p.press("play", lambda s: s["screen"] == "game")
    s = d.state()
    p.need(s["model"] == "female" and not s["creator"], "old save: character is '%s'" % s["model"])
    p.shot("old_save")
    d.key("HOME")
    time.sleep(2)
    kept = json.loads(d.shell("run-as %s cat %s" % (PACKAGE, SAVE)))
    p.need("Luma" in kept["stamps"] and kept["best"] == 900, "old progress lost")
    d.shell("am start -n " + ACTIVITY)
    d.until(lambda s: s["screen"] == "game", "the return")


@step
def notch(p):
    """A cutout at the short edge must not cover anything to press."""
    d = p.d
    names = d.shell("cmd overlay list | grep -i cutout").split()
    tall = next((n for n in names if n.endswith("cutout.emulation.tall")), None)
    if not tall:
        p.note("no cutout overlay in this image")
        return
    # Changing the overlay restarts any activity, so the game starts afresh with it.
    d.shell("cmd overlay enable-exclusive --category " + tall)
    time.sleep(4)
    launch(p, "cold_start_notch")
    for turn in (1, 3):
        d.shell("settings put system user_rotation %d" % turn)
        time.sleep(4)
        s = p.world()
        time.sleep(1)
        p.shot("notch_%d" % turn)
        p.report["notch_%d" % turn] = {k: s[k] for k in ("window", "screen_px", "safe", "cutouts", "view")}
        x, y, w, h = s["safe"]
        for b in s["buttons"]:
            half = b["rect"][2] * s["scale"] / 2
            p.need(b["at"][0] - half >= x - 2 and b["at"][0] + half <= x + w + 2, "'%s' lies under the cutout" % (b["name"]))
    d.shell("cmd overlay disable " + tall)
    d.shell("settings put system user_rotation 1")
    time.sleep(3)
    launch(p, "cold_start_last")


@step
def long_run(p):
    """Twelve minutes of travelling, dressing and walking: memory must level off."""
    end, rounds = time.time() + p.minutes * 60, []
    while time.time() < end or len(rounds) < 3:
        for title, district in (("Atelier", "home"), ("Coastline", "coast"), ("Halcyon", "roof"), ("Downtown", "downtown")):
            p.travel(title, district)
        p.press("wardrobe", lambda s: s["screen"] == "wardrobe", wait=60)
        p.press("Bottoms")
        time.sleep(3)
        p.world()
        p.press("shop", lambda s: s["screen"] == "shop", wait=60)
        time.sleep(3)
        p.world()
        memory, _ = p.d.memory()
        perf = p.d.ask("perf")
        rounds.append([round(time.time() - end + p.minutes * 60), memory.get("pss_mb"), perf["static_mb"], perf["video_mb"], perf["nodes"], perf["objects"], perf["orphans"], memory.get("native_mb"), memory.get("graphics_mb")])
        print("   ", rounds[-1], flush=True)
        p.report["long_run"] = rounds
    first, last = rounds[1], rounds[-1]
    # What the engine counts must level off. The whole process is only noted: the software
    # driver of the Android 11 image keeps about 20 MB per round that the game gave back.
    p.need(last[2] - first[2] < 8 and last[3] - first[3] < 15, "memory grew: %s to %s" % (first, last))
    if last[1] - first[1] > 40:
        p.note("process memory outside the engine grew from %s to %s MB" % (first[1], last[1]))
    # The shop keeps one small picture for each of its items, about fifteen a round at first.
    p.need(last[5] - first[5] < 400, "objects grew from %d to %d" % (first[5], last[5]))
    p.need(last[4] - first[4] < 60 and last[6] <= first[6] + 5, "nodes grew: %s to %s" % (first, last))


def small_copies(out):
    """JPEG copies beside the full pictures, light enough to pass around."""
    try:
        from PIL import Image
    except ImportError:
        return
    folder = out / "small"
    folder.mkdir(exist_ok=True)
    for path in sorted(out.glob("*.png")):
        try:
            small = Image.open(path).convert("RGB")
        except OSError:
            continue
        small.thumbnail((1100, 1100))
        small.save(folder / (path.stem + ".jpg"), quality=70)


def small_targets(p, now, where):
    for b in now["buttons"]:
        if b["shown"] > .9 and min(b["rect"][2:]) < 52:
            p.report.setdefault("small_targets", {})["%s: %s" % (where, b["text"] or b["name"])] = b["rect"][2:]


def main():
    ask = argparse.ArgumentParser()
    ask.add_argument("--apk")
    ask.add_argument("--out", default="android_run")
    ask.add_argument("--only", default="")
    ask.add_argument("--serial")
    ask.add_argument("--minutes", type=float, default=12, help="length of the long run")
    ask.add_argument("--server", action="store_true", help="a room server listens on port 8080 of this computer")
    args = ask.parse_args()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    d = Device(args.serial)
    p = Play(d, out)
    p.server = args.server
    p.minutes = args.minutes
    for line in ("settings put global hide_error_dialogs 1", "settings put secure stylus_handwriting_enabled 0", "settings put secure show_ime_with_hard_keyboard 1", "settings put system screen_off_timeout 1800000",
                 "settings put secure immersive_mode_confirmations confirmed", "settings put system accelerometer_rotation 0", "settings put system user_rotation 1", "input keyevent WAKEUP", "wm dismiss-keyguard"):
        d.shell(line)
    if args.apk:
        d.adb("uninstall", PACKAGE)
        start = time.time()
        said = d.adb("install", args.apk, timeout=600)
        p.report["times"]["install"] = round(time.time() - start, 1)
        if "Success" not in said:
            sys.exit("install failed: " + said)
    # Before the log starts: becoming root restarts adb and would cut the recording off.
    d.adb("root")
    time.sleep(3)
    d.adb("wait-for-device")
    d.adb("logcat", "-G", "16M")
    d.adb("logcat", "-c")
    log = open(out / "logcat.txt", "wb")
    listener = subprocess.Popen(d.base + ["logcat", "-v", "threadtime"], stdout=log)
    p.report["device"] = {k: d.shell("getprop " + v) for k, v in {"android": "ro.build.version.release", "api": "ro.build.version.sdk", "model": "ro.product.model", "abis": "ro.product.cpu.abilist"}.items()}
    p.report["device"]["gl"] = d.shell("dumpsys SurfaceFlinger | grep -m1 GLES")
    p.report["device"]["size"] = d.shell("wm size")
    only = [n for n in args.only.split(",") if n]
    failed = 0
    for fn in STEPS + [f for f in (edges, comeback) if f.__name__ in only]:
        name = fn.__name__
        if only and name not in only:
            continue
        print("==", name, flush=True)
        start = time.time()
        problem = ""
        try:
            fn(p)
            small_targets(p, d.state(), name)
        except Exception as e:
            problem = str(e) or repr(e)
            if not isinstance(e, Failed):
                traceback.print_exc()
            print("   FAILED:", problem, flush=True)
            if not d.pid() or not d.link:
                print(d.last_words(), flush=True)
            failed += 1
            if d.hang:
                (out / ("stacks_%s.txt" % name)).write_text(d.hang)
                d.hang = ""
            try:
                p.shot("FAILED_" + name)
                (out / ("state_%s.json" % name)).write_text(json.dumps(d.state(), indent=1))
                p.world()
            except Exception:
                try:
                    launch(p, "restart_after_" + name)
                    p.world()
                except Exception as again:
                    print("   no way back:", again, flush=True)
        if fn is STEPS[0] or [name] == only[:1]:
            if d.link and d.screen_driver():
                d.connect()
                print("   touch screen driver:", d.driver, d.reach, d.size, d.turned)
        p.report["steps"].append({"step": name, "ok": not problem, "problem": problem, "seconds": round(time.time() - start, 1)})
        (out / "report.json").write_text(json.dumps(p.report, indent=1))
    time.sleep(1)
    (out / "gfxinfo.txt").write_text(d.shell("dumpsys gfxinfo " + PACKAGE))
    (out / "exit_info.txt").write_text(d.shell("dumpsys activity exit-info " + PACKAGE))
    listener.terminate()
    log.close()
    lines = (out / "logcat.txt").read_text(errors="replace").splitlines()
    bad = [l for l in lines if re.search(r"FATAL EXCEPTION|Fatal signal|ANR in " + PACKAGE + r"|\bgodot\b.*(ERROR)", l)]
    (out / "errors.txt").write_text("\n".join(bad))
    p.report["log_errors"] = len(bad)
    (out / "report.json").write_text(json.dumps(p.report, indent=1))
    (out / "summary.md").write_text(summary(p.report, bad))
    print((out / "summary.md").read_text())
    small_copies(out)
    sys.exit(1 if failed or bad else 0)


def summary(r, bad):
    text = ["## AFTERHOURS on Android %(android)s (API %(api)s), %(size)s" % r["device"], "", "| step | result | s |", "|---|---|---|"]
    text += ["| %s | %s | %s |" % (s["step"], "ok" if s["ok"] else "**" + s["problem"].replace("|", "/") + "**", s["seconds"]) for s in r["steps"]]
    text += ["", "Processor numbers are from a virtual phone; frame times contain a software graphics chip.", "", "| place | script ms | physics ms | frame p50 / max ms | draw calls | triangles | textures MB | PSS MB | CPU % |", "|---|---|---|---|---|---|---|---|---|"]
    for name, f in r["perf"].items():
        if f.get("frames"):
            text.append("| %s | %s | %s | %s / %s | %s | %s | %s | %s | %s |" % (name, f["process_ms"]["p50"], f["physics_ms"]["p50"], f["frame_ms"]["p50"], f["frame_ms"]["max"], f["draw_calls"], f["triangles"], f["texture_mb"], r["memory"][name].get("pss_mb"), f["cpu_percent"]))
    text += ["", "Times in seconds: " + ", ".join("%s %s" % i for i in r["times"].items()), "", "Notes: " + "; ".join(r["notes"]), "", "%d error lines" % len(bad), "```"] + [l[:260] for l in bad[:30]] + ["```"]
    return "\n".join(text)


if __name__ == "__main__":
    main()
