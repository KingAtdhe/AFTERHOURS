"""AFTERHOURS online server: one process, several rooms, SQLite. See README.md."""

import argparse
import asyncio
import json
import math
import os
import re
import secrets
import signal
import time
from collections import deque
from contextlib import suppress
from dataclasses import dataclass, field
from http import HTTPStatus

from websockets.asyncio.server import ServerConnection, serve
from websockets.exceptions import ConnectionClosed

from economy import DAILY_BONUS, Economy
from rules import Catalogue, WordFilter, decode, encode, number, whole
from social import Together
from store import MAX_CONTACTS, Store, code, normal_code

VERSION = 4
NEAR = 25.0           # others appear within this distance ...
FAR = 28.0            # ... and stay until they are further than this
MAX_SPEED = 8.0       # metres per second; running is 4.65
BURST = 5.0           # metres a late packet may still catch up
TICK = .1
HOME_GRACE = 30.0     # seconds a home survives its owner's lost connection
REASONS = {"chat", "name", "behaviour", "other"}
OUTDATED = "This server needs a newer AFTERHOURS. Update the app to play online."


@dataclass
class Settings:
    db: str = "afterhours.sqlite3"
    host: str = "127.0.0.1"
    port: int = 8765
    max_players: int = 200
    room_size: int = 24
    home_size: int = 12
    # Per network address and minute. Phones of one operator can share an address.
    joins_per_minute: int = 30
    accounts_per_hour: int = 20
    recoveries_per_hour: int = 10
    connections_per_address: int = 16
    trust_proxy: bool = False

    @classmethod
    def from_env(cls, env):
        values = {}
        for name, default in vars(cls()).items():
            raw = env.get("AFTERHOURS_" + name.upper())
            if raw not in (None, ""):
                values[name] = raw.lower() in ("1", "true", "yes") if isinstance(default, bool) else type(default)(raw)
        return cls(**values)


def allowed(history, count, seconds):
    now = time.monotonic()
    while history and history[0] <= now - seconds:
        history.popleft()
    if len(history) >= count:
        return False
    history.append(now)
    return True


class Limits:
    """Sliding windows per key, forgotten when unused."""

    def __init__(self):
        self.windows = {}

    def ok(self, key, count, seconds):
        if len(self.windows) > 5000:
            old = time.monotonic() - 3600
            self.windows = {k: v for k, v in self.windows.items() if v and v[-1] > old}
        return allowed(self.windows.setdefault(key, deque()), count, seconds)


class Room:
    def __init__(self, place, title, bounds, size, copy=1, owner=""):
        self.place, self.title, self.bounds, self.size = place, title, bounds, size
        self.copy, self.owner = copy, owner
        self.members = {}
        # Homes only.
        self.access = "closed"
        self.code = ""
        self.layout = None
        self.admitted = set()
        self.barred = set()
        self.guests = set()
        self.party = None
        self.expires = 0.0

    @property
    def full(self):
        return len(self.members) >= self.size


