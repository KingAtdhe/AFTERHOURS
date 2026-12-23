extends RefCounted
## Clothes that replace what a Studio character came with. Every garment is
## skinned to the same skeleton (tools/fit_garment.py) and brings a mask of the
## body triangles it covers, which are left out of the body so nothing pokes through.

## tuck: a waistband worn under this top is cut at that height (model units, one
## per character), so trousers never show through the front. 9 leaves it whole.
## closed: nothing on the neck shows with it. cloth: the colour the garment was made in. colors: other colourways, applied by
## cloth.gdshader to the same mesh and texture. keep: hue distance from the cloth
## at which stitching, buttons and other materials keep their own colour.
## prints: names in colors that are painted patterns, with their file; the colour is then
## only their dot in the wardrobe. set: what belongs together in the shop.
## open: bare shoulders, so the painted base layer has no straps (person.gd).
const BOTH := ["female","male"]
const ITEMS := {
	"oxford_shirt": {"slot":"top", "title":"Oxford shirt", "price":110, "for":BOTH, "tuck":{"female":0.57,"male":0.5}, "closed":true, "cloth":"f3f2ef",
		"colors":{"Sky":"a9c3e0","Blush":"e6b9b6","Sage":"a7b79b","Ink":"2c3448"}},
	"hoodie": {"slot":"top", "title":"Hoodie", "price":140, "for":BOTH, "tuck":{"female":0.55,"male":0.505}, "closed":true, "cloth":"758973",
		"colors":{"Oat":"d2c5ae","Graphite":"3d4046","Rust":"a7522f","Lilac":"a497c4","Navy":"2b3a5c"}},
	"knit_sweater": {"slot":"top", "title":"Knit sweater", "price":160, "for":BOTH, "tuck":{"female":0.57,"male":0.515}, "closed":true, "cloth":"cab799",
		"colors":{"Forest":"3f5a47","Cherry":"96303a","Charcoal":"4b4c50","Powder blue":"9db6cc"}},
	"denim_jacket": {"slot":"top", "title":"Denim jacket", "price":260, "level":2, "for":BOTH, "tuck":{"female":0.595,"male":0.525}, "cloth":"255084", "keep":Vector2(.55,.95),
		"colors":{"Washed black":"34353a","Light wash":"7f9fc0","Ecru":"cdc2ab"}},
	"biker_jacket": {"slot":"top", "title":"Biker jacket", "price":320, "level":3, "for":BOTH, "tuck":{"female":.607,"male":9.0}, "cloth":"2b2b2a",
		"colors":{"Oxblood":"521e24","Cognac":"7c4526","Bottle green":"1f3a30"}},
	"varsity_jacket": {"slot":"top", "title":"Varsity jacket", "price":340, "level":3, "for":BOTH, "tuck":{"female":0.6,"male":0.525}, "closed":true, "cloth":"5c0b27", "keep":Vector2(.55,1.0),
		"colors":{"Navy":"1c2a4e","Racing green":"17442f","Black":"232327","Violet":"4b2c78"}},
	"long_coat": {"slot":"top", "title":"Long coat", "price":380, "level":4, "for":BOTH, "tuck":{"female":0.42,"male":0.36}, "cloth":"434448",
		"colors":{"Camel":"b08a5c","Midnight":"232c44","Bordeaux":"5a2430"}},
	"trench_coat": {"slot":"top", "title":"Trench coat", "price":460, "level":5, "for":BOTH, "tuck":{"female":.42,"male":.36}, "cloth":"a89474",
		"colors":{"Black":"28282b","Navy":"28334e","Olive":"5d6044"}},
	"blazer": {"slot":"top", "title":"Tailored blazer", "price":420, "level":4, "for":BOTH, "tuck":{"female":0.585,"male":0.515}, "cloth":"9f8f77", "keep":Vector2(.07,.13),
		"colors":{"Black":"2a2a2d","Slate blue":"4c5f7d","Terracotta":"a35b42","Dove grey":"94959a"}},
	"puffer_jacket": {"slot":"top", "title":"Puffer jacket", "price":300, "level":3, "for":BOTH, "tuck":{"female":.595,"male":.525}, "closed":true, "cloth":"2e4e9e",
		"colors":{"Black":"26272b","Olive":"5c6040","Silver":"b9bdc4","Tangerine":"d9692a"}},
	"turtleneck": {"slot":"top", "title":"Fine turtleneck", "price":130, "for":BOTH, "tuck":{"female":.58,"male":.515}, "closed":true, "cloth":"bbaf9c",
		"colors":{"Black":"26262a","Burgundy":"5f2331","Moss":"5d6446","Ice blue":"a9bfd0"}},
	"leather_trousers": {"slot":"bottom", "title":"Leather trousers", "price":280, "level":2, "for":BOTH, "cloth":"2b2d2b",
		"colors":{"Chocolate":"44291d","Burgundy":"4c1a24","Forest":"1f3529"}},
	"suede_sneakers": {"slot":"shoes", "title":"Suede sneakers", "price":160, "for":BOTH, "cloth":"79251c", "keep":Vector2(.65,1.0),
		"colors":{"Navy":"2a3a5e","Forest":"33523f","Charcoal":"3a3b40","Mustard":"b5832f"}},
	"ankle_boots": {"slot":"shoes", "title":"Chelsea boots", "price":220, "level":2, "for":BOTH, "cloth":"31312d",
		"colors":{"Chestnut":"6b3a22","Sand":"b39a76","Oxblood":"4f1c22"}},
	"wide_trousers": {"slot":"bottom", "title":"Wide trousers", "price":120, "for":BOTH, "cloth":"a07b68",
		"colors":{"Black":"2b2b2e","Cream":"d8cdb8","Olive":"626443","Slate":"596674"}},
	"joggers": {"slot":"bottom", "title":"Fleece joggers", "price":90, "for":BOTH, "cloth":"8f8f92",
		"colors":{"Black":"2d2d31","Navy":"2c3a58","Sand":"b9a88b"}},
	"straight_jeans": {"slot":"bottom", "title":"Straight jeans", "price":140, "for":BOTH, "cloth":"4d7296", "keep":Vector2(.45,.85),
		"colors":{"Indigo":"26365a","Washed black":"37383d","Ecru":"cfc5b0"}},
	"cargo_trousers": {"slot":"bottom", "title":"Cargo trousers", "price":150, "for":BOTH, "cloth":"5d6240",
		"colors":{"Black":"2c2d2e","Khaki":"9b8a68","Steel":"5b656e"}},
	# What the Studio characters came with, for people of one's own (person.gd).
	"white_tee": {"slot":"top", "title":"White T-shirt", "price":0, "person":true, "for":["female"], "tuck":{"female":.565}, "cloth":"e6e3e0",
		"colors":{"Black":"2a2a2d","Rose":"d79aa0","Sky":"9fbcd8","Olive":"6d7250"}},
	"teal_tee": {"slot":"top", "title":"Teal T-shirt", "price":0, "person":true, "for":["male"], "tuck":{"male":.478}, "cloth":"4b6b78",
		"colors":{"White":"e6e3e0","Black":"2a2a2d","Rust":"9c4f31","Olive":"5f6446"}},
	"black_jeans": {"slot":"bottom", "title":"Washed black jeans", "price":0, "person":true, "for":["female"], "cloth":"3a3b3e",
		"colors":{"Indigo":"2c3d62","Light wash":"86a3bf","Ecru":"cfc5b0"}},
	"indigo_jeans": {"slot":"bottom", "title":"Dark indigo jeans", "price":0, "person":true, "for":["male"], "cloth":"262a38",
		"colors":{"Washed black":"37383d","Mid blue":"4d7296","Ecru":"cfc5b0"}},
	"white_sneakers": {"slot":"shoes", "title":"White trainers", "price":0, "person":true, "for":["female"], "cloth":"dcdad8",
		"colors":{"Black":"2b2b2e","Blush":"d9a6a4","Navy":"2a3a5e"}},
	"court_sneakers": {"slot":"shoes", "title":"Court trainers", "price":0, "person":true, "for":["male"], "cloth":"d4d2d0",
		"colors":{"Black":"2b2b2e","Forest":"33523f","Navy":"2a3a5e"}},
	# The first clothes for bare arms and legs. bare: the legs show, so boots keep their shaft.
	# lined: a dark lining instead of the light base layer. whole: worn without anything in the bottom slot.
	"ribbed_top": {"slot":"top", "title":"Ribbed sleeveless top", "price":70, "person":true, "for":BOTH, "tuck":{"female":.561,"male":.484}, "cloth":"cfbfae",
		"colors":{"White":"e9e6e1","Black":"29292c","Terracotta":"b0593d","Sage":"94a487"}},
	"denim_shorts": {"slot":"bottom", "title":"Denim shorts", "price":80, "bare":true, "person":true, "for":BOTH, "cloth":"5f82a8", "keep":Vector2(.5,.9),
		"colors":{"Indigo":"2a3a5c","Washed black":"3a3b40","Ecru":"d3cab6"}},
	"chino_shorts": {"slot":"bottom", "title":"Chino shorts", "price":80, "bare":true, "person":true, "for":BOTH, "cloth":"c4b28e",
		"colors":{"Navy":"2a3652","Olive":"62674a","Brick":"9a4f3c"}},
	"pleated_skirt": {"slot":"bottom", "title":"Pleated skirt", "price":130, "bare":true, "lined":true, "person":true, "for":["female"], "cloth":"3a4a5c",
		"colors":{"Black":"27272a","Camel":"b08a5c","Bordeaux":"64242f"}},
	"summer_dress": {"slot":"top", "title":"Summer dress", "price":240, "lined":true, "level":2, "person":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"c45448", "keep":Vector2(.45,.8),
		"colors":{"Cornflower":"5673b4","Marigold":"d39a35","Forest":"33593f","Black":"2a2a2e"}},
	# Party (fitted by tools/fit_wear.py, like everything below)
	"slip_dress": {"slot":"top", "title":"Satin slip dress", "price":390, "level":4, "set":"party", "person":true, "open":true, "lined":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"deb880",
		"colors":{"Midnight":"27345c","Emerald":"1f6048","Rosewood":"8c3a44","Black":"29292d"}},
	"corset_top": {"slot":"top", "title":"Brocade corset top", "price":260, "level":2, "set":"party", "person":true, "open":true, "for":["female"], "tuck":{"female":.599}, "cloth":"6a0a2b",
		"colors":{"Ivory":"e2d8c8","Black":"28272b","Sapphire":"24407c","Forest":"23503c"}},
	"tux_trousers": {"slot":"bottom", "title":"Evening trousers", "price":210, "level":2, "set":"party", "person":true, "for":BOTH, "cloth":"2a2a2c",
		"colors":{"Ivory":"ddd5c5","Midnight":"232c48","Bordeaux":"54202c","Dove grey":"8d8e94"}},
	"velvet_jacket": {"slot":"top", "title":"Velvet dinner jacket", "price":520, "level":5, "set":"party", "closed":true, "for":BOTH, "tuck":{"female":.585,"male":.515}, "cloth":"11163f", "keep":Vector2(.5,.95),
		"colors":{"Bottle green":"143a2c","Burgundy":"571a2a","Plum":"43204f"}},
	"sequin_dress": {"slot":"top", "title":"Sequin party dress", "price":560, "level":5, "set":"party", "person":true, "closed":true, "lined":true, "whole":true, "for":["female"], "tuck":{"female":9.0}, "cloth":"8c8c8d",
		"colors":{"Ruby":"8c1c33","Midnight":"2b3270","Emerald":"17684c","Champagne":"c2a06a"}},
	"satin_skirt": {"slot":"bottom", "title":"Satin midi skirt", "price":240, "level":2, "set":"party", "bare":true, "lined":true, "person":true, "for":["female"], "cloth":"a84a26",
		"colors":{"Champagne":"d6bc93","Forest":"24503f","Midnight":"262f55","Black":"2a292d"}},
	"satin_shirt": {"slot":"top", "title":"Satin party shirt", "price":180, "set":"party", "person":true, "for":BOTH, "tuck":{"female":.575,"male":.505}, "cloth":"14684e",
		"colors":{"Ivory":"e5dccb","Midnight":"28335a","Plum":"5b2748","Copper":"a45b34"}},
	# Everyday
	"overshirt": {"slot":"top", "title":"Flannel overshirt", "price":150, "set":"everyday", "person":true, "closed":true, "for":BOTH, "tuck":{"female":.565,"male":.50}, "cloth":"cdb595",
		"colors":{"Red check":"8a2c29","Green check":"40604a","Blue check":"9aa6b6","Moss":"5c6343"},
		"prints":{"Red check":"check_red","Green check":"check_green","Blue check":"check_blue"}},
	"polo_shirt": {"slot":"top", "title":"Knitted polo", "price":120, "set":"everyday", "person":true, "closed":true, "for":BOTH, "tuck":{"female":.575,"male":.505}, "cloth":"e6d9bd",
		"colors":{"Navy stripe":"5a6580","Retro stripe":"a8805a","Bottle green":"24473a","Black":"29292c","Terracotta":"b0603f"},
		"prints":{"Navy stripe":"stripe_navy","Retro stripe":"retro"}},
	"cardigan": {"slot":"top", "title":"Cable knit cardigan", "price":170, "set":"everyday", "person":true, "closed":true, "for":BOTH, "tuck":{"female":.605,"male":.535}, "cloth":"d69ea4", "keep":Vector2(.45,.8),
		"colors":{"Cream":"e3d8c2","Mustard":"c08a34","Forest":"3d5c48","Sky":"9ab6cf"}},
	"flared_jeans": {"slot":"bottom", "title":"Flared jeans", "price":160, "set":"everyday", "person":true, "for":BOTH, "cloth":"335680", "keep":Vector2(.45,.85),
		"colors":{"Washed black":"37383d","Light wash":"86a3bf","Plum":"543049","Rust":"8a4527"}}}
