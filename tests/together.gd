extends SceneTree
## Solo: friends among the residents hug, dance, pose, walk hand in hand and visit.
const Duets := preload("res://actor/duets.gd")
var game
var failed := 0

func check(good: bool, what: String) -> void:
	if not good:
		failed += 1
		printerr("ERROR: together: ",what)

func _initialize() -> void:
	go.call_deferred()

func until(test: Callable, what: String, seconds := 12.0) -> void:
	var end := Time.get_ticks_msec()+seconds*1000
	while not test.call():
		if Time.get_ticks_msec() > end:
			check(false,"timed out: "+what)
			return
		await process_frame

func bone(avatar: Node3D, name: String) -> Vector3:
	var rig: Skeleton3D = avatar._imported.find_children("*","Skeleton3D",true,false)[0]
	return rig.global_transform*rig.get_bone_global_pose(rig.find_bone("mixamorig_"+name)).origin

func buttons() -> Dictionary:
	var found := {}
	for button: Button in game.sheet.root.find_children("*","Button",true,false)+game.together._bar.get_children():
		found[button.text] = button
	return found

func go() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.profile.life.done["intro"] = true
	game.command("play")
	await until(func() -> bool: return is_instance_valid(game.locals.residents) and game.locals.residents.is_physics_processing(),"residents",30.0)
	var mara: Node3D = game.locals.residents.people[0]
	mara.held = false
	mara.state = "stay"
	mara.path = PackedVector3Array()
	mara.left = 9999.0
	mara.body.process_mode = Node.PROCESS_MODE_INHERIT
	mara.global_position = Vector3(1.6,0,5.0)
	game.player.global_position = Vector3(0,.05,6.0)
	# Strangers only talk; from three points on there is more.
	game.locals.start("mara")
	buttons()["Do something"].pressed.emit()
	await process_frame
	check(hugging().disabled,"a stranger does not hug")
	game._play()
	game.profile.life.stats["friend_mara"] = 3
	await create_timer(.2).timeout
	check(game.locals.start("mara"),"talking")
	buttons()["Do something"].pressed.emit()
	await process_frame
	check(not hugging().disabled,"a friend offers more")
	hugging().pressed.emit()
	await process_frame
	var offered := buttons()
	for id: String in Duets.ITEMS:
		check(offered.has(("Photo: " if Duets.ITEMS[id].has("photo") else "")+Duets.ITEMS[id].title),"missing "+id)
	game._play()
	for id: String in ["high_five","hug","dance_salsa","pose_friends"]:
		check(game.together.begin_solo(id,mara),id+" starts")
		check(game.together.holds() and game.screen == "together" and mara.held,id+" holds both")
		await until(func() -> bool: return not game.together.holds() or game.together._clock(game.together.mine) > game.together.mine.start+800,id+" begins")
		if not game.together.holds():
			check(false,id+" ended too early")
			continue
		var gap: float = game.player.global_position.distance_to(mara.global_position)
		check(absf(gap-Duets.ITEMS[id].gap*Duets.CLOSER) < .06,"%s: %.2f m apart"%[id,gap])
		check(game.avatar._imported.active_role().begins_with(id) and mara.avatar._imported.active_role().begins_with(id),id+" plays on both")
		if id in ["high_five","dance_salsa"]:
			var hands := ["RightHandMiddle1","RightHandMiddle1"] if id == "high_five" else ["RightHandMiddle1","LeftHandMiddle1"]
			var least := INF
			for i in 12:
				await process_frame
				least = minf(least,bone(game.avatar,hands[0]).distance_to(bone(mara.avatar,hands[1])))
			check(least < .13,"%s: hands %.2f m apart"%[id,least])
		if Duets.ITEMS[id].loop:
			check(buttons().has("Stop"),id+" can be stopped")
			game.together.stop()
		await until(func() -> bool: return not game.together.holds(),id+" ends")
		check(game.screen == "game" and game.player.active and not mara.held,id+" gives both back")
	# Hand in hand: the player leads, at a stroll, and Mara stays beside.
	mara.global_position = Vector3(1.6,0,5.0)
	game.player.global_position = Vector3(0,.05,6.0)
	check(game.together.begin_solo("hold_hands",mara),"hand in hand")
	await until(func() -> bool: return game.together._clock(game.together.mine) > game.together.mine.start+200,"standing hand in hand")
	check(game.player.active and game.screen == "game","the player can walk")
	game.player._stick.axis = Vector2(0,-1)
	var from: Vector3 = game.player.global_position
	await create_timer(1.6).timeout
	var pace: float = Vector2(game.player.velocity.x,game.player.velocity.z).length()
	check(pace < 1.6 and from.distance_to(game.player.global_position) > 1.2,"a stroll, %.2f m/s"%pace)
	check(absf(mara.global_position.distance_to(game.player.global_position)-.62) < .06,"side by side")
	check(mara.avatar._imported.active_role().begins_with("hands_walk"),"both walk")
	check(bone(game.avatar,"RightHand").distance_to(bone(mara.avatar,"LeftHand")) < .13,"still holding hands")
	game.player._stick.axis = Vector2.ZERO
	game.together.stop()
	check(game.player.limit == INF,"free again")
	# A picture gets its frame.
	var photo := Image.create(640,360,false,Image.FORMAT_RGBA8)
	photo.fill(Color.RED)
	var card: Image = game.together.frame(photo)
	check(card.get_size().x > 640 and card.get_size().y > 380 and card.get_pixel(1,1).r > .9 and card.get_pixel(320,180).is_equal_approx(Color.RED),"the frame")
	# Mara comes home and sits on the sofa.
	game.locals.invited = "mara"
	game.command("home")
	await until(func() -> bool: return is_instance_valid(game.locals.residents) and game.locals.residents.people.size() == 1 and game.locals.residents.people[0].state == "sitting","Mara sits at home")
	await create_timer(1.0).timeout
	var guest: Node3D = game.locals.residents.people[0]
	check(game.link.someone_on(guest.global_position) == "Mara","her seat is taken")
	check(game.company.sit_next_to(guest.global_position) and game.screen == "sit","sitting next to her")
	check(game.avatar.global_position.distance_to(guest.global_position) < 1.0,"on the same sofa")
	game._play()
	game.command("city")
	await process_frame
	check(game.locals.invited == "","the visit is over")
	print("TOGETHER PASS" if failed == 0 else "TOGETHER FAILED %d"%failed)
	quit(1 if failed else 0)

## The way to the emotes for two on the page of things to do with somebody.
func hugging() -> Button:
	for button: Button in game.sheet.root.find_children("*","Button",true,false):
		if String(button.get_meta("words","")).begins_with("Hug") and not button.is_queued_for_deletion():
			return button
	return Button.new()
