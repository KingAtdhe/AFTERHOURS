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
	if game.avatar.imported_model_available("female"):
		game._select_model("female")
		assert(game.avatar.get_imported_model()=="female")
		await frame("studio-female")
	if game.avatar.imported_model_available("male"):
		game._select_model("male")
		assert(game.avatar.get_imported_model()=="male")
		var studio_profile=load("res://profile.gd").new()
		studio_profile.restore()
		assert(studio_profile.model_id=="male")
		await frame("studio-male")
		# Exercise the UI presentation switch only; the separate room tests use
		# actual WebSocket sessions. No synthetic online state reaches the network.
		game.net.connected=true
		game._sync_avatar_model()
		assert(game.avatar.get_imported_model()=="")
		assert(game.profile.model_id=="male")
		game.net.connected=false
		game._sync_avatar_model()
		assert(game.avatar.get_imported_model()=="male")
	game._select_model("street")
	assert(game.avatar.get_model()=="street" and game.avatar.get_imported_model()=="")
	assert(not game.avatar._rig.visible)
	await frame("street")
	game._select_model("")
	assert(game.avatar.get_model()=="" and game.avatar._rig.visible)
	game._change("top",2)
	game._store()
	game._change("top",1)
	game._wear(0)
	assert(game.profile.look.top==2)
	await frame("wardrobe")
	game._focus_face(true)
	game._change("face",1)
	game._change("eyes",2)
	await frame("portrait")
	game._play()
	for place in game.SPOTS:
		game.player.position=game.SPOTS[place]
		game._track()
	assert(game.profile.stamps.size()==game.SPOTS.size())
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
	game.command("home")
	await frame("home")
	if game.avatar.imported_model_available("female"):
		game.command("wardrobe")
		game._select_model("female")
		game._play()
	game.command("quests")
	game._sit()
	await frame("sofa")
	if game.avatar.get_imported_model()=="female":
		assert(game.avatar.imported_action_available("sit"))
		assert(game.avatar.get_node("ImportedAvatar").visible)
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
	if game.avatar.get_imported_model()!="":
		game.command("wardrobe")
		game._select_model("")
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
	assert(loaded.stamps.size()==game.SPOTS.size()+game.BEACH.size() and loaded.look.eyes==2 and loaded.look.top==2)
	print("SESSION PASS")
	quit()