## Tints for the Studio characters' own hair (key "hair" in the dyes).
const HAIR := {"Jet":"17161a","Chestnut":"6b3d22","Copper":"a5512a","Honey":"b98a4e","Platinum":"ddd2bd","Silver":"a7abb3","Rose":"cf6f8d","Teal":"1f8688","Violet":"6d47a8"}
const HAIR_CLOTH := {"female":"322218","male":"2a241e"}
## Boots go inside separate trousers: above this height they are left out.
const SHAFT := {"female":.078, "male":.070}
const EMPTY := {"top":"", "bottom":"", "shoes":""}
## Under a top everything lies this much deeper, so a thigh or a bent waist does
## not come through it. Coats, which fall over moving legs, need more.
const SLIM := {"short":.006, "long":.012}
const ArmRoom := preload("res://actor/arm_room.gd")
static var _bodies := {}
static var _dyed := {}

## Colour choices, one per garment id and one for "hair". The original is not stored.
static func sanitize_dyes(value: Variant) -> Dictionary:
	var result := {}
	if value is Dictionary:
		for id: Variant in value:
			if id is String and value[id] is String and value[id] in palette(id):
				result[id] = value[id]
	return result

static func palette(id: String) -> Dictionary:
	return HAIR if id == "hair" else ITEMS.get(id,{}).get("colors",{})

