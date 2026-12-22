"""What the server accepts from a client. No sockets and no database here."""

import json
import math
import re
import unicodedata
from pathlib import Path

HERE = Path(__file__).resolve().parent
LOOK = ("skin", "hair", "top", "bottom", "style", "eyes", "face")
IDENT = re.compile(r"[a-z0-9_]{1,40}")
NAME = re.compile(r"[a-zA-Z0-9_][a-zA-Z0-9_ ]{0,18}[a-zA-Z0-9_]")
RESERVED = {"admin", "administrator", "moderator", "mod", "staff", "official", "support",
            "system", "server", "afterhours"}
LAYOUT_BYTES = 8192
LAYOUT_ENTRIES = 80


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


def text_id(value):
    if not isinstance(value, str) or not IDENT.fullmatch(value):
        raise ValueError("Invalid id")
    return value


class Catalogue:
    """Items, places and actions exported from the client by tools/export_catalogue.gd."""

    def __init__(self, path=HERE / "catalogue.json"):
        data = json.loads(Path(path).read_text(encoding="utf-8"))
        self.protocol = data["protocol"]
        self.models = set(data["models"])
        self.actions = set(data["actions"])
        self.districts = data["districts"]
        self.home_bounds = data["home_bounds"]
        self.kinds = data["kinds"]
        self.items = {}
        for kind, items in self.kinds.items():
            for key, item in items.items():
                if key in self.items:
                    raise ValueError(f"Duplicate item {key}")
                self.items[key] = dict(item, kind=kind)
        self.prices = {key: item["price"] for key, item in self.items.items() if item["price"] > 0}

    def usable(self, item, owned):
        """Free, bought here, or part of the furniture every home starts with."""
        return item in self.items and (item not in self.prices or item in owned
                                       or self.items[item].get("starter", False))

    @staticmethod
    def plain_look():
        return dict(model="", look=dict.fromkeys(LOOK, 0), wear={}, colors={})

    def clean_look(self, data, owned):
        """(accepted appearance, ids refused because they are unknown or not owned)."""
        if not isinstance(data, dict) or set(data) != {"model", "look", "wear", "colors"}:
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
        named = {"hair", "skin"}
        for kind, slots in wear.items():
            if kind not in self.kinds or not isinstance(slots, dict) or len(slots) > 12:
                raise ValueError("Invalid clothes")
            kept = {}
            for slot, item in slots.items():
                text_id(slot)
                text_id(item)
                known = self.kinds[kind].get(item)
                if known is None or known.get("slot") != slot or not self.usable(item, owned):
                    denied.append(item)
                elif model in known.get("for", [model]):
                    kept[slot] = item
                    named |= {slot, item}
            result["wear"][kind] = kept
        for key, value in colors.items():
            text_id(key)
            value = whole(value, 0, 15)
            if key in named:
                result["colors"][key] = value
        return result, denied

    def clean_layout(self, data, owned):
        """(accepted layout, refused ids). Bounded, but free of any one furniture format:
        {"v": 1..99, "data": [entry, ...]} or {"v": .., "data": {"name": scalar or [entry, ...]}}.
        An entry holds numbers, flags and ids. Entries naming an item that is not
        in the catalogue, or not owned here, are left out; the first of each starter
        piece needs no purchase."""
        if not isinstance(data, dict) or set(data) != {"v", "data"}:
            raise ValueError("Invalid layout")
        if len(encode(data).encode()) > LAYOUT_BYTES:
            raise ValueError("Layout too large")
        denied = []
        count = 0
        free = {key for key, item in self.items.items() if item.get("starter")} - set(owned)

        def scalar(value):
            if isinstance(value, bool):
                return value
            if isinstance(value, str):
                return value if value == "" else text_id(value)
            return number(value, 1000)

        def entry(value):
            fields = value.values() if isinstance(value, dict) else value
            if not isinstance(value, (dict, list)) or len(value) > 12:
                raise ValueError("Invalid furniture")
            if isinstance(value, dict):
                for key in value:
                    text_id(key)
            for field in fields:
                if isinstance(field, list):
                    if len(field) > 4:
                        raise ValueError("Invalid furniture")
                    for part in field:
                        number(part, 1000)
                else:
                    scalar(field)
            # The item is named by "id", or by the only text in a plain row.
            named = [value["id"]] if isinstance(value, dict) and "id" in value else \
                [f for f in fields if isinstance(f, str) and f]
            for item in named:
                if not isinstance(item, str):
                    raise ValueError("Invalid furniture")
                if item in free:
                    free.discard(item)  # every home comes with one of these
                elif not self.usable(item, owned):
                    denied.append(item)
                    return False
            return True

        def entries(values):
            nonlocal count
            count += len(values)
            if count > LAYOUT_ENTRIES:
                raise ValueError("Too much furniture")
            return [value for value in values if entry(value)]

        body = data["data"]
        if isinstance(body, list):
            body = entries(body)
        elif isinstance(body, dict) and len(body) <= 12:
            clean = {}
            for key, value in body.items():
                text_id(key)
                if isinstance(value, list):
                    clean[key] = entries(value)
                elif isinstance(value, str) and value in self.prices and value not in owned:
                    denied.append(value)
                else:
                    clean[key] = scalar(value)
            body = clean
        else:
            raise ValueError("Invalid layout")
        return dict(v=whole(data["v"], 1, 99), data=body), denied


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
