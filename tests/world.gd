extends SceneTree
## Places, residents, conversations and seats.
## Run: AFTERHOURS_TEST=1 XDG_DATA_HOME=$(mktemp -d) godot --headless --path client --fixed-fps 60 -s ../tests/world.gd
const SECONDS := 180
const STEP := 1.0/15.0
const SCENES := {"downtown":"city", "coast":"coast", "roof":"roof"}
var game
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _fail(reason: String) -> void:
	if not failed:
		push_error(reason)
		failed = true
		quit(1)

func _run() -> void:
	if OS.get_environment("AFTERHOURS_TEST") != "1":
		return _fail("Set AFTERHOURS_TEST=1 with an isolated XDG_DATA_HOME")
	# The newer places take their turn alone (tests/check.sh), each in a run of its own.
	var only := OS.get_environment("WORLD_PLACE")
	# The city is tested in the dress of the day; WORLD_SEASON=on or off chooses.
	if OS.has_environment("WORLD_SEASON"):
		load("res://world/season.gd").mode = OS.get_environment("WORLD_SEASON")
	if only == "downtown":
		await _place(only,load("res://main.gd").get_script_constant_map().SPOTS)
		if not failed:
			print("WORLD PASS "+only)
			quit()
		return
	if only:
		var places := load("res://world/places.gd")
		await _place(only,places.LIST[only].stops,places.LIST[only].scene)
		if not failed:
			print("WORLD PASS "+only)
			quit()
		return
	_cast()
	var stops: Dictionary = load("res://main.gd").get_script_constant_map()
	for place: String in SCENES:
		await _place(place,{"downtown":stops.SPOTS,"coast":stops.BEACH,"roof":stops.ROOF}[place])
		if failed:
			return
	await _talk()
	if not failed:
		print("WORLD PASS")
		quit()

func _cast() -> void:
	var cast := load("res://world/resident_cast.gd")
	var ids := {}
	for place: String in cast.PLACES:
		var group: Array = cast.PLACES[place]
		if group.size() < 6 or group.size() > 8:
			_fail("%s has %d residents"%[place,group.size()])
		for person: Dictionary in group:
			if ids.has(person.id):
				_fail("Duplicate resident "+person.id)
			ids[person.id] = true
			var lines: int = person.hello.size()+person.doing.size()+2
			for topic: Dictionary in person.talk:
				lines += 1+topic.ask.size()
				if topic.ask.size() < 2:
					_fail(person.id+" has a topic without a choice")
			if lines < 12 or person.hello.size() != 4:
				_fail("%s has only %d lines"%[person.id,lines])
	if cast.level(0) != 0 or cast.level(3) != 1 or cast.level(99) != 3 or cast.part_of_day(23.0) != "night" or cast.part_of_day(6.0) != "morning":
		_fail("Friendship levels or parts of the day are wrong")