static func _rgb(hex: String) -> Vector3:
	var color := Color(hex)
	return Vector3(color.r,color.g,color.b)

## The garment's material in another colour, or null for the original.
static func dyed(id: String, original: Material, color: String) -> Material:
	if not color in palette(id) or not original is BaseMaterial3D:
		return null
	# By file, not by object: garments are unloaded and come back as new objects, and
	# every visit to a district then added a material that was never freed.
	var key: String = id+":"+color+":"+original.albedo_texture.resource_path
	if not _dyed.has(key):
		var made := ShaderMaterial.new()
		made.shader = preload("res://actor/cloth.gdshader")
		made.set_shader_parameter("albedo",original.albedo_texture)
		made.set_shader_parameter("surface",original.roughness_texture)
		made.set_shader_parameter("relief",original.normal_texture)
		made.set_shader_parameter("cloth",_rgb(ITEMS[id].cloth))
		made.set_shader_parameter("dye",_rgb(ITEMS[id].colors[color]))
		made.set_shader_parameter("keep",ITEMS[id].get("keep",Vector2(9,10)))
		if color in ITEMS[id].get("prints",{}): # a painted pattern (tools/print_cloth.py) is shown as it is
			made.set_shader_parameter("albedo",load("res://assets/garments/%s_print_%s.jpg"%[id,ITEMS[id].prints[color]]))
			made.set_shader_parameter("keep",Vector2(-2,-1))
		_dyed[key] = made
	return _dyed[key]

