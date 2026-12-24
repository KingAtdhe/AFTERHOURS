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
	for saved in [[{"street":true},"female"],[{"street":false},""],[{"street":true,"model_id":"street"},"street"],[{"model_id":"../x"},""]]:
		file=FileAccess.open("user://life.json",FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema":1,"look":before}.merged(saved[0])))
		file.close()
		profile=load("res://profile.gd").new()
		profile.restore()
		assert(profile.model_id==saved[1])
	# A value of the wrong kind costs that value, never the rest of the save.
	for wrong in [{"low":"x"},{"low":[]},{"street":5}]:
		file=FileAccess.open("user://life.json",FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema":1,"look":before,"name":"Ana","life":{"credits":77}}.merged(wrong)))
		file.close()
		profile=load("res://profile.gd").new()
		profile.restore()
		assert(profile.life.credits==77 and profile.name=="Ana" and not profile.fresh)
	DirAccess.remove_absolute("user://life.json")
	var life=load("res://game/life.gd").new()
	assert(life.credits==life.START and life.level()==1 and not life.owns("hoodie"))
	life.credits=600
	life.xp=life.needed(3)
	assert(life.buy("hoodie")=="" and life.credits==460 and life.owns("hoodie") and life.buy("hoodie")!="")
	assert(life.buy("long_coat").begins_with("Reach level") and life.credits==460)
	life.xp=life.needed(4)
	assert(life.buy("long_coat")=="" and life.buy("biker_jacket")!="" and life.buy("nothing")!="")
	assert(life.daily("2026-12-22")==60 and life.daily("2026-12-22")==0 and life.daily("2026-12-23")==80 and life.daily("2026-12-25")==60)
	var copy=load("res://game/life.gd").new()
	copy.unpack(JSON.parse_string(JSON.stringify(life.pack())))
	assert(copy.pack()==life.pack() and copy.owns("long_coat"))
	copy.unpack({"credits":-5,"xp":"x","owned":[3,"ok"],"stats":{"a":INF}})
	assert(copy.credits==0 and copy.xp==0 and copy.owned=={"ok":true})
	print("Legacy save migration passed")
	quit()
