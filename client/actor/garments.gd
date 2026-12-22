extends RefCounted
## Clothes that replace what a Studio character came with. Every garment is
## skinned to the same skeleton (tools/fit_garment.py) and brings a mask of the
## body triangles it covers, which are left out of the body so nothing pokes through.

## tuck: a waistband worn under this top is cut at that height (model units),
## so trousers never show through the front.
const ITEMS := {
	"biker_jacket": {"slot":"top", "title":"Biker jacket", "price":320, "for":["female"], "tuck":.607},
	"hoodie": {"slot":"top", "title":"Hoodie", "price":140, "for":["female"], "tuck":.51},
	"knit_sweater": {"slot":"top", "title":"Knit sweater", "price":160, "for":["female"], "tuck":.53},
	"long_coat": {"slot":"top", "title":"Long coat", "price":380, "for":["female"], "tuck":.315},
	"wide_trousers": {"slot":"bottom", "title":"Wide trousers", "price":120, "for":["female"]},
	"cargo_trousers": {"slot":"bottom", "title":"Cargo trousers", "price":150, "for":["female"]}}
const EMPTY := {"top":"", "bottom":""}
static var _bodies := {}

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

static func apply(root: Node3D, model: String, wanted: Dictionary) -> void:
	var body: MeshInstance3D
	for item: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if item.has_meta("garment"):
			item.get_parent().remove_child(item)
			item.free()
		elif item.skin:
			body = item
	if not body:
		return
	if not body.has_meta("whole"):
		body.set_meta("whole",body.mesh)
	var worn: Array[String] = []
	for slot: String in EMPTY:
		if wanted.get(slot,"") in choices(slot,model) and wanted.get(slot,"") != "":
			worn.append(wanted[slot])
	body.mesh = _uncovered(body.get_meta("whole"),model,worn)
	for id in worn:
		var scene := (load("res://assets/garments/%s_%s.glb"%[model,id]) as PackedScene).instantiate()
		var source := scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var cloth := MeshInstance3D.new()
		cloth.name = "Garment_"+id
		cloth.set_meta("garment",id)
		cloth.mesh = _tucked(source.mesh,id,ITEMS[worn[0]].tuck) if ITEMS[id].slot == "bottom" and worn.size() > 1 else source.mesh
		cloth.skin = source.skin
		body.get_parent().add_child(cloth)
		cloth.transform = body.transform
		cloth.skeleton = body.skeleton
		scene.free()

static func _tucked(whole: Mesh, id: String, height: float) -> Mesh:
	var key := "%s@%.3f"%[id,height]
	if _bodies.has(key):
		return _bodies[key]
	var arrays := whole.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var old: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0,old.size(),3):
		if minf(points[old[i]].y,minf(points[old[i+1]].y,points[old[i+2]].y)) < height:
			kept.append_array([old[i],old[i+1],old[i+2]])
	return _rebuilt(key,whole,arrays,kept)

static func _rebuilt(key: String, whole: Mesh, arrays: Array, kept: PackedInt32Array) -> Mesh:
	arrays[Mesh.ARRAY_INDEX] = kept
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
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
