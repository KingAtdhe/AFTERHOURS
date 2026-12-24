extends SceneTree
## Plays every game of client/play through by itself: won, lost, left early, and with the
## other one gone. Checks what is paid, that nobody can farm it, that travelling and the
## back button end or keep a game as promised, and that nothing stays behind.
const Bout := preload("res://play/bout.gd")
const Fish := preload("res://play/fish.gd")
const Profile := preload("res://profile.gd")
const Taste := preload("res://play/taste.gd")
const Trivia := preload("res://play/trivia.gd")
const Four := preload("res://play/four.gd")
const Snapshot := preload("res://play/snapshot.gd")
const Balance := preload("res://game/balance.gd")
const Mind := preload("res://world/mind.gd")
var game
var games
var last := {}
var bad := false
const STEP := 1.0/30

func _initialize() -> void:
	_run.call_deferred()

func check(good: bool, what: String) -> bool:
	if not good:
		bad = true
		push_error(what)
	return good

func _run() -> void:
	_rules()
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	games = game.games
	games.over.connect(func(kind: String, with: String, result: Dictionary) -> void: last = {"kind":kind,"with":with,"result":result})
	game.profile.model_id = "female"
	game.profile.person = game.profile.Person.Looks.person("w_bella")
	game.avatar.person = game.profile.person
	game.avatar.set_model("female")
	game._travel("downtown")
	await _settle()
	await _played()
	await _left()
	await _limits()
	await _places()
	await _page()
	game.free()
	if bad:
		quit(1)
		return
	print("GAMES PASS")
	quit()

## The place is ready when residents walk about on their map.
func _settle() -> void:
	for k in 700:
		await process_frame
		var crowd = game.locals.residents
		if is_instance_valid(crowd) and crowd.grid and crowd.is_physics_processing():
			return
	check(false,"Residents never came out")

# ------------------------------------------------------------------------ rules

func _rules() -> void:
	# Sparring: a stronger mind wins more often, bouts end, and every answer has its use.
	var won := [0,0]
	for k in 40:
		var bout := Bout.new()
		var a := Bout.Mind.new()
		var b := Bout.Mind.new()
		a.setup(bout,0,2,"competitive",k*2+1)
		b.setup(bout,1,0,"calm",k*2+2)
		bout.fight()
		var seconds := 0.0
		while bout.phase != "done" and seconds < 400.0:
			seconds += STEP
			a.advance(STEP)
			b.advance(STEP)
			bout.advance(STEP)
			if bout.phase == "down": bout.next()
		check(bout.phase == "done","A bout does not end")
		if bout.winner >= 0: won[bout.winner] += 1
	check(won[0] >= 32,"Strength does not show in sparring: %d : %d"%won)
	print("sparring, strong against weak: %d : %d"%won)
	var bout := Bout.new()
	bout.fight()
	bout.heavy(1)
	while bout.sides[1].time < .55: bout.advance(.01)
	bout.dodge(0)
	while bout.sides[1].state == "heavy" and not bout.sides[1].landed: bout.advance(.01)
	check(bout.sides[0].balance == 100.0 and bout.sides[1].state == "open","A dodge does not work")
	bout = Bout.new()
	bout.fight()
	bout.strike(1)
	while bout.sides[1].time < .15: bout.advance(.01)
	bout.guard(0,true)
	for k in 20: bout.advance(.01)
	check(bout.sides[1].state == "open" and bout.perfect == 1,"The guard at the last moment does not work")
	# Fish: everything can be caught somewhere, and there is always something.
	var seen := {}
	for where: String in ["river","sea","ice"]:
		for part: String in ["morning","day","evening","night"]:
			var there := Fish.about(where,part)
			check(there.size() >= 7,"Hardly anything bites in %s, %s"%[where,part])
			for id: String in there: seen[id] = true
	check(seen.size() == Fish.ITEMS.size() and Fish.ITEMS.size() >= 40,"Some fish can never be caught")
	var titles := {}
	for id: String in Fish.ITEMS:
		var item: Dictionary = Fish.ITEMS[id]
		check(id.length() <= 32 and not titles.has(item.title) and item.size[0] < item.size[1],"A fish is written wrongly: "+id)
		titles[item.title] = true
	# The quiz: four different answers, and the right one among them.
	var dice := RandomNumberGenerator.new()
	for k in 30:
		dice.seed = k
		var questions := Trivia.make(dice,8)
		check(questions.size() == 8,"Not enough questions")
		for row: Array in questions:
			var different := {}
			for answer: String in row[1]: different[answer] = true
			check(different.size() == row[1].size() and row[1].size() == 4 and row[2] in range(4),"A question is broken: "+str(row))
	# Four in a row: finds the win, stops the loss.
	var board := PackedInt32Array()
	board.resize(42)
	for column in 3: board[column] = 2
	check(Four.search(board.duplicate(),2,1)[1] == 3,"Misses four in a row")
	check(Four.search(board.duplicate(),1,2)[1] == 3,"Does not stop four in a row")
	var began := Time.get_ticks_msec()
	board.fill(0)
	Four.search(board,2,5)
	print("five moves ahead: %d ms"%(Time.get_ticks_msec()-began))
	# Judges only speak of what is there.
	var mixed := Profile.new()
	mixed.person = {"face":"w_bella","outfit":"o_lena","legs":"o_noor","bottom":"Red"}
	mixed.worn = {}
	var named: Array = Taste.pieces(mixed,"").map(func(one): return [one.title,one.colour,one.id])
	check(named[0][0] == "hoodie" and named[1] == ["trousers","red","o_noor"],"The trousers of another outfit are not named: %s"%[named])
	for theme: String in Taste.THEMES:
		for who: String in Taste.OUTFITS:
			var other := Profile.new()
			other.person = {"face":"w_bella","outfit":"o_"+who,"top":"Red"}
			other.worn = {}
			var worn: Array = Taste.pieces(other,"")
			check(not worn.is_empty() and worn[0].colour == "red","The outfit of %s has no words"%who)
			for id: String in ["ines","rafael","salome"]:
				var verdict := Taste.judge(theme,worn,Mind.NATURE[id],"calm","stance",false,[])
				check(verdict.score in range(1,11) and verdict.why != "" and not "%" in verdict.why,"A judge is speechless")
	check(Taste.colour(Color("151517")) == "black" and Taste.colour(Color("f0f0ee")) == "white" and Taste.colour(Color("7c2426")) == "red" and Taste.colour(Color("4a78b0")) == "blue" and Taste.colour(Color("1a5232")) == "green","Colours have the wrong names")
	for task: Array in Snapshot.TASKS:
		for condition: String in task[2]: check(Snapshot.words(condition) != condition,"A photo condition has no words: "+condition)