## person: true for a person of one's own, who can wear everything made for the
## body; the Studio characters keep to clothes that cover what is modelled in.
static func choices(slot: String, model: String, person := false) -> Array:
	var result := [""]
	for id: String in ITEMS:
		if ITEMS[id].slot == slot and wearable(id,model,person):
			result.append(id)
	return result

static func wearable(id: String, model: String, person: bool) -> bool:
	return model in ITEMS[id]["for"] and (person or not ITEMS[id].has("person"))

static func sanitize(value: Variant) -> Dictionary:
	var result := EMPTY.duplicate()
	if value is Dictionary:
		for slot: String in EMPTY:
			var id: Variant = value.get(slot,"")
			if id is String and ITEMS.has(id) and ITEMS[id].slot == slot:
				result[slot] = id
	return result

static func worn_ids(model: String, wanted: Dictionary, person := false) -> Array[String]:
	var worn: Array[String] = []
	for slot: String in EMPTY:
		if wanted.get(slot,"") in choices(slot,model,person) and wanted.get(slot,"") != "":
			if slot == "bottom" and not worn.is_empty() and ITEMS[worn[0]].has("whole"):
				continue
			worn.append(wanted[slot])
	return worn

## Dresses the character and returns the garments that have a seated shape
## (blend shape 0), which local_avatar.gd blends in while sitting.
static func apply(root: Node3D, model: String, wanted: Dictionary, dyes := {}) -> Array:
	var body: MeshInstance3D
	for item: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if item.has_meta("garment"):
			item.get_parent().remove_child(item)
			item.free()
		elif item.skin and not item.has_meta("strap") and item.get_meta("part","body") == "body":
			body = item
	if not body:
		return []
	# A person of one's own (person.gd) comes already undressed there; a Studio
	# character still has to take off what is modelled in.
	var person := body.has_meta("part")
	var worn := worn_ids(model,wanted,person)
	if not person:
		if not body.has_meta("whole"):
			body.set_meta("whole",body.mesh)
		body.material_override = _hair(model,body.get_meta("whole").surface_get_material(0),dyes.get("hair",""))
		body.mesh = _uncovered(body.get_meta("whole"),model,worn)
	var over := _hem(model,worn[0]) if not worn.is_empty() and ITEMS[worn[0]].slot == "top" else 9.0
	if over < 9.0:
		body.mesh = _slimmer("%s%s+%s"%["own:" if person else "",model,"+".join(worn)],body.mesh,over,model)
	var drapes := []
	var meshes := [body.mesh] if person else [] # bare hips and thighs count as well
	for id in worn:
		var scene := (load("res://assets/garments/%s_%s.glb"%[model,id]) as PackedScene).instantiate()
		var source := scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var cloth := MeshInstance3D.new()
		cloth.name = "Garment_"+id
		cloth.set_meta("garment",id)
		cloth.mesh = _tucked(source.mesh,id,ITEMS[worn[0]].tuck[model],model) if ITEMS[id].slot == "bottom" and ITEMS[worn[0]].slot == "top" else source.mesh
		if ITEMS[id].slot == "shoes" and wanted.get("bottom","") in worn and not ITEMS[wanted.bottom].has("bare"):
			cloth.mesh = _tucked(source.mesh,id,SHAFT[model],model,false)
		if person and ITEMS[id].has("lined"):
			cloth.mesh = _wider(cloth.mesh,"%s:%s"%[model,id],FLARE.get(body.get_node(body.skeleton).get_meta("shape",""),0.0))
		if over < 9.0 and ITEMS[id].slot == "bottom":
			cloth.mesh = _slimmer("%s:%s<%s"%[model,id,worn[0]],cloth.mesh,over,model)
		if ITEMS[id].slot != "shoes":
			meshes.append(cloth.mesh)
		cloth.skin = body.skin if person else source.skin # the body's own carries the figure
		cloth.material_override = dyed(id,source.mesh.surface_get_material(0),dyes.get(id,""))
		body.get_parent().add_child(cloth)
		cloth.transform = body.transform
		cloth.skeleton = body.skeleton
		if cloth.mesh.get_blend_shape_count() > 0:
			drapes.append(cloth)
		scene.free()
	ArmRoom.fit(body.get_node(body.skeleton) as Skeleton3D,body,meshes)
	return drapes

