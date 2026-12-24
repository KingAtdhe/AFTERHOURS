"""What the server accepts from a client. No sockets and no database here."""

import json
import math
import re
import unicodedata
from pathlib import Path

HERE = Path(__file__).resolve().parent
RETIRED = {"garments"}   # kinds of clothes that builds before 0.10 still send
LOOK = ("skin", "hair", "top", "bottom", "style", "eyes", "face")
IDENT = re.compile(r"[a-z0-9_]{1,40}")
NAME = re.compile(r"[a-zA-Z0-9_][a-zA-Z0-9_ ]{0,18}[a-zA-Z0-9_]")
RESERVED = {"admin", "administrator", "moderator", "mod", "staff", "official", "support",
            "system", "server", "afterhours"}


def encode(data):
    return json.dumps(data, ensure_ascii=False, separators=(",", ":"), allow_nan=False)


def decode(raw):
    if not isinstance(raw, str):
        raise ValueError("Text frames only")
    data = json.loads(raw)
    if not isinstance(data, dict):
        raise ValueError("Object expected")
    return data


def number(value, limit):
    if type(value) not in (int, float) or not math.isfinite(value) or abs(value) > limit:
        raise ValueError("Number out of range")
    return value


def whole(value, low, high):
    number(value, 1e12)
    if value != int(value) or not low <= value <= high:
        raise ValueError("Whole number out of range")
    return int(value)


def tenth(value, limit):
    """A place in the fine grid of a home: whole cells or tenths of them."""
    number(value, limit)
    fine = round(value * 10) / 10
    return int(fine) if fine == int(fine) else fine


def text_id(value):
    if not isinstance(value, str) or not IDENT.fullmatch(value):
        raise ValueError("Invalid id")
    return value


def fitting(slot, made_for):
    """Trousers are worn alone or taken from a whole outfit."""
    return slot == made_for or (slot, made_for) == ("legs", "outfit")