@dataclass(eq=False)
class Guest:
    socket: ServerConnection
    uid: str
    name: str
    look: dict
    blocked: dict
    contacts: dict
    owned: set
    refunded: int = 0      # items no longer sold that were paid back just now
    room: Room = None
    x: float = 0.0
    y: float = 0.0
    z: float = 6.0
    yaw: float = 0.0
    seat: tuple = None
    action: str = ""
    fresh: bool = True
    travel: float = BURST
    moved: float = field(default_factory=time.monotonic)
    clock: float = None
    sampled: float = 0.0
    limits: dict = field(default_factory=dict)
    card: dict = None
    duet: object = None
    asked: dict = field(default_factory=dict)      # uid of the asker -> (duet, x, z, until, yaw)
    refusals: dict = field(default_factory=dict)
    told: set = field(default_factory=set)         # numbers of the duets this player was shown
    erased: bool = False
    said: deque = field(default_factory=lambda: deque(maxlen=3))
    said_at: float = 0.0
    entries: int = 0      # rooms entered; poses meant for an earlier room are ignored
    ticked: float = 0.0
    visible: set = field(default_factory=set)
    sent: dict = field(default_factory=dict)
    out: asyncio.Queue = field(default_factory=asyncio.Queue)

    def limit(self, key, count, seconds):
        return allowed(self.limits.setdefault(key, deque()), count, seconds)

    def send(self, **data):
        self.post(encode(data))

    def post(self, line):
        if self.out.qsize() < 400:
            self.out.put_nowait(line)
        else:
            self.socket.transport.abort()

    def notice(self, text):
        self.send(type="notice", text=text)

    async def write(self):
        with suppress(ConnectionClosed, TimeoutError):
            while (line := await self.out.get()) is not None:
                await asyncio.wait_for(self.socket.send(line), 10)
            await self.socket.close(4002, "Deleted")
            return
        self.socket.transport.abort()

    def pose(self, packet, catalogue):
        values = [number(packet.get(key), 1000) for key in ("x", "y", "z", "yaw")]
        action = packet.get("action")
        if not isinstance(action, str) or (action and action not in catalogue.actions):
            raise ValueError("Unknown action")
        sent_at = number(packet.get("t"), 1e12)
        x0, z0, x1, z1 = self.room.bounds
        x, z = max(x0, min(x1, values[0])), max(z0, min(z1, values[2]))
        y, yaw = max(-3.0, min(8.0, values[1])), math.remainder(values[3], math.tau)
        if whole(packet.get("n"), 0, 1e9) != self.entries:
            return
        now = time.monotonic()
        # The client's clock spaces the samples evenly; it can only make them older.
        offset = now * 1000 - sent_at
        self.clock = offset if self.clock is None or offset < self.clock or offset > self.clock + 5000 \
            else self.clock + .02 * (offset - self.clock)
        self.sampled = max(now - 1.0, min(now, (sent_at + self.clock) / 1000))
        self.travel = min(BURST, self.travel + (now - self.moved) * MAX_SPEED)
        self.moved = now
        if self.duet:
            item = catalogue.duets[self.duet.kind]
            if not item.get("walk") or self.duet.a is not self or now < self.duet.start:
                return   # both stand where the emote needs them
            action = ""
        self.action = catalogue.shows(action, self.visible_look(catalogue)["model"])
        if action == "sit":
            # Seats are reached without walking, and standing up returns to the feet.
            near = math.hypot(x - self.x, z - self.z) <= 20 or self.fresh
            wanted = (x, y, z, yaw) if near else (self.x, self.y, self.z, yaw)
            if self.seat is None and any(
                    peer is not self and peer.seat and math.dist(peer.seat[:3], wanted[:3]) < .3
                    for peer in self.room.members.values()):
                self.action = ""
                self.send(type="stand")
                return
            self.seat = wanted
            return
        self.seat = None
        dx, dz = x - self.x, z - self.z
        distance = math.hypot(dx, dz)
        part = 1.0 if self.fresh or distance <= self.travel else self.travel / distance
        if not self.fresh:
            self.travel -= part * distance
        self.fresh = False
        self.x += part * dx
        self.z += part * dz
        self.y, self.yaw = y, yaw

    def place(self):
        return self.seat or (self.x, self.y, self.z, self.yaw)

    def sees(self, other):
        if other is self or other.room is not self.room or other.uid in self.blocked or self.uid in other.blocked:
            return False
        ax, _, az, _ = self.place()
        bx, _, bz, _ = other.place()
        return math.hypot(ax - bx, az - bz) <= (FAR if other.uid in self.visible else NEAR)

    def visible_look(self, catalogue):
        return self.look or catalogue.plain_look()


