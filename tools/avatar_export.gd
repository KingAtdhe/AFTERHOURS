extends SceneTree
## Export the same geometry the game renders. Includes skeletal weights without baked animation.
func _initialize():
	call_deferred("_export")

func _export():
	var avatar=preload("res://actor/avatar.gd").new()
	root.add_child(avatar)
	avatar.name="Afterhours"
	var path:=ProjectSettings.globalize_path("res://../build")
	DirAccess.make_dir_recursive_absolute(path)
	for i in 4:
		avatar.dress({"top":i,"bottom":i,"skin":i,"eyes":i,"face":i,"style":i,"hair":i})
		var document:=GLTFDocument.new()
		var state:=GLTFState.new()
		if document.append_from_scene(avatar,state)!=OK or document.write_to_filesystem(state,path+"/look%d.glb"%i)!=OK:
			quit(1)
			return
	quit()