class Catalogue:
    """Items, places and actions exported from the client by tools/export_catalogue.gd."""

    def __init__(self, path=HERE / "catalogue.json"):
        data = json.loads(Path(path).read_text(encoding="utf-8"))
        self.protocol = data["protocol"]
        self.models = set(data["models"])
        self.actions = data["actions"]
        self.hair = set(data["hair"])
        self.homes = data["homes"]
        self.home_version = data["home_version"]
        self.home_known = set(data["home_known"])
        self.home_more = data["home_more"]
        self.home_style = data["home_style"]
        self.home_pieces = data["home_pieces"]
        self.home_copies = data["home_copies"]
        self.districts = data["districts"]
        self.home_bounds = data["home_bounds"]
        self.duets = data["duets"]
        self.duet_models = set(data["duet_models"])
        self.party = data["party"]
        self.statuses = data["statuses"]
        self.badges = data["badges"]
        self.person = data["person"]
        self.retired = data.get("retired", {})   # what is no longer sold, with its price
        self.kinds = data["kinds"]
        self.items = {}
        for kind, items in self.kinds.items():
            for key, item in items.items():
                if key in self.items:
                    raise ValueError(f"Duplicate item {key}")
                self.items[key] = dict(item, kind=kind)
        # Sold online: what is worn. Homes are decoration from solo play.
        self.prices = {key: item["price"] for key, item in self.items.items()
                       if item["price"] > 0 and item.get("slot")}

    def shows(self, action, model):
        """Characters without a motion are shown standing."""
        return action if action and model in self.actions[action].get("for", [model]) else ""

    def pairs(self, model):
        return model in self.duet_models

    def clean_person(self, data, model):
        """The body made in the character creator: one flat object, every key described in
        the catalogue by its ids (for all or per character), or by a range and a count.
        Unknown keys and values are dropped; the client fills in the defaults."""
        if not isinstance(data, dict) or len(data) > 24 or len(encode(data)) > 600:
            raise ValueError("Invalid person")
        clean = {}
        for key, value in data.items():
            text_id(key)
            rule = self.person.get(key)
            if not rule or model not in self.duet_models:
                continue
            if "ids" in rule:
                ids = rule["ids"].get(model, []) if isinstance(rule["ids"], dict) else rule["ids"]
                if isinstance(value, str) and value in ids:
                    clean[key] = value
            else:
                low, high = rule["range"]
                values = value if rule.get("count") else [value]
                if isinstance(values, list) and len(values) == rule.get("count", 1) \
                        and all(type(one) in (int, float) and one == int(one) and low <= one <= high for one in values):
                    clean[key] = [int(one) for one in values] if rule.get("count") else int(value)
        return clean if "face" in clean else {}   # as Person.sanitize() in the client

    def usable(self, item, owned):
        return item in self.items and (item not in self.prices or item in owned)

    @staticmethod
    def plain_look():
        return dict(model="", look=dict.fromkeys(LOOK, 0), wear={}, colors={})

    def clean_look(self, data, owned):
        """(accepted appearance, ids refused because they are unknown or not owned)."""
        if not isinstance(data, dict) or set(data) - {"person"} != {"model", "look", "wear", "colors"}:
            raise ValueError("Invalid appearance")
        model, look, wear, colors = data["model"], data["look"], data["wear"], data["colors"]
        if not isinstance(model, str) or model not in self.models:
            raise ValueError("Unknown character")
        if not isinstance(look, dict) or set(look) != set(LOOK):
            raise ValueError("Invalid look")
        if not isinstance(wear, dict) or len(wear) > 8 or not isinstance(colors, dict) or len(colors) > 16:
            raise ValueError("Invalid clothes")
        result = dict(model=model, look={key: whole(look[key], 0, 3) for key in LOOK}, wear={}, colors={})
        denied = []
        palettes = {"hair": self.hair}
        for kind, slots in wear.items():
            if kind in RETIRED and isinstance(slots, dict) and len(slots) <= 12:
                denied += [item for item in slots.values() if isinstance(item, str) and len(item) <= 40]
                continue   # an older app; its people arrive as they are
            if kind not in self.kinds or not isinstance(slots, dict) or len(slots) > 12:
                raise ValueError("Invalid clothes")
            kept = {}
            for slot, item in slots.items():
                text_id(slot)
                text_id(item)
                known = self.kinds[kind].get(item)
                if known is None or not fitting(slot, known.get("slot")) or not self.usable(item, owned):
                    denied.append(item)
                elif model in known.get("for", [model]):
                    kept[slot] = item
                    palettes[item] = known.get("colors", [])
            result["wear"][kind] = kept
        for key, value in colors.items():
            text_id(key)
            if not isinstance(value, str) or len(value) > 40:
                raise ValueError("Invalid colour")
            if value in palettes.get(key, ()):
                result["colors"][key] = value
        if person := self.clean_person(data.get("person", {}), model):
            result["person"] = person
        return result, denied

    def clean_layout(self, data):
        """(accepted home, ids left out). A home is {"v", "data": {home, wall, floor,
        items: [[id, x, z, turn], ...]}} with half-metre cells and quarter turns, and
        since version 3 a "style" and a fifth entry in a row, {letter: value}: size,
        angle, height, shelf and colours (tools/export_catalogue.gd "home_more").

        It is decoration: a player shows the home furnished in solo play, which this
        server cannot check, and nothing can be earned or bought with it. So only
        known pieces, in the room, in limited number, and no ledger."""
        if not isinstance(data, dict) or set(data) != {"v", "data"} or type(data["v"]) not in (int, float) or data["v"] not in self.home_known:
            raise ValueError("Invalid home")
        home = data["data"]
        if not isinstance(home, dict) or set(home) - {"style"} != {"home", "wall", "floor", "items"}:
            raise ValueError("Invalid home")
        shell, rows = home["home"], home["items"]
        if not isinstance(shell, str) or shell not in self.homes or not isinstance(rows, list) \
                or len(rows) > self.home_pieces:
            raise ValueError("Invalid home")
        for side in ("wall", "floor"):
            if self.kinds["furniture"].get(text_id(home[side]), {}).get("kind") != side:
                raise ValueError("Unknown finish")
        (x0, x1), (z0, z1) = self.homes[shell]["x"], self.homes[shell]["z"]
        kept, denied, copies = [], [], {}
        for row in rows:
            if not isinstance(row, list) or len(row) not in (4, 5):
                raise ValueError("Invalid furniture")
            more = self.clean_more(row[4]) if len(row) == 5 else {}
            item = text_id(row[0])
            x, z, turn = tenth(row[1], 100), tenth(row[2], 100), whole(row[3], 0, 3)
            copies[item] = copies.get(item, 0) + 1
            if not self.kinds["furniture"].get(item, {}).get("stack") or copies[item] > self.home_copies \
                    or not (x0 <= x / 2 <= x1 and z0 <= z / 2 <= z1):
                denied.append(item)
            else:
                kept.append([item, x, z, turn, more] if more else [item, x, z, turn])
        result = dict(home=shell, wall=home["wall"], floor=home["floor"], items=kept)
        if style := self.clean_style(home.get("style", {})):
            result["style"] = style
        return dict(v=int(data["v"]), data=result), denied

    @staticmethod
    def _allowed(rule, value):
        if "ids" in rule:
            return isinstance(value, str) and value in rule["ids"]
        low, high = rule["range"]
        return type(value) in (int, float) and math.isfinite(value) and value == int(value) and low <= value <= high

    def clean_more(self, data):
        """Size, angle and colours of one piece. Anything else is left out, above all file
        names of the player's own photos."""
        if not isinstance(data, dict) or len(data) > 12:
            raise ValueError("Invalid furniture")
        return {key: int(value) if "range" in rule else value for key, rule in self.home_more.items()
                if (value := data.get(key)) is not None and self._allowed(rule, value)}

    def clean_style(self, data):
        """Walls, panels, curtains, view, season and light, each from the catalogue."""
        if not isinstance(data, dict) or len(data) > 24:
            raise ValueError("Invalid style")
        furniture, clean = self.kinds["furniture"], {}
        for key, rule in self.home_style.items():
            value = data.get(key)
            if value is None:
                continue
            def fits(one):
                if "kind" in rule:
                    return isinstance(one, str) and furniture.get(one, {}).get("kind") == rule["kind"]
                return self._allowed(rule, one)
            if rule.get("sides"):
                if not isinstance(value, dict) or len(value) > 3:
                    raise ValueError("Invalid style")
                if kept := {side: value[side] for side in ("1", "2", "3") if fits(value.get(side))}:
                    clean[key] = kept
            elif fits(value):
                clean[key] = int(value) if "range" in rule else value
        return clean


