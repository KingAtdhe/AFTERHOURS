extends RefCounted
## What the client and the online server agree on. tools/export_catalogue.gd turns
## this file, the map and every item list into server/catalogue.json.

const VERSION := 4
## Address of the public server. Empty: there is none, and the address field shows.
const DEFAULT_SERVER := ""
const MINIMUM_AGE := 16
## "" and "street" were characters of builds before 0.10. The server still lets them in;
## here they are shown as the whole person nearest to them.
const MODELS := ["", "female", "male", "street"]
## x0, z0, x1, z1 of the walkable ground. A map place without an entry gets OPEN.
const OPEN := [-60, -60, 60, 60]
const BOUNDS := {"downtown": [-20, -24, 20, 16], "coast": [-20, -36, 20, 16], "roof": [-14, -12, 14, 13], "home": [-8, -13, 8, 10]}
## Format of a shared home, see home_of().
const HOME_VERSION := 3
## Version 2 had no colours, sizes and styles; it is still understood.
const HOME_KNOWN := [2, 3]
const Duets := preload("res://actor/duets.gd")
## Lines a player can show on the own profile. No free text.
const STATUSES := {"": "", "chatty": "Happy to talk", "dance": "Looking for a dance partner", "photos": "Taking photos", "new": "New in town",
	"explore": "Showing people around", "style": "Trying new outfits", "home": "Decorating my home", "quiet": "Just enjoying the view", "listen": "Here for the music"}
## A party at home: what it is called, which of the game's tracks plays, and the light.
const PARTY := {"title": {"house": "House party", "warming": "House warming", "dance": "Dance night", "birthday": "Birthday", "chill": "Easy evening", "film": "Film night", "style": "Style evening"},
	"music": {"club": "After Dark", "downtown": "Downtown", "night": "City night", "coast": "Coastline", "home": "Home"},
	"mood": {"lights": "Dance floor", "warm": "Warm and low", "day": "As it is"}}
const BADGES := ["Café Sol", "Luma", "West Pier", "After Dark", "Tide Club", "Coral Beach", "Sun Deck", "Glass Pool", "Fire Lounge", "Lantern Garden"]
const Places := preload("res://world/places.gd")
const QUICK := ["Hi!", "Follow me", "Nice outfit!", "Want to dance?", "See you later"]
const Person := preload("res://actor/person.gd")
const Looks := preload("res://actor/looks.gd")
const Outfits := preload("res://actor/outfits.gd")
const Data := preload("res://actor/whole_data.gd")
const PLAIN := {"skin": 0, "style": 0, "hair": 0, "top": 0, "bottom": 0, "eyes": 0, "face": 0}
const Accessories := preload("res://actor/accessories.gd")
const Life := preload("res://game/life.gd")
const Atlas := preload("res://ui/map.gd")
const Emotes := preload("res://actor/emotes.gd")
const Home := preload("res://world/home.gd")
const Furniture := preload("res://world/furniture.gd")


static func places() -> Dictionary:
	var result := {}
	for id: String in Atlas.NAMES:
		if id != "home":
			result[id] = Atlas.NAMES[id]
	return result


## What a player can be seen doing: every emote, and sitting on a seat. "for" names
## the characters that know it when not all do.
static func actions() -> Dictionary:
	var result := {"sit": {"loop": true, "length": 0.0}}
	for id: String in Emotes.ITEMS:
		result[id] = {"loop": Emotes.ITEMS[id].loop, "length": Emotes.ITEMS[id].length}
		if id not in Emotes.BASIC:
			result[id]["for"] = MODELS.filter(func(model: String) -> bool: return id in Emotes.available(model))
	return result


## What a changed person (actor/person.gd) may hold, for the server: {key: {"ids": [...] or
## {model: [...]}}} or {key: {"range": [low, high]}}. The faces of the residents are theirs.
## The outfit is not here: it is worn like a hat, so that the ledger can be asked.
static func person_rules() -> Dictionary:
	var faces := {}
	for model: String in Person.FACES:
		faces[model] = Person.FACES[model].keys().filter(func(id: String) -> bool: return Looks.ITEMS.has(id))
	var rules := {"face": {"ids": faces}, "build": {"ids": Looks.BUILDS.keys()}, "height": {"range": [-3, 3]}}
	for key: String in Looks.COLOURS:
		rules[key] = {"ids": [""] + Looks.COLOURS[key].keys()}
	for name: String in Looks.Palette.CLOTH: # a headscarf has the colours of cloth
		if not name in rules.hair.ids:
			rules.hair.ids.append(name)
	return rules


