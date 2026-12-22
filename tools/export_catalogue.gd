extends SceneTree
## Writes server/catalogue.json from the client's item lists, map and protocol.
##   godot --headless --path client -s ../tools/export_catalogue.gd
## With "-- --check" it only compares, and fails when the file is out of date.

func _initialize() -> void:
	var path := ProjectSettings.globalize_path("res://").path_join("../server/catalogue.json")
	var text := JSON.stringify(load("res://online/protocol.gd").catalogue(), "  ", true) + "\n"
	if "--check" in OS.get_cmdline_user_args():
		if not FileAccess.file_exists(path) or FileAccess.get_file_as_string(path) != text:
			printerr("ERROR: server/catalogue.json is out of date. Run tools/export_catalogue.gd")
			quit(1)
			return
		print("CATALOGUE PASS")
	else:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		print("Wrote ", path)
	quit()
