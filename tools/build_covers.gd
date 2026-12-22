extends SceneTree
## Packs the result of tools/people_covers.py into client/assets/people/covers.res.
func _initialize() -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var made := {}
	for id: String in rows:
		made[id] = PackedByteArray(rows[id])
	var result := Resource.new()
	result.set_meta("covers",made)
	assert(ResourceSaver.save(result,"res://assets/people/covers.res",ResourceSaver.FLAG_COMPRESS) == OK)
	print("covers ",made.size())
	quit()
