extends SceneTree
## The wardrobe screen: trying on, colours, buying, outfits and giving back.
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
	if not closet or closet._model != "female" or closet.tabs().size() != 11 or not closet.tabs().has("ears"):
		return _fail("The wardrobe did not open for the woman")
	for tab: String in closet.tabs():
		closet.open_tab(tab)
		if closet._grid.get_child_count() < 1:
			return _fail("Nothing to choose under "+tab)
	# Trying on shows an item but does not give it.
	closet.open_tab("top")
	closet._pick("oxford_shirt")
	closet._dye("oxford_shirt","Sky")
	if game.avatar.clothes.top != "oxford_shirt" or profile.clothes.top != "" or profile.dyes.has("oxford_shirt"):
		return _fail("Trying on is mixed up with owning")
	closet.open_tab("looks")
	closet._save_look()
	if not profile.looks.is_empty():
		return _fail("An outfit with an unpaid item was saved")
	# Too expensive or too high a level leaves everything as it was.
	closet.open_tab("top")
	closet._pick("blazer")
	closet._buy()
	if profile.life.owns("blazer") or profile.life.credits != 600:
		return _fail("The level gate does not hold")
	closet._pick("oxford_shirt")
	closet._buy()
	if profile.clothes.top != "oxford_shirt" or profile.dyes.get("oxford_shirt","") != "Sky" or profile.life.credits != 490:
		return _fail("Buying did not work: %s %s %d"%[profile.clothes,profile.dyes,profile.life.credits])
	closet.open_tab("hair")
	closet._dye("hair","Copper")
	closet.open_tab("looks")
	closet._save_look()
	if profile.looks.size() != 1 or profile.looks[0].dyes != {"oxford_shirt":"Sky","hair":"Copper"}:
		return _fail("The outfit was not saved")
	closet.open_tab("back")
	closet._pick("backpack")
	closet.model_wanted.emit("male")
	if game.closet != closet or closet._model != "male" or game.avatar.worn.back != "":
		return _fail("Changing character kept an unpaid item")
	closet.open_tab("top")
	closet._pick("")
	closet.open_tab("looks")
	closet._wear_look(0)
	if game.avatar.get_model() != "female" or game.avatar.clothes.top != "oxford_shirt" or profile.clothes.top != "oxford_shirt":
		return _fail("The saved outfit was not put on")
	for i in 8:
		closet._save_look()
	if profile.looks.size() != 6:
		return _fail("Too many outfits")
	closet._look = 0
	closet._delete_look()
	# Dragging turns the character.
	var before: float = game.turn
	for event in [_press(true),_move(80),_press(false),_move(90)]:
		closet._drag(event)
	if absf(game.turn-before-80*.011) > .001:
		return _fail("Dragging does not turn the character")
	closet.open_tab("head")
	closet._pick("cap")
	closet.closed.emit()
	await process_frame
	if game.closet or game.screen != "game" or game.avatar.worn.head != "" or profile.worn.head != "":
		return _fail("Leaving kept an unpaid item")
	# The editable avatar keeps its own editor and shares the accessories.
	game.command("wardrobe")
	game.closet.model_wanted.emit("")
	if game.closet or game.sheet.column.get_child_count() < 6:
		return _fail("The editable avatar lost its editor")
	game._change("style",1)
	game._open_closet()
	if game.closet.tabs().size() != 6:
		return _fail("The editable avatar should be offered accessories only")
	game.closet._choose_model("")
	if game.closet or not game.sheet.root.visible:
		return _fail("There is no way back to the editor")
	game._play()
	game.free()
	for path in [Profile.FILE,Profile.FILE+".old"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Wardrobe passed")
	quit()

func _press(down: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	return event

func _move(x: float) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(x,0)
	return event

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
