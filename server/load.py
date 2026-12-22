"""Load test: simulated players on a real server process.

python server/load.py                 60 players for 20 seconds
Reports server tick time, processor use, memory and traffic per player."""

import argparse
import asyncio
import json
import math
import os
from pathlib import Path
import random
import sys
import tempfile
import time

from websockets.asyncio.client import connect

from rules import encode

TOTAL = {"in": 0, "out": 0, "ticks": 0, "gaps": [], "most": 0, "start": math.inf}
LOOK = dict(skin=0, hair=0, top=0, bottom=0, style=0, eyes=0, face=0)


async def player(url, index, seconds, start):
    rng = random.Random(index)
    async with connect(url, proxy=None, compression=None) as socket:
        async def send(**data):
            line = encode(data)
            TOTAL["out"] += len(line) + 6 + 2 * (len(line) > 125)
            await socket.send(line)

        entry = 0
        near = set()

        async def read():
            nonlocal entry
            last = 0
            async for raw in socket:
                if start.is_set():
                    TOTAL["in"] += len(raw.encode()) + 2 + 2 * (len(raw) > 125)
                data = json.loads(raw)
                if data["type"] == "room":
                    entry = data["n"]
                elif data["type"] == "tick":
                    near.difference_update(data.get("gone", []))
                    near.update(data.get("seen", {}))
                    TOTAL["most"] = max(TOTAL["most"], len(near))
                    now = time.monotonic()
                    if start.is_set():
                        TOTAL["ticks"] += 1
                        # Not the pause before the start: players who stand still get a tick every two seconds.
                        if last > TOTAL["start"] and "p" in data:
                            TOTAL["gaps"].append(now - last)
                    last = now

        await send(type="join", version=4, of_age=True, name=f"Load_{index}", place="downtown")
        reader = asyncio.create_task(read())
        while not entry:
            await asyncio.sleep(.02)
        await send(type="wear", look=dict(model=rng.choice(["female", "male"]), look=LOOK, wear={}, colors={}))
        await start.wait()
        await asyncio.sleep(rng.random() * .1)   # real phones do not send in the same instant
        x, z, heading = rng.uniform(-10, 10), rng.uniform(-10, 10), rng.uniform(-3, 3)
        end = time.monotonic() + seconds
        speed, step = 1.75, 0
        while time.monotonic() < end:
            step += 1
            if step % 20 == 0:
                heading, speed = rng.uniform(-3, 3), rng.choice([0, 1.75, 1.75, 4.65])
            x = max(-13, min(13, x - math.sin(heading) * speed * .1))
            z = max(-12, min(12, z - math.cos(heading) * speed * .1))
            await send(type="pose", n=entry, t=round(time.monotonic() * 1000), x=round(x, 2), y=0,
                       z=round(z, 2), yaw=round(heading, 2), action="")
            if rng.random() < .01:
                await send(type="say", text=rng.choice(["Hi!", "Follow me", "Nice outfit!"]))
            await asyncio.sleep(.1)
        reader.cancel()


def usage(pid):
    fields = Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()
    status = Path(f"/proc/{pid}/status").read_text()
    memory = int(status.split("VmRSS:")[1].split()[0]) / 1024
    return (int(fields[11]) + int(fields[12])) / os.sysconf("SC_CLK_TCK"), memory


async def main(args):
    with tempfile.TemporaryDirectory() as folder:
        env = dict(os.environ, AFTERHOURS_JOINS_PER_MINUTE="9999", AFTERHOURS_ACCOUNTS_PER_HOUR="9999",
                   AFTERHOURS_CONNECTIONS_PER_ADDRESS="9999", AFTERHOURS_ROOM_SIZE=str(args.room),
                   AFTERHOURS_MAX_PLAYERS=str(args.players + 10))
        server = await asyncio.create_subprocess_exec(
            sys.executable, Path(__file__).with_name("main.py"), "--port", str(args.port),
            "--db", str(Path(folder) / "load.sqlite3"), env=env, stdout=asyncio.subprocess.PIPE)
        try:
            await server.stdout.readline()
            start = asyncio.Event()
            async with asyncio.TaskGroup() as group:
                for index in range(args.players):
                    group.create_task(player(f"ws://127.0.0.1:{args.port}", index, args.seconds, start))
                await asyncio.sleep(3)
                before, _ = usage(server.pid)
                TOTAL["start"] = time.monotonic()
                start.set()
                await asyncio.sleep(args.seconds - 1)
                after, memory = usage(server.pid)
                reader, writer = await asyncio.open_connection("127.0.0.1", args.port)
                writer.write(b"GET /healthz HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n")
                health = json.loads((await reader.read()).split(b"\r\n\r\n", 1)[1])
                writer.close()
        finally:
            server.terminate()
            await server.wait()
    gaps = sorted(TOTAL["gaps"])
    players, seconds = args.players, args.seconds
    result = dict(players=health["players"], rooms=health["rooms"], most_visible=TOTAL["most"],
                  tick_ms_p95=health["tick_ms_p95"], server_cpu_percent=round((after - before) / (seconds - 1) * 100, 1),
                  server_memory_mb=round(memory, 1),
                  down_kbytes_per_second_each=round(TOTAL["in"] / players / seconds / 1000, 2),
                  up_kbytes_per_second_each=round(TOTAL["out"] / players / seconds / 1000, 2),
                  update_gap_ms_p50=round(gaps[len(gaps) // 2] * 1000), update_gap_ms_p99=round(gaps[int(len(gaps) * .99)] * 1000),
                  update_gap_ms_max=round(gaps[-1] * 1000))
    print(json.dumps(result, indent=2))
    # Guard rails for the test suite; the machine may be busy with other work.
    ok = health["players"] == players and health["tick_ms_p95"] < 50 and result["down_kbytes_per_second_each"] < 40 \
        and result["update_gap_ms_p99"] < 350
    print("LOAD PASS" if ok else "LOAD FAIL")
    return 0 if ok else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--players", type=int, default=60)
    parser.add_argument("--seconds", type=int, default=20)
    parser.add_argument("--room", type=int, default=24)
    parser.add_argument("--port", type=int, default=18765)
    sys.exit(asyncio.run(main(parser.parse_args())))
