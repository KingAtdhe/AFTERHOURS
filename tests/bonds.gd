extends SceneTree
## Love, rivals, gifts, favours and dates (game/bonds.gd): who says no and why, what
## counts, that a whole evening can be played and left, and that damaged saves are safe.
const Bonds := preload("res://game/bonds.gd")
const Mind := preload("res://world/mind.gd")
const Talk := preload("res://world/talk.gd")
const Cast := preload("res://world/resident_cast.gd")
const Profile := preload("res://profile.gd")
var game
var bonds
var bad := false
var hearts := 0

func _initialize() -> void:
	_run.call_deferred()

func check(good: bool, what: String) -> bool:
	if not good:
		bad = true
		push_error(what)
	return good

func _run() -> void:
	_lists()
	_saves()
	Mind.forget_everything()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	bonds = game.bonds
	bonds.date_over.connect(func(_id: String, n: int) -> void: hearts = n)
	game.profile.bonds = Bonds.clean(null)
	game.profile.life.stats.clear()
	game.profile.life.credits = 500
	game._travel("downtown")
	game._play()
	await _settle()
	_refusals()
	_gifts()
	_favours()
	_rivals()
	await _pages()
	await _evening("mara","roof",false)
	await _evening("theo","park",true)
	_couple()
	await _party()
	game.free()
	Mind.forget_everything()
	# The tests after this one start with a new save.
	for file: String in DirAccess.get_files_at("user://"):
		if file.begins_with(Profile.FILE.get_file().get_basename()):
			DirAccess.remove_absolute(ProjectSettings.globalize_path("user://"+file))
	if bad:
		quit(1)
		return
	print("BONDS PASS")
	quit()

func _settle() -> void:
	for k in 900:
		await process_frame
		var crowd = game.locals.residents
		if is_instance_valid(crowd) and crowd.grid and crowd.is_physics_processing():
			return
	check(false,"Residents never came out")

func _lists() -> void:
	for id: String in Mind.NATURE:
		var loves: Array = Mind.NATURE[id].loves
		check(Bonds.GIFTS.values().any(func(item): return loves.any(func(love): return love in item.tags)),"Nothing one can give would delight "+id)
	for favour: Dictionary in Bonds.FAVOURS:
		check(favour.n > 0 and favour.ask.length() > 20 and favour.done.length() > 20,"A favour without words")
	for spot: Dictionary in Bonds.PLACES:
		check(spot.say.length() > 20 and spot.tags.size() > 3,"Nothing to say at "+spot.title)
		if spot.at is String:
			var made: GDScript = load(preload("res://world/places.gd").LIST[spot.place].scene)
			check(made.get_script_constant_map().ANCHORS.has(spot.at),"No such spot: "+spot.title)

func _saves() -> void:
	for broken: Variant in [null,7,"x",[],{"with":7},{"with":{"mara":3}},{"partner":"mara"},{"partner":5,"with":{"nobody":{"love":3}}},{"with":{"mara":{"love":INF,"rival":"x","fav":99,"who":"nobody","last":4}}}]:
		var kept := Bonds.clean(broken)
		check(kept.partner == "" and kept["with"].values().all(func(one): return one.love == 0 and one.fav == -1),"Believes a damaged save: "+str(broken))
	var good := Bonds.clean({"partner":"theo","since":5.0,"with":{"theo":{"love":70.0,"rival":3.0,"dates":2.0,"fav":-1.0}}})
	check(good.partner == "theo" and good.since == 5 and good["with"].theo.love == 70 and good["with"].theo.dates == 2,"Forgets a good save")

func _refusals() -> void:
	check(bonds.no_date("mara") != "","Goes out with a stranger")
	game.profile.life.stats["friend_mara"] = 5
	game.profile.life.stats["friend_tomas"] = 30
	check(bonds.no_date("mara") == "","A friend says no: "+bonds.no_date("mara"))
	check(bonds.no_date("tomas").contains("married"),"Tomas goes on dates")
	check(bonds.no_couple("mara") != "","A couple without an evening together")
	bonds.with("mara").rival = 60
	check(bonds.no_date("mara").contains("peace"),"A date in the middle of a war")
	var world: Dictionary = {"hour":20.0,"level":1}
	var mind := Mind.new()
	mind.setup(Cast.find("mara"),3)
	for row: Array in [["would you go on a date with me?","date"],["I challenge you","challenge"],["I have a present for you","gift"],["do you need anything?","favour"],["will you be my girlfriend","couple"]]:
		check(Talk.answer(mind,row[0],world).do == row[1],"Does not understand: "+row[0])
	check(Talk.answer(mind,"let's make peace",world).get("peace",false),"No peace")
	check(Talk.answer(mind,"you are stupid",world).get("rude",false),"Does not mind")
	check(Talk.answer(mind,"I had a fight with my sister",world).do == "","Takes trouble at home for a challenge")
	bonds.make_peace("mara")
	bonds.make_peace("mara")
	check(bonds.with("mara").rival < Bonds.WAR,"Peace changes nothing")

