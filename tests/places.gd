extends SceneTree
## The newer places in the whole game: travel both ways, everything there is to do,
## trips that begin and end, stamps, map, cover, and the winter dress of the city.
## Run: AFTERHOURS_TEST=1 XDG_DATA_HOME=$(mktemp -d) godot --headless --path client --fixed-fps 60 -s ../tests/places.gd
const Places := preload("res://world/places.gd")
var game
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, reason: String) -> bool:
	if not ok and not failed:
		failed = true
		push_error(reason)
	return ok

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame

func _button(text: String) -> Button:
	for one: Button in game.sheet.root.find_children("*","Button",true,false):
		if one.text == text:
			return one
	return null

func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await _wait(2)
	game.command("play")
	game.play.skip_intro()
	game.profile.stamps.clear()   # an earlier test may have left a save
	var stamps := 0
	for place: String in Places.LIST:
		game._map()
		await _wait(2)
		check(game.atlas._buttons.has(place) and Rect2(0,0,1280,720).encloses(Rect2(game.atlas._buttons[place].position,game.atlas._buttons[place].size)),place+" is not on the map")
		game.atlas.travel.emit(place)
		await _wait(8)
		check(game.district == place and game.screen == "game",place+" could not be reached")
		check(game.audio.music == Places.LIST[place].tune,place+" plays the wrong music")
		var room: Node3D = game.room
		var start: Vector3 = game.player.position
		await _wait(20)
		check(game.player.is_on_floor() and absf(game.player.position.y) < .05 and game.player.position.distance_to(start) < .3,"Arriving in %s goes wrong: %s"%[place,game.player.position])
		for stop: String in game.stops:
			game.player.position = game.stops[stop]
			await _wait(4)
			check(stop in game.profile.stamps,"No stamp at "+stop)
			stamps += 1
		check(room._things.size() >= 3,place+" has too little to do")
		for thing: Dictionary in room._things:
			await _try(room,place,thing)
			if failed:
				return quit(1)
		await _extras(room,place)
		if failed:
			return quit(1)
		# Leaving in the middle of a trip puts the player back on their feet.
		game._travel("downtown")
		await _wait(4)
		check(game.district == "downtown" and game.player.grip == 1.0 and game.avatar.position.length() < .01 and game.screen == "game","Leaving %s goes wrong"%place)
		print(place," passed: ",Places.stops(place).size()," stamps, ",room_things," things to do")
	check(game.play.progress.value("stamps") == stamps,"Stamps are missing")
	game._save()
	var again = load("res://profile.gd").new()
	again.restore()
	check(again.stamps.size() == stamps,"The new stamps were not saved")
	await _season()
	game.free()
	await _wait(3)
	if failed:
		return quit(1)
	print("Places passed")
	quit()

var room_things := 0
func _try(room: Node3D, place: String, thing: Dictionary) -> void:
	room_things = room._things.size()
	# Stand where somebody can stand, close enough for the button.
	var crowd = game.locals.residents
	while not crowd.is_physics_processing():
		await process_frame
	var stood := false
	for ring in [.95,.75,.55,.35]:
		for i in 16:
			var at: Vector3 = thing.at+Vector3(thing.reach*ring,0,0).rotated(Vector3.UP,TAU*i/16.0)
			if not stood and crowd.walkable(at):
				var list: Array = room.offers(Vector3(at.x,0,at.z))
				if list.any(func(one): return one[0] == "do:"+thing.id):
					game.player.position = Vector3(at.x,0,at.z)
					stood = true
	if not check(stood,"Nobody can use %s in %s"%[thing.id,place]):
		return
	await _wait(3)
	var button: Button = null
	for one: Button in game.play._prompts.get_children():
		if one.text == room._title(thing):
			button = one
	if not check(button != null and button.size.y >= 56 and button.is_visible_in_tree(),"No button for %s in %s"%[thing.id,place]):
		return
	var before: Vector3 = game.player.position
	button.pressed.emit()
	await _wait(3)
	if game.screen != "ride":
		await _wait(30)
		check(game.screen == "game" or game.screen == "photo" or game.screen == "sit",thing.id+" ends on the screen "+game.screen)
		if game.screen != "game":
			game._play()
		game.action = ""
		return
	if room._trip.is_empty():
		# A photo spot: poses change, and it can be left.
		check(_button("Next pose") != null and _button("Leave") != null,thing.id+" has no buttons")
		_button("Next pose").pressed.emit()
		await _wait(2)
		_button("Leave").pressed.emit()
	else:
		var length: float = room._trip.length
		var seen := {}
		var worst := 0.0
		for i in int(length*60.0)+30:
			await process_frame
			if game.screen != "ride":
				break
			var p: Vector3 = game.avatar.global_position
			seen[Vector3i(p.round())] = true
			check(p.is_finite() and p.length() < 80.0,thing.id+" throws the player away")
			worst = maxf(worst,(game.stage.global_position-p).length())
			if failed:
				return
		check(game.screen == "game",thing.id+" does not end")
		check(worst < 30.0,"The camera loses the player in "+thing.id)
	await _wait(3)
	check(game.screen == "game" and game.player.active and game.avatar.position.length() < .01 and game.avatar.visible,thing.id+" leaves the player in a strange state")
	check(game.player.position.distance_to(before) < 6.0 and crowd.walkable(game.player.position),"%s ends in a wall at %s"%[thing.id,game.player.position])
	# Getting off early works as well.
	button = null
	game.player.position = before
	await _wait(3)
	room.do(thing.id)
	await _wait(10)
	if game.screen == "ride" and not room._trip.is_empty():
		var off: Array = game.sheet.root.find_children("*","Button",true,false)
		check(off.size() == 1,thing.id+" has no way off")
		off[0].pressed.emit()
		await _wait(3)
		check(game.screen == "game" and room._trip.is_empty() and game.action == "",thing.id+" cannot be left early")
	elif game.screen != "game":
		game._play()

