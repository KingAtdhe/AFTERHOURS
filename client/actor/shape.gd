extends RefCounted
## The shape of a person of one's own. Body, clothes, hair and hats are put together
## on the first body, whose heights all the rules about hems, tucked shirts and hats
## know. finish() then moves every point and every joint to the second body, which has
## the proportions of a real person (tools/people_body2.py, tools/shape_clothes.gd).
static var _data := {}
static var _meshes := {}   ## mesh put together -> [that mesh, the same in the new shape]
static var _skins := {}

static func data(model: String) -> Dictionary:
	if not _data.has(model):
		var raw: Dictionary = (load("res://assets/people/shape_%s.res"%model) as Resource).get_meta("shape")
		_data[model] = {"head":raw.head, "joints":raw.joints, "raw":raw.ways, "ways":{}}
	return _data[model]

## How far each point of the body or of a garment goes, in the order of its mesh.
static func ways(model: String, id: String) -> PackedVector3Array:
	var own := data(model)
	if not own.ways.has(id):
		var result := PackedVector3Array()
		if own.raw.has(id):
			var bytes: PackedByteArray = own.raw[id]
			result.resize(bytes.size()/6)
			for i in result.size():
				result[i] = Vector3(bytes.decode_half(i*6),bytes.decode_half(i*6+2),bytes.decode_half(i*6+4))
		own.ways[id] = result
	return own.ways[id]

## A bone's place in the modelled pose; the new one once finish() has been here.
static func rest(rig: Skeleton3D, bone: int) -> Transform3D:
	var place := rig.get_bone_global_rest(bone)
	if rig.has_meta("joints"):
		place.origin = joint(rig,rig.get_meta("joints"),bone)
	return place

static func joint(rig: Skeleton3D, model: String, bone: int) -> Vector3:
	return data(model).joints.get(String(rig.get_bone_name(bone)).replace("mixamorig","").trim_prefix(":").trim_prefix("_"),rig.get_bone_global_rest(bone).origin)

## Back to the first body, before anything is changed.
static func undo(rig: Skeleton3D) -> void:
	if not rig.has_meta("joints"):
		return
	rig.remove_meta("joints")
	for item: MeshInstance3D in _parts(rig):
		if item.has_meta("before"):
			item.mesh = item.get_meta("before")[0]
			item.skin = item.get_meta("before")[1]
			item.remove_meta("before")
			item.remove_meta("plain_shape")

static func finish(rig: Skeleton3D, model: String) -> void:
	undo(rig)
	var person := preload("res://actor/person.gd")
	var body: MeshInstance3D
	var clothes := []
	rig.set_meta("joints",model)
	for item: MeshInstance3D in _parts(rig):
		var part: String = item.get_meta("part","")
		item.set_meta("before",[item.mesh,item.skin])
		item.mesh = _moved(item,model)
		if part == "body":
			body = item
			clothes.append(item.mesh)
		elif item.has_meta("garment") and preload("res://actor/garments.gd").ITEMS[item.get_meta("garment")].slot != "shoes":
			clothes.append(item.mesh)
	for item: MeshInstance3D in _parts(rig):
		item.skin = _bound(rig,model,body.get_meta("plain"),rig.get_meta("shape","average"))
	body.set_meta("plain_shape",_bound(rig,model,body.get_meta("plain"),""))
	for holder: BoneAttachment3D in rig.find_children("Worn_*","BoneAttachment3D",false,false):
		var visual := holder.get_child(0) as Node3D
		var bone := holder.bone_idx
		var place := rig.get_bone_global_rest(bone)*visual.transform
		if String(rig.get_bone_name(bone)).ends_with("Head"):
			place = _on_head(model)*place
		else:
			place.origin += way(model,place.origin,1)
		visual.transform = rest(rig,bone).affine_inverse()*place
		if holder.has_meta("rest"):
			holder.set_meta("rest",visual.transform)
	if clothes.size() > 1:
		preload("res://actor/arm_room.gd").fit(rig,body,clothes)

static func _parts(rig: Skeleton3D) -> Array:
	return rig.get_parent().find_children("*","MeshInstance3D",true,false).filter(func(item): return item.skin and item.get_node_or_null(item.skeleton) == rig)

static func _on_head(model: String) -> Transform3D:
	var head: PackedFloat32Array = data(model).head
	return Transform3D(Basis.from_scale(Vector3.ONE*head[0]),Vector3(head[1],head[2],head[3]))

static func _moved(item: MeshInstance3D, model: String) -> Mesh:
	var whole := item.mesh
	var key := whole.get_instance_id()
	if _meshes.has(key):
		return _meshes[key][1]
	var part: String = item.get_meta("part","")
	var result := ArrayMesh.new()
	if whole is ArrayMesh:
		result.blend_shape_mode = whole.blend_shape_mode
	for i in whole.get_blend_shape_count():
		result.add_blend_shape(whole.get_blend_shape_name(i))
	for surface in whole.get_surface_count():
		var arrays := whole.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var shapes := whole.surface_get_blend_shape_arrays(surface)
		var laid := ways(model,"hair:"+String(item.get_meta("style",""))) if part == "hair" else PackedVector3Array()
		if part == "hair" and laid.size() == points.size(): # long hair lies on the shoulders
			for i in points.size():
				points[i] += laid[i]
		elif part in ["head","hair"]:
			points = _on_head(model)*points
			for shape: Array in shapes:
				var offsets: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
				for i in offsets.size():
					offsets[i] *= data(model).head[0]
				shape[Mesh.ARRAY_VERTEX] = offsets
		else:
			var far := ways(model,item.get_meta("garment","") if item.has_meta("garment") else part)
			if far.size() == points.size():
				for i in points.size():
					points[i] += far[i]
			else: # a strap, made for these clothes a moment ago
				for i in points.size():
					points[i] += way(model,points[i],7)
		arrays[Mesh.ARRAY_VERTEX] = points
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,shapes)
		result.surface_set_material(surface,whole.surface_get_material(surface))
	if _meshes.size() > 160:
		_meshes.clear()
	_meshes[key] = [whole,result]
	return result

## The way of any place near the body: a mean of the skin around it.
static func way(model: String, at: Vector3, step: int) -> Vector3:
	var skin: PackedVector3Array = preload("res://actor/person.gd").data().bodies[model].v
	var far := ways(model,"body")
	var sum := Vector3.ZERO
	var share := 0.0
	for i in range(0,skin.size(),step):
		var near := skin[i].distance_squared_to(at)
		if near < .0144:
			var weight := 1.0/pow(near+.0002,2.0)
			sum += far[i]*weight
			share += weight
	return sum/share if share > 0.0 else Vector3.ZERO

## The same binding for the new joints, with the figure worked in.
static func _bound(rig: Skeleton3D, model: String, plain: Skin, shape: String) -> Skin:
	var key := "%d:%s:%s"%[plain.get_instance_id(),model,shape]
	if not _skins.has(key):
		var made := plain.duplicate(true) as Skin
		for i in made.get_bind_count():
			var bone := made.get_bind_bone(i)
			if bone < 0:
				bone = rig.find_bone(made.get_bind_name(i))
			if bone < 0:
				continue
			var shift := Transform3D(Basis.IDENTITY,rig.get_bone_global_rest(bone).origin-joint(rig,model,bone))
			var own := preload("res://actor/person.gd").figure(shape,rig,bone) if shape else Transform3D.IDENTITY
			made.set_bind_pose(i,plain.get_bind_pose(i)*shift*own)
		if _skins.size() > 60:
			_skins.clear()
		_skins[key] = made
		made.set_meta("of",plain)
	return _skins[key]
