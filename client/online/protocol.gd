extends RefCounted
## What the client and the online server agree on. tools/export_catalogue.gd turns
## this file, the map and every item list into server/catalogue.json.

const VERSION := 3
## Address of the public server. Empty: there is none, and the address field shows.
const DEFAULT_SERVER := ""
const MINIMUM_AGE := 16
const MODELS := ["", "female", "male", "street"]
## Emotes other players may see. Each must be known to actor/local_avatar.gd.
const ACTIONS := ["wave", "dance", "sit"]
## x0, z0, x1, z1 of the walkable ground. A map place without an entry gets OPEN.
const OPEN := [-60, -60, 60, 60]
const BOUNDS := {"downtown": [-20, -24, 20, 16], "coast": [-20, -36, 20, 16], "roof": [-14, -12, 14, 13], "home": [-16, -16, 16, 20]}
const QUICK := ["Hi!", "Follow me", "Nice outfit!", "Want to dance?", "See you later"]
const LOOK_KEYS := ["skin", "style", "hair", "top", "bottom", "eyes", "face"]
const Garments := preload("res://actor/garments.gd")
const Accessories := preload("res://actor/accessories.gd")
const Life := preload("res://game/life.gd")
const Atlas := preload("res://ui/map.gd")


static func places() -> Dictionary:
	var result := {}
	for id: String in Atlas.NAMES:
		if id != "home":
			result[id] = Atlas.NAMES[id]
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
			for key: String in ["slot", "for", "starter"]:
				if entries[id].has(key):
					entry[key] = entries[id][key]
			# Every home comes with one of these.
			if entries[id].has("starter"):
				entry["starter"] = true
			kind[id] = entry
		kinds[path.get_file().get_basename()] = kind
	var districts := {}
	for id: String in places():
		districts[id] = {"title": places()[id], "bounds": BOUNDS.get(id, OPEN)}
	return {"protocol": VERSION, "models": MODELS, "actions": ACTIONS, "districts": districts,
		"home_bounds": BOUNDS.home, "kinds": kinds}


## The solo profile as an appearance message.
static func look_of(profile) -> Dictionary:
	var colors: Variant = profile.get("colors")
	return {"model": profile.model_id, "look": profile.look.duplicate(),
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
		if not key is String or key.length() > 40 or not is_whole(colors[key], 0, 15):
			return {}
		result.colors[key] = int(colors[key])
	return result


static func is_whole(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)) and float(value) == floorf(float(value)) and value >= low and value <= high


## Show an appearance on any actor/local_avatar.gd. light: skip building the modular
## body when a Studio character covers it.
static func apply_look(avatar: Node3D, value: Dictionary, light := false) -> void:
	if not light or value.model not in ["female", "male"]:
		avatar.dress(value.look)
	if avatar.has_method("tint"):
		avatar.call("tint", value.colors)
	avatar.worn = Accessories.sanitize(value.wear.accessories)
	avatar.clothes = Garments.sanitize(value.wear.garments)
	if avatar.get_model() == value.model:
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
		for id: String in value.wear.garments.values():
			if id:
				result.append("res://assets/garments/%s_%s.glb" % [value.model, id])
				result.append("res://assets/garments/%s_%s_mask.png" % [value.model, id])
	for id: String in value.wear.accessories.values():
		if id:
			result.append("res://assets/props/%s.glb" % id)
	return result
