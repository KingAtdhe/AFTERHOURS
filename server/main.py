"""Small, single-process authoritative downtown server for trusted playtests."""

import argparse
import asyncio
import hashlib
import json
import math
import re
import secrets
import sqlite3
import time
import unicodedata
from collections import deque
from contextlib import suppress
from dataclasses import dataclass, field

from websockets.asyncio.server import ServerConnection, serve
from websockets.exceptions import ConnectionClosed

LEGACY = ("skin", "hair", "top", "bottom", "style")
APPEARANCE = LEGACY + ("eyes", "face")
DEFAULT = dict.fromkeys(APPEARANCE, 0)
NEAR = 25.0
MAX_SPEED = 8.0
LIMIT = 32


def encode(data):
    return json.dumps(data, ensure_ascii=False, separators=(",", ":"), allow_nan=False)


def decode(raw):
    if not isinstance(raw, str):
        raise ValueError
    data = json.loads(raw)
    if not isinstance(data, dict):
        raise ValueError
    return data


def allowed(history, count, seconds):
    now = time.monotonic()
    while history and history[0] <= now - seconds:
        history.popleft()
    if len(history) >= count:
        return False
    history.append(now)
    return True


@dataclass
class Guest:
    socket: ServerConnection
    uid: str
    name: str
    look: dict
    blocked: set
    version: int = 1
    x: float = 0.0
    z: float = 6.0
    yaw: float = 0.0
    action: str = ""
    last_move: float = field(default_factory=time.monotonic)
    packets: deque = field(default_factory=deque)
    chats: deque = field(default_factory=deque)
    reports: deque = field(default_factory=deque)
    visible: set = field(default_factory=set)
    last_snapshot: str = ""
    last_sent: float = 0.0

    def pose(self, packet):
        look = packet.get("look")
        if not isinstance(look, dict) or set(look) not in (set(LEGACY), set(APPEARANCE)):
            raise ValueError
        if not all(type(v) in (float, int) and v in range(4) for v in look.values()):
            raise ValueError
        action = packet.get("action")
        if action not in ("", "wave", "dance"):
            raise ValueError
        x, z, yaw = [packet.get(key) for key in ("x", "z", "yaw")]
        if not all(type(v) in (float, int) and math.isfinite(v) for v in (x, z, yaw)):
            raise ValueError
        now = time.monotonic()
        # A late packet never accumulates more than 350ms of travel.
        budget = min(.35, now - self.last_move) * MAX_SPEED
        self.last_move = now
        dx = max(-14, min(14, x)) - self.x
        dz = max(-12, min(12, z)) - self.z
        scale = min(1.0, budget / max(1e-8, math.hypot(dx, dz)))
        self.x += scale * dx
        self.z += scale * dz
        self.yaw = math.remainder(yaw, math.tau)
        self.action = action
        self.look = DEFAULT | {key: int(value) for key, value in look.items()}

    def public(self, version):
        look = self.look if version == 2 else {k: self.look[k] for k in LEGACY}
        return dict(name=self.name, look=look, x=round(self.x, 3),
                    z=round(self.z, 3), yaw=round(self.yaw, 3), action=self.action)

    def sees(self, other):
        return (other is not self and other.uid not in self.blocked
                and self.uid not in other.blocked
                and math.hypot(self.x - other.x, self.z - other.z) <= NEAR)


