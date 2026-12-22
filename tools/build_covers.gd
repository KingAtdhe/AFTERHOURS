extends SceneTree
## Packs the result of tools/people_covers.py into client/assets/people/covers.res.
func _initialize() -> void:
	var rows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_source("covers.json")))
	var made := {}
	for id: String in rows:
		made[id] = PackedByteArray(rows[id])
	var result := Resource.new()
	result.set_meta("covers",made)
	assert(ResourceSaver.save(result,"res://assets/people/covers.res",ResourceSaver.FLAG_COMPRESS) == OK)
	print("covers ",made.size())
	quit()

## The file named after --, or the one the tool writes by default.
func _source(file: String) -> String:
	var args := OS.get_cmdline_user_args()
	var folder := OS.get_environment("PEOPLE_SOURCE") if OS.has_environment("PEOPLE_SOURCE") else "/home/claude/src3d/people"
	return args[0] if args else folder.path_join("build").path_join(file)
