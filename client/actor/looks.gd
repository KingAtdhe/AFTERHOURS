extends RefCounted
## Complete looks: whole people (person.gd FACES with "whole") the player can be, with
## their price and level. The ids are those of the faces.
const ITEMS := {
	"w_bella":{"title":"Bella","model":"female","price":0},
	"w_dante":{"title":"Dante","model":"male","price":0},
	"w_amara":{"title":"Amara","model":"female","price":0},
	"w_malik":{"title":"Malik","model":"male","price":0},
	"w_yuna":{"title":"Yuna","model":"female","price":150},
	"w_kai":{"title":"Kai","model":"male","price":150},
	"w_nadia":{"title":"Nadia","model":"female","price":190,"level":2},
	"w_rio":{"title":"Rio","model":"male","price":190,"level":2},
	"w_scarlet":{"title":"Scarlet","model":"female","price":320,"level":3},
	"w_leon":{"title":"Leon","model":"male","price":320,"level":3},
	"w_selene":{"title":"Selene","model":"female","price":480,"level":5},
	"w_finn":{"title":"Finn","model":"male","price":480,"level":5},
	"w_ada":{"title":"Ada","model":"female","price":320,"level":3},
	"w_freya":{"title":"Freya","model":"female","price":150},
	"w_mei":{"title":"Mei","model":"female","price":260,"level":2},
	"w_lucia":{"title":"Lucia","model":"female","price":420,"level":4},
	"w_zuri":{"title":"Zuri","model":"female","price":190,"level":2},
	"w_hana":{"title":"Hana","model":"female","price":150},
	"w_ingrid":{"title":"Ingrid","model":"female","price":190,"level":2},
	"w_carmen":{"title":"Carmen","model":"female","price":190,"level":2},
	"w_aisha":{"title":"Aisha","model":"female","price":260,"level":2},
	"w_tess":{"title":"Tess","model":"female","price":150},
	"w_ravi":{"title":"Ravi","model":"male","price":320,"level":3},
	"w_lars":{"title":"Lars","model":"male","price":150},
	"w_jamal":{"title":"Jamal","model":"male","price":190,"level":2},
	"w_hiro":{"title":"Hiro","model":"male","price":420,"level":4},
	"w_diego":{"title":"Diego","model":"male","price":150},
	"w_george":{"title":"George","model":"male","price":150},
	"w_noah":{"title":"Noah","model":"male","price":150},
	"w_milo":{"title":"Milo","model":"male","price":260,"level":2},
	"w_samir":{"title":"Samir","model":"male","price":260,"level":2},
	"w_tane":{"title":"Tane","model":"male","price":190,"level":2}}
const Palette := preload("res://actor/palette.gd")
const Data := preload("res://actor/whole_data.gd")
## What can be changed on a whole person, "" everywhere is as they were made.
## outfit: the clothes of somebody else (outfits.gd); the rest are names of palette.gd.
const PLAIN := {"outfit":"","legs":"","build":"average","height":0,"skin":"","eyes":"","hair":"","lips":"","lids":"","cheeks":"","top":"","under":"","bottom":"","shoes":""}
const COLOURS := {"skin":Palette.SKIN,"eyes":Palette.EYES,"hair":Palette.HAIR,"lips":Palette.LIPS,"lids":Palette.LIDS,"cheeks":Palette.CHEEKS,"top":Palette.CLOTH,"under":Palette.CLOTH,"bottom":Palette.CLOTH,"shoes":Palette.CLOTH}
const BUILDS := {"lean":"Slim","average":"As made","strong":"Athletic","soft":"Soft"}
const Outfits := preload("res://actor/outfits.gd")
const CLOTHES := ["top","under","bottom","shoes"]

static func person(id: String) -> Dictionary:
	return {"face":id}.merged(PLAIN)

## Any value from a save or another player; face has been checked already.
static func clean(value: Dictionary, model: String) -> Dictionary:
	var result := person(value.face)
	if Outfits.fits(value.get("outfit"),model,value.face) and value.outfit.substr(2) != value.face.substr(2):
		result.outfit = value.outfit
	if preload("res://actor/whole_legs.gd").fits(value.get("legs"),result.face,result.outfit):
		result.legs = value.legs
	for key: String in COLOURS:
		var known: Dictionary = Palette.hair_of(value.face.substr(2)) if key == "hair" else COLOURS[key]
		if value.get(key) is String and known.has(value[key]):
			result[key] = value[key]
	if value.get("build") is String and BUILDS.has(value.build):
		result.build = value.build
	var tall: Variant = value.get("height")
	if typeof(tall) in [TYPE_INT,TYPE_FLOAT] and is_finite(tall):
		result.height = clampi(int(tall),-3,3)
	return result

## Somebody for a small part: a guest at the counter, a customer at the door.
static func stranger(dice: RandomNumberGenerator) -> Array:
	var ids := ITEMS.keys()
	var id: String = ids[dice.randi()%ids.size()]
	var who := person(id)
	if dice.randf() < .5 and not id.substr(2) in Palette.SCARF:
		who.hair = Palette.NATURAL[dice.randi()%Palette.NATURAL.size()]
	if dice.randf() < .5 and not preload("res://actor/whole.gd").PRINTS.has(id.substr(2)):
		who.top = Palette.CLOTH.keys()[dice.randi()%Palette.CLOTH.size()]
	return [ITEMS[id].model,who]
