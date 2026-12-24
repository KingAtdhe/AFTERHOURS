extends RefCounted
## Until 0.9 people could be put together from parts, wear single garments, or be one of
## the first simple characters. Their saves keep working: everybody becomes the whole
## person who looks most like them, with skin and hair in their own colours, and Credits
## spent on garments that are gone come back once (profile.gd).
const Looks := preload("res://actor/looks.gd")
## Skins and hair of then, by the names of now.
const SKIN := ["Porcelain","Rose","Sand","Honey","Olive","Amber","Chestnut","Umber","Espresso","Ebony"]
const TINTS := {"Jet":"Jet","Espresso":"Espresso","Chestnut":"Chestnut","Copper":"Copper","Honey":"Honey","Blonde":"Blonde","Platinum":"Platinum","Silver":"Silver","Rose":"Rose","Teal":"Teal","Violet":"Violet","Cobalt":"Cobalt"}
const EYES := {"brown":"Brown","dark":"Dark","hazel":"Hazel","amber":"Amber","green":"Green","blue":"Blue","grey":"Grey","teal":"Teal"}
const LIPS := {"red":"Red","berry":"Berry","plum":"Plum","peach":"Peach","bronze":"Bronze","coral":"Coral","neon":"Pink","nude":"Nude"}
## Who somebody of then becomes: the skin that person has by nature, and the hair styles near it.
const NEAR := {
	"female":[["w_bella",3,["waves","long","glam","ponytail"]],["w_amara",7,["braids","ponytail","bun"]]],
	"male":[["w_dante",3,["crop","swept","taper","pixie"]],["w_malik",7,["fade","buzz","coils","","curls","locs"]]]}
## The prices of garments that are no longer sold.
const PRICES := {
	"crossbody_bag":210,
	"oxford_shirt":110, "hoodie":140, "knit_sweater":160, "denim_jacket":260, "biker_jacket":320, "varsity_jacket":340, "long_coat":380,
	"trench_coat":460, "blazer":420, "puffer_jacket":300, "turtleneck":130, "leather_trousers":280, "suede_sneakers":160, "ankle_boots":220,
	"wide_trousers":120, "straight_jeans":140, "cargo_trousers":150, "loafers":140, "runners":130, "oxfords":180, "hiking_boots":170,
	"ballet_flats":80, "knee_boots":290, "denim_shorts":80, "pleated_skirt":130, "summer_dress":240, "velvet_jacket":540, "sequin_dress":620,
	"satin_shirt":280, "brocade_top":300, "satin_skirt":260, "evening_gown":860, "tuxedo_trousers":240, "waistcoat_shirt":380, "chunky_cardigan":170,
	"flared_jeans":160, "corduroy_skirt":150, "shirt_dress":270, "dungarees":250, "polo_shirt":120, "parka":420, "aviator_jacket":480,
	"ski_suit":540, "fur_coat":740, "knit_dress":290, "quilted_vest":280, "corduroy_trousers":150, "camp_shirt":110, "sun_dress":260,
	"swim_shorts":70, "swimsuit":100, "linen_trousers":130, "linen_vest":150, "wrap_skirt":100, "sculpt_top":120, "skinny_jeans":140,
	"sleeveless_hoodie":160, "ripped_jeans":150, "leggings":80, "sports_top":60, "track_trousers":110, "track_jacket":170, "windbreaker":170,
	"baggy_jeans":140, "suit_jacket":380, "pencil_skirt":130, "jumpsuit":280, "chef_jacket":150, "pyjama_trousers":60, "pyjama_shirt":70,
	"long_tunic":560, "wedding_gown":920, "dressing_gown":120, "shield_sunglasses":120, "headphones":180, "necklace":90, "bead_necklace":40,
	"bold_chain":170, "braided_band":35, "bangles":70, "sport_watch":150, "watch":240, "moon_bag":160}

## The nearest free person, so that nobody has to pay for what they had.
static func whole(value: Dictionary, model: String) -> Dictionary:
	if value.is_empty() or not value.get("face") is String or not String(value.face).left(1) in ["f","m"]:
		return {}
	var skin := 3
	if typeof(value.get("skin")) in [TYPE_INT,TYPE_FLOAT] and is_finite(value.skin):
		skin = clampi(int(value.skin),0,SKIN.size()-1)
	var best: Array = NEAR[model][0]
	var least := INF
	for row: Array in NEAR[model]:
		var far := absf(row[1]-skin)-(1.0 if value.get("hair","-") in row[2] else 0.0)
		if far < least:
			least = far
			best = row
	var result := Looks.person(best[0])
	if absi(best[1]-skin) > 1:
		result.skin = SKIN[skin]
	for pair: Array in [["tint","hair",TINTS],["eyes","eyes",EYES],["makeup","lips",LIPS]]:
		if value.get(pair[0]) is String and pair[2].has(value[pair[0]]):
			result[pair[1]] = pair[2][value[pair[0]]]
	if value.get("shape") is String:
		result.build = {"slim":"lean","athletic":"strong","curvy":"soft","plus":"soft"}.get(value.shape,"average")
	if typeof(value.get("height")) in [TYPE_INT,TYPE_FLOAT] and is_finite(value.height):
		result.height = clampi(int(value.height),-3,3)
	return result

## [model, person] for a save that still had one of the first characters.
static func first(model: Variant, look: Variant) -> Array:
	var who := "male" if model is String and model == "male" else "female"
	var result := Looks.person("w_dante" if who == "male" else "w_bella")
	if model is String and model == "" and look is Dictionary and typeof(look.get("skin")) in [TYPE_INT,TYPE_FLOAT]:
		var skin: int = [3,1,6,8][clampi(int(look.skin),0,3)] # the four skins of the simple avatar
		result = whole({"face":"f1","skin":skin,"tint":["Jet","Copper","Blonde","Violet"][clampi(int(look.get("hair",0)) if typeof(look.get("hair")) in [TYPE_INT,TYPE_FLOAT] else 0,0,3)]},who)
	return [who,result]

## Credits for owned things that are gone, and removes them from the list.
static func refund(owned: Dictionary) -> int:
	var sum := 0
	for id: String in owned.keys():
		if PRICES.has(id):
			sum += int(PRICES[id])
			owned.erase(id)
	return sum
