extends SceneTree
## One of two complete games that meet on a test server. Run by test_room.py with
## TEST_ROOM (address) and TEST_ROLE (one or two). For pictures, run with a
## display, SHOTS=folder and SHOT_NAMES=street,sofa (few: drawing in software stalls the game).
var game
var role := OS.get_environment("TEST_ROLE")
var shots := OS.get_environment("SHOTS")
var other := ""
var talk: Array = []
var notices: Array = []


var step := "start"


func _initialize() -> void:
	go.call_deferred()
	# A script error only stops go(); do not leave the test waiting for its limit.
	create_timer(400 if shots else 110).timeout.connect(func() -> void: check(false, "stuck after: " + step))


func check(good: bool, what: String) -> void:
	step = what
	if good:
		print("ok   ", what)
	else:
		printerr("ERROR: failed: ", what, "   notices ", notices)
		quit(1)
		process_mode_stop()


func process_mode_stop() -> void:
	OS.kill(OS.get_process_id())   # nothing after a failed step makes sense


func until(test: Callable, what: String, seconds := 25.0, detail := Callable()) -> void:
	var end := Time.get_ticks_msec() + seconds * (4000 if shots else 1000)
	while not test.call():
		if Time.get_ticks_msec() > end:
			check(false, "timed out: " + what + (" (" + detail.call() + ")" if detail.is_valid() else ""))
			return
		await process_frame
	check(true, what)


func shot(name: String) -> void:
	if shots and name in OS.get_environment("SHOT_NAMES").split(","):
		for bubble: Dictionary in game.link.crowd._bubbles.values():
			bubble.until += 60000   # the first drawn frame takes longer than a bubble lasts
		RenderingServer.render_loop_enabled = true
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(shots.path_join(role + "-" + name + ".png"))
		RenderingServer.render_loop_enabled = false


func buttons() -> Dictionary:
	var found := {}
	for button: Button in game.sheet.root.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			found[button.text] = button
	return found


func press(title: String) -> void:
	await until(func() -> bool: return buttons().has(title) and not buttons()[title].disabled, "button " + title, 25.0,
		func() -> String: return "screen %s, buttons %s" % [game.screen, buttons().keys()])
	buttons()[title].pressed.emit()


func person():
	return game.link.crowd.people.get(other)


func worn_by(avatar: Node, id: String) -> bool:
	return avatar.find_children("Garment_" + id, "MeshInstance3D", true, false).size() > 0


func say(word: String) -> void:
	game.net.say(word)


func heard(word: String) -> void:
	await until(func() -> bool: return talk.any(func(line: Array) -> bool: return line[0] == other and line[1] == word), "heard " + word)


func own_person(one: bool) -> Dictionary:
	var made: Dictionary = {"face": "f4", "skin": 7, "eyes": "hazel", "hair": "braids", "tint": "Copper", "makeup": "red", "shape": "plus", "height": -3, "tune": [2, 0, -3, 1, 0, 5]} if one \
		else {"face": "m2", "skin": 1, "eyes": "blue", "hair": "swept", "tint": "Honey", "beard": "full", "shape": "slim", "height": 3, "tune": [0, 1, 0, -5, 0, 0]}
	return load("res://actor/person.gd").sanitize(made, "female" if one else "male")