class Hub(Together):
    def __init__(self, settings=None, **changes):
        self.settings = settings or Settings(**changes)
        self.catalogue = Catalogue()
        self.words = WordFilter()
        self.store = Store(self.settings.db)
        self.economy = Economy(self.settings.db, self.catalogue.prices, self.catalogue.retired)
        self.limits = Limits()
        self.online = {}
        self.addresses = {}
        self.districts = {key: [self._district(key, 1)] for key in self.catalogue.districts}
        self.homes = {}
        self.duets = {}
        self.duet_count = 0
        self.tick_ms = deque(maxlen=600)

    def close(self):
        self.store.close()
        self.economy.close()

    # Rooms

    def _district(self, key, copy):
        entry = self.catalogue.districts[key]
        return Room(key, entry["title"], entry["bounds"], self.settings.room_size, copy)

    def open_district(self, key, user=None):
        """The copy with most friends, then the fullest one that has space, else a new one."""
        if user and user.room in self.districts[key]:
            return user.room
        rooms = [room for room in self.districts[key] if not room.full]
        if not rooms:
            used = {room.copy for room in self.districts[key]}
            room = self._district(key, next(i for i in range(1, 10000) if i not in used))
            self.districts[key].append(room)
            return room
        known = {uid for uid, (_, status) in user.contacts.items() if status == "friend"} if user else set()
        return max(rooms, key=lambda room: (len(known & room.members.keys()), len(room.members), -room.copy))

    def home_of(self, user):
        if user.uid not in self.homes:
            self.homes[user.uid] = Room("home", "", self.catalogue.home_bounds, self.settings.home_size,
                                        owner=user.uid)
        return self.homes[user.uid]

    def may_enter(self, user, room):
        """Empty when allowed, otherwise the reason."""
        if not room.owner or room.owner == user.uid:
            return ""
        owner = self.online.get(room.owner)
        blocked = owner and (user.uid in owner.blocked or owner.uid in user.blocked)
        if not owner or blocked or user.uid in room.barred or room.access == "closed":
            return "This home is not open to you."
        if room.access == "list":
            return "" if user.uid in room.guests else "This home is not open to you."
        if user.uid in room.admitted or self.store.friends(user.uid, room.owner):
            return ""
        return "This home is not open to you."

    def leave_room(self, user):
        if user.duet:
            self.end_duet(user.duet)
        user.asked.clear()
        room, user.room = user.room, None
        if not room:
            return
        room.members.pop(user.uid, None)
        if room.copy > 1 and not room.members and room in self.districts.get(room.place, []):
            self.districts[room.place].remove(room)

    def room_info(self, room, user):
        info = dict(place=room.place, title=room.title, copy=room.copy, size=room.size, owner=room.owner)
        if room.owner:
            owner = self.online.get(room.owner)
            info |= dict(owner_name=owner.name if owner else "", access=room.access, layout=room.layout,
                         party=room.party, guests=sorted(room.guests) if room.owner == user.uid else [],
                         code=room.code if room.owner == user.uid else "")
        return info

    def enter(self, user, room):
        if user.room is not room:
            if room.full:
                user.notice("That place is full right now.")
                return False
            self.leave_room(user)
            user.room = room
            room.members[user.uid] = user
        user.x, user.y, user.z, user.yaw, user.seat, user.action = 0.0, 0.0, 6.0, 0.0, None, ""
        user.entries += 1
        user.fresh = True
        user.travel = BURST
        user.visible = set()
        user.sent = {}
        user.told = set()
        for peer in room.members.values():
            # Seen again from the start, at the new position.
            peer.sent.pop(user.uid, None)
        user.send(type="room", n=user.entries, room=self.room_info(room, user))
        self.refresh(user.uid, *self.friends_of(user))
        return True

    def turn_out(self, room, text, members=None):
        for user in list(members if members is not None else room.members.values()):
            if user.uid != room.owner:
                self.enter(user, self.open_district("downtown", user))
                user.notice(text)

    def close_home(self, room, text):
        room.access, room.code, room.party = "closed", "", None
        room.admitted.clear()
        room.barred.clear()
        self.turn_out(room, text)

    # Accounts

    def address(self, socket):
        if self.settings.trust_proxy:
            forwarded = socket.request.headers.get_all("X-Forwarded-For")
            if forwarded:
                return forwarded[-1].split(",")[-1].strip()
        return socket.remote_address[0] if socket.remote_address else ""

    def login(self, socket, data, address):
        """(guest, token). PermissionError carries the text for the player."""
        if data.get("type") != "join":
            raise ValueError("Join first")
        version = data.get("version", 1)
        if type(version) not in (int, float):
            raise ValueError("Invalid version")
        if version != VERSION:
            raise PermissionError(OUTDATED if version < VERSION
                                  else "This server runs an older version than your app.")
        if data.get("of_age") is not True:
            raise PermissionError("Confirm your age to play online.")
        name = data.get("name")
        if problem := self.words.name(name):
            raise PermissionError(problem + ".")
        token, written = data.get("token", ""), data.get("recover", "")
        if not isinstance(token, str) or not isinstance(written, str) or len(token) > 128 or len(written) > 64:
            raise ValueError("Invalid credentials")
        look = None
        if written:
            if not self.limits.ok(("recover", address), self.settings.recoveries_per_hour, 3600) \
                    or not self.limits.ok("recover", 120, 3600):
                raise PermissionError("Too many recovery attempts. Try again later.")
            found = self.store.recover(written)
            if not found:
                raise PermissionError("This recovery code is not valid.")
            uid, look, token = found
        elif token:
            found = self.store.by_token(token)
            if not found:
                raise PermissionError("Guest unavailable.")
            uid, look = found
        else:
            if not self.limits.ok(("account", address), self.settings.accounts_per_hour, 3600):
                raise PermissionError("Too many new guests from this network. Try again later.")
            uid, token = self.store.create(name)
        self.store.rename(uid, name)
        self.economy.open_account(uid)
        refunded = self.economy.refund(uid)
        owned = set(self.economy.inventory(uid))
        if look:
            # The catalogue may have changed since this was saved.
            try:
                look = self.catalogue.clean_look(look, owned)[0]
            except (ValueError, KeyError, TypeError):
                look = None
        guest = Guest(socket, uid, name, look, self.store.blocked(uid), self.store.contacts(uid), owned, refunded)
        try:
            guest.card = self.clean_card(self.store.card(uid))
        except (ValueError, TypeError):
            guest.card = dict(status="", badges=[], asks="all")
        return guest, token

    def friends_of(self, user):
        return [uid for uid, (_, status) in user.contacts.items() if status == "friend"]

    def refresh(self, *ids):
        for uid in set(ids):
            user = self.online.get(uid)
            if not user:
                continue
            listed = {}
            for key, (name, status) in user.contacts.items():
                peer = self.online.get(key) if status == "friend" else None
                entry = dict(name=peer.name if peer else name, status=status, online=bool(peer),
                             place="", join=False, home=False, party="")
                if peer and peer.room:
                    room = peer.room
                    entry["place"] = room.title if not room.owner else "At home" if room.owner == key else "Visiting"
                    entry["join"] = room is not user.room and not self.may_enter(user, room)
                    home = self.homes.get(key)
                    entry["home"] = bool(home and home is not user.room and not self.may_enter(user, home))
                    if home and home.party and not self.may_enter(user, home):
                        entry["party"] = home.party["title"]
                listed[key] = entry
            user.send(type="contacts", contacts=listed, blocked=dict(list(user.blocked.items())[-200:]))

    def reload_contacts(self, *ids):
        for uid in ids:
            if uid in self.online:
                self.online[uid].contacts = self.store.contacts(uid)
        self.refresh(*ids)

    def wallet(self, user):
        day = time.strftime("%Y-%m-%d", time.gmtime())
        user.send(type="wallet", balance=self.economy.balance(user.uid), owned=sorted(user.owned),
                  giftable=self.economy.giftable(user.uid),
                  bonus=DAILY_BONUS if self.economy.bonus_ready(user.uid, day) else 0)

    # Requests

    async def dispatch(self, user, packet, size):
        kind = packet.get("type")
        if not isinstance(kind, str):
            raise ValueError("Type expected")
        if size > 2048 and kind != "home":
            raise ValueError("Too large")
        handler = getattr(self, "on_" + kind, None) if re.fullmatch("[a-z_]{1,20}", kind) else None
        if not handler:
            raise ValueError("Unknown request")
        handler(user, packet)

    def on_pose(self, user, packet):
        user.pose(packet, self.catalogue)
        if user.duet:
            self.lead(user)

    def _text(self, user, packet):
        text = self.words.message(packet.get("text"))
        if text is None:
            user.notice("Not sent. Links, contact details and control characters are not allowed.")
        elif not user.limit("chat", 4, 8):
            user.notice("You are writing too quickly.")
        elif len(user.said) == 3 and set(user.said) == {text} and time.monotonic() - user.said_at < 60:
            user.notice("Please do not repeat the same message.")
        else:
            user.said.append(text)
            user.said_at = time.monotonic()
            return text
        return None

    def on_say(self, user, packet):
        if text := self._text(user, packet):
            line = encode(dict(type="chat", id=user.uid, name=user.name, text=text))
            for peer in user.room.members.values():
                if peer is user or peer.sees(user):
                    peer.post(line)

    def on_dm(self, user, packet):
        peer = self.online.get(self._target(packet))
        text = self._text(user, packet)
        if not text:
            return
        if not peer or peer.uid in user.blocked or user.uid in peer.blocked \
                or not self.store.friends(user.uid, peer.uid):
            user.notice("This friend is not online.")
            return
        peer.send(type="dm", id=user.uid, text=text, outgoing=False)
        user.send(type="dm", id=peer.uid, text=text, outgoing=True)

    @staticmethod
    def _target(packet):
        target = packet.get("id")
        if not isinstance(target, str) or not re.fullmatch("[0-9a-f]{16}", target):
            raise ValueError("Invalid player")
        return target

    def _known(self, user, packet):
        """The target, if it is a contact, stands nearby or shares this home."""
        target = self._target(packet)
        peer = self.online.get(target)
        if target != user.uid and (target in user.contacts or (peer and target in user.visible and user.sees(peer))):
            return target
        user.notice("This player is no longer nearby.")
        return None

    def on_befriend(self, user, packet):
        target = self._known(user, packet)
        if not target:
            return
        if not user.limit("befriend", 10, 60):
            user.notice("Too many requests. Wait a minute.")
            return
        theirs = self.store.contacts(target)
        if target not in user.contacts and (len(user.contacts) >= MAX_CONTACTS or len(theirs) >= MAX_CONTACTS):
            user.notice("The contact list is full.")
            return
        self.store.befriend(user.uid, target)
        self.reload_contacts(user.uid, target)
        if user.contacts[target][1] == "friend":
            user.notice(f"You and {user.contacts[target][0]} are now friends.")
            if target in self.online:
                self.online[target].notice(f"You and {user.name} are now friends.")
        else:
            user.notice("Friend request sent.")
            if target in self.online:
                self.online[target].notice(f"Friend request from {user.name}.")

    def on_unfriend(self, user, packet):
        if target := self._known(user, packet):
            self.store.unfriend(user.uid, target)
            self._shut_out(user, target)
            self.reload_contacts(user.uid, target)
            user.notice("Contact removed.")

    def _shut_out(self, user, target):
        """Someone who lost access leaves the other's home."""
        for owner, visitor in ((user.uid, target), (target, user.uid)):
            home, guest = self.homes.get(owner), self.online.get(visitor)
            if home and guest and guest.room is home and self.may_enter(guest, home):
                self.turn_out(home, "You are no longer in that home.", [guest])

    def on_block(self, user, packet):
        if target := self._known(user, packet):
            peer = self.online.get(target)
            if user.duet and peer in (user.duet.a, user.duet.b):
                self.end_duet(user.duet)
            user.asked.pop(target, None)
            user.blocked[target] = peer.name if peer else user.contacts[target][0]
            self.store.block(user.uid, target)
            for home in (self.homes.get(user.uid), self.homes.get(target)):
                if home:
                    home.admitted -= {user.uid, target}
            self._shut_out(user, target)
            self.reload_contacts(user.uid, target)
            user.notice("Player blocked.")

    def on_unblock(self, user, packet):
        target = self._target(packet)
        if user.blocked.pop(target, None) is not None:
            self.store.unblock(user.uid, target)
            self.refresh(user.uid)
            user.notice("Player unblocked.")

    def on_report(self, user, packet):
        reason = packet.get("reason", "other")
        if not isinstance(reason, str) or reason not in REASONS:
            raise ValueError("Invalid reason")
        if target := self._known(user, packet):
            if user.limit("report", 3, 60):
                self.store.report(user.uid, target, reason)
                user.notice("Report saved for review.")
            else:
                user.notice("Report limit reached. Try again later.")

    def on_enter(self, user, packet):
        place = packet.get("place")
        if place != "home" and (not isinstance(place, str) or place not in self.catalogue.districts):
            raise ValueError("Unknown place")
        if user.limit("enter", 10, 20):
            self.enter(user, self.home_of(user) if place == "home" else self.open_district(place, user))
        else:
            user.notice("Too many trips. Wait a moment.")

    def _visit(self, user, room):
        if not user.limit("enter", 10, 20):
            user.notice("Too many trips. Wait a moment.")
        elif not room or (problem := self.may_enter(user, room)):
            user.notice(problem if room else "This player is not available.")
        elif user.room is not room:
            self.enter(user, room)

    def on_visit(self, user, packet):
        """Go to the room a friend is in, or back to a home that admitted this player."""
        target = self._target(packet)
        peer = self.online.get(target)
        if packet.get("home") is True:
            self._visit(user, self.homes.get(target))
        else:
            self._visit(user, peer.room if peer and self.store.friends(user.uid, target) else None)

    def on_code(self, user, packet):
        written = packet.get("code")
        if not isinstance(written, str) or len(written) > 32:
            raise ValueError("Invalid code")
        if not user.limit("code", 5, 60):
            user.notice("Too many codes. Wait a minute.")
            return
        plain = normal_code(written)
        room = next((home for home in self.homes.values()
                     if home.code and secrets.compare_digest(home.code, plain)), None)
        owner = self.online.get(room.owner) if room else None
        if not owner or user.uid in room.barred or user.uid in owner.blocked or owner.uid in user.blocked:
            user.notice("No open home has this code.")
            return
        room.admitted.add(user.uid)
        self._visit(user, room)

    def on_home(self, user, packet):
        """The owner's layout and who may come in. Applies to the owner's home only."""
        home = self.home_of(user)
        if not user.limit("home", 12, 20):
            user.notice("Too many changes. Wait a moment.")
            return
        if "layout" in packet:
            home.layout, denied = self.catalogue.clean_layout(packet["layout"])
            line = encode(dict(type="layout", layout=home.layout))
            for peer in home.members.values():
                if peer is not user:
                    peer.post(line)
            user.send(type="layout_saved", denied=sorted(set(denied)))
        if "access" in packet:
            access = packet["access"]
            if access not in ("closed", "friends", "code", "list"):
                raise ValueError("Invalid access")
            if access == "closed":
                self.close_home(home, "The owner closed this home.")
            else:
                home.access = access
                # A new code each time; people already admitted may stay.
                home.code = code(8) if access == "code" else ""
                if access in ("friends", "list"):
                    home.admitted.clear()
                    self.turn_out(home, "This home is now for friends only." if access == "friends"
                                  else "This home is now open to a guest list only.",
                                  [peer for peer in home.members.values() if self.may_enter(peer, home)])
            self.refresh(*self.friends_of(user))
        user.send(type="home", room=self.room_info(home, user))

    def on_remove(self, user, packet):
        target, home = self._target(packet), self.homes.get(user.uid)
        guest = home.members.get(target) if home else None
        if guest and guest is not user:
            home.barred.add(target)
            home.admitted.discard(target)
            self.turn_out(home, "The owner asked you to leave.", [guest])
            user.notice(f"{guest.name} was removed until you close your home.")
        else:
            user.notice("This player is not in your home.")

    def on_wear(self, user, packet):
        if not user.limit("wear", 20, 10):
            user.notice("Too many changes. Wait a moment.")
            return
        user.look, denied = self.catalogue.clean_look(packet.get("look"), user.owned)
        if user.duet and not self.catalogue.pairs(user.look["model"]):
            self.end_duet(user.duet)
        self.store.save_look(user.uid, user.look)
        for peer in user.room.members.values():
            if user.uid in peer.visible:
                peer.send(type="look", id=user.uid, look=user.look)
        user.send(type="wearing", look=user.look, denied=sorted(set(denied)))

    def on_buy(self, user, packet):
        item, request, price = packet.get("item"), packet.get("request"), packet.get("price")
        if not isinstance(request, str) or not re.fullmatch("[a-f0-9]{16,64}", request) or not isinstance(item, str):
            raise ValueError("Invalid purchase")
        whole(price, 1, 1_000_000)
        problem = ""
        if not user.limit("buy", 10, 20):
            problem = "Too many purchases. Wait a moment."
        elif item not in self.catalogue.prices:
            problem = "This item is not sold here."
        elif self.catalogue.prices[item] != price:
            problem = "The price has changed. Update the app."
        else:
            try:
                self.economy.buy(user.uid, item, request)
                user.owned.add(item)
            except ValueError as error:
                problem = {"Insufficient Credits": "Not enough online Credits.",
                           "Already owned": "You already own this online."}.get(str(error), "Purchase refused.")
        user.send(type="bought", item=item, request=request, problem=problem)
        self.wallet(user)

    def on_bonus(self, user, packet):
        if not user.limit("bonus", 5, 20):
            return
        amount = self.economy.bonus(user.uid, time.strftime("%Y-%m-%d", time.gmtime()))
        user.notice(f"Daily bonus: {amount} online Credits." if amount
                    else "You already have today's bonus. The next one comes after midnight UTC.")
        self.wallet(user)

    def on_recovery(self, user, packet):
        if user.limit("recovery", 3, 600):
            user.send(type="recovery", code=self.store.new_recovery(user.uid))
        else:
            user.notice("Too many new codes. Try again in ten minutes.")

    # Connections

    async def handle(self, socket):
        user = writer = None
        address = self.address(socket)
        self.addresses[address] = self.addresses.get(address, 0) + 1
        try:
            if self.addresses[address] > self.settings.connections_per_address \
                    or not self.limits.ok(("join", address), self.settings.joins_per_minute, 60):
                raise PermissionError("Too many connections from this network. Try again later.")
            raw = await asyncio.wait_for(socket.recv(), 6)
            if len(raw) > 2048:
                raise ValueError("Too large")
            data = decode(raw)
            place = data.get("place", "downtown")
            if place != "home" and (not isinstance(place, str) or place not in self.catalogue.districts):
                place = "downtown"
            if len(self.online) >= self.settings.max_players:
                await socket.close(1013, "The server is full")
                return
            user, token = self.login(socket, data, address)
            previous = self.online.get(user.uid)
            if previous:
                # The same guest again: usually a phone that changed network.
                self.leave_room(previous)
                asyncio.create_task(previous.socket.close(4001, "Opened on another device"))
            self.online[user.uid] = user
            writer = asyncio.create_task(user.write())
            user.send(type="joined", version=VERSION, id=user.uid, token=token, name=user.name)
            self.wallet(user)
            user.send(type="wearing", look=user.look, denied=[])
            user.send(type="mycard", card=user.card)
            if user.refunded:
                user.notice("Clothes that are no longer sold were paid back into your online purse.")
            self.deliver(user)
            # Guests may have filled the home while its owner was away: then the city.
            if place != "home" or not self.enter(user, self.home_of(user)):
                self.enter(user, self.open_district("downtown" if place == "home" else place, user))
            if user.uid in self.homes:
                self.homes[user.uid].expires = 0.0
                user.send(type="home", room=self.room_info(self.homes[user.uid], user))
            async for raw in socket:
                if not user.limit("packets", 32, 1):
                    await socket.close(1008, "Slow down")
                    return
                if self.online.get(user.uid) is not user:
                    if user.erased:
                        await asyncio.wait({writer}, timeout=3)
                    return
                await self.dispatch(user, decode(raw), len(raw))
        except PermissionError as refusal:
            await socket.close(1008, str(refusal))
        except (ValueError, RecursionError, OverflowError, TimeoutError):
            await socket.close(1008, "Invalid request")
        except ConnectionClosed:
            pass
        finally:
            self.addresses[address] -= 1
            if not self.addresses[address]:
                del self.addresses[address]
            if writer:
                writer.cancel()
            if user and not user.erased and self.online.get(user.uid) is user:
                del self.online[user.uid]
                self.leave_room(user)
                if user.uid in self.homes:
                    self.homes[user.uid].expires = time.monotonic() + HOME_GRACE
                self.refresh(*self.friends_of(user))

    # Publishing

    def publish(self, now):
        poses, late = {}, []
        for user in self.online.values():
            x, y, z, yaw = user.place()
            poses[user.uid] = (round(x * 100), round(y * 100), round(z * 100), round(yaw * 100), user.action)
        stamp = round(now * 1000)
        for user in list(self.online.values()):
            if not user.room or user.out.qsize() > 3:
                continue   # a slow reader gets the newest state once it caught up
            data = {}
            view = {peer.uid: peer for peer in user.room.members.values() if user.sees(peer)}
            gone = [uid for uid in user.visible if uid not in view]
            if gone:
                data["gone"] = gone
            seen = {uid: dict(name=peer.name, look=peer.visible_look(self.catalogue), card=self.shown_card(peer))
                    for uid, peer in view.items() if uid not in user.visible}
            if seen:
                data["seen"] = seen
            moved = {}
            for uid, peer in view.items():
                if user.sent.get(uid) != poses[uid]:
                    moved[uid] = [*poses[uid], max(0, min(1000, round((now - peer.sampled) * 1000)))]
                    user.sent[uid] = poses[uid]
            if moved:
                data["p"] = moved
            for uid in gone:
                user.sent.pop(uid, None)
            user.visible = set(view)
            for uid in seen:
                duet = view[uid].duet
                if duet and {duet.a.uid, duet.b.uid} <= user.visible:
                    late.append((user, duet))
            if data or now - user.ticked >= 2:
                user.ticked = now
                user.post(encode(dict(type="tick", t=stamp, **data)))
        for user, duet in late:
            self.show_duet(user, duet)

    def expire_homes(self, now):
        for uid, home in list(self.homes.items()):
            if uid not in self.online and home.expires and now >= home.expires:
                self.close_home(home, "The owner went offline.")
                del self.homes[uid]

    async def tick(self):
        due, beat = time.monotonic(), 0
        while True:
            due = max(due + TICK, time.monotonic())
            await asyncio.sleep(due - time.monotonic())
            begun = time.perf_counter()
            now = time.monotonic()
            self.publish(now)
            self.expire_homes(now)
            self.expire_duets(now)
            beat += 1
            if beat % 50 == 0:
                self.drop_banned()
            if beat % 36000 == 1:
                self.store.expire_cases()   # at the start and every hour
            self.tick_ms.append((time.perf_counter() - begun) * 1000)

    def drop_banned(self):
        for uid in self.store.banned(self.online):
            asyncio.create_task(self.online[uid].socket.close(1008, "Guest unavailable."))

    def health(self):
        ticks = sorted(self.tick_ms) or [0.0]
        return dict(ok=True, protocol=VERSION, players=len(self.online),
                    rooms=sum(len(rooms) for rooms in self.districts.values()) + len(self.homes),
                    tick_ms_p95=round(ticks[int(len(ticks) * .95)], 2) if len(ticks) > 1 else 0.0)

    def request(self, connection, request):
        """Plain HTTP: /healthz for monitoring, everything else must be a WebSocket."""
        if request.path.split("?")[0] == "/healthz":
            response = connection.respond(HTTPStatus.OK, json.dumps(self.health()) + "\n")
            del response.headers["Content-Type"]
            response.headers["Content-Type"] = "application/json"
            return response
        return None

    def listen(self, host, port):
        return serve(self.handle, host, port, max_size=32768, max_queue=16, close_timeout=1,
                     ping_interval=15, ping_timeout=15, compression=None, origins=[None],
                     process_request=self.request)


async def run(settings):
    hub = Hub(settings)
    stop = asyncio.Event()
    for name in (signal.SIGTERM, signal.SIGINT):
        with suppress(NotImplementedError):
            asyncio.get_running_loop().add_signal_handler(name, stop.set)
    ticker = asyncio.create_task(hub.tick())
    try:
        async with hub.listen(settings.host, settings.port):
            print(f"AFTERHOURS server on {settings.host}:{settings.port}, protocol {VERSION}", flush=True)
            await asyncio.wait({ticker, asyncio.create_task(stop.wait())}, return_when=asyncio.FIRST_COMPLETED)
            if ticker.done():
                ticker.result()
    finally:
        ticker.cancel()
        hub.close()


if __name__ == "__main__":
    chosen = Settings.from_env(os.environ)
    parser = argparse.ArgumentParser(description="Every option can also be set as AFTERHOURS_<NAME>.")
    for option, value in vars(chosen).items():
        if isinstance(value, bool):
            parser.add_argument("--" + option.replace("_", "-"), action=argparse.BooleanOptionalAction, default=value)
        else:
            parser.add_argument("--" + option.replace("_", "-"), type=type(value), default=value)
    asyncio.run(run(Settings(**vars(parser.parse_args()))))