func _extras(room: Node3D, place: String) -> void:
	match place:
		"village":
			# Skates glide, come off at the shore, and the year is counted down.
			game.player.position = Vector3(12,0,-3)
			await _wait(3)
			for model: String in ["","street","male","female"]:
				game.avatar.set_model(model)
				room.do("skates")
				await _wait(2)
				check(room.skating and room._blades.size() == 2,"The skates do not fit "+model)
				room.do("skates")
				await _wait(2)
			room.do("skates")
			await _wait(3)
			check(room.skating and game.player.grip < .5 and room._blades.size() == 2,"The skates do not work")
			game.player.velocity = Vector3(2.5,0,0)
			await _wait(30)
			check(Vector2(game.player.velocity.x,game.player.velocity.z).length() > 1.0,"The ice does not carry")
			game.player.position = Vector3(4,0,-3)
			await _wait(4)
			check(not room.skating and game.player.grip == 1.0 and room._blades.is_empty(),"The skates stay on ashore")
			room.forced_date = {"year":2026,"month":12,"day":31,"hour":23,"minute":59,"second":30}
			check(room.new_year_in() == 30,"The clock counts wrong")
			room.forced_date = {"year":2027,"month":1,"day":2,"hour":9,"minute":0,"second":0}
			check(room.new_year_in() == 0,"No New Year on 2 January")
			room.forced_date = {}
			room.do("countdown")
			await _wait(60*11)
			check(room._words.text == "HAPPY NEW YEAR" and room._count < 0.0,"The countdown does not arrive")

func _season() -> void:
	var season := load("res://world/season.gd")
	for date: Array in [[12,1,true,false],[2,28,true,false],[3,1,false,false],[11,30,false,false],[7,14,false,false],[12,26,true,false],[12,27,true,true],[1,6,true,true],[1,7,true,false]]:
		season.forced_date = {"year":2027,"month":date[0],"day":date[1],"hour":12,"minute":0,"second":0}
		season.mode = "auto"
		check(season.winter() == date[2] and season.new_year() == date[3],"The season is wrong on %d/%d"%[date[1],date[0]])
	season.forced_date = {"year":2026,"month":7,"day":14,"hour":12,"minute":0,"second":0}
	game._travel("downtown")
	await _wait(3)
	check(not game.room.snowy and game.room.find_child("Snowfall",true,false) == null,"It snows in July")
	# Switched on in the settings the city changes at once, and the choice is kept.
	game.player.position = Vector3(3,0,9)
	game.command("settings")
	await _wait(2)
	var button: Button = null
	for one: Button in game.sheet.root.find_children("*","Button",true,false):
		if one.text.begins_with("Snow in the city"):
			button = one
	if not check(button != null,"No switch for the snow"):
		return
	button.pressed.emit()
	await _wait(2)
	check(season.mode == "on","The switch does nothing")
	game._leave_settings()
	await _wait(3)
	check(game.room.snowy and game.screen == "game" and game.player.position.distance_to(Vector3(3,0,9)) < .5,"The snow does not come")
	season.mode = "auto"
	var again = load("res://profile.gd").new()
	again.restore()
	check(season.mode == "on","The choice of season was not saved")
	season.mode = "auto"
	season.forced_date = {"year":2026,"month":12,"day":31,"hour":12,"minute":0,"second":0}
	game._travel("downtown")
	await _wait(3)
	check(game.room.snowy,"No New Year's city")
	season.forced_date = {}
	print("Seasons passed")