class WordFilter:
    """Masks listed words, also when accented, l33t, stretched or s p a c e d."""

    LEET = str.maketrans("013457@$!|", "oieastasii")
    SUFFIX = ("", "s", "es", "er", "ers", "ed", "ing", "in", "y")
    CONTACT = re.compile(r"(?i)https?:|www\.|@|(?:\d[ .()+-]*){7}|\b[\w-]+\s?\.\s?(?:com|net|org|gg|me|io|eu|app|ly)\b")

    def __init__(self, path=HERE / "blocked_words.txt"):
        lines = Path(path).read_text(encoding="utf-8").splitlines()
        self.words = {line.strip() for line in lines if line.strip() and not line.startswith("#")}

    def _plain(self, token):
        token = unicodedata.normalize("NFKD", token.strip(".,!?:;'\"()")).lower().translate(self.LEET)
        return re.sub(r"[^a-z]", "", token)

    def _bad(self, token):
        plain = self._plain(token)
        for form in (plain, re.sub(r"(.)\1+", r"\1", plain), re.sub(r"(.)\1{2,}", r"\1\1", plain)):
            if any(form == word + end for word in self.words for end in self.SUFFIX):
                return True
        return False

    def mask(self, message):
        parts = re.split(r"(\s+)", message)
        for i in range(0, len(parts), 2):
            if self._bad(parts[i]):
                parts[i] = "*" * len(parts[i])
        # Letters typed one by one.
        i = 0
        while i < len(parts):
            j = i
            while j < len(parts) and len(self._plain(parts[j])) == 1:
                j += 2
            if j - i >= 6 and self._bad("".join(parts[i:j:2])):
                parts[i:j - 1] = ["*" * (j - 1 - i)]
                j = i + 2
            i = max(j, i + 2)
        return "".join(parts)

    def message(self, value):
        """The text to publish, or None when it must not be sent."""
        if not isinstance(value, str):
            raise ValueError("Text expected")
        value = value.strip()
        if not 1 <= len(value) <= 160 or any(unicodedata.category(c).startswith("C") for c in value):
            return None
        if self.CONTACT.search(unicodedata.normalize("NFKC", value)):
            return None
        return self.mask(value)

    def name(self, value):
        """An empty string when the name may be used, otherwise why not."""
        if not isinstance(value, str) or not NAME.fullmatch(value) or "  " in value:
            return "Use 2 to 20 letters, digits, spaces or underscores"
        if len(re.findall(r"\d", value)) > 4:
            return "Use at most 4 digits in a name"
        tokens = [t for t in re.split(r"[ _]|(?<=[a-z])(?=[A-Z])", value) if t]
        whole_name = self._plain(value)
        if whole_name in RESERVED or any(self._plain(t) in RESERVED for t in tokens):
            return "This name is reserved"
        if self._bad(value) or any(self._bad(t) for t in tokens) or self.mask(" ".join(tokens)) != " ".join(tokens) \
                or any(len(w) > 4 and w in whole_name for w in self.words):
            return "Choose another name"
        return ""