## Room between a skirt and fuller thighs, which move more: outwards at the hem.
const FLARE := {"plus":.024, "curvy":.012, "athletic":.006}
static func _wider(whole: Mesh, id: String, amount: float) -> Mesh:
	var key := "wide:%s:%.3f"%[id,amount]
	if amount == 0.0:
		return whole
	if _bodies.has(key):
		return _bodies[key]
	var arrays := whole.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var off := Vector3(points[i].x+.012,0,points[i].z)
		points[i] += off.normalized()*amount*(1.4 if off.x > 0.0 else 1.0)*smoothstep(.55,.36,points[i].y)
	arrays[Mesh.ARRAY_VERTEX] = points
	return _rebuilt(key,whole,arrays,arrays[Mesh.ARRAY_INDEX])

## The height of a top's lower edge.
static func _hem(model: String, id: String) -> float:
	var key := "hem:%s:%s"%[model,id]
	if not _bodies.has(key):
		var scene := (load("res://assets/garments/%s_%s.glb"%[model,id]) as PackedScene).instantiate()
		_bodies[key] = (scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh.get_aabb().position.y
		scene.free()
	return _bodies[key]

## What lies under the top, a little thinner. Not the hair, which falls over it.
static func _slimmer(key: String, whole: Mesh, hem: float, model: String) -> Mesh:
	key = "slim:"+key
	if _bodies.has(key):
		return _bodies[key]
	var tall := 1.0 if model == "female" else .945
	var most: float = SLIM.long if hem < .45 else SLIM.short
	var arrays := whole.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		var p := points[i]
		if p.y > hem and absf(p.z) < .17 and (p.y < .64*tall or p.x > .0):
			points[i] = p-normals[i]*most*smoothstep(hem+.01,hem+.05,p.y)*(1.0-smoothstep(.70*tall,.74*tall,p.y))
	arrays[Mesh.ARRAY_VERTEX] = points
	return _rebuilt(key,whole,arrays,arrays[Mesh.ARRAY_INDEX])

## The body's own material with only the hair in another colour (tools/hair_mask.py).
static func _hair(model: String, original: Material, color: String) -> Material:
	if not color in HAIR or not model in HAIR_CLOTH or not original is BaseMaterial3D:
		return null
	var key := "hair:"+model+":"+color
	if not _dyed.has(key):
		var made := ShaderMaterial.new()
		made.shader = preload("res://actor/cloth.gdshader")
		made.set_shader_parameter("albedo",original.albedo_texture)
		made.set_shader_parameter("surface",original.roughness_texture)
		made.set_shader_parameter("relief",original.normal_texture)
		made.set_shader_parameter("region",load("res://assets/avatars/%s-hair.png"%model))
		made.set_shader_parameter("cloth",_rgb(HAIR_CLOTH[model]))
		made.set_shader_parameter("dye",_rgb(HAIR[color]))
		made.set_shader_parameter("depth",.55)
		_dyed[key] = made
	return _dyed[key]

## Without the triangles above a height; whole also drops those that cross it.
static func _tucked(whole: Mesh, id: String, height: float, model: String, crossing := true) -> Mesh:
	var key := "%s:%s@%.3f"%[model,id,height]
	if _bodies.has(key):
		return _bodies[key]
	var arrays := whole.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0,old.size(),3):
		var ys := [points[old[i]].y,points[old[i+1]].y,points[old[i+2]].y]
		if (ys.min() if crossing else ys.max()) < height:
			kept.append_array([old[i],old[i+1],old[i+2]])
	if crossing: # a straight edge: what is kept ends exactly at the height
		for i in kept:
			points[i].y = minf(points[i].y,height)
		arrays[Mesh.ARRAY_VERTEX] = points
	return _rebuilt(key,whole,arrays,kept)

