extends SceneTree
## Packs the data of tools/whole_people.py into client/assets/people/whole/<name>.res:
## one mesh with coarser levels for the distance, and the places of the joints.
## godot --headless --path client -s ../tools/pack_whole.gd [-- name ...]
func _initialize() -> void:
	var folder := (OS.get_environment("PEOPLE_SOURCE") if OS.has_environment("PEOPLE_SOURCE") else "/home/claude/src3d/people").path_join("build")
	var only := OS.get_cmdline_user_args()
	for file in DirAccess.get_files_at(folder):
		if not file.begins_with("whole_") or not file.ends_with(".bin"):
			continue
		var id := file.trim_prefix("whole_").trim_suffix(".bin")
		if only and not id in only:
			continue
		var data := FileAccess.open(folder.path_join(file),FileAccess.READ)
		var head: Dictionary = JSON.parse_string(data.get_buffer(data.get_32()).get_string_from_utf8())
		var n := int(head.points)
		var v := data.get_buffer(n*12).to_vector3_array()
		var normal := data.get_buffer(n*12).to_vector3_array()
		var uv := data.get_buffer(n*8).to_vector2_array()
		var bones := data.get_buffer(n*16).to_int32_array()
		var weights := data.get_buffer(n*16).to_float32_array()
		var index := data.get_buffer(int(head.faces)*12).to_int32_array()
		# The mesh counts bones in the order of the shared binding.
		var scene := (load("res://assets/people/%s.glb"%head.who) as PackedScene).instantiate()
		var skin := (scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).skin
		var rig: Skeleton3D = scene.find_children("*","Skeleton3D",true,false)[0]
		var place := {}
		for i in skin.get_bind_count():
			var name := String(skin.get_bind_name(i)) if skin.get_bind_bone(i) < 0 else String(rig.get_bone_name(skin.get_bind_bone(i)))
			place[_plain(name)] = i
		scene.free()
		for i in bones.size():
			assert(place.has(head.names[bones[i]]),head.names[bones[i]])
			bones[i] = place[head.names[bones[i]]]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = normal
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = index
		var face := _face(folder.path_join("face_%s.bin"%id),n)
		if face:
			arrays[Mesh.ARRAY_TEX_UV2] = face.places
			arrays[Mesh.ARRAY_COLOR] = face.marks
		var parts := _parts(folder.path_join("parts_%s.bin"%id),n)
		if parts and face: # what the triangles of a point show, for whole_mix.gd
			for i in n:
				face.marks[i].a = parts.flags[i]*16/255.0
			arrays[Mesh.ARRAY_COLOR] = face.marks
		var tool := SurfaceTool.new()
		tool.create_from_arrays(arrays)
		tool.generate_tangents()
		var made := ImporterMesh.new()
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES,tool.commit_to_arrays())
		made.generate_lods(60.0,25.0,[])
		var mesh := made.get_mesh()
		var joints := {}
		for bone: String in head.joints:
			joints[bone] = Vector3(head.joints[bone][0],head.joints[bone][1],head.joints[bone][2])
		mesh.set_meta("joints",joints)
		var order := PackedStringArray()
		order.resize(place.size())
		for bone: String in place:
			order[place[bone]] = bone
		mesh.set_meta("bones",order)
		if face:
			mesh.set_meta("face",{"shape":face.shape,"picture":face.picture,"paint":face.paint,"across":face.across,"marks":face.marks_at})
		if parts:
			parts.erase("flags")
			mesh.set_meta("parts",parts)
		var out := "res://assets/people/whole/%s.res"%id
		assert(ResourceSaver.save(mesh,out,ResourceSaver.FLAG_COMPRESS) == OK)
		print(out," ",FileAccess.get_file_as_bytes(out).size()/1024," KB, levels ",made.get_surface_lod_count(0))
	quit()

## Eyes and mouth (tools/whole_faces.py): where each point lies in the front picture of
## the face, whether it is seen there (red) and how far it goes with the jaw
## (green), and where the front picture is the better one (blue).
func _face(file: String, points: int) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var data := FileAccess.open(file,FileAccess.READ)
	var head: Dictionary = JSON.parse_string(data.get_buffer(data.get_32()).get_string_from_utf8())
	assert(int(head.points) == points,file)
	var places := data.get_buffer(points*8).to_vector2_array()
	var raw := data.get_buffer(points*12).to_float32_array()
	var marks := PackedColorArray()
	for i in points:
		marks.append(Color(raw[i*3],raw[i*3+1],raw[i*3+2]))
	var shape := PackedVector4Array()
	for row: Array in head.shape:
		shape.append(Vector4(row[0],row[1],row[2],row[3]))
	var at := PackedVector3Array()
	for mark: Array in head.marks:
		at.append(Vector3(mark[0],mark[1],mark[2]))
	return {"places":places, "marks":marks, "shape":shape, "picture":data.get_buffer(int(head.picture)), "paint":data.get_buffer(int(head.get("paint",0))), "across":float(head.across), "marks_at":at}

## The tables of tools/whole_parts.py: neck and trunk of this person.
func _parts(file: String, points: int) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var data := FileAccess.open(file,FileAccess.READ)
	var head: Dictionary = JSON.parse_string(data.get_buffer(data.get_32()).get_string_from_utf8())
	var cells := int(head.sides)*int(head.steps)
	return {"ears":head.ears, "sides":int(head.sides), "steps":int(head.steps), "low":head.low, "high":head.high, "round":int(head.round), "up":int(head.up), "hair_low":head.hair_low,
		"centre":Vector3(head.centre[0],head.centre[1],head.centre[2]), "swatch":head.swatch, "throat":Vector3(head.throat[0],head.throat[1],head.throat[2]), "tone":Vector3(head.tone[0],head.tone[1],head.tone[2]), "far":data.get_buffer(cells*4).to_float32_array(), "neck":data.get_buffer(int(head.sides)*4).to_float32_array(), "kind":data.get_buffer(cells), "colour":data.get_buffer(cells*3),
		"trunk":data.get_buffer(int(head.round)*int(head.up)*4).to_float32_array(), "flags":data.get_buffer(points), "under":data.get_buffer(int(head.get("under",0))), "rest":int(head.get("rest",0)), "waist":_waist(head.get("waist"))}

func _waist(row: Variant) -> Dictionary:
	if not row is Dictionary:
		return {}
	var tone := PackedVector3Array()
	for one: Array in row.tone:
		tone.append(Vector3(one[0],one[1],one[2]))
	return {"hem":PackedFloat32Array(row.hem), "rim":PackedFloat32Array(row.rim), "wide":PackedFloat32Array(row.wide), "tone":tone, "inside":PackedFloat32Array(row.inside), "turns":int(row.turns), "low":row.low, "step":row.step, "count":int(row.count)}

func _plain(name: String) -> String:
	return name.replace("mixamorig","").trim_prefix(":").trim_prefix("_")
