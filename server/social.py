"""Being together: emotes for two, parties, gifts, profile cards, export and deletion.

Mixed into Hub in main.py. Nothing here trusts a client: who may ask whom, when a
shared emote begins and where both stand, what a gift costs and who owns it."""

import json
import math
import time
from dataclasses import dataclass

from rules import number, whole

ASK_SECONDS = 15.0       # a question waits this long for an answer
ASK_AGAIN = 30.0         # after a refusal the same question may be asked again
ASK_REACH = 5.0          # metres between the two
WALK = 1.4               # metres per second on the way into place
LONGEST = 900.0          # seconds after which any shared emote ends
GIFTS_A_DAY = 3
RECEIVED_A_DAY = 3
WHO_MAY_ASK = ("all", "friends", "none")


@dataclass
class Duet:
    number: int
    kind: str
    a: object
    b: object
    x: float
    z: float
    yaw: float
    start: float         # monotonic seconds at which both begin
    ends: float

    def stand(self, item, role):
        """Place and heading of role 0 or 1; the same as Duets.stand() in the client."""
        k = -1 if role == 0 else 1
        half = item["gap"] / 2
        if item["way"] == "side":
            dx, dz, turn = k * half, 0.0, 0.0
        elif item["way"] == "back":
            dx, dz, turn = 0.0, -k * half, math.pi if role == 0 else 0.0
        else:
            dx, dz, turn = 0.0, -k * half, 0.0 if role == 0 else math.pi
        c, s = math.cos(self.yaw), math.sin(self.yaw)
        return self.x + c * dx + s * dz, self.z - s * dx + c * dz, math.remainder(self.yaw + turn, math.tau)


