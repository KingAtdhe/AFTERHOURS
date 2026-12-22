extends SceneTree
## Packs the hairstyles of tools/people_hair.py into client/assets/people/hair.res.
## godot --headless --path client -s ../tools/build_hair.gd
var _blob: PackedByteArray

func _initialize() -> void:
	var file := FileAccess.open(_source("hair.bin"),FileAccess.READ)
	var head: Dictionary = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
	_blob = file.get_buffer(file.get_length()-file.get_position())
	var made := {}
	for id: String in head:
		var row: Dictionary = head[id]
		var index := _raw(row.f).to_int32_array()
		for i in range(0,index.size(),3): # clockwise, as Godot counts
			var keep := index[i+1]
			index[i+1] = index[i+2]
			index[i+2] = keep
		made[id] = {"uv":_pairs(row.uv), "uv2":_pairs(row.uv2), "f":index, "low":row.low}
		for who in ["female","male"]:
			made[id][who] = {"v":_points(row[who].v), "n":_points(row[who].n), "w":_raw(row[who].w).to_float32_array()}
	var result := Resource.new()
	result.set_meta("hair",made)
	var out := "res://assets/people/hair.res"
	assert(ResourceSaver.save(result,out,ResourceSaver.FLAG_COMPRESS) == OK)
	print(out," ",FileAccess.get_file_as_bytes(out).size()/1024," KB")
	quit()

func _raw(place: Array) -> PackedByteArray:
	return _blob.slice(int(place[0]),int(place[0])+int(place[1])*4)

func _points(place: Array) -> PackedVector3Array:
	var from := _raw(place).to_float32_array()
	var result := PackedVector3Array()
	for i in range(0,from.size(),3):
		result.append(Vector3(from[i],from[i+1],from[i+2]))
	return result

func _pairs(place: Array) -> PackedVector2Array:
	var from := _raw(place).to_float32_array()
	var result := PackedVector2Array()
	for i in range(0,from.size(),2):
		result.append(Vector2(from[i],from[i+1]))
	return result

## The file named after --, or the one the tool writes by default.
func _source(file: String) -> String:
	var args := OS.get_cmdline_user_args()
	var folder := OS.get_environment("PEOPLE_SOURCE") if OS.has_environment("PEOPLE_SOURCE") else "/home/claude/src3d/people"
	return args[0] if args else folder.path_join("build").path_join(file)