## Being together: a hug, a refusal, a dance in step, a photo, a stroll, a party, a gift.
func social(one: bool) -> void:
	game.profile.model_id = "female" if one else "male"
	# Two people of their own from the creator, as different as they come.
	game.profile.person = own_person(one)
	game.profile.clothes = {"top": "white_tee", "bottom": "black_jeans", "shoes": "white_sneakers"} if one else {"top": "teal_tee", "bottom": "indigo_jeans", "shoes": "court_sneakers"}
	game._sync_avatar_model()
	game.profile.life.done["intro"] = true
	game.profile.stamps = ["Luma", "Café Sol"]
	game.command("play")
	game.player.position = Vector3(0, 0, 6) if one else Vector3(1.6, 0, 5)
	game.net.join(OS.get_environment("TEST_ROOM"), "Ira" if one else "Remy", true)
	await until(func() -> bool: return game.net.connected and game.net.look and game.net.peers.size() == 1, "joined")
	other = game.net.peers.keys()[0]
	await until(func() -> bool: return person() and person().avatar and person().dressed and person().look.model == ("male" if one else "female"), "the other is here")
	var seen: Dictionary = person().avatar.person
	check(JSON.stringify(seen) == JSON.stringify(own_person(not one)) and person().avatar._imported_person, "with their own face, hair and figure: %s" % [seen])
	check(worn_by(person().avatar, "teal_tee" if one else "white_tee"), "in clothes made for that body")
	game.net.set_card({"status": "dance", "badges": game.profile.stamps, "asks": "all"})
	await until(func() -> bool: return game.net.peers[other].card.status == "dance" and game.net.peers[other].card.badges.size() == 2, "status and badges")
	await create_timer(1.5).timeout

	# A question, a refusal, another question, a yes.
	if one:
		game.company._ask(other, "handshake")
		await until(func() -> bool: return notices.any(func(text: String) -> bool: return text.contains("not now")), "Remy says not now")
		check(not game.together.holds(), "and nothing happens")
	else:
		await until(func() -> bool: return game.company._card != null, "a question on screen")
		await shot("ask")
		game.company._reply(false)
	await together(one, "hug")
	await until(func() -> bool: return game.together._clock(game.together.mine) > game.together.mine.start + 1900, "in the middle of it")
	check(game.avatar._imported.active_role().begins_with("hug") and person().avatar._imported.active_role().begins_with("hug"), "both hug")
	check(absf(game.player.global_position.distance_to(person().root.global_position) - .5) < .06, "at the right distance")
	await shot("hug")
	await until(func() -> bool: return not game.together.holds(), "the hug ends by itself")
	check(game.screen == "game" and game.player.active and not person().held, "both are free again")

	await together(one, "dance_salsa")
	await until(func() -> bool: return game.together._clock(game.together.mine) > game.together.mine.start + 1500, "dancing")
	var mine: AnimationPlayer = game.avatar._imported._player
	var theirs: AnimationPlayer = person().avatar._imported._player
	var apart := 0.0
	for i in 30:
		await process_frame
		apart = maxf(apart, absf(wrapf(mine.current_animation_position - theirs.current_animation_position, -2, 2)))
	check(apart < .06, "in step, %.3f s apart" % apart)
	await shot("salsa")
	if one:
		await create_timer(.5).timeout
		game.together.stop()
	await until(func() -> bool: return not game.together.holds(), "one of them stops")

	await together(one, "pose_friends")
	await until(func() -> bool: return game.together._clock(game.together.mine) > game.together.mine.start + 600, "posing")
	if one:
		game.net.say_cheese()
	await until(func() -> bool: return game.together._shutter > 0.0, "the timer runs on both phones")
	await shot("pose")
	if not one:
		await until(func() -> bool: return game.together._shutter == 0.0, "click")
		await create_timer(.5).timeout
		game._play()
	if not shots.is_empty():     # the photo waits for a drawn frame
		RenderingServer.render_loop_enabled = true
		await until(func() -> bool: return game.together._shutter == 0.0 and game.sheet.visible, "the photo is taken")
		RenderingServer.render_loop_enabled = false
	await until(func() -> bool: return not game.together.holds(), "leaving the pose")

	# Hand in hand: Ira leads, Remy is taken along, and sees her walk beside him.
	await together(one, "hold_hands")
	await until(func() -> bool: return game.together._clock(game.together.mine) > game.together.mine.start + 300, "holding hands")
	var from: Vector3 = game.player.global_position
	if one:
		game.player._stick.axis = Vector2(0, -1)
	await until(func() -> bool: return from.distance_to(game.player.global_position) > 2.0, "walking together")
	check(absf(game.player.global_position.distance_to(person().root.global_position) - .62) < .15, "side by side, %.2f m" % game.player.global_position.distance_to(person().root.global_position))
	check(person().avatar._imported.active_role().begins_with("hands_walk"), "in step")
	check(game.player.camera.current, "seen by both")
	await shot("stroll")
	if one:
		await create_timer(1).timeout
		game.player._stick.axis = Vector2.ZERO
	else:
		await create_timer(3).timeout
		game.together.stop()
	await until(func() -> bool: return not game.together.holds(), "letting go")

	# Friends; then a party at Ira's.
	if one:
		await create_timer(.5).timeout
		game.net.about("befriend", other)
	else:
		await until(func() -> bool: return game.net.contacts.has(other), "a friend request")
		game.net.about("befriend", other)
	await until(func() -> bool: return game.net.contacts.get(other, {}).get("status") == "friend", "friends")
	if one:
		game.net.claim_bonus()
		await until(func() -> bool: return game.net.giftable == 100, "Credits to give")
		await shot_gift_list()
		game.net.give(other, "cap", 50)
		game.net.give(other, "cap", 50)
		await until(func() -> bool: return game.net.giftable == 50 and game.net.balance == 550, "one gift, paid once")
		game.command("online")
		game.social.show_tab("Places")
		game.social._open_part("party")
		await shot("party-plan")
		await press("Start the party")
		await until(func() -> bool: return game.home and game.net.room.party.get("title") == "house", "the party is on")
	else:
		await until(func() -> bool: return game.company._present != null, "a present")
		await shot("present")
		var unwrap: Button = game.company._present.find_children("*", "Button", true, false)[0]
		unwrap.pressed.emit()
		await until(func() -> bool: return game.company._present.find_children("*", "Button", true, false).size() == 3, "unwrapped")
		await shot("unwrapped")
		for button: Button in game.company._present.find_children("*", "Button", true, false):
			if button.text == "Put it on":
				button.pressed.emit()
		await until(func() -> bool: return game.net.look.wear.accessories.head == "cap", "and worn")
		await until(func() -> bool: return game.net.contacts[other].party == "house", "Ira's party is in the list")
		game.net.visit(other, true)
	await until(func() -> bool: return game.home and person() and person().dressed, "both at the party")
	await until(func() -> bool: return game.room.has_node("Party") and game.room.get_node("Party").mood == "lights", "with party light")
	await until(func() -> bool: return game.audio.music == "club", "and club music")
	if one:
		await create_timer(1).timeout
		await together(one, "dance_boogie")
	else:
		game.player.position = Vector3(1.5, 0, 3.5)
		await together(one, "dance_boogie")
	await until(func() -> bool: return game.together._clock(game.together.mine) > game.together.mine.start + 900, "dancing at the party")
	await shot("party")
	await create_timer(1).timeout
	if one:
		game.net.throw_party({})
		await until(func() -> bool: return not game.room.has_node("Party"), "the lights go out")
		await until(func() -> bool: return not game.net.contacts.has(other), "Remy has deleted his account", 30)
	else:
		await until(func() -> bool: return not game.room.has_node("Party"), "the party ends")
		game.together.stop()
		await until(func() -> bool: return not game.together.holds(), "the dance ends")
		game.command("online")
		game.social.show_tab("Profile")
		await shot("profile")
		game.social._open_part("account")
		await press("Copy my data")
		await until(func() -> bool: return FileAccess.get_file_as_string("user://Afterhours-my-data.json").contains("Remy"), "my data")
		await press("Delete account")
		await shot("delete")
		check(game.net.has_guest(OS.get_environment("TEST_ROOM")), "there is a guest key")
		game.sheet.root.find_children("*", "LineEdit", true, false)[0].text = "Remy"
		await press("Delete permanently")
		await until(func() -> bool: return not game.net.connected and not game.net.pending(), "signed out")
		check(not game.net.has_guest(OS.get_environment("TEST_ROOM")), "the key is gone too")
		check(game.district == "downtown", "back in the solo city")
	print("SMOKE PASS")
	quit()


