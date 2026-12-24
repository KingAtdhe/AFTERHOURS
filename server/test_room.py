"""Integration tests with real loopback sockets and an isolated SQLite database."""
import asyncio
import contextlib
import io
import json
import os
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import time
import unittest
import urllib.request

from websockets.asyncio.client import connect
from websockets.exceptions import ConnectionClosed

import admin
import main
from main import Hub, Settings
from rules import Catalogue, WordFilter, encode

SHARED = Catalogue()
PAID = "o_celeste"
LOOK = dict(skin=0, hair=0, top=0, bottom=0, style=0, eyes=0, face=0)


def outfit(model="female", outfits=None, accessories=None, colors=None, **look):
    return dict(model=model, look=LOOK | look, colors=colors or {},
                wear=dict(outfits=outfits or {}, accessories=accessories or {}))


def shared(home="atelier", items=(), wall="wall_sand", floor="floor_oak"):
    return dict(v=2, data=dict(home=home, wall=wall, floor=floor, items=[list(row) for row in items]))


class Player:
    """A bare protocol client that remembers everything it received."""

    def __init__(self, socket):
        self.socket, self.inbox, self.peers, self.poses = socket, [], {}, {}
        self.reader = asyncio.create_task(self.read())
        self.closed = None

    async def read(self):
        try:
            async for raw in self.socket:
                data = json.loads(raw)
                if data["type"] == "tick":
                    for uid in data.get("gone", []):
                        self.peers.pop(uid, None)
                        self.poses.pop(uid, None)
                    self.peers |= data.get("seen", {})
                    self.poses |= data.get("p", {})
                elif data["type"] == "look":
                    self.peers[data["id"]]["look"] = data["look"]
                elif data["type"] == "room":
                    self.room, self.n = data["room"], data["n"]
                    self.peers, self.poses = {}, {}
                self.inbox.append(data)
        except ConnectionClosed:
            pass
        self.closed = (self.socket.close_code, self.socket.close_reason)

    async def send(self, kind, **data):
        await self.socket.send(encode(dict(type=kind, **data)))

    async def until(self, test, seconds=3):
        async with asyncio.timeout(seconds):
            while not (found := test()):
                await asyncio.sleep(.01)
            return found

    async def get(self, kind):
        """The next message of this kind; earlier ones are consumed."""
        def take():
            for i, data in enumerate(self.inbox):
                if data["type"] == kind:
                    del self.inbox[:i + 1]
                    return data
        return await self.until(take)

    async def notice(self, part):
        def take():
            for data in self.inbox:
                if data["type"] == "notice" and part in data["text"]:
                    self.inbox.remove(data)
                    return data
        return await self.until(take)

    async def pose(self, x=0, z=6, yaw=0, action="", y=0, **extra):
        await self.send("pose", **(dict(n=self.n, t=round(time.monotonic() * 1000), x=x, y=y, z=z, yaw=yaw,
                                        action=action) | extra))

    async def stop(self):
        await self.socket.close()
        await self.reader


