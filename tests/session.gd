extends SceneTree
var game
var render:=DisplayServer.get_name()!="headless"

func _initialize():
	run.call_deferred()

func frame(id:String):
	await physics_frame
	await process_frame
	if render:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://"+id+".png")
	print(id," / ",game.screen)

func run():
	if OS.get_environment("AFTERHOURS_TEST")!="1":
		printerr("Set AFTERHOURS_TEST=1 with an isolated XDG_DATA_HOME")
		quit(1)
		return
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await frame("menu")
	game.command("play")
	await frame("plaza")
	assert(game.player.active)
	game.command("wardrobe")
	game.closet.choose_person("w_malik")
	assert(game.avatar.get_model()=="male" and game.avatar.person.face=="w_malik")
	var kept=load("res://profile.gd").new()
	kept.restore()
	assert(kept.model_id=="male" and kept.person.face=="w_malik")
	await frame("man")
	game.closet.choose_person("w_amara")
	assert(game.avatar.get_model()=="female" and game.profile.person.face=="w_amara")
	game.closet.open_tab("hair")
	game.closet.choose("Copper","hair")
	game.closet.save_look()
	game.closet.choose("Jet","hair")
	game.closet.wear_look(0)
	assert(game.profile.person.hair=="Copper" and game.avatar.person.hair=="Copper")
	await frame("wardrobe")
	game.closet.open_tab("makeup")
	game.closet.choose("Red","lips")
	await frame("portrait")
	game._play()
	for place in game.SPOTS:
		game.player.position=game.SPOTS[place]
		game._track()
	assert(game.SPOTS.keys().all(func(place): return place in game.profile.stamps)) # other tests share the save
	game.command("quests")
	await frame("journal")
	game._play()
	game.command("quests")
	game._dance_game()
	await frame("dance")
	game._back()
	assert(game.screen=="game")
	game.command("online")
	await frame("social")
	game._play()
	game.room.set_hour(23.0)
	await frame("night")
	game.room.set_hour(12)
	await frame("noon")
	game.command("map")
	await frame("map")
	game.atlas.travel.emit("coast")
	await frame("coast")
	for spot in game.BEACH:
		game.player.position=game.BEACH[spot]
		game._track()
	game.command("map")
	game.atlas.travel.emit("roof")
	await frame("roof")
	for spot in game.ROOF:
		game.player.position=game.ROOF[spot]
		game._track()
	game.command("home")
	await frame("home")
	game.command("quests")
	game._sit()
	await frame("sofa")
	assert(game.avatar._imported.has_action("sit") and game.avatar._imported.visible)
	game._play()
	# A real tap on the sofa: the finger goes down and up on the same spot.
	var cushion:Vector2=game.player.camera.unproject_position(game.room.seat_transform(0,1).origin+Vector3.UP*.5)
	for down in [true,false]:
		var finger:=InputEventScreenTouch.new()
		finger.position=root.get_screen_transform()*cushion
		finger.pressed=down
		Input.parse_input_event(finger)
		Input.flush_buffered_events()
	await process_frame
	assert(render or game.screen=="sit")
	game._play()
	game.command("quests")
	game._edit()
	assert(game.room.move_item(1,0))
	await frame("editor")
	var layout=game.room.save_layout()
	game._play()
	game.command("city")
	game.command("home")
	assert(game.room.save_layout()==layout)
	game.command("city")
	game.command("dance")
	if render:
		await game._photo()
		game.command("quests")
		game._album(0)
		await frame("album")
		game._play()
	await frame("return")
	var loaded=load("res://profile.gd").new()
	loaded.restore()
	assert(loaded.stamps.size()==game.SPOTS.size()+game.BEACH.size()+game.ROOF.size() and loaded.person==game.profile.person and loaded.person.lips=="Red")
	print("SESSION PASS")
	quit()