static func clean_person(value: Variant, model: String) -> Dictionary:
	var result := Person.sanitize(value, model)
	return result if not result.is_empty() and Looks.ITEMS.has(result.face) else {}


## Things no longer sold and what they had cost: the online ledger gives it back once.
static func retired() -> Dictionary:
	var result := {}
	var prices: Dictionary = preload("res://actor/old_people.gd").PRICES
	for id: String in prices:
		result[id] = int(prices[id])
	return result


static func catalogue() -> Dictionary:
	var kinds := {}
	for path: String in Life.CATALOGS:
		if not ResourceLoader.exists(path):
			continue
		var entries: Dictionary = (load(path) as GDScript).get_script_constant_map().get("ITEMS", {})
		var kind := {}
		for id: String in entries:
			var entry := {"price": int(entries[id].get("price", 0))}
			for key: String in ["slot", "for", "kind", "stack", "home"]:
				if entries[id].has(key):
					entry[key] = entries[id][key]
			kind[id] = entry
		kinds[path.get_file().get_basename()] = kind
	var districts := {}
	for id: String in places():
		districts[id] = {"title": places()[id], "bounds": Places.LIST[id].bounds if Places.has(id) else BOUNDS.get(id, OPEN)}
	var homes := {}
	for id: String in Home.HOMES:
		homes[id] = {"x": Home.HOMES[id].x, "z": [Home.HOMES[id].get("yard", Home.HOMES[id].z[0]), Home.HOMES[id].z[1]]}
	var duets := {}
	for id: String in Duets.ITEMS:
		duets[id] = {"way": Duets.ITEMS[id].way, "gap": Duets.ITEMS[id].gap, "loop": Duets.ITEMS[id].loop, "length": Duets.ITEMS[id].length}
		if Duets.ITEMS[id].has("walk"):
			duets[id]["walk"] = true
	return {"protocol": VERSION, "duets": duets, "duet_models": Duets.MODELS, "party": PARTY, "statuses": STATUSES, "badges": BADGES + Places.badges(), "person": person_rules(), "models": MODELS, "actions": actions(), "districts": districts, "hair": [],
		"home_bounds": BOUNDS.home, "homes": homes, "home_version": HOME_VERSION, "home_known": HOME_KNOWN, "home_more": home_more(), "home_style": Home.Style.rules(), "home_pieces": Home.MAX_PIECES,
		"home_copies": Furniture.MAX_COPIES, "kinds": kinds, "retired": retired()}


## The home the player lives in, as others will see it. Read from the save, so it
## works from anywhere, and finishes that are only being tried are not included.
static func home_of(profile) -> Dictionary:
	var id: Variant = profile.homes.get("now", "atelier")
	if not Home.HOMES.has(id):
		id = "atelier"
	var saved: Dictionary = profile.homes.get(id, {})
	var items := []
	for row: Variant in saved.get("items", Home.starter_layout()):
		if row is Array and row.size() == 5 and row[4] is Dictionary:
			row = row.duplicate(true)
			row[4].erase("photo")   # the player's own pictures never leave the device
			if row[4].is_empty():
				row = row.slice(0, 4)
		items.append(row)
	var style: Variant = saved.get("style", {})
	return {"v": HOME_VERSION, "data": {"home": id, "items": items,
		"wall": saved.get("wall", Home.HOMES[id].wall), "floor": saved.get("floor", Home.HOMES[id].floor),
		"style": style if style is Dictionary else {}}}


## What the fifth entry of a furniture row may hold, for the server.
static func home_more() -> Dictionary:
	var result := {"a": {"range": [0, 89]}, "s": {"range": [50, 160]}, "h": {"range": [-90, 130]}, "l": {"range": [0, 7]}}
	for part: String in ["f", "w", "m", "p", "k"]:
		result[part] = {"ids": Home.Paint.colours(part).keys()}
	return result


