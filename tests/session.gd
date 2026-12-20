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
	assert(game.profile.stamps.size()==3)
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
	game.command("quests")
	game._sit()
	await frame("sofa")
	game._play()
	game.command("quests")
	game._edit()
	game._place("E")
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
	assert(loaded.stamps.size()==6 and loaded.look.eyes==2 and loaded.look.top==2)
	print("SESSION PASS")
	quit()
