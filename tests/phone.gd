extends SceneTree
## Phone matters without a phone: quality levels, old settings and safe edges.
## Real touches, with two fingers too, are in tests/android_steps.
const Quality := preload("res://game/quality.gd")
var failed := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("ERROR: phone: "+what)


func run() -> void:
	if OS.get_environment("AFTERHOURS_TEST") != "1":
		printerr("ERROR: Set AFTERHOURS_TEST=1 with an isolated XDG_DATA_HOME")
		quit(1)
		return
	for chip: Array in [["Adreno (TM) 506","low"],["Adreno (TM) 610","low"],["Mali-G52","low"],["Mali-G52 MC2","low"],["Mali-T830","low"],["PowerVR Rogue GE8320","low"],
			["Adreno (TM) 660","high"],["Adreno (TM) 740","high"],["Adreno (TM) 830","high"],["Mali-G78","high"],["Mali-G715","high"],["Mali-G610","high"]]:
		check(Quality.guess(chip[0],8.0,8) == chip[1],"%s should start at %s, not %s"%[chip[0],chip[1],Quality.guess(chip[0],8.0,8)])
	check(Quality.guess("Adreno (TM) 740",2.8,8) == "low","little memory means low")
	profiles()
	root.size = Vector2i(1280,720)
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	levels(game)
	await edges(game)
	await fingers(game)
	await visits(game)
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute("user://life.json")
	print("PHONE PASS" if failed == 0 else "PHONE FAILED %d"%failed)
	quit(mini(failed,1))


func profiles() -> void:
	var look := {"skin":0,"style":0,"hair":0,"top":0,"bottom":0,"eyes":0,"face":0}
	for entry: Array in [[{"low":true},"low",30],[{"low":false},"auto",60],[{},"auto",60],[{"quality":"medium","fps":30},"medium",30],[{"quality":"best","fps":"x","auto_level":7},"auto",60]]:
		var file := FileAccess.open("user://life.json",FileAccess.WRITE)
		file.store_string(JSON.stringify({"schema":1,"look":look}.merged(entry[0])))
		file.close()
		var profile = load("res://profile.gd").new()
		profile.restore()
		check(profile.quality == entry[1] and profile.fps == entry[2],"settings from "+str(entry[0]))
		check(profile.save(),"save")
		var again = load("res://profile.gd").new()
		again.restore()
		check(again.quality == entry[1] and again.fps == entry[2],"settings after saving "+str(entry[0]))
	for name_of in ["user://life.json","user://life.json.old"]:
		DirAccess.remove_absolute(name_of)


func levels(game) -> void:
	var q = game.quality
	game.profile.quality = "auto"
	game.profile.auto_level = "high"
	q.apply()
	q._ceiling = 2
	q.judge(30.0,4.0)
	check(q.level == "high","one slow moment changes nothing")
	q.judge(30.0,4.0)
	check(q.level == "medium","steadily slow goes down")
	for i in 40:
		q.judge(60.0,4.0)
	check(q.level == "medium","never back to a level that was too slow")
	q._ceiling = 2
	for i in 32:
		q.judge(60.0,4.0)
	check(q.level == "high","two smooth minutes go up")
	for i in 8:
		q.judge(20.0,4.0)
	check(q.level == "low" and game.profile.low,"down to low")
	game.profile.quality = "high"
	q.apply()
	check(q.level == "high" and not game.profile.low and q.people() == 5,"a fixed level holds")
	game.profile.fps = 30
	q.apply()
	check(Engine.max_fps == 30,"30 frames")
	game.profile.fps = 60
	q.idle = 0.0
	q._process(31.0)
	check(Engine.max_fps == 30,"an untouched phone rests")
	q._input(InputEventScreenTouch.new())
	check(Engine.max_fps == 60,"a touch wakes it")


func edges(game) -> void:
	var safe: Node
	for node in game.get_children():
		if node.get_script() == preload("res://ui/safe.gd"):
			safe = node
	safe.set_process(false)
	await process_frame
	await process_frame
	game._play()
	var menu: Button = game.hud._game.get_node("Menu")
	var social: Button = game.hud._game.get_node("Online")
	var before := Vector2(menu.global_position.x,social.global_position.x)
	safe.set_margins(80,30)
	await process_frame
	check(is_equal_approx(menu.global_position.x,before.x+80) and is_equal_approx(social.global_position.x,before.y-30),"HUD keeps clear of the cutout")
	game.command("settings")
	await process_frame
	await process_frame
	check(game.sheet.column.global_position.x >= 80+34,"a new panel keeps clear of the cutout")
	game._leave_settings()
	safe.set_margins(0,0)
	await process_frame
	check(is_equal_approx(menu.global_position.x,before.x) and is_equal_approx(social.global_position.x,before.y),"HUD goes back when the phone is turned")


## Two landings of one finger without a lift must not leave a camera finger behind:
## it swallowed the lift of the next tap, so the first button after walking did nothing.
func fingers(game) -> void:
	game._play()
	await process_frame
	var stick = game.player._stick
	for down in [true,true,false]:
		var touch := InputEventScreenTouch.new()
		touch.position = root.get_final_transform()*(stick.global_position+stick.size*.5)
		touch.pressed = down
		Input.parse_input_event(touch)
		Input.flush_buffered_events()
	check(game.player._finger == -1 and game.player._orbit.is_empty(),"no finger is left behind")


func dressed(game) -> void:
	while not game.locals.residents.is_physics_processing():
		await process_frame


## Leaving and entering a place again and again must not add up.
func visits(game) -> void:
	var counts := []
	await dressed(game)
	for i in 5:
		for place in ["coast","downtown"]:
			game._travel(place)
			for k in 60:
				await process_frame
			await dressed(game)
		counts.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	check(counts[4]-counts[2] <= 2,"every visit leaves objects behind: %s"%[counts])