## Prepare a new world/home.gd, before it enters the tree, as another player's home.
## It gets a stand-in inventory: nothing of the visitor's own save is read or written.
static func furnish(room: Node3D, value: Dictionary, low: bool) -> void:
	room.set_meta("visited", true)   # see main.gd _save()
	room.low = low
	room.life = Life.new()
	room.elsewhere = {}
	var data: Variant = value.get("data")
	if value.get("v") not in [2.0, 3.0, 2, 3] or not data is Dictionary or not data.get("items") is Array or not Home.HOMES.has(data.get("home")):
		return   # nothing shared yet: the starter home
	room.home_id = data.home
	for row: Variant in data["items"]:
		if row is Array and row.size() in [4, 5] and row[0] is String:
			room.life.stats["have_" + row[0]] = int(room.life.stats.get("have_" + row[0], 0)) + 1
	for kind: String in ["wall", "floor"]:
		if data.get(kind) is String and Furniture.item(data[kind]).get("kind", "") == kind:
			room.life.owned[data[kind]] = true
			room.set(kind + "_finish", data[kind])
	room.style = Home.Style.sanitize(data.get("style"), func(id: String) -> bool: return Furniture.ITEMS.has(id), Furniture.ITEMS)
	for id: String in Furniture.ITEMS:   # everything the owner shows counts as owned here
		if Furniture.ITEMS[id].kind in Home.Style.KINDS:
			room.life.owned[id] = true
	room.restore_layout(data["items"])


## The solo profile as an appearance message. "look" and "colors" are empty places kept
## for builds before 0.10.
static func look_of(profile) -> Dictionary:
	return look_from(profile.model_id, profile.person, profile.worn)


static func look_from(model: String, person: Dictionary, worn: Dictionary) -> Dictionary:
	var sent := person.duplicate()
	sent.erase("outfit")
	sent.erase("legs")
	return {"model": model, "look": PLAIN.duplicate(), "person": sent, "colors": {},
		"wear": {"outfits": filled({"outfit": person.get("outfit", ""), "legs": person.get("legs", "")}), "accessories": filled(worn)}}


## Without the empty slots, as the server expects it.
static func filled(slots: Dictionary) -> Dictionary:
	var result := {}
	for slot: String in slots:
		if slots[slot]:
			result[slot] = slots[slot]
	return result


## A received appearance reduced to what this build can show, or {} if malformed.
static func clean_look(value: Variant) -> Dictionary:
	if not value is Dictionary or not value.get("model") is String or value.model not in MODELS or not value.get("wear") is Dictionary:
		return {}
	var model: String = value.model
	var person := clean_person(value.get("person"), model)
	if person.is_empty():
		var first: Array = preload("res://actor/old_people.gd").first(model, value.get("look"))
		model = first[0]
		person = first[1]
	var clothes: Variant = value.wear.get("outfits")
	var outfit: Variant = clothes.get("outfit", "") if clothes is Dictionary else ""
	person.outfit = outfit if Outfits.fits(outfit, model, person.face) and outfit.substr(2) != String(person.face).substr(2) else ""
	var legs: Variant = clothes.get("legs", "") if clothes is Dictionary else ""
	person.legs = legs if Person.Whole.Legs.fits(legs, person.face, person.outfit) else ""
	var result := look_from(model, person, {})
	result.wear = {"outfits": {"outfit": person.outfit, "legs": person.legs}, "accessories": Accessories.sanitize(value.wear.get("accessories"))}
	return result


static func is_whole(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)) and float(value) == floorf(float(value)) and value >= low and value <= high


## The changed person of an appearance, with the outfit in its place.
static func person_of(value: Dictionary) -> Dictionary:
	var person: Dictionary = value.get("person", {}).duplicate()
	person.outfit = value.wear.get("outfits", {}).get("outfit", "")
	person.legs = value.wear.get("outfits", {}).get("legs", "")
	return person


## Show an appearance on any actor/local_avatar.gd.
static func apply_look(avatar: Node3D, value: Dictionary) -> void:
	avatar.person = person_of(value)
	avatar.worn = Accessories.sanitize(value.wear.get("accessories"))
	avatar.set_model(value.model)


## Every file an appearance needs, for loading in the background.
static func files_of(value: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	result.append("res://assets/people/%s.glb" % value.model)
	result.append(Emotes.LIBRARY % value.model)
	result.append(Duets.LIBRARY % value.model)
	var person := person_of(value)
	if person.get("face", ""):
		var head := Person.model_of(person, value.model)
		for id: String in [head, String(person.outfit).trim_prefix("o_"), String(person.legs).trim_prefix("o_")]:
			if id == "":
				continue
			for end: String in [".res", ".jpg", "_n.jpg", "_m.png"]:
				result.append("res://assets/people/whole/" + id + end)
	for id: String in value.wear.get("accessories", {}).values():
		if id:
			result.append("res://assets/props/%s.glb" % id)
	return result
