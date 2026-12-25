extends SceneTree
## Every emote on both bodies: finite poses, shoes that stay where they are, no sinking
## into the floor, and a way back to the idle; and the same for whole people, also in
## the outfit of somebody else.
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
	for id: String in Emotes.ITEMS: # nobody yet: nothing happens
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
			if is_instance_valid(driver._phone) != (item.get("prop") == "phone"):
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
	var trouble: String = await _wholes()
	if trouble:
		return _fail(trouble)
	# The picker.
	if Emotes.ordered("female",["bow","clap"]).slice(0,2) != ["bow","clap"] or Emotes.ordered("",["bow"]) != ["wave","dance"] or Emotes.sanitize(["bow",3,"none","bow"]) != ["bow"]:
		return _fail("Recent emotes are wrong")
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.command("play")
	game._play()
	game.command("emotes")
	await process_frame
	var tiles: Array = game.picker.find_children("*","GridContainer",true,false)[0].get_children()
	if tiles.size() != Emotes.available("female").size() or tiles[0].size.y < 56:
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

var _joints := {}   # joints after everything that build.gd and life.gd do, in the world

func _keep(rig: Skeleton3D) -> void:
	for bone in rig.get_bone_count():
		_joints[String(rig.get_bone_name(bone)).trim_prefix("mixamorig_")] = rig.global_transform*rig.get_bone_global_pose(bone)

