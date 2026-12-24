extends RefCounted
## Colours and materials for single pieces of furniture, and the paint box for walls,
## curtains, doors and window frames. Which parts of a model take a colour is written
## by tools/build_paint.py in paint_parts.gd.
const Parts := preload("res://world/paint_parts.gd")

## [title, colour]. Every colour is free; what costs Credits is the furniture.
const FABRICS := {"ivory":["Ivory","efe5d3"],"sand":["Sand","cdb394"],"honey":["Honey","dc9f45"],"rust":["Rust","b3552f"],"brick":["Brick","8f3b32"],"rose":["Rose","d68f97"],
	"blush":["Blush","ecc3bd"],"plum":["Plum","6d3557"],"lilac":["Lilac","a996cc"],"dusk":["Dusk blue","7d95c0"],"navy":["Navy","2f4068"],"sea":["Sea green","3f8583"],
	"sage":["Sage","96a88a"],"forest":["Forest","2f5a42"],"stone":["Stone","9a958f"],"coal":["Coal","34353d"]}
const WOODS := {"birch":["Birch","dcc09a"],"oak":["Oak","b98a55"],"teak":["Teak","9c6034"],"walnut":["Walnut","70462f"],"cherry":["Cherry","86402b"],"ebony":["Ebony","35281f"],
	"white":["White stain","ece6da"],"grey":["Driftwood","9d958a"],"olive":["Olive stain","6d7355"],"blue":["Blue stain","53687f"]}
## Metals also have a roughness.
const METALS := {"brass":["Brass","cda052",.28],"gold":["Pale gold","e0c088",.25],"copper":["Copper","c07a52",.28],"chrome":["Chrome","c9ccd2",.14],"steel":["Brushed steel","9b9ea6",.42],
	"black":["Black steel","2a2b30",.5],"white":["White enamel","ebe8e0",.45],"bronze":["Dark bronze","5d4632",.4]}
const PAINTS := {"white":["White","f5f1e8"],"cream":["Cream","eadbb8"],"butter":["Butter","f0cf7a"],"coral":["Coral","e8876a"],"red":["Signal red","b3302a"],"rose":["Rose","dba0a4"],
	"lilac":["Lilac","b3a2d4"],"sky":["Sky","9cc0dd"],"blue":["Harbour blue","3f6592"],"mint":["Mint","9fd0b6"],"sage":["Sage","9fae90"],"green":["Bottle green","2f5643"],
	"clay":["Clay","b9765a"],"grey":["Pebble","a9a6a1"],"slate":["Slate","555a66"],"black":["Black","26262c"]}
const CLOTHS := {"velvet":["Velvet",1],"leather":["Leather",2],"satin":["Satin",3]}
const NAMES := {"f":"Fabric","w":"Wood","m":"Metal","p":"Paint","k":"Cloth"}

static var _masks := {}
static var _made := {}      ## what a piece looks like -> its material, shared by equal pieces

static func colours(part: String) -> Dictionary:
	return {"f":FABRICS,"w":WOODS,"m":METALS,"p":PAINTS,"k":CLOTHS}.get(part,{})

## Parts of a piece that take a colour, as letters: "fw".
static func parts(id: String) -> String:
	var entry: Dictionary = load("res://world/furniture.gd").item(id)
	if entry.has("rug"):
		return "f"
	if entry.has("shift"):
		return Parts.PARTS.get(entry.model,"")
	var found: String = Parts.PARTS.get(entry.get("model",""),"")
	return found.replace("l","f") if "f" not in found else found.replace("l","")

## Dress the built piece (Furniture.build) in the colours of its row.
static func dress(item: Node3D, id: String, said: Dictionary) -> void:
	var node: MeshInstance3D = null
	for one: MeshInstance3D in item.find_children("*","MeshInstance3D",true,false):
		if one.mesh is ArrayMesh:
			node = one
			break
	if not node:
		return
	if not node.has_meta("plain"):
		node.set_meta("plain",node.material_override)
	var usual: Material = node.get_meta("plain")
	var wanted := {}
	for key in ["f","w","m","p","k"]:
		if said.has(key):
			wanted[key] = said[key]
	if wanted.is_empty():
		node.material_override = usual
		return
	var entry: Dictionary = load("res://world/furniture.gd").item(id)
	if entry.has("rug"):
		var dyed := (node.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		if wanted.has("f"):
			dyed.albedo_color = Color(FABRICS[wanted.f][1]).lerp(Color.WHITE,.25)
		node.material_override = dyed
		return
	var path: String = entry.model
	var key := path+str(wanted)+str(entry.get("shift",""))
	if not _made.has(key):
		_made[key] = _mix(path,wanted,_source(node,usual))
	node.material_override = _made[key]

static func _source(node: MeshInstance3D, usual: Material) -> StandardMaterial3D:
	# A shop variant is dyed from the plain model, not from its own colour.
	return usual if usual is StandardMaterial3D and node.mesh.surface_get_material(0) is not StandardMaterial3D or usual is StandardMaterial3D and (usual as StandardMaterial3D).emission_enabled else node.mesh.surface_get_material(0)

static func _mix(path: String, wanted: Dictionary, base: StandardMaterial3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/dye.gdshader")
	mat.set_shader_parameter("surface",base.albedo_texture)
	mat.set_shader_parameter("relief",base.normal_texture)
	mat.set_shader_parameter("rm",base.roughness_texture)
	mat.set_shader_parameter("rough",base.roughness)
	mat.set_shader_parameter("metal",base.metallic if base.metallic_texture else 0.0)
	mat.set_shader_parameter("bump",base.normal_scale if base.normal_enabled else 0.0)
	if base.emission_enabled and base.emission_texture:
		mat.set_shader_parameter("glow",base.emission_texture)
	mat.set_shader_parameter("mask",mask(path))
	mat.set_shader_parameter("linen",1.0 if "l" in Parts.PARTS.get(path,"") and "f" not in Parts.PARTS.get(path,"") else 0.0)
	for part: Array in [["f","fabric"],["w","wood"],["m","steel"],["p","paint"]]:
		if wanted.has(part[0]):
			mat.set_shader_parameter(part[1],Color(colours(part[0])[wanted[part[0]]][1]))
	if wanted.has("m"):
		mat.set_shader_parameter("shine",METALS[wanted.m][2])
	if wanted.has("k"):
		mat.set_shader_parameter("cloth",CLOTHS[wanted.k][1])
	return mat

static func mask(path: String) -> Texture2D:
	var file := "res://assets/home/atlas_mask.png" if path.begins_with("home/") else "res://assets/furniture/cloud-sofa-mobile_mask.png" if path == "sofa" else "res://assets/%s_mask.png"%path
	if not _masks.has(file):
		_masks[file] = load(file)
	return _masks[file]

## An atlas piece of the building itself (door, curtain, kitchen) in other colours.
static func fixture(wanted: Dictionary, path: String, atlas: StandardMaterial3D) -> Material:
	if wanted.is_empty():
		return atlas
	var key := path+str(wanted)
	if not _made.has(key):
		_made[key] = _mix(path,wanted,atlas)
	return _made[key]
