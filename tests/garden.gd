extends SceneTree
## godot --headless --path client -s ../tests/garden.gd
## The home with a garden: ground, door, beds, seeds that need real days, and the save.
const Garden := preload("res://world/garden.gd")
const Furniture := preload("res://world/furniture.gd")
const DAY := 86400.0
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)

func _run() -> void:
	for crop: String in Garden.CROPS:
		var data: Dictionary = Garden.CROPS[crop]
		check(data.model == "" or ResourceLoader.exists("res://assets/%s.glb"%data.model),"No model of "+crop)
		check(data.credits > data.price and data.days >= 1.0,"%s is worth sowing"%crop)
	# Damaged saves become empty places, never an error.
	for bad: Variant in [null,3,"x",{},[1,"a",null],[[{"crop":"gold","sown":5}]],[[{"crop":"tomato","sown":"now"}]],[[{"crop":"tomato","sown":-3}]],[[{"crop":"tomato","sown":INF}]]]:
		for bed: Array in Garden.sanitize(bad):
			check(bed == [{},{},{}],"Damaged bed %s became %s"%[bad,bed])
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var life = game.profile.life
	life.credits = 20000
	life.owned["home_garden"] = true
	game.profile.homes["now"] = "garden"
	game._travel("home")
	await process_frame
	var room = game.room
	check(room.home_id == "garden" and room.garden != null,"The house with the garden opens: %s"%room.home_id)
	# Its own furniture stands well, and every row is kept as it is.
	var own: Array = room.save_layout()
	check(own.size() == 2 and room.load_layout(own) and room.save_layout() == own,"Its first furniture has a good place")
	check(room.ground().has_point(Vector2(0,-8)) and room.ground().has_point(Vector2(0,3)),"The garden is ground too")
	var beds: Array = room.garden.rows()
	check(beds.size() >= 2,"Two beds to begin with")
	if beds.is_empty():
		quit(1)
		return
	var garden = room.garden
	garden.beds = []
	garden.clock = 1800000000.0
	var before: int = life.credits
	check(garden.sow(0,0,"tomato",life) == "" and life.credits == before-14,"A tomato is sown")
	check(garden.sow(0,0,"lavender",life) != "" and garden.sow(0,5,"lavender",life) != "" and garden.sow(99,0,"lavender",life) != "" and garden.sow(0,1,"gold",life) != "","No seed on top of another, outside, or unknown")
	check(garden.sow(1,2,"lavender",life) == "","Lavender in the second bed")
	check(garden.harvest(0,0,life) == 0 and garden.ripe() == [],"Nothing is ripe at once")
	check(garden.thirsty(0) and garden.water(0) and not garden.water(0) and not garden.thirsty(0),"Water once a day")
	garden.clock += DAY*1.01
	check(garden.ripe() == ["lavender"],"Lavender after a day: %s"%[garden.ripe()])
	var share: float = garden.grown(garden.at(0,0))
	check(share > .39 and share < .42,"A watered tomato after a day: %.2f"%share)
	garden.clock -= DAY*3
	check(garden.grown(garden.at(0,0)) < .08,"A clock set back does no harm")
	garden.clock += DAY*30
	check(garden.grown(garden.at(0,0)) == 1.0 and garden.words(garden.at(0,0)) == "Ripe","Ripe things wait")
	garden.sync()
	check(garden.get_child_count() == 2,"Two plants are seen: %d"%garden.get_child_count())
	before = life.credits
	life.paused = true
	check(garden.harvest(0,0,life) == 0,"No Solo Credits online")
	life.paused = false
	check(garden.harvest(0,0,life) == 46 and life.credits >= before+46 and garden.at(0,0) == {},"The harvest pays")
	check(garden.harvest(0,0,life) == 0,"Only once")
	# The page of a bed, and the save.
	game._use_piece(beds[1])
	await process_frame
	check(game.screen == "garden","The page of the bed opens: %s"%game.screen)
	game._play()
	game._save()
	var saved: Variant = game.profile.homes.garden.get("beds",[])
	check(Garden.sanitize(JSON.parse_string(JSON.stringify(saved)))[1][2].get("crop","") == "lavender","The seeds are in the save: %s"%[saved])
	game._travel("city")
	await process_frame
	game._travel("home")
	await process_frame
	check(game.room.garden.at(1,2).get("crop","") == "lavender","And still there after a walk")
	for season: String in ["","spring","autumn","winter"]:
		game.room.set_style("season",season)
	game.queue_free()
	await process_frame
	for path in ["user://life.json","user://life.json.old"]: # nothing stays for the next test
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not failed:
		print("PASS garden")
	quit(1 if failed else 0)
