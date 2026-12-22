extends SceneTree
## Packs the data of tools/people_faces.py into client/assets/people/people.res.
## godot --headless --path client -s ../tools/build_people.gd
var _blob: PackedByteArray

func _initialize() -> void:
	var file := FileAccess.open(_source("people.bin"),FileAccess.READ)
	var head: Dictionary = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
	_blob = file.get_buffer(file.get_length()-file.get_position())
	var result := Resource.new()
	var data := {"faces":{}, "bodies":{}, "at":_ints(head.at), "uv":_pairs(head.uv), "f":_ints(head.f), "f_welded":_ints(head.f_welded), "neck":_ints(head.neck), "eye_f":_ints(head.eye_f), "eye_dark":_floats(head.eye_dark)}
	for id: String in head.faces:
		var face: Dictionary = head.faces[id]
		data.faces[id] = {"v":_points(face.v), "shapes":_points(face.shapes), "eye_v":_points(face.eye_v), "eye_grow":_points(face.eye_grow), "eye_uv":_pairs(face.eye_uv), "ball":PackedFloat32Array(face.ball), "marks":face.marks}
	for id: String in head.bodies:
		var body: Dictionary = head.bodies[id]
		data.bodies[id] = {"v":_points(body.v), "n":_points(body.n), "t":_floats(body.t), "uv":_pairs(body.uv), "j":_ints(body.j), "w":_floats(body.w), "f":_wound(_ints(body.f)),
			"head_j":_ints(head["j_"+id]), "head_w":_floats(head["w_"+id]), "neck_n":_points(head["neck_n_"+id])}
	data.f = _wound(data.f)
	data.eye_f = _wound(data.eye_f)
	result.set_meta("people",data)
	var out := "res://assets/people/people.res"
	assert(ResourceSaver.save(result,out,ResourceSaver.FLAG_COMPRESS) == OK)
	print(out," ",FileAccess.get_file_as_bytes(out).size()/1024," KB")
	quit()

func _raw(place: Array) -> PackedByteArray:
	return _blob.slice(int(place[0]),int(place[0])+int(place[1])*4)

func _floats(place: Array) -> PackedFloat32Array:
	return _raw(place).to_float32_array()

func _ints(place: Array) -> PackedInt32Array:
	return _raw(place).to_int32_array()

func _points(place: Array) -> PackedVector3Array:
	var from := _floats(place)
	var result := PackedVector3Array()
	result.resize(from.size()/3)
	for i in result.size():
		result[i] = Vector3(from[i*3],from[i*3+1],from[i*3+2])
	return result

func _pairs(place: Array) -> PackedVector2Array:
	var from := _floats(place)
	var result := PackedVector2Array()
	result.resize(from.size()/2)
	for i in result.size():
		result[i] = Vector2(from[i*2],from[i*2+1])
	return result

## glTF and Godot count the corners of a triangle in opposite directions.
func _wound(index: PackedInt32Array) -> PackedInt32Array:
	for i in range(0,index.size(),3):
		var keep := index[i+1]
		index[i+1] = index[i+2]
		index[i+2] = keep
	return index

## The file named after --, or the one the tool writes by default.
func _source(file: String) -> String:
	var args := OS.get_cmdline_user_args()
	var folder := OS.get_environment("PEOPLE_SOURCE") if OS.has_environment("PEOPLE_SOURCE") else "/home/claude/src3d/people"
	return args[0] if args else folder.path_join("build").path_join(file)