func _place(place: String, stops: Dictionary, scene := "") -> void:
	var room: Node3D = load(scene if scene else "res://world/%s.gd"%SCENES[place]).new()
	root.add_child(room)
	room.cycling = false
	var crowd: Node3D = load("res://world/residents.gd").new()
	room.add_child(crowd)
	var walker := Node3D.new()
	room.add_child(walker)
	walker.position = Vector3(0,0,6)
	var chance: int = int(OS.get_environment("WORLD_SEED")) if OS.has_environment("WORLD_SEED") else randi()%100000+1
	crowd.chance = chance
	crowd.open(place,room,walker)
	await crowd.ready_to_walk
	crowd.set_physics_process(false)
	crowd.set_process(false)
	# Every discovery can be walked to from where the player arrives.
	for stop: String in stops:
		var path: PackedVector3Array = crowd._route(Vector3(0,0,6),stops[stop])
		if path.size() < 2 or path[-1].distance_to(stops[stop]) > 1.0:
			return _fail("%s cannot be reached in %s"%[stop,place])
	for i: int in room.seats.size():
		if not crowd.walkable(room.seat_exit(i)) and crowd._open_cell(room.seat_exit(i)) == Vector2i.MAX:
			return _fail("Seat %d (%s) in %s is walled in"%[i,room.seats[i].title,place])
		if crowd._route(Vector3(0,0,6),room.seat_exit(i)).is_empty():
			return _fail("Seat %d (%s) in %s cannot be reached"%[i,room.seats[i].title,place])
	if "ANCHORS" in room:
		for title: String in room.ANCHORS:
			var spot: Vector3 = room.ANCHORS[title]
			if crowd._route(Vector3(0,0,6),spot).is_empty() or crowd._route(Vector3(0,0,6),spot)[-1].distance_to(spot) > 1.0:
				return _fail("Anchor %s in %s cannot be reached"%[title,place])
		for one: Dictionary in room._things:
			var open := false
			for i in 16:
				var beside: Vector3 = one.at+Vector3(one.reach*.85,0,0).rotated(Vector3.UP,TAU*i/16.0)
				open = open or crowd.walkable(beside) and not crowd._route(Vector3(0,0,6),beside).is_empty()
			if not open:
				return _fail("Nobody can get to %s in %s"%[one.id,place])
		var gone := 0
		for one: Dictionary in room.hangouts():
			gone += int(crowd._open_cell(one.at) == Vector2i.MAX or crowd._route(Vector3(0,0,6),one.at).is_empty())
		if gone > 0:
			return _fail("%d hangouts in %s are out of reach"%[gone,place])
	if room.seats.size() < 10:
		return _fail("%s has only %d seats"%[place,room.seats.size()])
	# Three minutes of life, evening first, then noon.
	var space := room.get_world_3d().direct_space_state
	var hull := CapsuleShape3D.new()
	hull.radius = .25
	hull.height = 1.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = hull
	query.collision_mask = 1
	var stats := {"walk":0.0, "sit":0, "dance":0, "visits":0}
	crowd.arrived.connect(func(_id: String, _spot: Dictionary): stats.visits += 1)
	room.set_hour(20.0)
	# Somebody strolls about among them, often straight up to a resident. Bodies
	# stop them as they stop the real player.
	var rng := RandomNumberGenerator.new()
	rng.seed = chance
	var way := PackedVector3Array()
	var pause := 1.0
	var waiting := {}
	for tick in int(SECONDS/STEP):
		if tick == int(SECONDS/STEP)/2:
			room.set_hour(12.0)
		var before: Array = crowd.people.map(func(one): return one.global_position)
		pause -= STEP
		if way.is_empty() and pause <= 0.0:
			var goal: Vector3 = crowd._spots[rng.randi()%crowd._spots.size()].stand if rng.randf() < .6 else crowd.people[rng.randi()%crowd.people.size()].global_position
			way = crowd._route(walker.position,goal)
			pause = rng.randf()*5.0
		elif not way.is_empty() and pause <= 0.0:
			var next: Vector3 = walker.position+(way[0]-walker.position).limit_length(1.75*STEP)
			for one in crowd.people:
				var gap: float = next.distance_to(one.global_position)
				if one.grounded() and gap < .59 and gap < walker.position.distance_to(one.global_position):
					way = PackedVector3Array()
					pause = 1.0
					break
			if not way.is_empty():
				walker.position = next
				if next.distance_to(way[0]) < .05:
					way.remove_at(0)
		crowd.advance(STEP)
		for i: int in crowd.people.size():
			var one = crowd.people[i]
			var at: Vector3 = one.global_position
			stats.walk += at.distance_to(before[i])
			if one.state == "sitting":
				stats.sit += 1
				continue
			stats.dance += int(one.action == "dance")
			if one.state == "rising":
				continue
			var beside: float = at.distance_to(walker.position)
			if beside < .4:
				return _fail("%s stands in the player at %s in %s, seed %d"%[one.name,at,place,chance])
			waiting[i] = waiting.get(i,0.0)+STEP if one.state == "walk" and one.speed < .05 and beside > 1.5 else 0.0
			if waiting[i] > 20.0:
				return _fail("%s is stuck at %s in %s, seed %d"%[one.name,at,place,chance])
			if absf(at.y) > .001:
				return _fail("%s floats at %s"%[one.name,at])
			if tick%3 == 0:
				query.transform.origin = at+Vector3.UP*.95
				var hits := space.intersect_shape(query,1)
				if not hits.is_empty():
					return _fail("%s walked into something at %s in %s"%[one.name,at,place])
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.5,at-Vector3.UP*.3,1)).is_empty():
					return _fail("%s left the ground at %s in %s"%[one.name,at,place])
			for j in i:
				var other = crowd.people[j]
				if other.grounded() and at.distance_to(other.global_position) < .42:
					return _fail("%s and %s stand in each other at %s in %s, seed %d"%[one.name,other.name,at,place,chance])
	if stats.walk < 60.0 or stats.visits < 12 or stats.sit == 0:
		return _fail("%s is not lively: %s"%[place,stats])
	print("%s: stops and %d seats reachable; %d residents walked %d m, %d visits, %d s seated, %d s dancing"%[place,room.seats.size(),crowd.people.size(),stats.walk,stats.visits,stats.sit*STEP,stats.dance*STEP])
	room.free()
	await process_frame

