extends RefCounted
## Clothes that replace what a Studio character came with. Every garment is
## skinned to the same skeleton (tools/fit_garment.py) and brings a mask of the
## body triangles it covers, which are left out of the body so nothing pokes through.

## tuck: a waistband worn under this top is cut at that height (model units, one
## per character), so trousers never show through the front. 9 leaves it whole.
## closed: nothing on the neck shows with it. cloth: the colour the garment was made in. colors: other colourways, applied by
## cloth.gdshader to the same mesh and texture. keep: hue distance from the cloth
## at which stitching, buttons and other materials keep their own colour.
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
	"blazer": {"slot":"top", "title":"Tailored blazer", "price":420, "level":5, "for":BOTH, "tuck":{"female":0.585,"male":0.515}, "cloth":"9f8f77", "keep":Vector2(.07,.13),
		"colors":{"Black":"2a2a2d","Slate blue":"4c5f7d","Terracotta":"a35b42","Dove grey":"94959a"}},
	"puffer_jacket": {"slot":"top", "title":"Puffer jacket", "price":300, "level":2, "for":BOTH, "tuck":{"female":.595,"male":.525}, "closed":true, "cloth":"2e4e9e",
		"colors":{"Black":"26272b","Olive":"5c6040","Silver":"b9bdc4","Tangerine":"d9692a"}},
	"turtleneck": {"slot":"top", "title":"Fine turtleneck", "price":130, "for":BOTH, "tuck":{"female":.58,"male":.515}, "closed":true, "cloth":"bbaf9c",
		"colors":{"Black":"26262a","Burgundy":"5f2331","Moss":"5d6446","Ice blue":"a9bfd0"}},
	"leather_trousers": {"slot":"bottom", "title":"Leather trousers", "price":280, "level":3, "for":BOTH, "cloth":"2b2d2b",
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
	"cargo_trousers": {"slot":"bottom", "title":"Cargo trousers", "price":150, "level":2, "for":BOTH, "cloth":"5d6240",
		"colors":{"Black":"2c2d2e","Khaki":"9b8a68","Steel":"5b656e"}}}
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
	var key := id+":"+color+":"+str(original.get_instance_id())
	if not _dyed.has(key):
		var made := ShaderMaterial.new()
		made.shader = preload("res://actor/cloth.gdshader")
		made.set_shader_parameter("albedo",original.albedo_texture)
		made.set_shader_parameter("surface",original.roughness_texture)
		made.set_shader_parameter("relief",original.normal_texture)
		made.set_shader_parameter("cloth",_rgb(ITEMS[id].cloth))
		made.set_shader_parameter("dye",_rgb(ITEMS[id].colors[color]))
		made.set_shader_parameter("keep",ITEMS[id].get("keep",Vector2(9,10)))
		_dyed[key] = made
	return _dyed[key]

static func choices(slot: String, model: String) -> Array:
	var result := [""]
	for id: String in ITEMS:
		if ITEMS[id].slot == slot and model in ITEMS[id]["for"]:
			result.append(id)
	return result

static func sanitize(value: Variant) -> Dictionary:
	var result := EMPTY.duplicate()
	if value is Dictionary:
		for slot: String in EMPTY:
			var id: Variant = value.get(slot,"")
			if id is String and ITEMS.has(id) and ITEMS[id].slot == slot:
				result[slot] = id
	return result

## Dresses the character and returns the garments that have a seated shape
## (blend shape 0), which local_avatar.gd blends in while sitting.
static func apply(root: Node3D, model: String, wanted: Dictionary, dyes := {}) -> Array:
	var body: MeshInstance3D
	for item: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if item.has_meta("garment"):
			item.get_parent().remove_child(item)
			item.free()
		elif item.skin and not item.has_meta("strap"):
			body = item
	if not body:
		return []
	if not body.has_meta("whole"):
		body.set_meta("whole",body.mesh)
	var worn: Array[String] = []
	for slot: String in EMPTY:
		if wanted.get(slot,"") in choices(slot,model) and wanted.get(slot,"") != "":
			worn.append(wanted[slot])
	body.material_override = _hair(model,body.get_meta("whole").surface_get_material(0),dyes.get("hair",""))
	body.mesh = _uncovered(body.get_meta("whole"),model,worn)
	var over := _hem(model,worn[0]) if not worn.is_empty() and ITEMS[worn[0]].slot == "top" else 9.0
	if over < 9.0:
		body.mesh = _slimmer("%s+%s"%[model,"+".join(worn)],body.mesh,over,model)
	var drapes := []
	var meshes := []
	for id in worn:
		var scene := (load("res://assets/garments/%s_%s.glb"%[model,id]) as PackedScene).instantiate()
		var source := scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var cloth := MeshInstance3D.new()
		cloth.name = "Garment_"+id
		cloth.set_meta("garment",id)
		cloth.mesh = _tucked(source.mesh,id,ITEMS[worn[0]].tuck[model],model) if ITEMS[id].slot == "bottom" and ITEMS[worn[0]].slot == "top" else source.mesh
		if ITEMS[id].slot == "shoes" and wanted.get("bottom","") in worn:
			cloth.mesh = _tucked(source.mesh,id,SHAFT[model],model,false)
		if over < 9.0 and ITEMS[id].slot == "bottom":
			cloth.mesh = _slimmer("%s:%s<%s"%[model,id,worn[0]],cloth.mesh,over,model)
		if ITEMS[id].slot != "shoes":
			meshes.append(cloth.mesh)
		cloth.skin = source.skin
		cloth.material_override = dyed(id,source.mesh.surface_get_material(0),dyes.get(id,""))
		body.get_parent().add_child(cloth)
		cloth.transform = body.transform
		cloth.skeleton = body.skeleton
		if cloth.mesh.get_blend_shape_count() > 0:
			drapes.append(cloth)
		scene.free()
	ArmRoom.fit(body.get_node(body.skeleton) as Skeleton3D,body,meshes)
	return drapes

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