## People in one piece have other proportions than the clips: their soles still stand on
## the ground, steps cover the ground they should, and hands meet the face and each other.
func _wholes() -> String:
	for who: Array in [["female","w_bella"],["female","r_yuki"],["female","r_celeste"],["male","r_andre"],["male","w_kai"],["female","w_scarlet","o_celeste"],["male","w_malik","o_lars"]]:
		var actor := Avatar.new()
		root.add_child(actor)
		actor.person = Avatar.Person.DEFAULT[who[0]].merged({"face":who[1],"outfit":who[2] if who.size() > 2 else ""},true)
		actor.set_model(who[0])
		var rig: Skeleton3D = actor._imported.find_children("*","Skeleton3D",true,false)[0]
		var player: AnimationPlayer = actor._imported._player
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var item: MeshInstance3D = actor._imported.find_children("Whole" if who.size() < 3 else "Clothes","MeshInstance3D",true,false)[0]
		var face: Dictionary = actor._imported.find_children("Whole","MeshInstance3D",true,false)[0].mesh.get_meta("face")
		rig.skeleton_updated.connect(_keep.bind(rig))
		actor.life.amount = 0.0
		# Standing: the lowest point of the shoes lies on the ground.
		await _play(actor,player,0.0,"",.5)
		var low := _ground(item,rig)
		if absf(low) > .018:
			return "%s stands %.3f m from the ground"%[who[1],low]
		# Walking: the shoe on the ground travels back as fast as the body goes forward.
		await _play(actor,player,1.12,"",.5)
		var speeds := []
		var last := {}
		for frame in 60:
			await _play(actor,player,1.12,"",1.0/60)
			var side := "Left" if _joints.LeftToeBase.origin.y < _joints.RightToeBase.origin.y else "Right"
			if last.has(side):
				speeds.append((_joints[side+"ToeBase"].origin.z-last[side])*60.0)
			last = {side:_joints[side+"ToeBase"].origin.z}
		speeds.sort()
		if absf(speeds[speeds.size()/2]-1.12) > .1:
			return "%s slides: shoe %.2f m/s"%[who[1],speeds[speeds.size()/2]]
		# A hand on the eyes, two hands clapping, on the seat.
		await _play(actor,player,0.0,"",.4)
		await _play(actor,player,0.0,"facepalm",1.4)
		var head := rig.find_bone("mixamorig_Head")
		var joint: Vector3 = load(Avatar.Person.Whole.file(who[1].substr(2))).get_meta("joints").Head
		var eyes: Vector3 = (_joints.Head as Transform3D)*(rig.get_bone_global_rest(head).basis.inverse()*(face.marks[3]-joint))
		var gap := minf(_joints.RightHandMiddle1.origin.distance_to(eyes),_joints.RightHandMiddle3.origin.distance_to(eyes))
		if gap > .085:
			return "%s holds the hand %.3f m from the eyes"%[who[1],gap]
		await _play(actor,player,0.0,"",.6)
		await _play(actor,player,0.0,"clap",.88)
		gap = _joints.RightHandMiddle1.origin.distance_to(_joints.LeftHandMiddle1.origin)
		if gap > .13:
			return "%s claps with %.3f m between the hands"%[who[1],gap]
		await _play(actor,player,0.0,"",.6)
		await _play(actor,player,0.0,"sit",1.2)
		if absf(_joints.Hips.origin.y-(rig.global_transform*rig.get_bone_pose_position(rig.find_bone("mixamorig_Hips"))).y) > .03:
			return "%s does not sit on the seat"%who[1]
		# They talk and listen on a chair too, and the shoes stay on the floor in every way to sit.
		actor.speak(2.0)
		await _play(actor,player,0.0,"sit",.3)
		if not String(actor._imported._standing).begins_with("sit_talk") or actor._imported.active_role() != "sit":
			return "%s talks on a chair like somebody made of wood: %s"%[who[1],actor._imported._standing]
		actor.hush()
		for clip: String in ["run","manners/sit","manners/sit_crossed","manners/sit_back","emotes/sit_ground_loop","emotes/dance_two_step"]:
			actor._imported._role = "sit" if clip.begins_with("manners/sit") else "sit_ground" if "ground" in clip else "idle"
			for part in 6:
				for again in (50 if part == 0 else 2):
					player.play(clip,0.0)
					player.seek(player.get_animation(clip).length*part/6.0,true)
					await process_frame
				var under := _ground(item,rig)
				if under < -.022 or (under > .03 and clip != "run"):
					return "%s has the shoes at %.3f m in %s"%[who[1],under,clip]
		# Sitting down: the shoes wait where they stand while the body goes to the seat.
		actor._imported._role = ""
		await _play(actor,player,0.0,"",.5)
		var stood: Vector3 = _joints.LeftFoot.origin
		for frame in 14:
			actor.position.z += .5/42
			await _play(actor,player,0.0,"sit",1.0/60)
		if Vector2(stood.x,stood.z).distance_to(Vector2(_joints.LeftFoot.origin.x,_joints.LeftFoot.origin.z)) > .03:
			return "%s drags the shoes to the seat: %.3f m"%[who[1],stood.distance_to(_joints.LeftFoot.origin)]
		actor.free()
		print("%s: ground %.3f m, shoe %.2f m/s"%[who[1],low,speeds[speeds.size()/2]])
	return ""

## The lowest point of the shoes as they are drawn.
func _ground(item: MeshInstance3D, rig: Skeleton3D) -> float:
	var arrays := item.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var per: int = arrays[Mesh.ARRAY_BONES].size()/points.size()
	var low := 9.0
	for i in points.size():
		if points[i].y > .03:
			continue
		var at := Vector3.ZERO
		for q in per:
			var bind: int = arrays[Mesh.ARRAY_BONES][i*per+q]
			var bone := item.skin.get_bind_bone(bind)
			var name := String(item.skin.get_bind_name(bind)) if bone < 0 else String(rig.get_bone_name(bone))
			at += arrays[Mesh.ARRAY_WEIGHTS][i*per+q]*((_joints[name.trim_prefix("mixamorig_")] as Transform3D)*item.skin.get_bind_pose(bind)*points[i])
		low = minf(low,at.y)
	return low

func _play(actor: Node3D, player: AnimationPlayer, speed: float, action: String, seconds: float) -> void:
	for frame in maxi(1,roundi(seconds*60)):
		actor.animate(speed,action,1.0/60)
		player.advance(1.0/60)
		await process_frame
