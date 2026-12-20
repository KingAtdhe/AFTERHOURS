"""Integration tests with real loopback sockets and an isolated SQLite database."""
import asyncio
import json
import os
from pathlib import Path
import tempfile
import unittest

from websockets.asyncio.client import connect
from websockets.asyncio.server import serve
from websockets.exceptions import ConnectionClosed

from main import Downtown, DEFAULT, encode


async def receive(client, kind):
    async with asyncio.timeout(3):
        while True:
            data = json.loads(await client.recv())
            if data["type"] == kind:
                return data


class RoomTest(unittest.IsolatedAsyncioTestCase):
    async def asyncSetUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.room = Downtown(Path(self.temp.name) / "test.sqlite3")
        self.server = await serve(self.room.handle, "127.0.0.1", 0, max_size=2048)
        self.url = "ws://127.0.0.1:" + str(self.server.sockets[0].getsockname()[1])
        self.publisher = asyncio.create_task(self.room.tick())

    async def asyncTearDown(self):
        self.server.close()
        await self.server.wait_closed()
        self.publisher.cancel()
        await asyncio.gather(self.publisher, return_exceptions=True)
        self.room.db.close()
        self.temp.cleanup()

    async def login(self, name, token="", version=1):
        socket = await connect(self.url, proxy=None)
        await socket.send(encode(dict(type="join", name=name, token=token, version=version)))
        return socket, await receive(socket, "joined")

    async def test_social(self):
        a, a_login = await self.login("Ira")
        b, b_login = await self.login("Tao")
        aid, bid = a_login["id"], b_login["id"]
        self.assertIn(bid, (await receive(a, "snapshot"))["peers"])
        self.assertIn(aid, (await receive(b, "snapshot"))["peers"])
        await b.send(encode(dict(type="pose", x=1e6, z=6, yaw=1.5, action="wave",
                                 look=dict(DEFAULT, top=3))))
        peer = (await receive(a, "snapshot"))["peers"][bid]
        self.assertEqual(peer["action"], "wave")
        self.assertEqual(peer["look"]["top"], 3)
        self.assertLessEqual(peer["x"], 2.8)
        await b.send(encode(dict(type="say", text="Meet by the pier")))
        self.assertIn("Meet by the pier", (await receive(a, "chat"))["text"])
        await b.send(encode(dict(type="say", text="www.example.test")))
        self.assertIn("filtered", (await receive(b, "notice"))["text"])
        await a.send(encode(dict(type="report", id=bid)))
        self.assertIn("recorded", (await receive(a, "notice"))["text"])
        self.assertEqual(self.room.db.execute("SELECT reporter,target FROM reports").fetchall(),
                         [(aid, bid)])
        await a.send(encode(dict(type="block", id=bid)))
        self.assertIn("blocked", (await receive(a, "notice"))["text"])
        self.assertFalse((await receive(a, "snapshot"))["peers"])
        self.assertFalse((await receive(b, "snapshot"))["peers"])
        await b.send(encode(dict(type="say", text="Hidden")))
        with self.assertRaises(TimeoutError):
            await asyncio.wait_for(a.recv(), .25)
        await a.close()
        await b.close()
        await asyncio.sleep(.05)
        for name, auth in (("Tao", b_login), ("Ira", a_login)):
            client, again = await self.login(name, auth["token"])
            self.assertEqual(again["id"], auth["id"])
            self.assertFalse((await receive(client, "snapshot"))["peers"])
        self.assertEqual(self.room.online[bid].look["top"], 3)

    async def test_login_and_limits(self):
        with self.assertRaises(ConnectionClosed):
            await self.login("Ira", "invalid")
        a, auth = await self.login("Ira")
        with self.assertRaises(ConnectionClosed):
            await self.login("Imposter", auth["token"])
        for _ in range(5):
            await a.send(encode(dict(type="say", text="Hi")))
        self.assertIn("quickly", (await receive(a, "notice"))["text"])
        await a.send(encode(dict(type="pose", x=0, z=0, yaw=0, action="", look=dict(DEFAULT, skin=99))))
        with self.assertRaises(ConnectionClosed):
            await receive(a, "joined")

    async def test_interest(self):
        a, auth = await self.login("Ira")
        b, other = await self.login("Jade")
        self.room.online[auth["id"]].x = -14
        self.room.online[other["id"]].x = 14
        self.assertFalse((await receive(a, "snapshot"))["peers"])
        await b.send(encode(dict(type="say", text="Out of range")))
        with self.assertRaises(TimeoutError):
            await asyncio.wait_for(a.recv(), .25)

    async def test_direct_messages(self):
        a, alice = await self.login("Alice", version=2)
        b, bob = await self.login("Bob", version=2)
        c, _ = await self.login("Observer")
        aid, bid = alice["id"], bob["id"]
        for client in (a, b, c):
            self.assertFalse((await receive(client, "contacts"))["contacts"])
            snapshot = (await receive(client, "snapshot"))["peers"]
            if client is c:
                self.assertNotIn("eyes", snapshot[aid]["look"])
            elif client is a:
                self.assertEqual(snapshot[bid]["look"]["eyes"], 0)

        dm = encode(dict(type="dm", id=bid, text="Private message"))
        await a.send(encode(dict(type="befriend", id=bid)))
        self.assertIn("saved", (await receive(a, "notice"))["text"])
        await a.send(dm)
        self.assertIn("unavailable", (await receive(a, "notice"))["text"])
        await b.send(encode(dict(type="befriend", id=aid)))
        self.assertIn("saved", (await receive(b, "notice"))["text"])
        await a.send(dm)
        self.assertEqual(await receive(b, "dm"),
                         dict(type="dm", text="Private message", id=aid, outgoing=False))
        self.assertTrue((await receive(a, "dm"))["outgoing"])
        with self.assertRaises(TimeoutError):
            await asyncio.wait_for(c.recv(), .15)
        await b.send(encode(dict(type="block", id=aid)))
        self.assertIn("blocked", (await receive(b, "notice"))["text"])
        await a.send(dm)
        self.assertIn("unavailable", (await receive(a, "notice"))["text"])

    async def test_godot(self):
        root = Path(__file__).resolve().parents[1]
        env = dict(os.environ, XDG_DATA_HOME=self.temp.name, TEST_ROOM=self.url)
        proc = await asyncio.create_subprocess_exec(
            "godot", "--headless", "--path", root / "client",
            "--script", root / "server/smoke.gd", env=env)
        try:
            self.assertEqual(await asyncio.wait_for(proc.wait(), 12), 0)
        finally:
            if proc.returncode is None:
                proc.kill()
                await proc.wait()


if __name__ == "__main__":
    unittest.main()