class RoomTest(unittest.IsolatedAsyncioTestCase):
    settings = dict(joins_per_minute=1000, accounts_per_hour=1000, connections_per_address=1000)

    async def asyncSetUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.path = str(Path(self.temp.name) / "test.sqlite3")
        self.players = []
        await self.start(**self.settings)

    async def start(self, **settings):
        self.hub = Hub(Settings(db=self.path, **settings))
        self.server = await self.hub.listen("127.0.0.1", 0)
        self.port = self.server.sockets[0].getsockname()[1]
        self.url = f"ws://127.0.0.1:{self.port}"
        self.ticker = asyncio.create_task(self.hub.tick())

    async def halt(self):
        for player in self.players:
            await player.stop()
        self.players = []
        self.server.close()
        await self.server.wait_closed()
        self.ticker.cancel()
        await asyncio.gather(self.ticker, return_exceptions=True)
        self.hub.close()

    async def asyncTearDown(self):
        await self.halt()
        self.temp.cleanup()

    async def raw(self, **data):
        socket = await connect(self.url, proxy=None)
        with main.suppress(ConnectionClosed):   # may be refused before it says anything
            await socket.send(encode(data))
        player = Player(socket)
        self.players.append(player)
        return player

    async def join(self, name="Ira", **data):
        player = await self.raw(**(dict(type="join", version=4, of_age=True, name=name) | data))
        joined = await player.get("joined")
        player.id, player.token = joined["id"], joined["token"]
        await player.until(lambda: hasattr(player, "room"))
        return player

    async def refused(self, part, **data):
        player = await self.raw(**(dict(type="join", version=4, of_age=True, name="Ira") | data))
        await player.until(lambda: player.closed)
        self.assertEqual(player.closed[0], 1008)
        self.assertIn(part, player.closed[1])

    async def befriend(self, a, b):
        await a.until(lambda: b.id in a.peers)
        await a.send("befriend", id=b.id)
        await b.notice("Friend request from")
        await b.send("befriend", id=a.id)
        await a.notice("are now friends")
        await a.until(lambda: self.hub.store.friends(a.id, b.id))

    # Protocol

    async def test_versions_and_age(self):
        await self.refused("newer AFTERHOURS", version=2)
        await self.refused("newer AFTERHOURS", version=1)
        old = await self.raw(type="join", name="Ira", token="")
        await old.until(lambda: old.closed)
        self.assertIn("Update the app", old.closed[1])
        await self.refused("older version", version=5)
        await self.refused("Confirm your age", of_age=False)
        await self.refused("Confirm your age", of_age="yes")
        await self.refused("Guest unavailable", token="forged")
        self.assertEqual(self.hub.store.db.execute("SELECT count(*) FROM profiles").fetchone()[0], 0)

    async def test_names(self):
        for name, part in (("x", "2 to 20"), ("Admin", "reserved"), ("The_Moderator", "reserved"),
                           ("Fuck_you", "another"), ("sh1thead shit", "another"), ("Call 5551234", "digits"),
                           ("a\nb", "2 to 20"), ("<b>Ira", "2 to 20"), (7, "2 to 20")):
            await self.refused(part, name=name)
        await self.join("Scunthorpe Dickens")

    async def test_malformed_requests_close(self):
        bad = ['[]', 'null', '{"type":"pose"}', '{"type":"nope"}', '{"type":"__init__"}', '{"type":["say"]}',
               '{"type":"say","text":4}', '{"type":"enter","place":"moon"}', '{"type":"enter","place":{}}',
               '{"type":"visit","id":"../x"}', '{"type":"home","access":"all"}', '{"type":"dm","id":3,"text":"a"}',
               '{"type":"pose","n":1,"t":0,"x":NaN,"y":0,"z":0,"yaw":0,"action":""}',
               '{"type":"pose","n":1,"t":0,"x":1e999,"y":0,"z":0,"yaw":0,"action":""}',
               '{"type":"pose","n":1,"t":0,"x":0,"y":0,"z":0,"yaw":0,"action":"fly"}',
               '{"type":"say","text":"' + "x" * 3000 + '"}', "{" * 900, "[" * 1900]
        for wire in bad:
            player = await self.join()
            await player.socket.send(wire)
            await player.until(lambda: player.closed)
            self.assertEqual(player.closed[0], 1008, wire[:80])
        binary = await self.join()
        await binary.socket.send(b"{}")
        await binary.until(lambda: binary.closed)
        self.assertEqual(self.hub.online, {})

    async def test_health(self):
        await self.join()
        body = await asyncio.to_thread(lambda: urllib.request.build_opener(urllib.request.ProxyHandler({}))
                                       .open(f"http://127.0.0.1:{self.port}/healthz", timeout=3).read())
        self.assertEqual(json.loads(body)["players"], 1)
        self.assertTrue(json.loads(body)["ok"])

    async def test_catalogue_is_complete(self):
        self.assertTrue(set(SHARED.kinds) >= {"outfits", "accessories", "looks"})
        self.assertTrue(set(SHARED.districts) >= {"downtown", "coast", "roof"})
        # Newer places: a sane walkable box each, and their stamps can be shown as badges.
        for place, badge in (("village", "Mirror Lake"), ("fair", "Big Wheel"), ("park", "Rowing Pier")):
            x0, z0, x1, z1 = SHARED.districts[place]["bounds"]
            self.assertTrue(-60 <= x0 < 0 < x1 <= 60 and -60 <= z0 < 6 < z1 <= 60, place)
            self.assertTrue(SHARED.districts[place]["title"])
            self.assertIn(badge, SHARED.badges)
        self.assertEqual(SHARED.actions["clap"], {"loop": False, "length": 3.1, "for": ["female", "male"]})
        self.assertNotIn("sofa_cloud", SHARED.prices)
        self.assertIn(PAID, SHARED.prices)

    # Movement and visibility

    async def test_movement(self):
        a, b = await self.join("Ira"), await self.join("Tao")
        await b.pose(x=1, z=5)
        await a.until(lambda: a.poses.get(b.id, [0])[0] == 100)
        await b.pose(x=20, z=5, yaw=1.5)
        await a.until(lambda: a.poses[b.id][3] == 150)
        self.assertLessEqual(a.poses[b.id][0], 100 + 500)
        # A pose meant for a room left behind is ignored.
        await b.pose(x=-9, n=b.n - 1)
        await b.send("wear", look=outfit(model="male"))
        await b.pose(x=5, action="clap")
        await a.until(lambda: a.poses[b.id][4] == "clap")
        await b.send("wear", look=outfit(model="street"))
        await b.pose(x=5, action="clap")   # a motion this character does not have
        await a.until(lambda: a.poses[b.id][4] == "")
        await b.pose(x=5, action="wave")
        await a.until(lambda: a.poses[b.id][4] == "wave")
        self.assertGreater(a.poses[b.id][0], 0)
        # Sitting jumps to the seat, standing up returns to the feet.
        before = a.poses[b.id][0]
        await b.pose(x=-6, y=.4, z=0, action="sit")
        await a.until(lambda: a.poses[b.id][4] == "sit")
        self.assertEqual(a.poses[b.id][:3], [-600, 40, 0])
        await b.pose(x=before / 100, z=5)
        await a.until(lambda: a.poses[b.id][4] == "")
        self.assertAlmostEqual(a.poses[b.id][0], before, delta=60)

    async def test_interest(self):
        a, b = await self.join("Ira"), await self.join("Jade")
        await a.pose(x=-20, z=-5)
        await b.pose(x=20, z=-5)
        await a.until(lambda: self.hub.online[b.id].x == 20 and not a.peers)
        await b.send("say", text="Out of range")
        await b.get("chat")
        await asyncio.sleep(.25)
        self.assertFalse([m for m in a.inbox if m["type"] == "chat"])

    async def test_idle_peers_cost_nothing(self):
        a, b = await self.join("Ira"), await self.join("Jade")
        await a.until(lambda: b.id in a.poses)
        await b.pose()
        await asyncio.sleep(.3)
        a.inbox.clear()
        await asyncio.sleep(1)
        self.assertFalse([m for m in a.inbox if m["type"] == "tick" and "p" in m])

    # Appearance and economy

    async def test_forged_items(self):
        a, b = await self.join("Ira"), await self.join("Tao")
        await b.until(lambda: a.id in b.peers)
        await a.send("wear", look=outfit(outfits={"outfit": PAID, "bottom": "gold_trousers"},
                                         accessories={"head": "cap", "eyes": "cap"}, hair=2, colors={"hair": "No such colour"}))
        wearing = await a.until(lambda: next((m for m in a.inbox if m["type"] == "wearing" and m["look"]), None))
        self.assertEqual(wearing["denied"], sorted({PAID, "gold_trousers", "cap"}))
        self.assertEqual(wearing["look"]["wear"], dict(outfits={}, accessories={}))
        await b.until(lambda: b.peers[a.id]["look"]["model"] == "female")
        self.assertEqual(b.peers[a.id]["look"]["colors"], {})
        self.assertNotIn(PAID, json.dumps(b.inbox))
        for forged in (dict(model="robot"), dict(look={}), dict(look=LOOK | dict(hair=9)), dict(look=LOOK | dict(hair=True)),
                       dict(wear={"outfits": {"outfit": ["x"]}}), dict(wear={"weapons": {}}), dict(wear=[]),
                       dict(wear={"outfits": {"outfit": "../../secret"}}), dict(colors={"hair": 1}),
                       dict(colors={"hair": "x" * 41}), dict(colors={"c%d" % i: "x" for i in range(17)}), dict(script="quit()")):
            cheat = await self.join("Cheat")
            await cheat.send("wear", look=outfit() | forged)
            await cheat.until(lambda: cheat.closed)
            self.assertEqual(cheat.closed[0], 1008, forged)

    async def test_economy(self):
        self.hub.catalogue.kinds["outfits"][PAID]["colors"] = ["Test red"]
        self.hub.catalogue.hair = {"Test blue"}
        a, b = await self.join("Ira"), await self.join("Tao")
        wallet = await a.get("wallet")
        self.assertEqual((wallet["balance"], wallet["owned"], wallet["bonus"]), (500, [], 100))
        price = SHARED.prices[PAID]
        # Claimed balances are not part of the protocol, and a wrong price buys nothing.
        await a.send("buy", item=PAID, price=1, request="a" * 16, balance=99999)
        self.assertIn("price", (await a.get("bought"))["problem"])
        for _ in range(3):
            await a.send("buy", item=PAID, price=price, request="b" * 16)
            self.assertEqual((await a.get("bought"))["problem"], "")
            wallet = await a.get("wallet")
            self.assertEqual((wallet["balance"], wallet["owned"]), (500 - price, [PAID]))
        await a.send("buy", item=PAID, price=price, request="c" * 16)
        self.assertIn("already own", (await a.get("bought"))["problem"])
        rest = next(k for k, p in SHARED.prices.items() if p > 500 - price and k != PAID)
        await a.send("buy", item=rest, price=SHARED.prices[rest], request="d" * 16)
        self.assertIn("Not enough", (await a.get("bought"))["problem"])
        await a.send("buy", item="boutique", price=250, request="e" * 16)
        self.assertIn("not sold", (await a.get("bought"))["problem"])
        for expected in (600 - price, 600 - price):
            await a.send("bonus")
            await a.notice("bonus")
            wallet = await a.until(lambda: next((m for m in a.inbox if m["type"] == "wallet" and not m["bonus"]), None))
            self.assertEqual(wallet["balance"], expected)
            a.inbox.clear()
        # Bought here, so it may be worn here and others see it.
        await a.send("wear", look=outfit(outfits={"outfit": PAID}, colors={PAID: "Test red", "hair": "Test blue",
                                                                                     "cap": "Test red", "unknown": "x"}))
        await b.until(lambda: b.peers.get(a.id, {}).get("look", {}).get("wear", {}).get("outfits") == {"outfit": PAID})
        self.assertEqual(b.peers[a.id]["look"]["colors"], {PAID: "Test red", "hair": "Test blue"})
        # Clothes for another character are taken off.
        await a.send("wear", look=outfit(model="", outfits={"outfit": PAID}))
        await b.until(lambda: b.peers[a.id]["look"]["model"] == "")
        self.assertEqual(b.peers[a.id]["look"]["wear"]["outfits"], {})
        await b.send("buy", item="nothing", price=-5, request="f" * 16)
        await b.until(lambda: b.closed)

    async def test_everything_survives_a_restart(self):
        a = await self.join("Ira")
        await a.send("buy", item="cap", price=SHARED.prices["cap"], request="1" * 16)
        await a.get("bought")
        await a.send("wear", look=outfit(accessories={"head": "cap"}))
        await a.until(lambda: any(m["type"] == "wearing" and m["look"] for m in a.inbox))
        await self.halt()
        await self.start(**self.settings)
        again = await self.join("Ira", token=a.token)
        self.assertEqual(again.id, a.id)
        wallet = await again.get("wallet")
        self.assertEqual((wallet["balance"], wallet["owned"]), (450, ["cap"]))
        self.assertEqual((await again.get("wearing"))["look"]["wear"]["accessories"], {"head": "cap"})

    # Accounts

    async def test_recovery(self):
        a = await self.join("Ira")
        await a.send("recovery")
        written = (await a.get("recovery"))["code"]
        self.assertRegex(written, r"^([2-9A-Z]{5}-){3}[2-9A-Z]{5}$")
        stored = "|".join(map(str, self.hub.store.db.execute("SELECT * FROM profiles").fetchall()))
        self.assertNotIn(written.replace("-", ""), stored)
        self.assertNotIn(a.token, stored)
        phone = await self.join("Ira", recover=" " + written.lower().replace("-", " "))
        self.assertEqual(phone.id, a.id)
        await a.until(lambda: a.closed)
        self.assertEqual(a.closed[0], 4001)
        await self.refused("Guest unavailable", token=a.token)
        self.assertEqual((await self.join("Ira", token=phone.token)).id, a.id)
        await self.refused("not valid", recover="AAAAA-AAAAA-AAAAA-AAAAA")
        await self.refused("not valid", recover="'; DROP TABLE profiles; --")
        for _ in range(self.hub.settings.recoveries_per_hour - 3):
            await self.refused("not valid", recover="B" * 20)
        await self.refused("Too many recovery", recover=written)

    async def test_network_limits(self):
        await self.halt()
        await self.start(joins_per_minute=5, accounts_per_hour=2, connections_per_address=3)
        first, second = await self.join("One"), await self.join("Two")
        await self.refused("Too many new guests", name="Three")
        await self.join("One", token=first.token)
        await second.stop()
        await self.join("Two", token=second.token)
        await self.refused("Too many connections", token=second.token)

    async def test_ban_and_tools(self):
        a, b = await self.join("Ira"), await self.join("Tao")
        await b.until(lambda: a.id in b.peers)
        await b.send("report", id=a.id, reason="chat")
        await b.notice("Report saved")
        self.assertEqual(self.hub.store.db.execute("SELECT reporter,target,reason FROM reports").fetchall(),
                         [(b.id, a.id, "chat")])
        admin.main(["--db", self.path, "reports"])
        copy = self.path + ".backup"
        admin.main(["--db", self.path, "backup", copy])
        saved = sqlite3.connect(copy)
        self.assertEqual(saved.execute("SELECT count(*) FROM profiles").fetchone()[0], 2)
        saved.close()
        admin.main(["--db", self.path, "ban", a.id])
        self.hub.drop_banned()
        await a.until(lambda: a.closed)
        await self.refused("Guest unavailable", token=a.token)

    # Talking

    async def test_chat(self):
        a, b = await self.join("Ira"), await self.join("Tao")
        await a.until(lambda: b.id in a.peers)
        await b.send("say", text="  Meet by the pier ")
        self.assertEqual(await a.get("chat"), dict(type="chat", id=b.id, name="Tao", text="Meet by the pier"))
        for text in ("www.example.test", "mail me@example", "call 555 123 4567", "see my-site.com", "a\u202eb"):
            await a.send("say", text=text)
            await a.notice("Not sent")
        await a.send("say", text="what the FUCK")
        await b.until(lambda: any(m.get("text") == "what the ****" for m in b.inbox))
        for _ in range(6):
            await a.send("say", text="Hi")
        await a.notice("too quickly")

    async def test_same_message(self):
        a = await self.join("Ira")
        for _ in range(3):
            await a.send("say", text="Hi")
        await a.until(lambda: len([m for m in a.inbox if m["type"] == "chat"]) == 3)
        self.hub.online[a.id].limits.clear()
        await a.send("say", text="Hi")
        await a.notice("repeat")

    async def test_word_filter(self):
        words = WordFilter()
        for text, expected in (("sh1t happens", "**** happens"), ("fuuuuck", "*******"), ("f u c k you", "******* you"),
                               ("Scunthorpe classic grape cocktail", "Scunthorpe classic grape cocktail"),
                               ("I have a b c", "I have a b c"), ("fück!", "*****"), ("bitches.", "********")):
            self.assertEqual(words.mask(text), expected)

    async def test_flood(self):
        a, b = await self.join("Ira"), await self.join("Tao")
        for _ in range(60):
            with self.suppress_closed():
                await a.send("say", text="Hi")
        await a.until(lambda: a.closed)
        self.assertEqual(a.closed, (1008, "Slow down"))
        await b.pose()
        await asyncio.sleep(.1)
        self.assertIsNone(b.closed)

    @staticmethod
    def suppress_closed():
        return main.suppress(ConnectionClosed)

    # Contacts

    async def test_friends_and_messages(self):
        a, b, c = await self.join("Alice"), await self.join("Bob"), await self.join("Observer")
        await a.until(lambda: b.id in a.peers)
        await a.send("befriend", id=b.id)
        await a.notice("request sent")
        await a.send("dm", id=b.id, text="Too early")
        await a.notice("not online")
        await b.send("befriend", id=a.id)
        await a.notice("are now friends")
        await a.send("dm", id=b.id, text="Private hello")
        self.assertEqual(await b.get("dm"), dict(type="dm", text="Private hello", id=a.id, outgoing=False))
        self.assertTrue((await a.get("dm"))["outgoing"])
        # Friends can follow each other to another district.
        await b.send("enter", place="village")
        await b.until(lambda: b.room["place"] == "village")
        await b.send("enter", place="coast")
        await b.until(lambda: b.room["place"] == "coast")
        await a.until(lambda: [m for m in a.inbox if m["type"] == "contacts" and m["contacts"].get(b.id, {}).get("join")])
        await c.send("visit", id=b.id)
        await c.notice("not available")
        await a.send("visit", id=b.id)
        await a.until(lambda: a.room["place"] == "coast" and b.id in a.peers)
        self.assertNotIn("Private hello", json.dumps(c.inbox))
        await a.send("befriend", id=c.id)
        await a.notice("no longer nearby")

    async def test_blocked_users_never_meet(self):
        a, b = await self.join("Ira"), await self.join("Tao")
        await self.befriend(a, b)
        await b.send("home", access="friends")
        await a.send("visit", id=b.id, home=True)
        await a.until(lambda: a.room["place"] == "home")
        await b.send("enter", place="home")
        await a.until(lambda: b.id in a.peers)
        await a.send("block", id=b.id)
        await a.until(lambda: a.room["place"] == "downtown")
        await b.send("enter", place="downtown")
        await b.until(lambda: b.room["place"] == "downtown")
        self.assertIs(self.hub.online[a.id].room, self.hub.online[b.id].room)
        for player in (a, b):
            player.inbox.clear()
        await b.send("say", text="Can you hear me")
        await b.send("dm", id=a.id, text="Hello")
        await b.notice("not online")
        await b.send("visit", id=a.id)
        await b.notice("not available")
        await a.send("say", text="Hidden")
        await a.get("chat")
        await asyncio.sleep(.3)
        self.assertEqual((a.peers, b.peers), ({}, {}))
        self.assertNotIn(b.id, json.dumps([m for m in a.inbox if m["type"] != "contacts"]))
        self.assertNotIn(a.id, json.dumps(b.inbox))
        self.assertEqual(self.hub.online[a.id].contacts, {})
        # It also holds in a new session, until it is undone.
        a = await self.join("Ira", token=a.token)
        await asyncio.sleep(.3)
        self.assertEqual((a.peers, b.peers), ({}, {}))
        await a.send("unblock", id=b.id)
        await a.until(lambda: b.id in a.peers)

    # Places and homes

    async def test_overflow(self):
        await self.halt()
        await self.start(**self.settings, room_size=2)
        players = [await self.join(f"Guest_{i}") for i in range(5)]
        self.assertEqual([p.room["copy"] for p in players], [1, 1, 2, 2, 3])
        await players[0].until(lambda: list(players[0].peers) == [players[1].id])
        await players[4].send("enter", place="coast")
        await players[4].until(lambda: players[4].room["place"] == "coast")
        self.assertEqual([room.copy for room in self.hub.districts["downtown"]], [1, 2])
        await players[0].stop()
        await asyncio.sleep(.1)
        await players[4].send("enter", place="downtown")
        await players[4].until(lambda: players[4].room["place"] == "downtown")
        self.assertEqual(players[4].room["copy"], 1)

    async def test_homes(self):
        owner, friend, guest = await self.join("Owner"), await self.join("Friend"), await self.join("Guest")
        await self.befriend(owner, friend)
        layout = shared("beach", [["sofa_cloud", -2, -5, 0], ["table_coffee", -2, -1, 0]])
        await owner.send("enter", place="home")
        await owner.send("home", layout=layout)
        self.assertEqual((await owner.get("layout_saved"))["denied"], [])
        # Closed at first, also to friends.
        for visitor in (friend, guest):
            await visitor.send("visit", id=owner.id, home=True)
            await visitor.notice("not open")
        await owner.send("home", access="friends")
        await friend.until(lambda: [m for m in friend.inbox if m["type"] == "contacts"
                                    and m["contacts"].get(owner.id, {}).get("home")])
        await friend.send("visit", id=owner.id, home=True)
        await friend.until(lambda: friend.room["place"] == "home")
        self.assertEqual((friend.room["layout"], friend.room["owner_name"], friend.room["code"]), (layout, "Owner", ""))
        await friend.until(lambda: owner.id in friend.peers)
        await guest.send("visit", id=owner.id, home=True)
        await guest.notice("not open")
        # An invite code lets others in and is shown to the owner only.
        await owner.send("home", access="code")
        opened = await owner.until(lambda: next((m for m in owner.inbox if m["type"] == "home" and m["room"]["code"]), 0))
        code = opened["room"]["code"]
        await guest.send("code", code="22222222")
        await guest.notice("No open home")
        await guest.send("code", code=code[:4].lower() + "-" + code[4:])
        await guest.until(lambda: guest.room["place"] == "home" and friend.id in guest.peers)
        self.assertEqual(guest.room["code"], "")
        # Visitors follow the layout and cannot change it.
        layout["data"]["items"][0] = ["sofa_cloud", 3, 3, 1]
        await owner.send("home", layout=layout)
        self.assertEqual((await guest.get("layout"))["layout"], layout)
        await guest.send("home", layout=shared(), access="friends")
        await guest.get("layout_saved")
        self.assertEqual(self.hub.homes[owner.id].layout, layout)
        await guest.send("remove", id=friend.id)
        await guest.notice("not in your home")
        # Removed visitors stay out, even with the code.
        await owner.send("remove", id=guest.id)
        await guest.until(lambda: guest.room["place"] == "downtown")
        await guest.send("code", code=code)
        await guest.notice("No open home")
        await owner.send("home", access="closed")
        await friend.until(lambda: friend.room["place"] == "downtown")
        self.assertEqual(owner.room["place"], "home")

    async def test_code_guessing_is_limited(self):
        guest = await self.join("Guest")
        for _ in range(6):
            await guest.send("code", code="23456789")
        await guest.notice("Too many codes")

    async def test_home_outlives_a_short_drop(self):
        owner, friend = await self.join("Owner"), await self.join("Friend")
        await self.befriend(owner, friend)
        await owner.send("home", access="friends")
        await friend.send("visit", id=owner.id, home=True)
        await friend.until(lambda: friend.room["place"] == "home")
        await owner.stop()
        await asyncio.sleep(.3)
        self.assertEqual(friend.room["place"], "home")
        owner = await self.join("Owner", token=owner.token, place="home")
        await friend.until(lambda: owner.id in friend.peers)
        self.assertEqual(owner.room["access"], "friends")
        await owner.stop()
        await asyncio.sleep(.1)
        self.hub.homes[owner.id].expires = time.monotonic()
        await friend.until(lambda: friend.room["place"] == "downtown")
        self.assertEqual(self.hub.homes, {})

    async def test_owner_finds_home_full(self):
        owner, friend = await self.join("Owner"), await self.join("Friend")
        await self.befriend(owner, friend)
        await owner.send("home", access="friends")
        await owner.until(lambda: owner.id in self.hub.homes)
        self.hub.homes[owner.id].size = 1
        await friend.send("visit", id=owner.id, home=True)
        await friend.until(lambda: friend.room["place"] == "home")
        await owner.stop()
        owner = await self.join("Owner", token=owner.token, place="home")
        self.assertEqual(owner.room["place"], "downtown")
        await owner.send("say", text="Hello there")
        self.assertEqual((await owner.get("chat"))["text"], "Hello there")

    async def test_forged_layouts(self):
        clean = self.hub.catalogue.clean_layout
        chair, art = ["chair_dining", 1, 2, 3], ["art_cafe", 14, -2, 3]
        good = shared("beach", [chair, art], "wall_sage", "floor_marble")
        self.assertEqual(clean(good), (good, []))
        # Unknown, uncountable, misplaced and surplus pieces are left out.
        bad = [["gold_throne", 0, 0, 0], ["wall_sage", 0, 0, 0], ["cap", 0, 0, 0], ["art_cafe", 15, 0, 3], ["chair_dining", 0, 60, 0]]
        self.assertEqual(clean(shared("beach", [chair] + bad)), (shared("beach", [chair]), [row[0] for row in bad]))
        self.assertEqual(len(clean(shared(items=[chair] * 20))[0]["data"]["items"]), 12)
        deep = []
        for _ in range(200):
            deep = [deep]
        for forged in (None, [], dict(v=2), dict(v=1, data=[[0, 0, 0]] * 6), dict(shared(), v="2"), dict(shared(), path="x"),
                       dict(v=2, data=dict(shared()["data"], script="x")), shared("palace"), shared(["beach"]),
                       shared(wall="floor_oak"), shared(wall="res://x"), shared(floor=5), shared(items=[chair] * 141),
                       shared(items=[["chair_dining", 1e9, 0, 0]]), shared(items=[["chair_dining", "1", 0, 0]]),
                       shared(items=[["chair_dining", 0, 0, 4]]), shared(items=[["chair_dining", 0, 0]]),
                       shared(items=[["res://main.gd", 0, 0, 0]]), shared(items=[[5, 0, 0, 0]]), shared(items=[deep]),
                       shared(items=[["y" * 41, 0, 0, 0]]), shared(items=[["chair_dining", True, 0, 0]])):
            with self.assertRaises(ValueError, msg=str(forged)[:80]):
                clean(forged)
        cheat = await self.join("Cheat")
        await cheat.send("home", layout=shared(items=[["sofa_cloud", 99999, 0, 0]]))
        await cheat.until(lambda: cheat.closed)
        self.assertEqual(cheat.closed[0], 1008)
        cheat = await self.join("Cheat")
        with self.suppress_closed():
            await cheat.send("home", layout=shared(items=[["x" * 20000, 0, 0, 0]]))
        await cheat.until(lambda: cheat.closed)

    async def test_styled_homes(self):
        """Version 3: fine places, colours, sizes and the style of the room itself."""
        clean = self.hub.catalogue.clean_layout
        def styled(items=(), **style):
            return dict(v=3, data=dict(shared(items=items)["data"], style=style))
        rows = [["chair_dining", 1.3, 2, 3, {"a": 25, "s": 105, "w": "ebony", "k": "velvet"}], ["vase_olive", 0, 1, 0, {"l": 2}]]
        look = dict(walls={"1": "wall_brick"}, wall_paint={"3": "sage"}, panel={"2": "panel_slat"}, curtain="curtain_velvet", curtain_paint="plum",
                    door="p:green", view="view_sea", season="winter", light="cosy", level=130)
        self.assertEqual(clean(styled(rows, **look)), (styled(rows, **look), []))
        self.assertEqual(clean(shared(items=[["chair_dining", 1, 2, 3]]))[0]["v"], 2)   # an older game
        # What is not in the catalogue is left out; the player's photos never travel.
        odd = styled([["art_cafe", -12, 2, 1, {"photo": "Afterhours-1.png", "f": "res://x", "s": 9000, "h": 1.5, "x": 1}], ["chair_dining", 1.26, 2, 0]],
                     walls={"1": "floor_oak", "9": "wall_brick"}, curtain=["x"], door="p:none", level=900, script="x", season=5)
        self.assertEqual(clean(odd), (dict(v=3, data=shared(items=[["art_cafe", -12, 2, 1], ["chair_dining", 1.3, 2, 0]])["data"]), []))
        for forged in (styled([["chair_dining", 0, 0, 0, 5]]), styled([["chair_dining", 0, 0, 0, {}, {}]]), styled([["chair_dining", 0, 0, 0, dict.fromkeys(map(str, range(20)), 1)]]),
                       dict(v=3, data=dict(shared()["data"], style=[])), styled(walls=5), styled(**dict.fromkeys(map(str, range(30)), 1)),
                       dict(v=[3], data=shared()["data"]), dict(v=4, data=shared()["data"])):
            with self.assertRaises(ValueError, msg=str(forged)[:80]):
                clean(forged)

    # Together

    async def pair(self, model="female"):
        a, b = await self.join("Ira"), await self.join("Tao")
        for one in (a, b):
            await one.send("wear", look=outfit(model=model))
        await a.pose(x=0, z=6)
        await b.pose(x=1.5, z=6)
        await a.until(lambda: b.id in a.peers and a.poses.get(b.id, [0])[0] == 150 and a.peers[b.id]["look"]["model"] == model)
        await b.until(lambda: a.id in b.peers and b.peers[a.id]["look"]["model"] == model)
        return a, b

    async def test_duet(self):
        a, b = await self.pair()
        c = await self.join("Observer")
        await a.send("ask", id=b.id, duet="hug", x=.75, z=6, yaw=-1.5)
        asked = await b.get("asked")
        self.assertEqual((asked["id"], asked["name"], asked["duet"]), (a.id, "Ira", "hug"))
        self.assertEqual(self.hub.duets, {})   # nothing happens without a yes
        await b.send("answer", id=a.id, yes=True)
        seen = [await one.get("duet") for one in (a, b, c)]
        self.assertEqual(seen[0], seen[2])
        self.assertEqual((seen[0]["a"], seen[0]["b"], seen[0]["x"], seen[0]["z"]), (a.id, b.id, .75, 6))
        duet = self.hub.online[a.id].duet
        self.assertGreater(duet.start, time.monotonic() + .3)
        # The server holds both in place, whatever a client says.
        await a.pose(x=-9, z=-9)
        await asyncio.sleep(.2)
        self.assertAlmostEqual(self.hub.online[a.id].x, .5, delta=.02)
        self.assertAlmostEqual(self.hub.online[b.id].x, 1.0, delta=.02)
        late = await self.join("Late")
        self.assertEqual((await late.get("duet"))["n"], seen[0]["n"])
        duet.ends = time.monotonic()
        self.assertEqual((await c.get("duet_end"))["n"], seen[0]["n"])
        self.assertIsNone(self.hub.online[a.id].duet)

    async def test_duet_needs_consent(self):
        a, b = await self.pair()
        ask = dict(id=b.id, duet="hug", x=.75, z=6, yaw=0)
        await a.send("ask", **ask)
        await b.get("asked")
        await a.send("ask", **ask)
        await a.notice("Wait for the answer")
        await a.send("answer", id=b.id, yes=True)      # nobody can say yes for someone else
        await a.notice("too late")
        await b.send("answer", id=a.id, yes=False)
        await a.notice("not now")
        await a.send("ask", **ask)
        await a.notice("already said no")
        for rule, part in (("none", "does not take requests"), ("friends", "does not take requests")):
            await b.send("card", card=dict(status="", badges=[], asks=rule))
            await b.until(lambda: self.hub.online[b.id].card["asks"] == rule)
            await a.send("ask", **ask | dict(duet="high_five"))
            await a.notice(part)
        await self.befriend(a, b)
        await a.send("ask", **ask | dict(duet="high_five"))
        await b.get("asked")
        # An old question cannot be answered, and nobody is pulled across the room.
        waiting = self.hub.online[b.id].asked
        waiting[a.id] = (*waiting[a.id][:3], time.monotonic() - 1, 0)
        await b.send("answer", id=a.id, yes=True)
        await b.notice("did not work out")
        await a.send("ask", **ask | dict(duet="handshake", x=12))
        await a.notice("closer")
        self.assertEqual(self.hub.duets, {})
        for forged in (dict(duet="kiss"), dict(duet=["hug"]), dict(x="1"), dict(yaw=1e9), dict(id="x")):
            cheat = await self.join("Cheat")
            await cheat.send("ask", **ask | forged)
            await cheat.until(lambda: cheat.closed)
            self.assertEqual(cheat.closed[0], 1008, forged)

    async def test_duet_ends(self):
        a, b = await self.pair("male")

        async def dance(kind="dance_salsa"):
            self.hub.online[a.id].limits.clear()
            self.hub.online[b.id].limits.clear()
            await a.send("ask", id=b.id, duet=kind, x=.75, z=6, yaw=0)
            await b.get("asked")
            await b.send("answer", id=a.id, yes=True)
            await a.get("duet")
            self.assertEqual(len(self.hub.duets), 1)

        await dance()
        await b.send("stop")
        await a.get("duet_end")
        await dance()
        await a.send("cheese")
        self.assertEqual((await a.get("cheese"))["t"], (await b.get("cheese"))["t"])
        await b.send("enter", place="coast")
        await a.get("duet_end")
        await b.send("enter", place="downtown")
        await b.until(lambda: b.room["place"] == "downtown")
        await a.pose(x=0, z=6)
        await b.pose(x=1.5, z=6)
        await a.until(lambda: b.id in a.peers)
        await asyncio.sleep(.2)
        # Hand in hand the asker leads and the server moves the other along.
        await dance("hold_hands")
        duet = self.hub.online[a.id].duet
        duet.start = time.monotonic()
        await a.pose(x=.2, z=5, yaw=0)
        await a.until(lambda: self.hub.online[a.id].z == 5)
        self.assertAlmostEqual(self.hub.online[b.id].x, .82, delta=.02)
        self.assertAlmostEqual(self.hub.online[b.id].z, 5, delta=.02)
        await b.pose(x=9, z=9)
        await asyncio.sleep(.15)
        self.assertAlmostEqual(self.hub.online[b.id].z, 5, delta=.02)
        await a.send("block", id=b.id)
        await a.get("duet_end")
        self.assertEqual(self.hub.duets, {})

    async def test_duet_is_hidden_from_the_blocked(self):
        a, b = await self.pair()
        c = await self.join("Other")
        await c.until(lambda: a.id in c.peers and b.id in c.peers)
        await c.send("block", id=b.id)
        await c.until(lambda: b.id not in c.peers)
        c.inbox.clear()
        await a.send("ask", id=b.id, duet="dance_slow", x=.75, z=6, yaw=0)
        await b.get("asked")
        await b.send("answer", id=a.id, yes=True)
        await a.get("duet")
        await asyncio.sleep(.3)
        self.assertFalse([m for m in c.inbox if m["type"] == "duet"])
        self.assertNotIn(b.id, json.dumps([m for m in c.inbox if m["type"] == "tick"]))

    async def test_one_seat_each(self):
        a, b = await self.pair()
        await a.pose(x=2, y=.1, z=4, action="sit")
        await a.until(lambda: self.hub.online[a.id].seat)
        await b.pose(x=2, y=.1, z=4, action="sit")
        await b.get("stand")
        self.assertIsNone(self.hub.online[b.id].seat)
        await b.pose(x=2.62, y=.1, z=4, action="sit")
        await b.until(lambda: self.hub.online[b.id].seat)

    async def test_party(self):
        host, friend, guest = await self.join("Host"), await self.join("Friend"), await self.join("Guest")
        await self.befriend(host, friend)
        await self.befriend(host, guest)
        party = dict(title="dance", music="club", mood="lights")
        await host.send("party", party=party)
        await friend.notice("Host is having a party: Dance night.")
        await friend.until(lambda: [m for m in friend.inbox if m["type"] == "contacts"
                                    and m["contacts"].get(host.id, {}).get("party") == "dance"])
        await friend.send("visit", id=host.id, home=True)
        await friend.until(lambda: friend.room["place"] == "home")
        self.assertEqual(friend.room["party"], party)
        self.assertEqual(friend.room["guests"], [])
        # A guest list shuts out everybody who is not on it, also those inside.
        await host.send("guests", ids=[guest.id, "0" * 16])
        await host.send("home", access="list")
        await friend.until(lambda: friend.room["place"] == "downtown")
        await friend.send("visit", id=host.id, home=True)
        await friend.notice("not open")
        await guest.send("visit", id=host.id, home=True)
        await guest.until(lambda: guest.room["place"] == "home")
        self.assertEqual(self.hub.homes[host.id].guests, {guest.id})
        await host.send("party", party=dict(party, music="home"))
        await guest.until(lambda: [m for m in guest.inbox if m["type"] == "party" and m["party"]["music"] == "home"])
        await host.send("party", party=None)
        await guest.until(lambda: [m for m in guest.inbox if m["type"] == "party" and m["party"] is None])
        await host.send("party", party=dict(party, title="Free text <b>"))
        await host.until(lambda: host.closed)
        self.assertEqual(host.closed[0], 1008)

    async def test_gifts(self):
        a, b, c = await self.join("Giver"), await self.join("Friend"), await self.join("Stranger")
        price = SHARED.prices["cap"]
        gift = dict(id=b.id, item="cap", price=price, request="a" * 16)

        async def give(**changes):
            self.hub.online[a.id].limits.clear()
            a.inbox.clear()
            await a.send("gift", **gift | changes)
            return (await a.get("gifted"))["problem"], (await a.get("wallet"))

        self.assertIn("for friends", (await give())[0])
        await self.befriend(a, b)
        # The starter Credits cannot be passed on.
        problem, wallet = await give()
        self.assertIn("daily bonuses", problem)
        self.assertEqual((wallet["balance"], wallet["giftable"]), (500, 0))
        await a.send("bonus")
        await a.notice("Daily bonus")
        for _ in range(3):     # repeated after a lost answer: paid and delivered once
            problem, wallet = await give()
            self.assertEqual((problem, wallet["balance"], wallet["giftable"]), ("", 600 - price, 100 - price))
        arrived = await b.get("gift")
        self.assertEqual((arrived["item"], arrived["name"]), ("cap", "Giver"))
        await b.send("unwrap", n=arrived["n"])
        await b.until(lambda: [m for m in b.inbox if m["type"] == "wallet" and m["owned"] == ["cap"]])
        self.assertEqual(self.hub.economy.wrapped(b.id), [])
        await b.send("wear", look=outfit(accessories={"head": "cap"}))
        await a.until(lambda: a.peers.get(b.id, {}).get("look", {}).get("wear", {}).get("accessories") == {"head": "cap"})
        self.assertIn("already has", (await give(request="b" * 16))[0])
        self.assertIn("already used", (await give(item="beanie", price=SHARED.prices["beanie"]))[0])
        self.assertIn("price", (await give(price=1, request="c" * 16))[0])
        self.assertIn("not sold", (await give(item="sofa_cloud", request="d" * 16))[0])
        self.assertIn("for friends", (await give(id=c.id, request="e" * 16))[0])
        economy = self.hub.economy
        for i in range(12):
            economy.bonus(a.id, f"2026-01-{i + 1:02d}")
        for i, item in enumerate(("beanie", "round_glasses")):
            self.assertEqual((await give(item=item, price=SHARED.prices[item], request=f"f{i}" * 8))[0], "")
        self.assertIn("3 gifts a day", (await give(item="sunglasses", price=SHARED.prices["sunglasses"], request="g" * 16))[0])
        # Offline friends find it at the next login.
        await b.stop()
        again = await self.join("Friend", token=b.token)
        self.assertEqual({(await again.get("gift"))["item"] for _ in range(2)}, {"beanie", "round_glasses"})

    async def test_card(self):
        a, b = await self.join("Ira"), await self.join("Tao")
        await b.until(lambda: a.id in b.peers)
        self.assertEqual(b.peers[a.id]["card"], dict(status="", badges=[], asks=True))
        await a.send("card", card=dict(status="dance", badges=["Luma", "Moon", "Café Sol"], asks="none"))
        shown = await b.get("card")
        self.assertEqual(shown["card"], dict(status="dance", badges=["Café Sol", "Luma"], asks=False))
        await a.stop()
        a = await self.join("Ira", token=a.token)
        self.assertEqual((await a.get("mycard"))["card"]["asks"], "none")
        for forged in (dict(status="call me 555"), dict(badges=["x"] * 41), dict(asks="maybe"), dict(bio="hello")):
            cheat = await self.join("Cheat")
            await cheat.send("card", card=dict(status="", badges=[], asks="all") | forged)
            await cheat.until(lambda: cheat.closed)
            self.assertEqual(cheat.closed[0], 1008, forged)

    async def test_person(self):
        catalogue = self.hub.catalogue
        catalogue.person = {"face": {"ids": {"female": ["f1"], "male": ["m1"]}}, "skin": {"range": [0, 9]},
                            "hair": {"ids": ["bob", ""]}, "tune": {"range": [-5, 5], "count": 3}}
        look = dict(outfit(), person=dict(face="f1", skin=3, hair="", tune=[1, 0, -5]))
        self.assertEqual(catalogue.clean_look(look, set())[0]["person"], look["person"])
        odd = dict(outfit(), person=dict(face="m1", skin=12, hair="res://x", tune=[1, 2], wings=4))
        self.assertNotIn("person", catalogue.clean_look(odd, set())[0])
        self.assertNotIn("person", catalogue.clean_look(dict(look, model=""), set())[0])
        for forged in ([], "x", {str(i): 1 for i in range(30)}, dict(face="x" * 700), {"../x": 1}):
            with self.assertRaises(ValueError):
                catalogue.clean_look(dict(outfit(), person=forged), set())

    async def test_whole_people(self):
        """What the dressing room sends arrives; faces of residents and wild values do not."""
        catalogue = self.hub.catalogue
        person = dict(face="w_amara", build="soft", height=2, skin="Honey", eyes="Green", hair="Copper", lips="Red", lids="Gold",
                      cheeks="Rose", top="Navy", under="", bottom="", shoes="Black")
        a, b = await self.join("Ira"), await self.join("Tao")
        await a.send("wear", look=dict(outfit(), person=person))
        await b.until(lambda: b.peers.get(a.id, {}).get("look", {}).get("person") == person)
        for face in ("r_mara", "f1", "w_dante"):
            self.assertNotIn("person", catalogue.clean_look(dict(outfit(), person=dict(person, face=face)), set())[0])
        tamed = catalogue.clean_look(dict(outfit(), person=dict(face="w_amara", skin="Plaid", height=9, outfit="o_celeste")), set())[0]
        self.assertEqual(tamed["person"], dict(face="w_amara"))

    async def test_trousers_of_another_outfit(self):
        """They go into a place of their own and have to be owned like the outfit they are from."""
        clean = self.hub.catalogue.clean_look
        look, denied = clean(outfit(outfits={"outfit": "o_lena", "legs": "o_noor"}), {"o_lena"})
        self.assertEqual((look["wear"]["outfits"], denied), ({"outfit": "o_lena"}, ["o_noor"]))
        look, denied = clean(outfit(outfits={"outfit": "o_lena", "legs": "o_noor"}), {"o_lena", "o_noor"})
        self.assertEqual((look["wear"]["outfits"], denied), ({"outfit": "o_lena", "legs": "o_noor"}, []))
        look, denied = clean(outfit(outfits={"outfit": "o_bella", "legs": "o_bella"}), set())
        self.assertEqual((look["wear"]["outfits"], denied), ({"legs": "o_bella"}, ["o_bella"]))
        self.assertEqual(clean(outfit(outfits={"outfit": "o_lena", "legs": "cap"}), {"o_lena", "cap"})[1], ["cap"])
        self.assertEqual(clean(dict(outfit(), person=dict(face="w_aisha", hair="Emerald")), set())[0]["person"], dict(face="w_aisha", hair="Emerald"))

    async def test_an_older_app_still_gets_in(self):
        """Builds before 0.10 send garments and people made of parts: accepted, without them."""
        old = dict(model="female", look=LOOK, colors={"knit_sweater": "Navy"}, person=dict(face="f1", skin=3, tune=[0] * 6),
                   wear=dict(garments={"top": "knit_sweater"}, accessories={"head": "cap"}))
        accepted, denied = self.hub.catalogue.clean_look(old, {"cap"})
        self.assertEqual(accepted["wear"], dict(accessories={"head": "cap"}))
        self.assertEqual(denied, ["knit_sweater"])
        self.assertNotIn("person", accepted)

    async def test_retired_clothes_are_paid_back_once(self):
        a = await self.join("Ira")
        economy = self.hub.economy
        sku, price = next(iter(self.hub.catalogue.retired.items()))
        economy.db.execute("INSERT INTO purchases(buyer,request_id,sku,price,payout) VALUES (?,?,?,?,0)", (a.id, "old", sku, price))
        self.assertEqual(economy.balance(a.id), 500 - price)
        for _ in range(2):
            again = await self.join("Ira", token=a.token)
            wallet = await again.get("wallet")
            self.assertEqual((wallet["balance"], wallet["owned"]), (500, []))
        self.assertIn("refund_" + sku, [row["sku"] for row in economy.history(a.id)])

    async def test_export_and_erase(self):
        a, b = await self.join("Ira"), await self.join("Tao")
        await self.befriend(a, b)
        await a.send("bonus")
        await a.notice("Daily bonus")
        await a.send("gift", id=b.id, item="cap", price=SHARED.prices["cap"], request="a" * 16)
        await a.get("gifted")
        await a.send("buy", item="beanie", price=SHARED.prices["beanie"], request="b" * 16)
        await a.get("bought")
        await a.send("recovery")
        code = (await a.get("recovery"))["code"]
        await a.send("export")
        text = (await a.get("export"))["data"]
        data = json.loads(text)
        self.assertEqual((data["name"], data["contacts"], data["has_recovery_code"]), ("Ira", [dict(name="Tao", status="friend")], True))
        self.assertEqual({row["sku"] for row in data["economy"]["movements"]}, {"starter", "daily_bonus", "gift_cap", "beanie"})
        for secret in (a.token, code, b.id):
            self.assertNotIn(secret, text)
        await a.send("erase", name="Somebody")
        await a.notice("Nothing was deleted")
        await a.send("erase", name="Ira")
        await a.until(lambda: a.closed)
        self.assertEqual(a.closed[0], 4002)
        await b.until(lambda: a.id not in b.peers and not self.hub.online[b.id].contacts)
        for path in (self.path,):
            db = sqlite3.connect(path)
            tables = [row[0] for row in db.execute("SELECT name FROM sqlite_master WHERE type='table'")]
            for table in tables:
                self.assertNotIn(a.id, str(db.execute(f"SELECT * FROM {table}").fetchall()), table)
            db.close()
        self.assertEqual(self.hub.economy.inventory(b.id), ["cap"])
        await self.refused("Guest unavailable", token=a.token)
        await self.refused("not valid", recover=code)

    async def test_reports_outlive_the_account(self):
        a, b, c = await self.join("Ira"), await self.join("Tao"), await self.join("Noa")
        for one in (b, c):
            await one.until(lambda: a.id in one.peers)
            await one.send("report", id=a.id, reason="chat")
            await one.notice("Report saved")
        await c.send("report", id=b.id, reason="name")
        await c.notice("Report saved")
        await a.send("recovery")
        code = (await a.get("recovery"))["code"]
        await a.send("erase", name="Ira")
        await a.until(lambda: a.closed)
        await c.send("erase", name="Noa")
        await c.until(lambda: c.closed)
        db = self.hub.store.db
        rows = db.execute("SELECT * FROM reports").fetchall()
        self.assertEqual(len(rows), 3)
        for secret in (a.id, c.id, "Ira", "Noa"):
            self.assertNotIn(secret, str(rows))
        about = db.execute("SELECT DISTINCT target,reason,julianday(expires)-julianday('now') FROM reports WHERE target LIKE 'case-%'").fetchall()
        self.assertEqual((len(about), about[0][1], round(about[0][2])), (1, "chat", 90))
        self.assertEqual(db.execute("SELECT count(DISTINCT reporter) FROM reports WHERE target=?", (about[0][0],)).fetchone()[0], 2)
        self.assertEqual(db.execute("SELECT reason,expires FROM reports WHERE target=?", (b.id,)).fetchall(), [("name", None)])
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            admin.main(["--db", self.path, "reports"])
        self.assertIn("(deleted account)", out.getvalue())
        self.assertIn(about[0][0], out.getvalue())
        # A banned player who has the data deleted stays out with the old key and code.
        await b.send("recovery")
        other = (await b.get("recovery"))["code"]
        with self.assertRaises(SystemExit):
            admin.main(["--db", self.path, "erase", b.id])
        admin.main(["--db", self.path, "ban", b.id])
        self.hub.drop_banned()
        await b.until(lambda: b.closed)
        await self.refused("not valid", recover=other)
        admin.main(["--db", self.path, "erase", b.id])
        for one, written in ((a, code), (b, other)):
            await self.refused("Guest unavailable", token=one.token)
            await self.refused("not valid", recover=written)
        self.assertNotIn(b.id, str(db.execute("SELECT * FROM reports").fetchall()))
        # Ninety days later the server forgets, by itself.
        self.assertEqual(self.hub.store.expire_cases(), 0)
        db.execute("UPDATE reports SET expires=datetime('now','-1 second')")
        await self.halt()
        await self.start(**self.settings)
        for _ in range(40):
            left = self.hub.store.db.execute("SELECT count(*) FROM reports").fetchone()[0]
            if not left:
                break
            await asyncio.sleep(.05)
        self.assertEqual(left, 0)

    async def test_version_two_database(self):
        await self.halt()
        os.unlink(self.path)
        old = sqlite3.connect(self.path)
        old.executescript("""CREATE TABLE profiles(uid TEXT PRIMARY KEY, digest TEXT UNIQUE NOT NULL, name TEXT NOT NULL,
            look TEXT NOT NULL, banned INTEGER NOT NULL DEFAULT 0);
            CREATE TABLE reports(reporter TEXT, target TEXT, created TEXT DEFAULT CURRENT_TIMESTAMP);""")
        old.execute("INSERT INTO profiles VALUES ('0123456789abcdef',?,'Ira',?,0)",
                    (main.Store.__init__.__globals__["digest"]("token"), encode(LOOK | dict(top=3))))
        old.commit()
        old.close()
        await self.start(**self.settings)
        a = await self.join("Ira", token="token")
        self.assertEqual((await a.get("wearing"))["look"]["look"]["top"], 3)

    async def test_two_games(self):
        """Two separate Godot processes play together; see smoke.gd."""
        await godot_pair(self.url, self.temp.name)

    async def test_two_friends(self):
        """The same for being together: hug, dance, photo, stroll, party, gift, deletion."""
        await godot_pair(self.url, self.temp.name, "social")