# ------------------------------------------------------------------------ playing

func _solid() -> int:
	var grid: AStarGrid2D = game.locals.residents.grid
	var count := 0
	for x in grid.region.size.x:
		for y in grid.region.size.y: count += int(grid.is_point_solid(Vector2i(x,y)))
	return count

## Plays until the game is over: {} when it never ends. leave_at: seconds until "Leave".
func _through(kind: String, skill: float, leave_at := INF, with := "") -> Dictionary:
	last = {}
	if game.screen != "game": game._play()
	if not games.start(kind,with):
		check(false,"%s does not start: %s"%[kind,game.sheet.toast.text])
		return {}
	var seconds := 0.0
	while games.busy() and not games.now.over and seconds < 420.0:
		seconds += STEP
		games.now.tick(STEP)
		if games.busy() and not games.now.over:
			games.now.demo(STEP,skill)
		if seconds >= leave_at and games.busy() and not games.now.over:
			game._back()
		if games.busy() and games.now.roaming and int(seconds*30)%6 == 0: await process_frame
	if not check(not games.busy(),"%s never ends"%kind):
		games.stop()
		return {}
	if last: last["seconds"] = seconds
	return last

func _clean(kind: String, solid: int) -> void:
	game._play()
	await process_frame
	await process_frame
	check(game.screen == "game" and game.player.active,"%s: the player cannot walk afterwards"%kind)
	check(game.player.camera.is_current(),"%s: the camera stays behind"%kind)
	check(games.get_child_count() == 0,"%s leaves things in the scene"%kind)
	for one in game.locals.residents.people:
		check(not one.held and not one.busy,"%s: %s is not let go"%[kind,one.person.name])
		check(one.find_children("Held","BoneAttachment3D",true,false).is_empty(),"%s: %s still holds something"%[kind,one.person.name])
	check(game.avatar.find_children("Held","BoneAttachment3D",true,false).is_empty(),"%s: the player still holds something"%kind)
	check(_solid() == solid,"%s: the ground stays closed"%kind)
	check(game.hud._game.visible and game.play._dock_layer.visible,"%s: the buttons stay hidden"%kind)
	check(game.player.position.y > -1.0 and game.player.position.length() < 60.0,"%s: the player is lost"%kind)

