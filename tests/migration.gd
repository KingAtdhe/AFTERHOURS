extends SceneTree

func _initialize():
	if OS.get_environment("AFTERHOURS_TEST")!="1" or FileAccess.file_exists("user://life.json"):
		quit(1)
		return
	var before={"skin":2,"hair":3,"style":1,"top":2,"bottom":0}
	var file=FileAccess.open("user://life.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema":1,"look":before,"outfits":[before],"stamps":["Luma"]}))
	file.close()
	var profile=load("res://profile.gd").new()
	profile.restore()
	assert(profile.look.face==0 and profile.look.eyes==0 and profile.look.hair==3)
	assert(profile.outfits[0].eyes==0 and profile.stamps==["Luma"])
	assert(profile.model_id=="") # Legacy profiles retain the editable avatar.
	DirAccess.remove_absolute("user://life.json")
	print("Legacy save migration passed")
	quit()