static func _rebuilt(key: String, whole: Mesh, arrays: Array, kept: PackedInt32Array) -> Mesh:
	arrays[Mesh.ARRAY_INDEX] = kept
	var result := ArrayMesh.new()
	if whole is ArrayMesh:
		result.blend_shape_mode = whole.blend_shape_mode
	for i in whole.get_blend_shape_count():
		result.add_blend_shape(whole.get_blend_shape_name(i))
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,whole.surface_get_blend_shape_arrays(0))
	result.surface_set_material(0,whole.surface_get_material(0))
	_bodies[key] = result
	return result

static func _uncovered(whole: Mesh, model: String, worn: Array[String]) -> Mesh:
	if worn.is_empty():
		return whole
	var key := model+"+"+"+".join(worn)
	if _bodies.has(key):
		return _bodies[key]
	var masks: Array[Image] = []
	for id in worn:
		masks.append((load("res://assets/garments/%s_%s_mask.png"%[model,id]) as Image))
	var arrays := whole.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0,old.size(),3):
		var c := (uv[old[i]]+uv[old[i+1]]+uv[old[i+2]])/3.0
		var hidden := false
		for mask in masks:
			var size := mask.get_size()
			if mask.get_pixel(clampi(int(fposmod(c.x,1)*size.x),0,size.x-1),clampi(int(fposmod(c.y,1)*size.y),0,size.y-1)).r > .5:
				hidden = true
				break
		if not hidden:
			kept.append_array([old[i],old[i+1],old[i+2]])
	return _rebuilt(key,whole,arrays,kept)