const WINS := {"spar":1.0,"dance":1.0,"arm":1.0,"rps":1.0,"race":1.0,"fish":1.0,"fashion":1.0,"trivia":1.0,"four":1.0,"snow":1.0}
const LOSES := {"spar":0.0,"dance":0.0,"arm":0.0,"rps":0.0,"race":0.0,"fish":0.0,"trivia":0.0,"four":0.0,"snow":0.0}

func _played() -> void:
	var life = game.profile.life
	games.snow_everywhere = true
	var solid := _solid()
	for kind: String in WINS:
		_rested()
		life.stats.erase("d_g_paid")
		var before: int = life.credits
		var end: Dictionary = await _through(kind,WINS[kind])
		if not end: continue
		var result: Dictionary = end.result
		var sure: bool = kind in ["rps","race","trivia","arm","snow"]
		if sure: check(result.won == true,"%s cannot be won"%kind)
		check(result.done and result.has("score"),"%s has no proper result"%kind)
		check(life.credits-before == result.pay.x and result.pay.x <= Balance.GAMES[kind][0],"%s pays wrongly"%kind)
		if result.won == true: check(result.pay.x > 0 and int(life.stats.get("g_%s_won"%kind,0)) >= 1,"%s: winning counts for nothing"%kind)
		check(game.screen == "result","%s shows no result"%kind)
		print("%s: %s in %d s, %d points, +%d"%[kind,{true:"won",false:"lost",null:"draw"}[result.won],roundi(end.seconds),result.score,result.pay.x])
		await _clean(kind,solid)
	for kind: String in LOSES:
		_rested()
		life.stats.erase("d_g_paid")
		life.stats.erase("d_g_"+kind)
		var end: Dictionary = await _through(kind,LOSES[kind])
		if not end: continue
		if kind != "dance": check(end.result.won == false,"%s cannot be lost"%kind)
		check(end.result.pay.x < Balance.GAMES[kind][0]*.6,"%s: losing pays like winning"%kind)
		print("%s without playing: %s in %d s, +%d"%[kind,{true:"won",false:"lost",null:"draw"}[end.result.won],roundi(end.seconds),end.result.pay.x])
		await _clean(kind,solid)

## Nobody is worn out in this test, except where it asks for that.
func _rested() -> void:
	for one in game.locals.residents.people: one.mind.needs.rest = .2

func _left() -> void:
	var life = game.profile.life
	var solid := _solid()
	var credits: int = life.credits
	for kind: String in WINS:
		_rested()
		var played := int(life.stats.get("g_"+kind,0))
		var end: Dictionary = await _through(kind,.6,2.5)
		check(end and not end.result.done and end.result.won == null,"%s: leaving is not leaving"%kind)
		check(int(life.stats.get("g_"+kind,0)) == played and life.credits == credits,"%s: leaving costs or pays something"%kind)
		await _clean(kind+" left",solid)
	# The other one disappears.
	_rested()
	games.start("rps",game.locals.residents.people[0].person.id)
	var gone = game.locals.residents.people[0]
	check(games.now.rival == gone,"The asked person does not play")
	game.locals.residents.people.erase(gone)
	gone.free()
	await process_frame
	await process_frame
	check(not games.busy() and last.result.done == false and game.screen == "game","A game goes on without the other one")
	# Worn out people say no to sport, and only to that.
	var tired = game.locals.residents.people[0]
	tired.mind.needs.rest = .95
	check(not games.available("spar",tired.person.id) and games.available("rps",tired.person.id),"Tired people fight")
	tired.mind.needs.rest = .2
	# Somebody from another district comes over for the game and leaves again.
	check(games.start("rps","celeste") and games.now.rival.person.id == "celeste","Nobody comes over")
	check(not games.start("spar"),"Two games at once")
	games.stop()
	await _clean("guest",_solid())
	# The menu and travelling end a seated game.
	games.start("four")
	game.command("menu")
	await process_frame
	check(not games.busy(),"A game goes on behind the menu")
	game._play()

func _limits() -> void:
	var life = game.profile.life
	for key: String in life.stats.keys():
		if key.begins_with("d_g"): life.stats.erase(key)
	var before: int = life.credits
	var level: int = life.level()
	var pays := []
	for k in 9:
		_rested()
		pays.append((await _through("rps",1.0)).result.pay.x)
	check(pays[0] >= pays[3] and pays[8] == 0,"The same game pays for ever: "+str(pays))
	game._play()
	# All kinds together, far more than anybody plays.
	for kind: String in Balance.GAMES:
		for k in 6: games._pay(kind,"",{"won":true,"score":0,"done":true})
	var gifts := 0             # reaching a level gives something of its own
	for k in range(level+1,life.level()+1): gifts += Balance.LEVEL_GIFT*k
	check(life.credits-before-gifts <= Balance.GAME_DAY,"Games pay %d a day"%(life.credits-before-gifts))
	print("a whole day of games pays %d"%(life.credits-before-gifts))
	check(int(life.stats.get("d_g_paid",0)) <= Balance.GAME_DAY,"The daily sum is counted wrongly")
	# Online nothing is played.
	life.paused = true
	check(not games.available("spar"),"Games run online")
	life.paused = false

