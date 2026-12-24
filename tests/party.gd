extends SceneTree
## godot --headless --path client --fixed-fps 60 -s ../tests/party.gd
## Guests at home: places for them, the score read from the room, and the guest book.
const Party := preload("res://world/party.gd")
const Mind := preload("res://world/mind.gd")
const Furniture := preload("res://world/furniture.gd")
const Style := preload("res://world/style.gd")
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)

func _wait(seconds: float) -> void:
	for i in int(seconds*60):
		await process_frame

func _run() -> void:
	# Every word that a guest listens for is something that exists.
	for word: String in Party.MEANS:
		for sign_: String in Party.MEANS[word]:
			var id := sign_.trim_prefix("-")
			var known: bool = Furniture.ITEMS.has(id) or id in ["food","light","pet"] or id.begins_with("pet:") or id.begins_with("crop:") or id.begins_with("light:") and Style.LIGHTS.has(id.substr(6)) \
				or id.begins_with("tune:") and Furniture.TUNES.any(func(t: Array) -> bool: return t[0] == id.substr(5)) or id.begins_with("use:") or id.begins_with("kind:") and Furniture.KINDS.has(id.substr(5)) \
				or id.begins_with("set:") and Furniture.ITEMS.values().any(func(e: Dictionary) -> bool: return e.get("set","") == id.substr(4))
			check(known,"%s listens for %s, which is nowhere"%[word,sign_])
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for id: String in Furniture.ITEMS:
		if Furniture.ITEMS[id].has("stack"):
			game.profile.life.stats["have_"+id] = 3
	game.hour = 20.0
	check(game.party.begin(["mara"]) != "","No party in the middle of the city")
	game._travel("home")
	var room = game.room
	room.load_layout([["sofa_cloud",-4,-7,0]])
	var bare: Dictionary = game.party.score(["theo","celeste"])
	room.load_layout([["sofa_cloud",-4,-7,0],["armchair_rust",-1,-2,0],["console_record",11,2,3],["cocktail_bar",5,-8,0],["bar_cart",9,-2,3],["lamp_arc",-9,-8,0],["club_speaker",10,-9,0],["piano",10,8,3]])
	room.tune = "club"
	room.set_style("light","party")
	var full: Dictionary = game.party.score(["theo","celeste"])
	check(full.total > bare.total+30 and full.total <= 100,"A better room is a better party: %d, %d"%[bare.total,full.total])
	for part: String in Party.PARTS:
		check(full.parts[part] >= 0 and full.parts[part] <= Party.PARTS[part][1],"Points for %s: %d"%[part,full.parts[part]])
	check(bare.tips.size() > full.tips.size(),"An empty room gets more advice")
	check(game.party.taste("theo",room).value > game.party.taste("dario",room).value,"Theo loves this more than Dario")
	# Places: free ground, inside, and seats that residents.gd can use.
	var spots: Array = room.hangouts()
	check(spots.size() >= 10 and spots.any(func(s: Dictionary) -> bool: return s.act == "dance") and spots.any(func(s: Dictionary) -> bool: return s.act == "sit") and spots.any(func(s: Dictionary) -> bool: return s.tag == "food"),"Things to do: %d"%spots.size())
	for s: Dictionary in spots:
		check(room.ground().has_point(Vector2(s.at.x,s.at.z)),"A place outside at %s"%s.at)
		if s.act == "sit":
			check(absf(room.seat_pose(s.seat).origin.y+.409-room.seats[s.seat].at.y) < .001 and room.seat_exit(s.seat).y == 0.0,"Seat %d"%s.seat)
	var arrived := []
	var ended := []
	game.party.came.connect(func(id: String) -> void: arrived.append(id))
	game.party.over.connect(func(points: int, entries: Array) -> void: ended.append([points,entries]))
	check(game.party.begin(["theo","mara","kofi","nobody"],{"tune":"downtown","light":"cosy"}) == "" and game.party.guests.size() == 3,"Three guests are invited")
	check(game.party.begin(["ines"]) != "","One party at a time")
	check(room.tune == "downtown" and room.style.light == "cosy","Music and light as wished")
	await _wait(40.0)
	check(arrived == ["theo","mara","kofi"],"They come one after another: %s"%[arrived])
	var people: Array = game.locals.residents.people
	for one in people:
		check(room.ground().has_point(Vector2(one.global_position.x,one.global_position.z)),"%s is outside at %s"%[one.person.id,one.global_position])
		for other in people:
			check(other == one or one.global_position.distance_to(other.global_position) > .4,"%s stands in %s"%[one.person.id,other.person.id])
		check(game.party.remark(one.person.id).length() > 8,"Something to say")
	game.party.page()
	check(game.screen == "party","The page opens")
	var credits: int = game.profile.life.credits
	var book: Array = game.party.finish()
	check(book.size() == 3 and book.all(func(line: Dictionary) -> bool: return line.words.length() > 10) and ended.size() == 1 and ended[0][0] > 0,"Everybody writes a line: %s"%[book])
	check(game.profile.life.credits > credits and not game.party.on and game.locals.residents == null,"The evening is over")
	check(game.profile.homes.atelier.book.size() == 3,"The guest book is in the save")
	game._travel("downtown")
	game._travel("home")
	check(game.room.book.size() == 3,"and comes back")
	check(game.party.begin(["bea"]) == "","Another evening")
	await _wait(3.0)
	game._travel("downtown")
	await _wait(.2)
	check(not game.party.on and is_instance_valid(game.locals.residents) and game.locals.residents.people.size() > 0,"Leaving home ends it, and the city has its own people")
	game.free()
	for path in ["user://life.json","user://life.json.old"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("PARTY ","FAIL" if failed else "PASS")
	quit(1 if failed else 0)