async def godot_pair(url, folder, part=""):
    root = Path(__file__).resolve().parents[1]
    procs = []
    for role in ("one", "two"):
        home = Path(folder) / role
        home.mkdir()
        env = dict(os.environ, XDG_DATA_HOME=str(home), TEST_ROOM=url, TEST_ROLE=role, TEST_PART=part, AFTERHOURS_TEST="1")
        procs.append(await asyncio.create_subprocess_exec(
            "godot", "--headless", "--path", root / "client", "--script", root / "server/smoke.gd",
            env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT))
    try:
        async def follow(proc):
            out = await proc.communicate()
            if proc.returncode:   # the other game would only wait for this one
                for peer in procs:
                    if peer.returncode is None:
                        peer.kill()
            return out
        results = await asyncio.wait_for(asyncio.gather(*map(follow, procs)), 130)
        for role, (out, _) in zip(("one", "two"), results):
            print(f"--- game {role}\n{out.decode(errors='replace')}", file=sys.stderr)
        for role, proc, (out, _) in zip(("one", "two"), procs, results):
            text = out.decode(errors="replace")
            if proc.returncode or "ERROR:" in text or "SMOKE PASS" not in text:
                raise AssertionError(f"Game {role} failed")
    finally:
        for proc in procs:
            if proc.returncode is None:
                proc.kill()
                await proc.wait()


if __name__ == "__main__":
    unittest.main()