func _press(text: String) -> bool:
	for button: Button in game.sheet.root.find_children("*","Button",true,false):
		if button.text.begins_with(text):
			button.pressed.emit()
			return true
	return false

func _talk() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.command("play")
	await game.locals.residents.ready_to_walk
	var heard := []
	game.locals.talked.connect(func(id: String): heard.append(id))
	var credits: int = game.profile.life.credits
	for one in game.locals.residents.people:
		# Seated people talk too; only somebody getting up is left for a moment.
		while one.state == "rising":
			await physics_frame
		var id: String = one.person.id
		game.player.position = one.global_position-one.global_basis.z*1.2
		if game.locals.resident_near(game.player.position).get("id","") == "":
			return _fail("Nobody is near "+id)
		if game.locals.residents.resident_near(one.global_position).get("distance",9.0) > .01:
			return _fail(id+" is not found where they are")
		if not game.locals.start(id) or game.screen != "talk":
			return _fail("Conversation with %s did not open"%id)
		var topic: Dictionary = game.locals._topics()[0]
		if not _press("Ask: "+topic.title) or not _press(topic.ask[0][0]):
			return _fail("Conversation with %s has no choices"%id)
		if game.locals.points(id) != 2 or heard.back() != id:
			return _fail("%s did not warm up: %d"%[id,game.locals.points(id)])
		# Straight after, no more points; after a while the next level and its gift.
		if not _press("Ask something else") or not _press("Just saying hi") or game.locals.points(id) != 2:
			return _fail("Friendship with %s can be farmed"%id)
		if not _press("See you around") or game.screen != "game":
			return _fail("Conversation with %s does not close"%id)
		game.locals._cool.clear()
		game.locals.start(id)
		_press("Just saying hi")
		if game.locals.level(id) != 1 or game.locals._topics().size() != 2:
			return _fail("No new topic for a familiar face")
		game._play()
		await process_frame
	if heard.size() != game.locals.residents.people.size()*3 or game.profile.life.credits <= credits or game.profile.life.stats.talks != heard.size():
		return _fail("Talks, gifts or counters are missing: %s"%[heard])
	var saved = load("res://profile.gd").new()
	saved.restore()
	var known: String = heard[0]
	if int(saved.life.stats.get("friend_"+known,0)) != 3 or not saved.life.done.has("gift_%s_1"%known):
		return _fail("Friendship was not saved")
	# The player sits down, and stands up where they were.
	var locals = game.locals
	var index := 0
	while locals.residents.taken.has(index):
		index += 1
	var stand: Vector3 = game.room.seat_exit(index)
	game.player.position = stand
	locals.sit(index)
	await process_frame
	await process_frame
	var seat: Vector3 = game.room.seats[index].at
	if game.screen != "sit" or locals.residents.taken.get(index) != "player" or Vector2(game.avatar.global_position.x-seat.x,game.avatar.global_position.z-seat.z).length() > .05:
		return _fail("The player is not on the seat")
	if not _press("Stand up"):
		return _fail("No way to stand up")
	await process_frame
	await process_frame
	if game.screen != "game" or locals.residents.taken.has(index) or game.avatar.position != Vector3.ZERO or game.player.position.distance_to(stand) > .3:
		return _fail("Standing up went wrong")
	print("Conversations, friendship, gifts and seats passed")
