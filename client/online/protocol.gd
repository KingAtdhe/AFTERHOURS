extends RefCounted
## What the client and the online server agree on. tools/export_catalogue.gd turns
## this file, the map and every item list into server/catalogue.json.

const VERSION := 4
## Address of the public server. Empty: there is none, and the address field shows.
const DEFAULT_SERVER := ""
const MINIMUM_AGE := 16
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
const LOOK_KEYS := ["skin", "style", "hair", "top", "bottom", "eyes", "face"]
const Garments := preload("res://actor/garments.gd")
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


## What the body from the character creator (actor/person.gd) may hold, for the server:
## {key: {"ids": [...] or {model: [...]}}} or {key: {"range": [low, high], "count": n}}.
static func person_rules() -> Dictionary:
	if not ResourceLoader.exists("res://actor/person.gd"):
		return {}
	var known := (load("res://actor/person.gd") as GDScript).get_script_constant_map()
	var ids := func(name: String) -> Array:
		var list: Variant = known.get(name, [])
		return list.keys() if list is Dictionary else list
	var faces: Dictionary = known.get("FACES", {})
	var by_model := {}
	for model: String in faces:
		by_model[model] = faces[model].keys() if faces[model] is Dictionary else faces[model]
	return {"face": {"ids": by_model}, "skin": {"range": [0, known.get("SKIN", range(10)).size() - 1]}, "eyes": {"ids": ids.call("EYES")}, "hair": {"ids": ids.call("HAIR")},
		"tint": {"ids": ids.call("TINTS")}, "makeup": {"ids": ids.call("MAKEUP")}, "beard": {"ids": ids.call("BEARDS")},
		"marks": {"ids": ids.call("MARKS")}, "ink": {"ids": ids.call("INK")}, "nails": {"ids": ids.call("NAILS")},
		"shape": {"ids": ids.call("SHAPES")},
		"height": {"range": [-3, 3]}, "tune": {"range": [-5, 5], "count": known.get("TUNES", range(6)).size()}}


static func clean_person(value: Variant, model: String) -> Dictionary:
	if not value is Dictionary or value.is_empty() or not ResourceLoader.exists("res://actor/person.gd"):
		return {}
	return load("res://actor/person.gd").sanitize(value, model)


## Colour names by item id, and for "hair".
static func palette(id: String) -> Array:
	var constants := (Garments as GDScript).get_script_constant_map()
	var colors: Variant = constants.get("HAIR", {}) if id == "hair" else Life.item(id).get("colors", {})
	return colors.keys() if colors is Dictionary else []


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
			if not palette(id).is_empty():
				entry["colors"] = palette(id)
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
	return {"protocol": VERSION, "duets": duets, "duet_models": Duets.MODELS, "party": PARTY, "statuses": STATUSES, "badges": BADGES + Places.badges(), "person": person_rules(), "models": MODELS, "actions": actions(), "districts": districts, "hair": palette("hair"),
		"home_bounds": BOUNDS.home, "homes": homes, "home_version": HOME_VERSION, "home_known": HOME_KNOWN, "home_more": home_more(), "home_style": Home.Style.rules(), "home_pieces": Home.MAX_PIECES,
		"home_copies": Furniture.MAX_COPIES, "kinds": kinds}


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


## The solo profile as an appearance message.
static func look_of(profile) -> Dictionary:
	var colors: Variant = profile.get("dyes")
	var person: Variant = profile.get("person")
	return {"model": profile.model_id, "look": profile.look.duplicate(), "person": person.duplicate(true) if person is Dictionary else {},
		"wear": {"garments": filled(profile.clothes), "accessories": filled(profile.worn)},
		"colors": colors.duplicate() if colors is Dictionary else {}}


## The same with every slot present, for apply_look().
static func look_of_dressed(profile) -> Dictionary:
	var result := look_of(profile)
	result.wear = {"garments": profile.clothes, "accessories": profile.worn}
	return result


## Without the empty slots, as the server expects it.
static func filled(slots: Dictionary) -> Dictionary:
	var result := {}
	for slot: String in slots:
		if slots[slot]:
			result[slot] = slots[slot]
	return result


## A received appearance reduced to what this build can show, or {} if malformed.
static func clean_look(value: Variant) -> Dictionary:
	if not value is Dictionary or not value.get("model") is String or value.model not in MODELS:
		return {}
	var look: Variant = value.get("look")
	var wear: Variant = value.get("wear")
	var colors: Variant = value.get("colors")
	if not look is Dictionary or look.size() != LOOK_KEYS.size() or not wear is Dictionary or not colors is Dictionary:
		return {}
	var result := {"model": value.model, "look": {}, "wear": {}, "colors": {}}
	for key: String in LOOK_KEYS:
		if not is_whole(look.get(key), 0, 3):
			return {}
		result.look[key] = int(look[key])
	result.wear["garments"] = Garments.sanitize(wear.get("garments"))
	result.wear["accessories"] = Accessories.sanitize(wear.get("accessories"))
	if colors.size() > 16:
		return {}
	for key: Variant in colors:
		if key is String and colors[key] is String and colors[key] in palette(key):
			result.colors[key] = colors[key]
	result["person"] = clean_person(value.get("person"), value.model)
	return result


static func is_whole(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)) and float(value) == floorf(float(value)) and value >= low and value <= high


## Show an appearance on any actor/local_avatar.gd. light: skip building the modular
## body when a Studio character covers it.
static func apply_look(avatar: Node3D, value: Dictionary, light := false) -> void:
	if "dyes" in avatar:   # colour name per garment id, and "hair"
		avatar.set("dyes", value.colors.duplicate())
	if not light or value.model not in ["female", "male"]:
		avatar.dress(value.look)
	avatar.worn = Accessories.sanitize(value.wear.accessories)
	avatar.clothes = Garments.sanitize(value.wear.garments)
	var own := "person" in avatar     # before the model, so that only one body is built
	if own:
		avatar.set("person", value.get("person", {}).duplicate(true))
	if avatar.get_model() == value.model and not own:
		avatar._apply_worn()
	elif not avatar.set_model(value.model):
		avatar.set_model("")


## Every file an appearance needs, for loading in the background.
static func files_of(value: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	if value.model == "street":
		result.append("res://actor/street.glb")
	elif value.model:
		result.append("res://assets/avatars/%s-avatar-mobile.glb" % value.model)
		result.append(Emotes.LIBRARY % value.model)
		result.append(Duets.LIBRARY % value.model)
		if value.get("person", {}):
			for file: String in [value.model + ".glb", "people.res", "hair.res", "covers.res"]:
				result.append("res://assets/people/" + file)
		if value.get("colors", {}).has("hair"):
			result.append("res://assets/avatars/%s-hair.png" % value.model)
		for id: String in value.wear.garments.values():
			if id:
				result.append("res://assets/garments/%s_%s.glb" % [value.model, id])
				result.append("res://assets/garments/%s_%s_mask.png" % [value.model, id])
	for id: String in value.wear.accessories.values():
		if id:
			result.append("res://assets/props/%s.glb" % id)
	return result
