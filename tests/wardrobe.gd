extends SceneTree
## The dressing room: trying on, colours, buying, favourites, saved looks and giving back.
const Profile = preload("res://profile.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var profile: RefCounted = game.profile
	game.command("wardrobe")
	var closet: CanvasLayer = game.closet
	profile.life.credits = 600
	if not closet or closet._model != "female" or closet.tabs().size() != 11:
		return _fail("The dressing room did not open")
	for tab: String in closet.tabs():
		closet.open_tab(tab)
		if closet._page.get_child_count() < 1 or closet._bar.get_child_count() < 1:
			return _fail("Nothing to choose under "+tab)
	# Another person: tried on, given back, bought, worn.
	closet.open_tab("people")
	closet.choose_person("w_yuna")
	if game.avatar.person.face != "w_yuna" or profile.person.face == "w_yuna" or profile.life.owns("w_yuna"):
		return _fail("Trying on a person went wrong")
	closet.closed.emit()
	await process_frame
	if game.closet or game.screen != "game" or game.avatar.person.face != "w_bella":
		return _fail("A person that was only tried on stays")
	game.command("wardrobe")
	closet = game.closet
	closet.choose_person("w_yuna")
	closet.buy_picked()
	if not profile.life.owns("w_yuna") or profile.person.face != "w_yuna" or profile.life.credits != 450:
		return _fail("Buying a person went wrong")
	if not closet.owns("o_yuna") or closet.owns("o_lena"):
		return _fail("The clothes of a bought person are hers, others are not")
	# Colours are free and kept at once; nonsense is not.
	closet.open_tab("hair")
	closet.choose("Copper","hair")
	closet.choose("Honey","skin")
	closet.choose("Mud","eyes")
	closet.choose("soft","build")
	if profile.person.hair != "Copper" or profile.person.skin != "Honey" or profile.person.eyes != "" or profile.person.build != "soft":
		return _fail("Colours are not kept: %s"%[profile.person])
	# An outfit of somebody else, in another colour, before and after paying.
	closet.open_tab("outfit")
	closet.choose_outfit("o_lena")
	closet.choose("Red","top")
	if game.avatar.person.outfit != "o_lena" or game.avatar.person.hair != "Copper" or profile.person.outfit != "" or profile.person.top != "":
		return _fail("Trying on is mixed up with owning")
	if game.avatar.find_children("Clothes","MeshInstance3D",true,false).size() != 1:
		return _fail("The other clothes are not on the body")
	closet.save_look()
	if not profile.looks.is_empty():
		return _fail("A look with an unpaid outfit was saved")
	closet.open_tab("outfit")
	closet.buy_picked()
	if profile.person.outfit != "o_lena" or profile.person.top != "Red" or profile.life.credits != 370:
		return _fail("Buying an outfit did not work: %s %d"%[profile.person,profile.life.credits])
	# Trousers of somebody else under what hangs over the waist; only paid ones stay.
	closet.open_tab("legs")
	closet.choose_legs("o_noor")
	if game.avatar.person.legs != "o_noor" or profile.person.legs != "" or closet.unpaid() != ["o_noor"]:
		return _fail("Trying on trousers went wrong")
	closet.choose_legs("o_bella")
	closet.choose("Red","bottom")
	if profile.person.legs != "o_bella" or profile.person.bottom != "Red" or game.avatar.find_children("Legs","MeshInstance3D",true,false).size() != 1:
		return _fail("Her own jeans are not under the hoodie: %s"%[profile.person])
	closet.choose_outfit("")
	if profile.person.legs != "" or game.avatar.find_children("Legs","MeshInstance3D",true,false).size() != 0:
		return _fail("The trousers stay under clothes that they do not fit")
	closet.choose_outfit("o_lena")
	closet.choose("Red","top")
	# Too high a level leaves everything as it was.
	closet.choose_outfit("o_celeste")
	closet.buy_picked()
	if profile.life.owns("o_celeste") or profile.life.credits != 370 or profile.person.outfit != "o_lena":
		return _fail("The level gate does not hold")
	closet.choose_outfit("o_lena")
	closet.open_tab("looks")
	closet.save_look()
	if profile.looks.size() != 1 or profile.looks[0].person.outfit != "o_lena" or profile.looks[0].person.hair != "Copper":
		return _fail("The look was not saved")
	# Extras: only what this head can wear, and only paid things stay.
	closet.open_tab("extras")
	closet._slot = "head"
	closet.choose_extra("cap")
	if game.avatar.find_children("Worn_cap","BoneAttachment3D",true,false).size() != 1 or profile.worn.head != "":
		return _fail("Trying on a hat went wrong")
	# Changing to a man and back through the saved look.
	closet.choose_person("w_dante")
	if closet._model != "male" or profile.model_id != "male" or profile.person.outfit != "" or profile.worn.head != "":
		return _fail("Changing to a man went wrong: %s"%[profile.person])
	closet.wear_look(0)
	if game.avatar.get_model() != "female" or game.avatar.person.outfit != "o_lena" or profile.person.face != "w_yuna":
		return _fail("The saved look was not put on")
	for i in 8:
		closet.save_look()
	if profile.looks.size() != 6:
		return _fail("Too many looks")
	closet.wear_look(0)
	closet.delete_look()
	if profile.looks.size() != 5:
		return _fail("The look was not deleted")
	closet.favour("o_mara")
	closet.favour("w_kai")
	closet.favour("w_kai")
	closet.open_tab("outfit")
	closet._shelf = "liked"
	closet._show_page()
	if profile.favourites != ["o_mara"] or closet._cards.size() != 1:
		return _fail("Favourites are not kept")
	# Random: always valid, always one's own.
	for i in 25:
		closet.random()
		if not closet.unpaid().is_empty() or closet.Person.sanitize(closet._person,closet._model) != closet._person or profile.person != closet._person:
			return _fail("A random person is not one's own: %s"%[closet._person])
	# Dragging turns the character.
	var before: float = game.turn
	for event in [_move(80,true),_move(90,false)]:
		closet._drag(event)
	if absf(game.turn-before-80*.011) > .001:
		return _fail("Dragging does not turn the character")
	closet.open_tab("extras")
	closet._slot = "back"
	closet.choose_extra("backpack")
	closet.closed.emit()
	await process_frame
	if game.closet or game.screen != "game" or game.avatar.worn.back != "" or profile.worn.back != "":
		return _fail("Leaving kept an unpaid item")
	# What was saved comes back.
	game._save()
	var again := Profile.new()
	again.restore()
	if again.person != profile.person or again.model_id != profile.model_id or again.looks.size() != 5 or again.favourites != ["o_mara"]:
		return _fail("The save lost something")
	# The first start offers the same room, and Start leads to the menu.
	game._welcome()
	if not game.closet or not game.closet.first:
		return _fail("No welcome")
	game.closet.closed.emit()
	await process_frame
	if game.closet or game.screen != "menu":
		return _fail("The welcome does not lead to the menu")
	# Money back is told once.
	profile.refunded = 140
	game._refund()
	if profile.refunded != 0 or not game.sheet.root.visible:
		return _fail("Nobody hears of the refund")
	game.free()
	for path in [Profile.FILE,Profile.FILE+".old"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Wardrobe passed")
	quit()

func _move(x: float, down: bool) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(x,0)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	return event

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