class Downtown:
    def __init__(self, path):
        self.online = {}
        self.db = sqlite3.connect(path, isolation_level=None)
        self.db.executescript("""
            PRAGMA journal_mode=WAL;
            CREATE TABLE IF NOT EXISTS profiles(
                uid TEXT PRIMARY KEY, digest TEXT UNIQUE NOT NULL, name TEXT NOT NULL,
                look TEXT NOT NULL, banned INTEGER NOT NULL DEFAULT 0);
            CREATE TABLE IF NOT EXISTS blocks(
                owner TEXT, target TEXT, PRIMARY KEY(owner, target));
            CREATE TABLE IF NOT EXISTS requests(
                sender TEXT, recipient TEXT, PRIMARY KEY(sender, recipient));
            CREATE TABLE IF NOT EXISTS reports(
                reporter TEXT, target TEXT, created TEXT DEFAULT CURRENT_TIMESTAMP);
        """)

    def login(self, socket, data):
        if data.get("type") != "join":
            raise ValueError
        name = data.get("name")
        token = data.get("token", "")
        if not isinstance(name, str) or not re.fullmatch(r"[a-zA-Z0-9_][a-zA-Z0-9_ ]{0,18}[a-zA-Z0-9_]", name):
            raise ValueError
        if not isinstance(token, str):
            raise ValueError
        if token:
            digest = hashlib.sha256(token.encode()).hexdigest()
            row = self.db.execute("SELECT uid,look FROM profiles WHERE digest=? AND banned=0",
                                  (digest,)).fetchone()
            if not row or row[0] in self.online:
                raise PermissionError
            uid, look = row
            self.db.execute("UPDATE profiles SET name=? WHERE uid=?", (name, uid))
        else:
            token = secrets.token_urlsafe(32)
            digest = hashlib.sha256(token.encode()).hexdigest()
            uid, look = secrets.token_hex(8), encode(DEFAULT)
            self.db.execute("INSERT INTO profiles(uid,digest,name,look) VALUES (?,?,?,?)",
                            (uid, digest, name, look))
        blocked = {r[0] for r in self.db.execute("SELECT target FROM blocks WHERE owner=?", (uid,))}
        version = 2 if data.get("version") == 2 else 1
        return Guest(socket, uid, name, DEFAULT | json.loads(look), blocked, version), token

    async def refresh(self, *ids):
        for uid in ids:
            user = self.online.get(uid)
            if not user:
                continue
            rows = self.db.execute("""
                SELECT p.uid,p.name,
                    CASE WHEN sent.sender IS NULL THEN 'incoming'
                         WHEN got.sender IS NULL THEN 'outgoing'
                         ELSE 'friend' END AS status
                FROM profiles p
                LEFT JOIN requests sent ON sent.sender=? AND sent.recipient=p.uid
                LEFT JOIN requests got ON got.recipient=? AND got.sender=p.uid
                WHERE sent.sender IS NOT NULL OR got.sender IS NOT NULL
            """, (uid, uid))
            contacts = {key: dict(name=name, status=status,
                                  online=status == "friend" and key in self.online)
                        for key, name, status in rows}
            with suppress(ConnectionClosed, TimeoutError):
                await asyncio.wait_for(user.socket.send(encode(dict(type="contacts", contacts=contacts))), .4)

    def contacts(self, uid):
        return {r[0] for r in self.db.execute("""
            SELECT recipient FROM requests WHERE sender=?
            UNION SELECT sender FROM requests WHERE recipient=?
        """, (uid, uid))}

    def friends(self, uid, target):
        return uid != target and self.db.execute("""
            SELECT COUNT(*) FROM requests WHERE (sender=? AND recipient=?)
            OR (sender=? AND recipient=?)
        """, (uid, target, target, uid)).fetchone()[0] == 2

    async def dispatch(self, user, packet):
        kind = packet.get("type")
        if kind == "pose":
            user.pose(packet)
            return
        if kind in ("say", "dm"):
            message = packet.get("text")
            if not isinstance(message, str):
                raise ValueError
            if (not 1 <= len(message.strip()) <= len(message) <= 160
                    or any(unicodedata.category(c).startswith("C") for c in message)
                    or re.search(r"(?i)https?://|www\.|@|(?:\d[ .()+-]*){7}", message)
                    or not allowed(user.chats, 4, 8)):
                await user.socket.send(encode(dict(type="notice", text="Chat filtered or sent too quickly.")))
                return
            if kind == "dm":
                target = packet.get("id")
                if not isinstance(target, str):
                    raise ValueError
                peer = self.online.get(target)
                if (not peer or peer.version != 2 or user.version != 2
                        or target in user.blocked or user.uid in peer.blocked
                        or not self.friends(user.uid, target)):
                    await user.socket.send(encode(dict(type="notice", text="Friend unavailable.")))
                    return
                try:
                    line = dict(type="dm", id=user.uid, text=message.strip(), outgoing=False)
                    await asyncio.wait_for(peer.socket.send(encode(line)), .4)
                except (ConnectionClosed, TimeoutError):
                    await user.socket.send(encode(dict(type="notice", text="Delivery unconfirmed.")))
                    return
                await user.socket.send(encode(dict(line, id=target, outgoing=True)))
                return
            line = encode(dict(type="chat", text=f"{user.name} · {user.uid[:4]}   {message.strip()}"))
            for peer in list(self.online.values()):
                if peer is user or peer.sees(user):
                    with suppress(ConnectionClosed, TimeoutError):
                        await asyncio.wait_for(peer.socket.send(line), .2)
            return
        if kind in ("befriend", "unfriend", "block", "report"):
            target = packet.get("id")
            if not isinstance(target, str):
                raise ValueError
            known = self.contacts(user.uid)
            peer = self.online.get(target)
            nearby = peer and target in user.visible and user.sees(peer)
            if target not in known and not nearby:
                await user.socket.send(encode(dict(type="notice", text="Player is no longer nearby.")))
                return
            if kind in ("unfriend", "block"):
                self.db.execute("""DELETE FROM requests WHERE (sender=? AND recipient=?)
                                   OR (sender=? AND recipient=?)""", (target, user.uid, user.uid, target))
            if kind == "befriend":
                if target not in known and (len(known) >= 64 or len(self.contacts(target)) >= 64):
                    await user.socket.send(encode(dict(type="notice", text="Contact limit reached.")))
                    return
                self.db.execute("INSERT OR IGNORE INTO requests VALUES (?,?)", (user.uid, target))
                text = "Friend request saved."
            elif kind == "unfriend":
                text = "Contact removed."
            elif kind == "block":
                user.blocked.add(target)
                self.db.execute("INSERT OR IGNORE INTO blocks VALUES (?,?)", (user.uid, target))
                text = "Player blocked."
            elif allowed(user.reports, 3, 60):
                self.db.execute("INSERT INTO reports(reporter,target) VALUES (?,?)", (user.uid, target))
                text = "Report recorded."
            else:
                text = "Report limit reached. Try later."
            if kind != "report":
                await self.refresh(user.uid, target)
            await user.socket.send(encode(dict(type="notice", text=text)))
            return
        raise ValueError

    async def handle(self, socket):
        user = None
        try:
            request = decode(await asyncio.wait_for(socket.recv(), 6))
            if len(self.online) >= LIMIT:
                await socket.close(1013, "Room full")
                return
            user, token = self.login(socket, request)
            self.online[user.uid] = user
            await socket.send(encode(dict(type="joined", token=token, id=user.uid)))
            await self.refresh(user.uid, *self.contacts(user.uid))
            async for raw in socket:
                if not allowed(user.packets, 32, 1):
                    await socket.close(1008, "Slow down")
                    return
                await self.dispatch(user, decode(raw))
        except PermissionError:
            await socket.close(1008, "Guest unavailable")
        except (ValueError, RecursionError, OverflowError, TimeoutError):
            await socket.close(1008, "Invalid request")
        except ConnectionClosed:
            pass
        finally:
            if user:
                del self.online[user.uid]
                self.db.execute("UPDATE profiles SET look=? WHERE uid=?", (encode(user.look), user.uid))

                await self.refresh(*self.contacts(user.uid))

    async def publish(self, user, peers):
        view = {peer.uid: peer.public(user.version) for peer in peers if user.sees(peer)}
        wire = encode(dict(type="snapshot", peers=view))
        if wire != user.last_snapshot or time.monotonic() - user.last_sent >= 15:
            try:
                await asyncio.wait_for(user.socket.send(wire), .5)
                user.visible = set(view)
                user.last_snapshot = wire
                user.last_sent = time.monotonic()
            except (TimeoutError, ConnectionClosed):
                await user.socket.close(1013, "Slow connection")

    async def tick(self):
        while True:
            await asyncio.sleep(.1)
            peers = list(self.online.values())
            await asyncio.gather(*(self.publish(user, peers) for user in peers))


async def run(args):
    room = Downtown(args.db)
    async with serve(room.handle, args.host, args.port, max_size=2048, max_queue=8,
                     close_timeout=1, compression=None, origins=[None]):
        print(f"Downtown listening on {args.host}:{args.port}", flush=True)
        await room.tick()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", default="afterhours.sqlite3")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8765)
    with suppress(KeyboardInterrupt):
        asyncio.run(run(parser.parse_args()))
