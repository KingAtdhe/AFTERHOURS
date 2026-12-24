extends SceneTree
## Saves of every older build: the person becomes a whole one near to it, nothing else is
## lost, and Credits for garments that are gone come back exactly once.
const Profile = preload("res://profile.gd")
const Life = preload("res://game/life.gd")
var before := {"skin":2,"hair":3,"style":1,"top":2,"bottom":0}

func _load(data: Dictionary) -> RefCounted:
	var file := FileAccess.open(Profile.FILE,FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema":1,"look":before}.merged(data,true)))
	file.close()
	var profile := Profile.new()
	profile.restore()
	return profile

func _initialize() -> void:
	if OS.get_environment("AFTERHOURS_TEST") != "1" or FileAccess.file_exists("user://life.json"):
		quit(1)
		return
	# The first builds: a simple avatar, a flag for a third character, or one of two others.
	var profile := _load({"stamps":["Luma"]})
	assert(profile.model_id == "female" and profile.person.skin == "Chestnut" or profile.person.face == "w_amara")
	assert(profile.stamps == ["Luma"] and not profile.fresh)
	for saved: Array in [[{"street":true},"female","w_bella"],[{"model_id":"street"},"female","w_bella"],[{"model_id":"female"},"female","w_bella"],[{"model_id":"male"},"male","w_dante"],[{"model_id":"../x"},"female",""],[{"model_id":7},"female",""]]:
		profile = _load(saved[0])
		assert(profile.model_id == saved[1] and (saved[2] == "" or profile.person.face == saved[2]))
	# A person put together from parts keeps skin, hair, eyes, lips, height and build.
	var parts := {"face":"f9","skin":8,"eyes":"green","hair":"braids","tint":"Copper","makeup":"red","shape":"curvy","height":2,"tune":[1,0,0,0,0,0]}
	profile = _load({"model_id":"female","person":parts,"clothes":{"top":"hoodie","bottom":"black_jeans","shoes":""},"dyes":{"hoodie":"Navy","black_jeans":"No such"}})
	var who: Dictionary = profile.person
	assert(who.face == "w_amara" and who.hair == "Copper" and who.eyes == "Green" and who.lips == "Red" and who.height == 2 and who.build == "soft" and who.top == "Navy" and who.bottom == "")
	profile = _load({"model_id":"male","person":{"face":"m4","skin":1,"hair":"taper","tint":"Blonde"}})
	assert(profile.model_id == "male" and profile.person.face == "w_dante" and profile.person.skin == "Rose" and profile.person.hair == "Blonde")
	# Somebody who wore a ready-made character but had made a person gets that person.
	profile = _load({"model_id":"female","person":{},"me":{"model":"male","person":{"face":"m3","skin":7,"hair":"fade","tint":"Jet"}}})
	assert(profile.model_id == "male" and profile.person.face == "w_malik")
	# A whole person that was bought stays; one that was not cannot be worn.
	profile = _load({"model_id":"female","person":{"face":"w_yuna"},"life":{"credits":10,"owned":["w_yuna"]}})
	assert(profile.person.face == "w_yuna" and profile.owns_outfit("o_yuna"))
	profile = _load({"model_id":"female","person":{"face":"w_yuna"},"life":{"credits":10,"owned":[]}})
	assert(profile.person.face == "w_bella")
	profile = _load({"model_id":"female","person":{"face":"r_mara"},"life":{"credits":10}})
	assert(profile.person.face == "w_bella")
	# Money, once, and only for what is gone.
	var old := {"model_id":"female","person":{},"name":"Ana","best":900,"homes":{"now":"beach"},"worn":{"head":"cap","wrist":"watch"},"life":{"credits":50,"xp":300,"owned":["hoodie","long_coat","watch","cap","home_beach"]}}
	profile = _load(old)
	assert(profile.refunded == 140+Profile.Old.PRICES.long_coat+240 and profile.life.credits == 50+profile.refunded)
	assert(profile.life.owned.keys() == ["cap","home_beach"] and profile.worn.head == "cap" and profile.life.xp == 300)
	assert(profile.name == "Ana" and profile.best_score == 900 and profile.homes.now == "beach")
	var credits: int = profile.life.credits
	assert(profile.save())
	profile = Profile.new()
	profile.restore()
	assert(profile.refunded == 0 and profile.life.credits == credits and profile.person.face == "w_bella")
	# A value of the wrong kind costs that value, never the rest of the save.
	for wrong: Dictionary in [{"low":"x"},{"low":[]},{"street":5},{"person":[1]},{"person":{"face":7}},{"looks":[{"model":"female","person":{"face":"f1","skin":3}},{"model":"x"},4]},{"favourites":["w_kai","nothing",3]},{"me":4,"clothes":7,"dyes":[]}]:
		profile = _load({"name":"Ana","life":{"credits":77}}.merged(wrong))
		assert(profile.life.credits == 77 and profile.name == "Ana" and not profile.fresh and Profile.Person.FACES[profile.model_id].has(profile.person.face))
	assert(_load({"favourites":["w_kai","nothing",3]}).favourites == ["w_kai"])
	for path: String in [Profile.FILE,Profile.FILE+".old",Profile.FILE+".new"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var life := Life.new()
	assert(life.credits == life.START and life.level() == 1 and not life.owns("o_lena"))
	life.credits = 600
	life.xp = life.needed(3)
	assert(life.buy("o_lena") == "" and life.credits == 520 and life.owns("o_lena") and life.buy("o_lena") != "")
	assert(life.buy("w_selene").begins_with("Reach level") and life.credits == 520)
	life.xp = life.needed(5)
	assert(life.buy("w_selene") == "" and life.buy("w_finn") != "" and life.buy("nothing") != "")
	assert(life.daily("2026-12-22") == 60 and life.daily("2026-12-22") == 0 and life.daily("2026-12-23") == 80 and life.daily("2026-12-25") == 60)
	var copy := Life.new()
	copy.unpack(JSON.parse_string(JSON.stringify(life.pack())))
	assert(copy.pack() == life.pack() and copy.owns("w_selene"))
	copy.unpack({"credits":-5,"xp":"x","owned":[3,"ok"],"stats":{"a":INF}})
	assert(copy.credits == 0 and copy.xp == 0 and copy.owned == {"ok":true})
	print("Legacy save migration passed")
	quit()
