extends SceneTree
## Every emote on both Studio characters: finite poses, shoes that stay where
## they are, no sinking into the floor, and a way back to the idle. The editable
## avatar and Street 01 only offer what they can do.
const Emotes := preload("res://actor/emotes.gd")
const Avatar := preload("res://actor/local_avatar.gd")

func _initialize() -> void:
	_run.call_deferred()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func _point(rig: Skeleton3D, label: String) -> Vector3:
	return rig.global_transform*rig.get_bone_global_pose(rig.find_bone("mixamorig_"+label)).origin

func _run() -> void:
	var actor := Avatar.new()
	root.add_child(actor)
	actor.dress({})
	for model: String in ["","street"]:
		actor.set_model(model)
		if Emotes.available(model) != ["wave","dance"]:
			return _fail("Unsupported emotes are offered to "+model)
		for id: String in Emotes.ITEMS:
			actor.animate(0.0,id,1.0/30)
	for model: String in ["female","male"]:
		if not actor.set_model(model):
			return _fail("Missing "+model)
		var driver: Node3D = actor._imported
		var player: AnimationPlayer = driver._player
		var rig: Skeleton3D = driver.find_children("*","Skeleton3D",true,false)[0]
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for id: String in Emotes.ITEMS:
			var item: Dictionary = Emotes.ITEMS[id]
			if not driver.has_action(id):
				return _fail("%s cannot %s"%[model,id])
			var length := player.get_animation(driver._clips[id]).length
			if not item.loop and absf(length-item.length) > .05:
				return _fail("%s is listed with the wrong length: %.2f"%[id,length])
			actor.animate(0.0,"",1.0/30)
			for k in 20:
				player.advance(1.0/30)
			actor.animate(0.0,id,1.0/30)
			if driver.active_role() != id:
				return _fail("%s did not start for %s"%[id,model])
			if (driver._phone.visible if driver._phone else false) != (item.get("prop") == "phone"):
				return _fail("The phone is wrong in "+id)
			var start := {}
			var moved := 0.0
			var when := 0
			var shown := 0.0
			var hands := _point(rig,"RightHand")
			for frame in ceili((minf(item.length,6.0)+(2.0 if id == "sit_ground" else 0.0))*30)-3:
				actor.animate(0.0,id,1.0/30)
				player.advance(1.0/30)
				rig.force_update_all_bone_transforms()
				for bone in rig.get_bone_count():
					if not rig.get_bone_global_pose(bone).is_finite():
						return _fail("Broken pose in %s for %s"%[id,model])
				shown = maxf(shown,_point(rig,"RightHand").distance_to(hands))
				shown = maxf(shown,_point(rig,"Head").distance_to(_point(rig,"Head")))
				for shoe: String in ["LeftToeBase","RightToeBase"]:
					var at := _point(rig,shoe)
					if at.y < .005:
						return _fail("%s sinks into the floor in %s for %s: %.3f"%[shoe,id,model,at.y])
					if not start.has(shoe):
						start[shoe] = at
					if item.get("steps",false):
						continue
					var slide := Vector2(at.x-start[shoe].x,at.z-start[shoe].z).length()
					if item.get("jumps",false) and at.y > start[shoe].y+.01:
						slide = 0.0
					elif at.y > start[shoe].y+.03:
						return _fail("%s leaves the floor in %s"%[shoe,id])
					if slide > moved:
						moved = slide
						when = frame
			if moved > .03:
				return _fail("Shoes slide %.3f m in %s for %s at frame %d"%[moved,id,model,when])
			if shown < .08:
				return _fail("Nothing happens in %s for %s"%[id,model])
			if item.loop and id != "sit_ground" and not player.is_playing():
				return _fail(id+" does not loop")
			if id == "sit_ground" and _point(rig,"Hips").y > .35:
				return _fail("Nobody sits down")
			# Back to the idle.
			for frame in (75 if id == "sit_ground" else 15):
				actor.animate(0.0,"",1.0/30)
				player.advance(1.0/30)
			if driver.active_role() != "idle" or player.current_animation != driver._clips["idle"] or _point(rig,"Hips").y < .85:
				return _fail("%s does not return to the idle for %s: %s"%[id,model,player.current_animation])
			print("%s %s: shoes %.1f mm at frame %d"%[model,id,moved*1000,when])
		# Walking away in the middle.
		actor.animate(0.0,"sit_ground",1.0/30)
		player.advance(2.5)
		actor.animate(1.7,"",1.0/30)
		if driver.active_role() != "walk":
			return _fail("Cannot walk out of an emote")
		# A dance keeps to the music.
		Emotes.tempo = 108.0
		actor.animate(0.0,"",1.0/30)
		for frame in 240:
			Emotes.beat = 3.3+frame/30.0*108.0/60.0
			actor.animate(0.0,"dance_two_step",1.0/30)
			player.advance(1.0/30)
		var off := fposmod(player.current_animation_position*2.0-Emotes.beat-108.0/1800.0+4.0,8.0)-4.0
		Emotes.beat = -1.0
		Emotes.tempo = 120.0
		if absf(off) > .1:
			return _fail("The dance is %.2f beats off the music"%off)
	actor.free()
	# The picker.
	if Emotes.ordered("female",["bow","clap"]).slice(0,2) != ["bow","clap"] or Emotes.ordered("",["bow"]) != ["wave","dance"] or Emotes.sanitize(["bow",3,"none","bow"]) != ["bow"]:
		return _fail("Recent emotes are wrong")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.command("play")
	game._select_model("female")
	game._play()
	game.command("emotes")
	await process_frame
	var tiles: Array = game.picker.find_children("*","GridContainer",true,false)[0].get_children()
	if tiles.size() != Emotes.ITEMS.size() or tiles[0].size.y < 56:
		return _fail("The picker is incomplete")
	tiles[4].pressed.emit()
	if game.picker or game.action != tiles[4].name or game.profile.emotes[0] != String(tiles[4].name):
		return _fail("Picking an emote does nothing")
	for frame in 400:
		await process_frame
	if game.action != "":
		return _fail("A one-shot emote never ends")
	game.command("emotes")
	game._back()
	if game.picker or game.screen != "game":
		return _fail("Back does not close the picker")
	game.free()
	print("Emotes passed")
	quit()