func _places() -> void:
	var life = game.profile.life
	# The photo really looks: at the fountain, and away from it.
	game.player.position = Vector3(0,0,6)
	game.player._orbit_yaw = 0.0
	game.player._boom.rotation.y = 0.0
	life.stats.erase("d_g_photo")
	games.start("photo")
	var on = games.now
	on.task = ["Test","downtown",["see:fountain"]]
	for k in 5: await physics_frame
	check(on.holds_true("see:fountain"),"The fountain is not seen")
	check(not on.holds_true("see:club") or not on.holds_true("see:cart"),"Everything is seen at once")
	game.player._orbit_yaw = PI
	game.player._boom.rotation.y = PI
	for k in 5: await physics_frame
	check(not on.holds_true("see:fountain"),"The fountain is seen from behind")
	on.snapped()
	check(games.busy(),"A wrong picture counts")
	game.action = "wave"
	check(on.holds_true("me:wave") and not on.holds_true("me:dance"),"What the player does is not seen")
	game.player._orbit_yaw = 0.0
	game.player._boom.rotation.y = 0.0
	for k in 5: await physics_frame
	on.snapped()
	check(not games.busy() and last.kind == "photo" and last.result.won,"The right picture does not count")
	check(not games.available("photo"),"The photo of the day pays twice")
	game._play()
	# The hunt goes on in other places, after leaving, and ends with the chest.
	for key: String in ["d_g_hunt","d_g_paid"]: life.stats.erase(key)
	var moved := {}
	games.start("hunt")
	var seconds := 0.0
	var paused := false
	while games.busy() and seconds < 300.0:
		moved[game.district] = true
		seconds += STEP
		games.now.tick(STEP)
		if not games.busy(): break
		games.now.demo(STEP,1.0)
		if games.now.step_ == 1 and not paused:
			paused = true
			var at: int = life.stats.hunt_step
			games.now.leave()
			check(not games.busy() and not last.result.done,"The hunt cannot be left")
			game._save()
			check(games.start("hunt") and games.now.step_ == at,"The hunt starts over after leaving")
		await process_frame
		if not is_instance_valid(game.locals.residents) or not game.locals.residents.grid: await _settle()
	check(not games.busy() and last.kind == "hunt" and last.result.won,"The hunt has no end")
	check(moved.size() == 3 and not life.stats.has("hunt_seed"),"The hunt stays in one place")
	print("hunt through %s in %d s"%[", ".join(moved.keys()),roundi(seconds)])
	game._play()
	await process_frame
	check(games.get_child_count() == 0,"The hunt leaves something behind")
	# At home there is no crowd and little room: quiet games find a visitor.
	game._travel("home")
	for k in 6: await physics_frame
	check(games.start("rps"),"Nobody visits at home: "+game.sheet.toast.text)
	games.stop()
	check(not games.available("fish") and not games.available("race"),"A race in the living room")
	game._travel("coast")
	await _settle()
	check(games.start("fish"),"No fishing at the coast")
	game._travel("roof")
	check(not games.busy(),"Fishing goes on after travelling")
	await _settle()
	games.snow_everywhere = false
	check(not games.available("snow"),"Snowballs without snow")
	for kind: String in ["spar","dance","arm"]:
		_rested()
		check(games.start(kind),"%s finds no room on the roof"%kind)
		games.stop()

func _page() -> void:
	game._play()
	game.command("games")
	await process_frame
	check(game.screen == "games","The games page does not open")
	var buttons: Array = game.sheet.root.find_children("Play","Button",true,false)
	check(buttons.size() == games.KINDS.size() and buttons.all(func(button): return button.size.y >= 56),"The page is incomplete")
	game._back()
	check(game.screen == "game","Back does not close the page")
	games.open_book()
	await process_frame
	check(games._book.find_children("*","GridContainer",true,false)[0].get_child_count() == Fish.ITEMS.size(),"The book is incomplete")
	game._back()
	game._back()
	await process_frame
	check(game.screen == "game" and games.get_child_count() == 0,"The book stays open")
	game.command("game:rps")
	check(games.busy() and games.now.kind == "rps","game:rps does not start it")
	games.stop()