class Together:
    # Emotes for two

    def _may_ask(self, user, peer):
        rule = peer.card["asks"]
        return rule == "all" or rule == "friends" and self.store.friends(user.uid, peer.uid)

    def _free_for_two(self, user):
        return user.duet is None and self.catalogue.pairs(user.visible_look(self.catalogue)["model"])

    def on_ask(self, user, packet):
        peer = self.online.get(self._target(packet))
        kind = packet.get("duet")
        if not isinstance(kind, str) or kind not in self.catalogue.duets:
            raise ValueError("Unknown emote")
        x, z, yaw = (number(packet.get(key), 100) for key in ("x", "z", "yaw"))
        now = time.monotonic()
        user.refusals = {key: until for key, until in user.refusals.items() if until > now}
        if not peer or peer is user or not user.sees(peer):
            problem = "This player is no longer nearby."
        elif not self._may_ask(user, peer):
            problem = f"{peer.name} does not take requests right now."
        elif not self.catalogue.pairs(user.visible_look(self.catalogue)["model"]):
            problem = "Only the Woman and the Man know emotes for two."
        elif not self._free_for_two(peer) or user.duet:
            problem = f"{peer.name} cannot do that right now."
        elif user.uid in peer.asked and peer.asked[user.uid][3] > now:
            problem = "Wait for the answer first."
        elif (peer.uid, kind) in user.refusals:
            problem = f"{peer.name} already said no to that. Try something else."
        elif not user.limit("ask", 6, 30) or not peer.limit("asked", 8, 30):
            problem = "Too many requests. Wait a moment."
        elif not self._close(user, peer, x, z):
            problem = "Come a little closer first."
        else:
            peer.asked[user.uid] = (kind, x, z, now + ASK_SECONDS, yaw)
            peer.send(type="asked", id=user.uid, name=user.name, duet=kind, ms=round(ASK_SECONDS * 1000))
            user.send(type="asking", id=peer.uid, duet=kind, ms=round(ASK_SECONDS * 1000))
            return
        user.notice(problem)
        user.send(type="answered", id=packet["id"], yes=False)

    @staticmethod
    def _close(user, peer, x, z):
        """Both stand near the chosen middle and on the ground."""
        x0, z0, x1, z1 = user.room.bounds
        return (x0 <= x <= x1 and z0 <= z <= z1
                and math.hypot(user.x - peer.x, user.z - peer.z) <= ASK_REACH
                and all(math.hypot(one.x - x, one.z - z) <= ASK_REACH for one in (user, peer)))

    def on_answer(self, user, packet):
        asker = self.online.get(self._target(packet))
        yes = packet.get("yes")
        if not isinstance(yes, bool):
            raise ValueError("Answer expected")
        waiting = user.asked.pop(packet["id"], None)
        now = time.monotonic()
        if not waiting or not asker:
            if yes:
                user.notice("That was too late.")
            return
        kind, x, z, until, yaw = waiting
        asker.send(type="answered", id=user.uid, yes=yes)
        if not yes:
            asker.refusals[(user.uid, kind)] = now + ASK_AGAIN
            asker.notice(f"{user.name}: not now, thanks.")
        elif now > until or not user.sees(asker) or not self._free_for_two(user) or not self._free_for_two(asker) \
                or not self._close(asker, user, x, z):
            for one in (user, asker):
                one.notice("That did not work out. You are too far apart or busy.")
        else:
            self._begin(kind, asker, user, x, z, yaw, now)

    def _begin(self, kind, a, b, x, z, yaw, now):
        item = self.catalogue.duets[kind]
        self.duet_count += 1
        duet = Duet(self.duet_count, kind, a, b, x, z, math.remainder(yaw, math.tau), 0.0, 0.0)
        way = max(math.dist((one.x, one.z), duet.stand(item, role)[:2]) for role, one in enumerate((a, b)))
        duet.start = now + .45 + max(.5, way / WALK)
        duet.ends = duet.start + (LONGEST if item["loop"] else item["length"])
        self.duets[duet.number] = duet
        for role, one in enumerate((a, b)):
            one.duet, one.seat, one.action = duet, None, ""
            one.asked.clear()
            one.x, one.z, one.yaw = duet.stand(item, role)
        self.tell_duet(duet)

    @staticmethod
    def duet_info(duet):
        """t is the start on the clock of the ticks."""
        return dict(type="duet", n=duet.number, duet=duet.kind, a=duet.a.uid, b=duet.b.uid, x=round(duet.x, 2),
                    z=round(duet.z, 2), yaw=round(duet.yaw, 3), t=round(duet.start * 1000))

    def tell_duet(self, duet):
        """To both, and to everybody who can see both; see also publish()."""
        for user in duet.a.room.members.values():
            if user.duet is duet or duet.a.uid in user.visible and duet.b.uid in user.visible:
                self.show_duet(user, duet)

    def show_duet(self, user, duet):
        if duet.number not in user.told:
            user.told.add(duet.number)
            user.send(**self.duet_info(duet))

    def end_duet(self, duet):
        if self.duets.pop(duet.number, None) is None:
            return
        for one in (duet.a, duet.b):
            if one.duet is duet:
                one.duet = None
        for user in self.online.values():
            if duet.number in user.told:
                user.told.discard(duet.number)
                user.send(type="duet_end", n=duet.number)

    def on_stop(self, user, _packet):
        if user.duet:
            self.end_duet(user.duet)

    def lead(self, user):
        """Hand in hand the one who asked leads; the other's place follows."""
        duet = user.duet
        item = self.catalogue.duets[duet.kind]
        if item.get("walk") and user is duet.a and time.monotonic() >= duet.start:
            c, s = math.cos(user.yaw), math.sin(user.yaw)
            duet.x, duet.z, duet.yaw = user.x + c * item["gap"] / 2, user.z - s * item["gap"] / 2, user.yaw
            duet.b.x, duet.b.z, duet.b.yaw = duet.stand(item, 1)
            duet.b.y = user.y
            duet.b.sampled = user.sampled

    def expire_duets(self, now):
        for duet in list(self.duets.values()):
            if now >= duet.ends:
                self.end_duet(duet)

    def on_cheese(self, user, _packet):
        """A timer for a photo together: both phones count down to the same moment."""
        if user.duet and user.limit("cheese", 4, 20):
            at = round((time.monotonic() + 3.5) * 1000)
            for one in (user.duet.a, user.duet.b):
                one.send(type="cheese", t=at)

    # Parties

    def on_party(self, user, packet):
        """The owner starts, changes or ends a party at home. Titles, tracks and moods
        are chosen from lists, so there is no free text to moderate."""
        if not user.limit("party", 10, 30):
            user.notice("Too many changes. Wait a moment.")
            return
        home = self.home_of(user)
        party = packet.get("party")
        was = home.party
        if party is None:
            home.party = None
        else:
            if not isinstance(party, dict) or set(party) != {"title", "music", "mood"} \
                    or any(not isinstance(party[key], str) or party[key] not in self.catalogue.party[key] for key in party):
                raise ValueError("Invalid party")
            home.party = dict(party)
            if home.access == "closed":
                home.access = "friends"
        self.tell_home(home)
        user.send(type="home", room=self.room_info(home, user))
        self.refresh(*self.friends_of(user))
        if home.party and not was and user.limit("invite", 2, 600):
            title = self.catalogue.party["title"][home.party["title"]]
            for uid in self.friends_of(user):
                friend = self.online.get(uid)
                if friend and not self.may_enter(friend, home):
                    friend.notice(f"{user.name} is having a party: {title}.")

    def tell_home(self, home):
        for peer in home.members.values():
            peer.send(type="party", party=home.party)

    def on_guests(self, user, packet):
        """Friends who may come when the home is open to a guest list."""
        ids = packet.get("ids")
        if not isinstance(ids, list) or len(ids) > 64 or any(not isinstance(uid, str) for uid in ids):
            raise ValueError("Invalid list")
        home = self.home_of(user)
        home.guests = set(ids) & set(self.friends_of(user))
        if home.access == "list":
            self.turn_out(home, "This home is now open to a guest list only.",
                          [peer for peer in home.members.values() if self.may_enter(peer, home)])
        user.send(type="home", room=self.room_info(home, user))
        self.refresh(*self.friends_of(user))

    # Gifts

    def on_gift(self, user, packet):
        target, item, request, price = self._target(packet), packet.get("item"), packet.get("request"), packet.get("price")
        if not isinstance(request, str) or not 16 <= len(request) <= 64 or not request.isalnum() or not isinstance(item, str):
            raise ValueError("Invalid gift")
        whole(price, 1, 1_000_000)
        day = time.strftime("%Y-%m-%d", time.gmtime())
        name = user.contacts.get(target, ("",))[0]
        if not user.limit("gift", 6, 30):
            problem = "Too many gifts at once. Wait a moment."
        elif not self.store.friends(user.uid, target):
            problem = "Gifts are for friends."
        elif self.store.has_blocked(target, user.uid) or target in user.blocked:
            problem = "This gift cannot be delivered."
        elif item not in self.catalogue.prices:
            problem = "This item is not sold here."
        elif self.catalogue.prices[item] != price:
            problem = "The price has changed. Update the app."
        else:
            try:
                fresh = self.economy.gift(user.uid, target, item, request, day, GIFTS_A_DAY, RECEIVED_A_DAY)
                problem = ""
                if fresh and target in self.online:
                    peer = self.online[target]
                    peer.owned.add(item)
                    self.deliver(peer)
            except ValueError as error:
                problem = str(error)
        user.send(type="gifted", item=item, request=request, problem=problem, name=name)
        self.wallet(user)

    def deliver(self, user):
        """Gifts that were not unwrapped yet."""
        for gift in self.economy.wrapped(user.uid):
            giver = gift["giver"]
            user.send(type="gift", n=gift["receipt"], item=gift["sku"],
                      name=self.store.name_of(giver) if giver else "A friend")

    def on_unwrap(self, user, packet):
        self.economy.unwrap(user.uid, whole(packet.get("n"), 1, 1 << 53))
        user.owned = set(self.economy.inventory(user.uid))
        self.wallet(user)

    # Profile card, export, deletion

    def clean_card(self, data):
        if not isinstance(data, dict) or set(data) != {"status", "badges", "asks"}:
            raise ValueError("Invalid profile")
        status, badges, asks = data["status"], data["badges"], data["asks"]
        if not isinstance(status, str) or status not in self.catalogue.statuses or asks not in WHO_MAY_ASK:
            raise ValueError("Invalid profile")
        if not isinstance(badges, list) or len(badges) > 40 or any(not isinstance(one, str) for one in badges):
            raise ValueError("Invalid badges")
        return dict(status=status, badges=[one for one in self.catalogue.badges if one in badges], asks=asks)

    def on_card(self, user, packet):
        if not user.limit("card", 10, 30):
            return
        user.card = self.clean_card(packet.get("card"))
        self.store.save_card(user.uid, user.card)
        for peer in user.room.members.values():
            if user.uid in peer.visible:
                peer.send(type="card", id=user.uid, card=self.shown_card(user))
        user.send(type="mycard", card=user.card)

    @staticmethod
    def shown_card(user):
        return dict(status=user.card["status"], badges=user.card["badges"], asks=user.card["asks"] != "none")

    def on_export(self, user, _packet):
        if not user.limit("export", 2, 300):
            user.notice("You just made a copy. Try again in a few minutes.")
            return
        data = dict(self.store.everything(user.uid), economy=self.economy.everything(user.uid))
        user.send(type="export", data=json.dumps(data, ensure_ascii=False, indent=1))

    def on_erase(self, user, packet):
        """The player types the own nickname to confirm. There is no way back."""
        if packet.get("name") != user.name:
            user.notice("The name does not match. Nothing was deleted.")
            return
        friends = list(user.contacts)
        home = self.homes.pop(user.uid, None)
        if home:
            home.access = "closed"
            self.turn_out(home, "This home no longer exists.")
        if user.duet:
            self.end_duet(user.duet)
        self.economy.erase(user.uid)
        self.store.erase(user.uid)
        user.erased = True
        self.leave_room(user)
        self.online.pop(user.uid, None)
        for uid in friends:
            peer = self.online.get(uid)
            if peer:
                peer.contacts = self.store.contacts(uid)
        self.refresh(*friends)
        user.send(type="erased")
        user.out.put_nowait(None)