func _gifts() -> void:
	var before: int = game.profile.life.credits
	var result: Dictionary = bonds.give("mara","mug")
	check(result.how == "loved" and game.profile.life.credits == before-25 and bonds.with("mara").love >= 5,"The right present is not loved: "+str(result))
	check(bonds.give("mara","novel").how == "refused" and game.profile.life.credits == before-25,"Two presents a day, or paid for nothing")
	game.profile.life.credits = 3
	check(bonds.give("theo","record").how == "poor" and game.profile.life.credits == 3,"Gives what cannot be paid")
	game.profile.life.credits = 500

func _favours() -> void:
	check(bonds.ask_favour("lena") == "" and not bonds.favour("lena").is_empty(),"No favour to do")
	check(bonds.finish_favour("lena") == "","Thanks for nothing")
	var now: Dictionary = bonds.favour("lena")
	check(not now.words.contains("{"),"A name is missing: "+now.words)
	game.profile.life.count(bonds._key(bonds.with("lena")),now.n)
	var before: int = game.profile.life.credits
	check(bonds.finish_favour("lena") != "" and game.profile.life.credits == before+35,"A favour without thanks")
	check(bonds.ask_favour("lena") != "","Endless favours")

func _rivals() -> void:
	var before: int = bonds.with("kofi").rival
	bonds._played("race","kofi",{"won":true,"done":true})
	check(bonds.with("kofi").rival > before,"Losing leaves no mark")
	bonds._played("race","kofi",{"won":true,"done":false})
	check(bonds.with("kofi").rival == before+5,"A race that was left counts")

func _pages() -> void:
	for open: Callable in [bonds.open_with,bonds.open_date,bonds.open_challenge,bonds.open_gifts,bonds.open_favour,bonds.person_page]:
		open.call("theo")
		await process_frame
		check(game.screen == "bonds" and game.sheet.root.find_children("*","Button",true,false).size() > 0,"An empty page")
		game._back()
		await process_frame
		check(game.screen == "game","The back button does not lead back")
	game.play.tab = "People"
	game.command("quests")
	await process_frame
	check(_find("Mara") != null,"The journal knows nobody")
	game._play()

func _find(words: String) -> Button:
	for button: Button in game.sheet.root.find_children("*","Button",true,false):
		if not button.is_queued_for_deletion() and (button.text == words or button.find_children("*","Label",true,false).any(func(label): return label.text == words)):
			return button
	return null

func _press_first(skip: Array) -> bool:
	for button: Button in game.sheet.root.find_children("*","Button",true,false):
		if not button.is_queued_for_deletion() and button.text not in skip and button.is_visible_in_tree():
			button.pressed.emit()
			return true
	return false

## A whole evening, or one that is left in the middle.
func _evening(id: String, place: String, early: bool) -> void:
	game.profile.life.stats["friend_"+id] = 5
	bonds.with(id).rival = 0
	var spot: String = Bonds.PLACES.filter(func(one): return one.place == place)[0].id
	var love: int = bonds.with(id).love
	hearts = 0
	bonds.go(id,spot)
	for k in 1500:
		await process_frame
		if bonds.on_date():
			break
	if not check(bonds.on_date() and game.district == place and game.screen == "date","The evening with %s never begins (%s, %s)"%[id,game.district,game.screen]):
		return
	var one: Node3D = bonds._date.one
	var gap: float = one.global_position.distance_to(Vector3(game.player.global_position.x,0,game.player.global_position.z))
	check(gap > .8 and gap < 1.9,"They stand %.1f m apart"%gap)
	if early:
		game._back()
		await process_frame
		await process_frame
		check(not bonds.on_date() and game.screen == "game" and not one.busy,"An evening cannot be left")
		return
	for k in 60*70:
		await process_frame
		if not bonds.on_date():
			break
		if game.screen == "date" and k%30 == 0:
			_press_first(["I have to go","Stay together a while"])
	check(not bonds.on_date() and hearts > 0,"The evening never ends")
	check(bonds.with(id).love > love and bonds.with(id).dates == 1 and not one.busy and not one.held,"The evening left nothing behind")
	check(bonds.no_date(id) != "","Two evenings on one day")
	check(game.screen == "game" and game.player.active,"The player cannot walk away")

func _party() -> void:
	game._travel("home")
	game._play()
	for k in 30: await process_frame
	bonds.open_invites()
	await process_frame
	check(_find("Theo") != null and _find("Open the door") == null,"No friends to invite")
	bonds._list_of = ["theo","mara"]
	bonds._let_them_in()
	check(game.party.on,"The party does not begin: "+game.sheet.toast.text)
	for k in 60*50: await process_frame
	var before: int = game.locals.points("theo")
	game.party.finish()
	await process_frame
	check(game.locals.points("theo") > before,"A party makes no friends")

func _couple() -> void:
	bonds.with("theo").love = 60
	bonds.with("theo").dates = 2
	check(bonds.no_couple("theo") == "","Never says yes")
	bonds.become("theo")
	check(bonds.partner() == "theo" and bonds.title("theo") == "Your partner","Not a couple")
	check(bonds.no_date("mara").contains("Theo"),"Goes out with somebody who is taken")
	var again := Profile.new()
	again.restore()
	check(again.bonds.partner == "theo" and again.bonds["with"].mara.dates == 1,"Love is not saved")
	bonds.part()
	check(bonds.partner() == "" and bonds.with("theo").love <= 15,"Cannot part")