func shot_gift_list() -> void:
	game.company.open_gifts(other)
	if not shots.is_empty() and DisplayServer.get_name() != "headless":
		RenderingServer.render_loop_enabled = true
		await until(func() -> bool: return not game.company._thumbs._busy, "pictures of the gifts", 60)
	await shot("gifts")
	game._play()


## Ira asks, Remy says yes.
func together(one: bool, kind: String) -> void:
	if one:
		await create_timer(.4).timeout
		game.company._ask(other, kind)
	else:
		await until(func() -> bool: return game.company._card != null, "asked for " + kind)
		game.company._reply(true)
	await until(func() -> bool: return game.together.holds() and game.together.mine.kind == kind, kind + " begins")


func go() -> void:
	var one := role == "one"
	# Software rendering takes seconds per frame: draw only while taking a picture.
	RenderingServer.render_loop_enabled = shots.is_empty()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.net.notice.connect(func(text: String) -> void: notices.append(text))
	game.net.chat_line.connect(func(id: String, _name: String, text: String) -> void: talk.append([id, text]))
	if OS.get_environment("TEST_PART") == "social":
		await social(one)
		return
	# The solo save owns clothes that the server has never heard of.
	game.profile.model_id = "female" if one else "male"
	game.profile.clothes = {"top": "biker_jacket", "bottom": ""} if one else {"top": "", "bottom": ""}
	game.profile.life.owned["biker_jacket"] = true
	if one:
		# Ira lives in the beach house, which Remy does not own.
		game.profile.life.owned.merge({"home_beach": true, "wall_sage": true, "floor_walnut": true, "armchair_rust": true})
		game.profile.homes = {"now": "beach", "beach": {"wall": "wall_sage", "floor": "floor_walnut",
			"items": [["sofa_cloud", 0, -5, 0], ["armchair_rust", 6, -2, 3], ["art_cafe", 4, 14, 2]]}}
	game.avatar.dress_studio(game.profile.clothes)
	game._sync_avatar_model()
	game.command("play")
	await until(func() -> bool: return game.locals.residents.people.size() > 3, "residents are about in solo play")
	game.play.start_delivery(7)
	if not one:
		game.player.position = Vector3(2, 0, 3)
		game.player.facing = PI * .8

	# Join through the panel, first without confirming the age.
	game.command("online")
	var fields: Array = game.sheet.root.find_children("*", "LineEdit", true, false)
	fields[0].text = "Ira" if one else "Remy"
	fields[1].text = OS.get_environment("TEST_ROOM")
	await shot("join")
	await press("Join")
	check(not game.net.pending(), "no connection without the age confirmation")
	await press("Tap to confirm: I am 16 or older")
	await press("Join")   # the delivery ends here and is settled, then solo progress rests
	var before: Dictionary = game.profile.life.pack().duplicate(true)
	check(not is_instance_valid(game.play.delivery) and game.locals.residents.people.is_empty(), "job ended, residents gone")
	await until(func() -> bool: return game.net.connected and game.net.look.get("model") == game.profile.model_id, "joined with the solo character")
	check(game.net.look.wear.garments.top == "", "clothes not owned online stay off")
	check(not worn_by(game.avatar, "biker_jacket"), "and the own character shows that")
	await until(func() -> bool: return game.net.peers.size() == 1, "one other player")
	other = game.net.peers.keys()[0]

	# Buy in the shop and wear it.
	await press("Shop")
	if one:
		await press("Clothes")
		game.net.buy("hoodie", 140)
		game.net.buy("hoodie", 140)
		await until(func() -> bool: return game.net.owned.has("hoodie"), "bought a hoodie online")
		game.net.buy("cargo_trousers", 150)
		await until(func() -> bool: return game.net.owned.has("cargo_trousers"), "bought trousers online")
		check(game.net.balance == 500 - 290, "each paid once")
		game.sheet.root.find_children("*", "ScrollContainer", true, false)
		game.social._wear("garments", "top", "hoodie")
		await until(func() -> bool: return game.net.look.wear.garments.top == "hoodie", "hoodie accepted")
		game.social._wear("garments", "bottom", "cargo_trousers")
		await until(func() -> bool: return worn_by(game.avatar, "cargo_trousers"), "both worn")
		if game.net.Protocol.palette("hoodie"):
			game.social._dye("hoodie")
			await until(func() -> bool: return game.net.look.colors.has("hoodie"), "in another colour")
	else:
		await press("Accessories")
		game.net.buy("cap", 50)
		await until(func() -> bool: return game.net.owned.has("cap"), "bought a cap online")
		await press("Wear")
		await until(func() -> bool: return game.net.look.wear.accessories.head == "cap", "cap accepted")
	await shot("shop")
	await press("Close")
	check(game.screen == "game" and game.player.camera.current, "back in the world")

	# See the other player's real character and clothes.
	await until(func() -> bool: return person() and person().avatar and person().dressed, "the other character is built")
	if one:
		await until(func() -> bool: return person().avatar.find_children("Worn_cap", "BoneAttachment3D", true, false).size() == 1, "Remy wears a cap")
		check(person().avatar.get_model() == "male" and person().name == "Remy", "Remy is the Studio man")
	else:
		await until(func() -> bool: return worn_by(person().avatar, "hoodie") and worn_by(person().avatar, "cargo_trousers"), "Ira wears her clothes")
		check(person().avatar.get_model() == "female" and person().name == "Ira", "Ira is the Studio woman")
		var colors: Array = game.net.Protocol.palette("hoodie")
		if colors:
			await until(func() -> bool: return person().avatar.dyes.get("hoodie") == colors[0], "in the colour she chose")
		check(not worn_by(person().avatar, "biker_jacket"), "but not the jacket she only owns solo")
	say("dressed")
	await heard("dressed")

	# Smooth running with steps that match the ground speed.
	if one:
		await until(func() -> bool: return person().action == "wave" and person().avatar._imported.active_role() == "wave", "Remy waves")
		say("saw you")
		await until(func() -> bool: return person().speed > 4.0, "Remy runs")
		await create_timer(.6).timeout
		var worst := 0.0
		var jump := 0.0
		var last: Vector3 = person().root.position
		var frames := 0
		var since := Time.get_ticks_usec()
		var end := Time.get_ticks_msec() + 900
		while Time.get_ticks_msec() < end:
			await process_frame
			var now := Time.get_ticks_usec()
			var seconds := (now - since) / 1e6
			var moved: float = person().root.position.distance_to(last)
			jump = maxf(jump, moved - 4.65 * 1.6 * seconds)
			worst = maxf(worst, absf(person().speed - 4.65))
			last = person().root.position
			since = now
			frames += 1
		print("run: speed error %.2f m/s, extra step %.3f m, %d frames" % [worst, jump, frames])
		if shots.is_empty():
			check(worst < .75 and jump < .25, "steady speed and no jumps")
			check(person().avatar._imported.active_role() == "run", "with the running animation")
		await shot("run")
	else:
		game.player.position = Vector3(0, 0, 6.4)   # where the circle begins
		game.command("wave")
		game.wave_time = 60
		await heard("saw you")
		game.action = ""
		await run_circles(3.5)

	if one:
		say("How was the run, Remy?")
	else:
		game.player.position = Vector3(1.4, 0, 2.6)
		game.player.facing = PI * .85
		game.player._orbit_yaw = PI * .85
		say("Nice hoodie!")
	await until(func() -> bool: return talk.any(func(line: Array) -> bool: return line[0] == other and line[1].length() > 9), "a sentence arrives")
	check(game.link.crowd._bubbles.has(other), "it shows above the head")
	await create_timer(1.0).timeout
	await shot("street")

	# A dropped connection comes back by itself, as the same player.
	if not one:
		game.net._peer.close()
		await until(func() -> bool: return not game.net.connected, "connection lost")
	else:
		await until(func() -> bool: return person() == null, "Remy's connection is lost")
	await until(func() -> bool: return game.net.connected and person() and person().dressed, "together again")
	say("back")
	await heard("back")

	# Solo Credits stand still, whatever happens here.
	game.command("shop")
	check(game.play.shop == null and game.social._tab == "Shop" and game.net.connected, "Shop opens the online shop")
	game._play()
	game.command("cafe")
	check(game.screen == "game" and game.play._offers().is_empty(), "no solo jobs online")
	check(game.profile.life.buy("cap") != "", "solo Credits cannot be spent online")
	game.profile.life.reward(500, 500)
	game.player.position = game.SPOTS["Café Sol"] if one else Vector3(1.4, 0, 2.6)
	await create_timer(.5).timeout
	check(game.profile.stamps.is_empty(), "no passport stamps online")
	game.player.position = Vector3(0, 0, 6) if one else Vector3(1.4, 0, 2.6)
	await create_timer(1.5).timeout

	# Emotes: a one-shot ends by itself, a loop goes on.
	if one:
		game.command("clap")
		var begun := Time.get_ticks_msec()
		await until(func() -> bool: return game.action == "", "the clap ends")
		check(absf(Time.get_ticks_msec() - begun - 3050) < 700, "after its own length")
		await heard("nice")
		game.command("sit_ground")
		await heard("cosy")
		game.command("dance_two_step")
		await heard("moves")
		game.action = ""
	else:
		await until(func() -> bool: return person().avatar._imported.active_role() == "clap", "Ira claps")
		var begun := Time.get_ticks_msec()
		await until(func() -> bool: return person().avatar._imported.active_role() == "idle", "and stops")
		check(absf(Time.get_ticks_msec() - begun - 3050) < 900, "after the same time")
		say("nice")
		await until(func() -> bool: return person().avatar._imported.active_role() == "sit_ground", "Ira sits on the ground")
		await create_timer(6).timeout
		check(person().action == "sit_ground", "and stays there")
		say("cosy")
		await until(func() -> bool: return person().avatar._imported.active_role() == "dance_two_step", "Ira dances")
		say("moves")

	# Friends, private messages, and a home that only opens when its owner says so.
	await press_social("People")
	if one:
		game.net.about("befriend", other)
	else:
		await press("Accept")
	await until(func() -> bool: return game.net.contacts.get(other, {}).get("status") == "friend", "friends")
	await shot("people")
	if not one:
		await press("Chat")
		await shot("chat")
	await create_timer(6).timeout   # the server allows four messages in eight seconds
	game.net.whisper(other, "Only for you")
	await until(func() -> bool: return game.net.threads.get(other, []).size() == 2, "private messages both ways")
	game._play()
	if one:
		game.command("home")
		await until(func() -> bool: return game.home and game.net.room.owner == game.net.id, "in my own home")
		check(game.room.home_id == "beach", "the beach house")
		await press_social("Places")
		await press("Friends")
		await until(func() -> bool: return game.net.home.get("access") == "friends", "open to friends")
		await shot("places")
		game._play()
		await until(func() -> bool: return person() != null and person().dressed, "Remy visits")
		game.command("quests")
		game._sit(0, 0)
		await heard("comfortable")
		game._play()
		game._edit()
		game.room.select(0)
		check(game.room.move_item(-1, 0), "moved the sofa")
		game._play()
		await heard("I saw that")
		game.net.about("remove", other)
		await until(func() -> bool: return person() == null, "Remy is sent out")
	else:
		var mine: Dictionary = game.profile.homes.duplicate(true)
		await until(func() -> bool: return game.net.contacts[other].home, "Ira's home is open")
		game.net.visit(other, true)
		await until(func() -> bool: return game.home and game.link.visiting == other, "visiting Ira")
		check(game.room.home_id == "beach" and game.room.wall_finish == "wall_sage" and game.room.floor_finish == "floor_walnut", "her beach house with her finishes")
		check(game.room.save_layout() == [["sofa_cloud", 0, -5, 0], ["armchair_rust", 6, -2, 3], ["art_cafe", 4, 14, 2]], "her furniture where she put it")
		check(not game.profile.life.owned.has("home_beach"), "which I still do not own")
		game.command("quests")
		check(not buttons().has("Decorate") and not buttons().has("My homes"), "a visitor cannot decorate")
		game._play()
		await until(func() -> bool: return person() and person().dressed and person().action == "sit", "Ira sits")
		var seat: Transform3D = game.room.global_transform * game.room.seat_transform(0, 0)
		await until(func() -> bool: return person().root.global_position.distance_to(seat.origin) < .06, "on her sofa")
		game.player.position = seat.origin * Vector3(1, 0, 1) + (-seat.basis.z) * 2.2 + Vector3(.6, 0, 0)
		await shot("sofa")
		game._sit(0, 0)
		check(game.screen == "game", "her seat is taken")
		say("comfortable")
		await until(func() -> bool: return game.room.save_layout()[0] == ["sofa_cloud", -1, -5, 0], "the sofa moves while I am here")
		await create_timer(8).timeout   # again the limit on messages
		say("I saw that")
		await until(func() -> bool: return game.district == "downtown" and game.link.visiting == "", "back in Downtown")
		game._save()
		check(game.profile.homes == mine, "my own home is untouched")
		await until(func() -> bool: return person() != null, "meet again")
	if one:
		game._travel("roof")
		await until(func() -> bool: return game.district == "roof" and game.net.room.place == "roof" and game.net.room.title == "Halcyon Roof", "up on Halcyon Roof")
		game.command("city")
		await until(func() -> bool: return game.district == "downtown" and person() != null, "meet again")
		await create_timer(2).timeout
		game.net.about("block", other)
		await until(func() -> bool: return game.net.blocked.has(other), "blocked")
	await until(func() -> bool: return game.net.peers.is_empty() and game.link.crowd.people.is_empty(), "nobody left to see", 40)

	# Back to solo: nothing leaked into the save, the solo look returns.
	game.net.leave()
	check(not game.net.connected and game.avatar.get_model() == game.profile.model_id, "solo again")
	check(worn_by(game.avatar, "biker_jacket") == one, "in the solo clothes")
	var after: Dictionary = game.profile.life.pack()
	for key: String in after:
		if after[key] != before[key]:
			print("changed ", key, ": ", before[key], " -> ", after[key])
	check(after == before, "solo Credits, items and counters unchanged")
	await until(func() -> bool: return game.locals.residents.people.size() > 3, "residents are back")
	print("SMOKE PASS")
	quit()


func press_social(tab: String) -> void:
	game.command("online")
	await press(tab if buttons().has(tab) else tab + " •")


func run_circles(seconds: float) -> void:
	var angle := 0.0
	var centre := Vector3(0, 0, 4)
	var last := Time.get_ticks_usec()
	var end := Time.get_ticks_msec() + seconds * 1000
	while Time.get_ticks_msec() < end:
		await process_frame
		var now := Time.get_ticks_usec()
		angle += (now - last) / 1e6 * 4.65 / 2.4
		last = now
		game.player.position = centre + Vector3(sin(angle), 0, cos(angle)) * 2.4
		game.player.facing = angle - PI / 2
