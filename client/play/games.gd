extends Node
## Everything that is played, alone or with a resident: starts a game, finds the place and
## the opponent, pays for it, keeps the best scores in profile.life, and clears up. One
## file for each game in this folder; what they share is in round.gd.
##
## Counters in life.stats: "g_<kind>" finished games, "g_<kind>_won", "g_<kind>_best",
## "g_with_<resident>", and for today "d_g_<kind>" and "d_g_paid".
signal began(kind: String, with: String)
signal over(kind: String, with: String, result: Dictionary)

const Kit := preload("res://ui/kit.gd")
const Balance := preload("res://game/balance.gd")
const Cast := preload("res://world/resident_cast.gd")
const Duets := preload("res://actor/duets.gd")
const Emotes := preload("res://actor/emotes.gd")
const Residents := preload("res://world/residents.gd")

## with: needs a resident. minutes: about how long. sport: nobody plays it worn out.
## motion: needs the Woman or the Man. room: free metres around the middle.
const KINDS := {
	"spar":{"title":"Sparring match","line":"A friendly bout on the mat. Strike, guard, dodge.","with":true,"minutes":2,"sport":true,"motion":true,"room":1.55,"mark":"glove"},
	"dance":{"title":"Dance battle","line":"Answer their moves on the beat, then lead with yours.","with":true,"minutes":2,"sport":true,"motion":true,"room":1.5,"mark":"dance","best":"%d"},
	"arm":{"title":"Arm wrestling","line":"Find the rhythm, push when they tire, hold on.","with":true,"minutes":1,"motion":true,"room":1.0,"mark":"arm"},
	"rps":{"title":"Rock, paper, scissors","line":"Quick, first to three. People have habits.","with":true,"minutes":1,"motion":true,"room":.75,"mark":"hand"},
	"race":{"title":"City race","line":"Through every gate before the other one.","with":true,"minutes":2,"sport":true,"roams":true,"ground":true,"mark":"race","best":"%.2f metres a second","unit":.01},
	"fish":{"title":"Fishing","line":"Five casts. Strike when the float goes under.","with":false,"minutes":3,"motion":true,"water":true,"mark":"fish","best":"%d points","extra":["Book","open_book"]},
	"hunt":{"title":"Treasure hunt","line":"Warm or cold? Three clues lead to a chest.","with":false,"minutes":3,"roams":true,"mark":"chest"},
	"fashion":{"title":"Fashion show","line":"A theme, your look, three judges who say why.","with":false,"minutes":1,"motion":true,"room":2.1,"mark":"dress","best":"%.1f of 30","unit":.1},
	"photo":{"title":"Photo of the day","line":"One subject a day. The picture is really checked.","with":false,"minutes":2,"roams":true,"daily":true,"mark":"photo"},
	"trivia":{"title":"City quiz","line":"Eight questions about the city and its people.","with":true,"minutes":2,"motion":true,"room":.8,"mark":"question","best":"%d points"},
	"four":{"title":"Four in a row","line":"Drop your discs. Four in a line wins.","with":true,"minutes":3,"motion":true,"room":.9,"mark":"board"},
	"snow":{"title":"Snowball fight","line":"Gather, aim, throw, and duck behind your wall.","with":true,"minutes":2,"sport":true,"motion":true,"snow":true,"room":2.6,"mark":"snow"}}
const SCRIPTS := {"spar":"res://play/spar.gd","dance":"res://play/dance.gd","arm":"res://play/arm.gd","rps":"res://play/rps.gd","race":"res://play/race.gd","fish":"res://play/fishing.gd","hunt":"res://play/hunt.gd",
	"fashion":"res://play/fashion.gd","photo":"res://play/snapshot.gd","trivia":"res://play/trivia.gd","four":"res://play/four.gd","snow":"res://play/snow.gd"}

var game
var now: Node                     # the game that is on
var _guests: Array[Node3D] = []   # who came only for this game
var _solid := []                  # cells of the residents' map that are taken meanwhile
var _last := {}                   # to play again
var _page := false


func _ready() -> void:
	# How the player walks and sits, chosen in the emote picker and kept as a number.
	for role: String in ["walk","sit"]:
		game.avatar.style(role,Emotes.ways(role)[clampi(int(game.profile.life.stats.get("way_"+role,0)),0,Emotes.ways(role).size()-1)])


func set_style(role: String, id: String) -> void:
	game.avatar.style(role,id)
	game.profile.life.stats["way_"+role] = Emotes.ways(role).find(id)
	game._save()


# ------------------------------------------------------------- what can be played

func busy() -> bool:
	return is_instance_valid(now)


## True while a game moves the player's character.
func holds() -> bool:
	return busy() and not now.over and (not now.roaming or now.get("holding") == true) and not now.people.is_empty()


func resident(id: String) -> Node3D:
	if is_instance_valid(game.locals.residents):
		for one in game.locals.residents.people:
			if one.person.id == id:
				return one
	return null


## Why this cannot be played now, for the player to read; "" when it can.
func why_not(kind: String, with := "") -> String:
	if not KINDS.has(kind):
		return "There is no such game"
	var item: Dictionary = KINDS[kind]
	if busy():
		return "Finish the game you are playing first"
	if game.net.connected or game.profile.life.paused:
		return "Games are part of solo play"
	if game.together.holds():
		return "Let go of each other first"
	if is_instance_valid(game.play.delivery):
		return "Deliver your parcels first"
	if item.get("motion",false) and game.avatar.get_model() not in Duets.MODELS:
		return "This needs the Woman or the Man, see the wardrobe"
	if item.has("snow") and not snowy():
		return "This needs a place with snow"
	if item.has("water") and water().is_empty():
		return "There is no water to fish in here"
	if item.has("ground") and not (is_instance_valid(game.locals.residents) and game.locals.residents.grid):
		return "This needs a street, not a living room"
	if item.get("daily",false) and int(game.profile.life.stats.get("d_g_"+kind,0)) > 0:
		return "Done for today. There is a new one tomorrow"
	if with:
		var who := Cast.find(with)
		if who.is_empty():
			return "Nobody knows this person"
		var one := resident(with)
		if one and item.get("sport",false) and tired(one):
			return "%s is worn out. Ask again later"%who.name
		if one and one.state == "rising":
			return "%s is just getting up"%who.name
	elif item.with and opponent(kind) == null and visitors().is_empty():
		return "Everybody here needs a rest"
	return ""


func available(kind: String, with := "") -> bool:
	return why_not(kind,with) == ""


func tired(one: Node3D) -> bool:
	return one.mind.needs.rest > .86


## The nearest resident who would like to play.
func opponent(kind: String) -> Node3D:
	var best: Node3D
	var least := INF
	if is_instance_valid(game.locals.residents):
		for one in game.locals.residents.people:
			if one.held or one.busy or one.state == "rising" or KINDS[kind].get("sport",false) and tired(one):
				continue
			var gap: float = one.global_position.distance_to(game.player.global_position)
			if gap < least:
				least = gap
				best = one
	return best


## Residents who are nowhere in this place and could come over.
func visitors() -> Array:
	var here := {}
	if is_instance_valid(game.locals.residents):
		for one in game.locals.residents.people:
			here[one.person.id] = true
	var result := []
	for place: String in Cast.PLACES:
		for person: Dictionary in Cast.PLACES[place]:
			if not here.has(person.id):
				result.append(person.id)
	return result


## How somebody plays follows from who they are (world/mind.gd NATURE).
static func temper(one: Node3D) -> String:
	var nature: Dictionary = one.mind.nature
	for thing: String in ["winning","sports","games","football","volleyball"]:
		if thing in nature.loves:
			return "competitive"
	return "lively" if nature.lively >= .6 else "calm"


## 0 easy, 1 even, 2 strong: their temper, and how often the player has won before.
func strength(kind: String, one: Node3D) -> int:
	var base: int = {"calm":0,"lively":1,"competitive":1}[temper(one)]
	return clampi(base+int(game.profile.life.stats.get("g_%s_won"%kind,0))/6,0,2)


func best(kind: String) -> int:
	return int(game.profile.life.stats.get("g_%s_best"%kind,0))


# ------------------------------------------------------------------------ places

## Places the world says are made for something: `const ANCHORS` of a district, either
## {kind: [place, ...]} or [{"kind": ..., "at": ..., "yaw": ...}, ...]. A place is a
## Vector3, a Transform3D or a dictionary with "at" (or "position") and "yaw".
func anchors(what: Array) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	if not is_instance_valid(game.room):
		return result
	var found: Variant = game.room.get_script().get_script_constant_map().get("ANCHORS")
	var rows := []
	if found is Dictionary:
		for key: Variant in found:
			if String(key) in what:
				rows.append_array(found[key] if found[key] is Array else [found[key]])
	elif found is Array:
		rows = found.filter(func(row): return row is Dictionary and String(row.get("kind",row.get("tag",row.get("for","")))) in what)
	for row: Variant in rows:
		if row is Transform3D:
			result.append(row)
		elif row is Vector3:
			result.append(Transform3D(Basis.IDENTITY,row))
		elif row is Dictionary and row.get("at",row.get("position")) is Vector3:
			result.append(Transform3D(Basis(Vector3.UP,float(row.get("yaw",0.0))),row.get("at",row.get("position"))))
	return result


## Water to fish in, seen from where one stands: -Z looks at it. Old places say it here.
const WATER := {"downtown":[[Vector3(-13.15,0,7.4),PI/2],[Vector3(-13.15,0,1.6),PI/2],[Vector3(-13.15,0,-5.0),PI/2]],
	"coast":[[Vector3(3.4,0,-33.25),0.0],[Vector3(0,0,-33.25),0.0],[Vector3(-3.4,0,-33.25),0.0]]}
## A railing 1.04 m high to lean on.
const RAILS := {"downtown":[[Vector3(-13.27,0,4.6),PI/2],[Vector3(-13.27,0,-1.6),PI/2],[Vector3(5.4,0,11.27),PI],[Vector3(-7.0,0,11.27),PI]]}

func water() -> Array[Transform3D]:
	return _told(WATER,["water","fish","fishing"])

func rails() -> Array[Transform3D]:
	return _told(RAILS,["rail","railing"])

func _told(own: Dictionary, what: Array) -> Array[Transform3D]:
	var result := anchors(what)
	for row: Array in own.get(game.district,[]):
		result.append(Transform3D(Basis(Vector3.UP,row[1]),row[0]))
	return result


var snow_everywhere := false      # only tests set this

## What the place offers the player right here, for the buttons at the lower edge:
## [[command, words], ...], see play.gd.
func offers() -> Array:
	var result := []
	if busy() or game.net.connected or game.action == "lean_rail":
		return result
	var at: Vector3 = game.player.global_position
	for spot in water():
		if Vector2(spot.origin.x-at.x,spot.origin.z-at.z).length() < 1.7 and available("fish"):
			result.append(["game:fish","Fish here"])
			break
	if _rail_near().size() and game.avatar.get_model() in Duets.MODELS:
		result.append(["lean","Lean on the railing"])
	return result


func _rail_near() -> Array:
	var at: Vector3 = game.player.global_position
	for spot in rails():
		# A railing is long: anywhere within a few steps along it will do.
		var off: Vector3 = spot.basis.inverse()*(at-spot.origin)
		if absf(off.x) < 2.4 and absf(off.z) < 1.3 and free_at(spot*Vector3(clampf(off.x,-2.0,2.0),0,.12)):
			return [spot*Vector3(clampf(off.x,-2.0,2.0),0,0),spot.basis.get_euler().y]
	return []


func _lean() -> void:
	var place := _rail_near()
	if place.is_empty() or game.screen != "game":
		return
	game.player.velocity = Vector3.ZERO
	game.player.global_position = Vector3(place[0].x,game.player.global_position.y,place[0].z)
	game.player.facing = place[1]
	# Beside them, where the camera has room; over the water there is none.
	game.player._orbit_yaw = place[1]+PI*.42
	game.player._boom.rotation.y = game.player._orbit_yaw
	game.action = "lean_rail"
	game.wave_time = INF


func snowy() -> bool:
	return snow_everywhere or is_instance_valid(game.room) and (not anchors(["snow"]).is_empty() or game.room.get("snowy") == true or game.room.get_script().get_script_constant_map().has("SNOW"))


func free_at(at: Vector3, radius := .24) -> bool:
	return game.together.room_at(at)


## An open place with this much room around it: where the world has one, or near the player.
func open_place(radius: float, what := ["open","mat","play","spar"]) -> Array:
	var start := Vector3(game.player.global_position.x,0,game.player.global_position.z)
	var tries: Array[Vector3] = []
	for spot in anchors(what):
		if spot.origin.distance_to(start) < 14.0:
			tries.append(spot.origin)
	tries.sort_custom(func(a,b): return a.distance_squared_to(start) < b.distance_squared_to(start))
	tries.append(start)
	for reach: float in [.8,1.6,2.4,3.4,4.6,6.0,8.0,10.0]:
		for k in 12:
			tries.append(start+Vector3(sin(k*TAU/12),0,cos(k*TAU/12))*reach)
	for size: float in [radius,radius*.78]:
		for at in tries:
			if _roomy(at,size):
				return [Transform3D(Basis(Vector3.UP,_heading(at,size)),at)]
	return []


func _roomy(at: Vector3, radius: float) -> bool:
	if not free_at(at):
		return false
	for k in 8:
		var way := Vector3(sin(k*TAU/8),0,cos(k*TAU/8))
		if not free_at(at+way*radius) or radius > 1.0 and not free_at(at+way*radius*.55):
			return false
	return true


## The two stand across the longest free line, so that the camera has room beside them.
func _heading(at: Vector3, radius: float) -> float:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var best_ := -INF
	var result := 0.0
	for k in 8:
		var angle := k*TAU/8
		var side := Vector3(cos(angle),0,-sin(angle))     # to the right of somebody heading there
		var from := at+Vector3.UP*1.3
		var ray := PhysicsRayQueryParameters3D.create(from,from+side*5.0,1,[game.player.get_rid()])
		var hit := space.intersect_ray(ray)
		var free: float = (hit.position-from).length() if hit else 5.0
		# Rather not turned right round from where the player looked before.
		free -= absf(angle_difference(game.player.facing,angle))*.25
		if free > best_:
			best_ = free
			result = angle
	return result


## Residents walk around the place while the game lasts.
func _cordon(at: Vector3, radius: float) -> void:
	_open_again()
	var crowd = game.locals.residents
	if not is_instance_valid(crowd) or not crowd.grid:
		return
	var cell: float = crowd.CELL
	var steps := ceili(radius/cell)
	for x in range(-steps,steps+1):
		for z in range(-steps,steps+1):
			var spot := at+Vector3(x*cell,0,z*cell)
			if spot.distance_to(at) > radius:
				continue
			var id: Vector2i = crowd._cell(spot)
			if crowd.grid.is_in_boundsv(id) and not crowd.grid.is_point_solid(id):
				crowd.grid.set_point_solid(id,true)
				_solid.append([crowd.grid,id])


func _open_again() -> void:
	for row: Array in _solid:
		if row[0]:
			row[0].set_point_solid(row[1],false)
	_solid.clear()


# ----------------------------------------------------------------- start and stop

func start(kind: String, with := "") -> bool:
	var reason := why_not(kind,with)
	if reason:
		game.sheet.flash(reason)
		return false
	var item: Dictionary = KINDS[kind]
	if game.screen != "game":
		game._play()
	game.locals._end()             # whoever was in a talk is free to play
	var one: Node3D
	if item.with or with:
		one = resident(with) if with else opponent(kind)
		if one == null:
			one = invite(with if with else visitors().pick_random())
	var place := []
	if item.has("room"):
		place = open_place(item.room)
		if place.is_empty():
			_send_home()
			game.sheet.flash("There is not enough room here")
			return false
	_last = {"kind":kind,"with":with}
	now = load(SCRIPTS[kind]).new()
	now.setup(game,self,kind,one)
	if not place.is_empty():
		now.centre = place[0]
		_cordon(place[0].origin,item.room+.35)
	now.finished.connect(_over)
	if not now.roaming:
		game._pause("playing")
	add_child(now)
	if is_instance_valid(now) and not now.over:
		began.emit(kind,now.with)
	return true


## Somebody from elsewhere in the city comes over for the game.
func invite(id: String) -> Node3D:
	var one := Residents.Resident.new()
	add_child(one)
	one.setup(Cast.find(id))
	one.mind.setup(Cast.find(id),0)
	one.global_position = game.player.global_position
	_guests.append(one)
	return one


func _send_home() -> void:
	for one in _guests:
		if is_instance_valid(one):
			remove_child(one)
			one.queue_free()
	_guests.clear()


func again() -> void:
	start(_last.kind,_last.with)


## Ends the game without a result: travel, an online room, a closed app. Nothing is lost.
func stop() -> void:
	if busy() and not now.over:
		now.leave()


func lost_rival() -> void:
	if busy() and not now.over:
		game.sheet.flash("The other one had to go")
		now.leave()


func _over(result: Dictionary) -> void:
	var played := now
	game.play.progress.roll()
	var kind: String = played.kind
	var with: String = played.with
	var roaming: bool = played.roaming
	var again_with: Variant = played.rival
	played.close(result.get("back",true))
	now = null
	_open_again()
	if is_instance_valid(again_with) and result.done:
		var mind = again_with.mind
		mind.needs.rest = minf(1.0,mind.needs.rest+(.13 if KINDS[kind].get("sport",false) else .03))
		mind.needs.company = maxf(0.0,mind.needs.company-.3)
		if result.won != null:
			mind.mood = clampf(mind.mood+(.05 if result.won else .15),-1.0,1.0)
	played.queue_free()
	_send_home()
	result["pay"] = _pay(kind,with,result) if result.done else Vector2i.ZERO
	if result.done:
		game._save()
	if roaming and game.screen != "game" and result.done:
		game._play()
	if result.done and not result.get("quiet",false):
		_show(kind,with,result)
	elif not roaming and game.screen == "playing":
		game._play()
	over.emit(kind,with,result)


## Pay falls with every game of one kind on one day and stops; so does the sum of all.
func _pay(kind: String, with: String, result: Dictionary) -> Vector2i:
	var life = game.profile.life
	if life.paused:
		return Vector2i.ZERO
	var worth: Array = Balance.GAMES[kind]
	var share: float = clampf(result.get("worth",1.0 if result.won == true else .45 if result.won == null else .3),0.0,1.0)
	var fade: float = Balance.GAME_FADE[mini(int(life.stats.get("d_g_"+kind,0)),Balance.GAME_FADE.size()-1)]
	var pay := Vector2i(roundi(worth[0]*share*fade),roundi(worth[1]*share*fade))
	pay.x = mini(pay.x,maxi(0,Balance.GAME_DAY-int(life.stats.get("d_g_paid",0))))
	life.count("d_g_"+kind)
	life.count("g_"+kind)
	if result.won == true:
		life.count("g_%s_won"%kind)
	if with:
		life.count("g_with_"+with)
	result["record"] = false
	var score := int(result.score)
	if score > 0:
		var before := best(kind)
		var low: bool = KINDS[kind].get("low",false)
		if before == 0 or (score < before if low else score > before):
			life.stats["g_%s_best"%kind] = score
			result["record"] = before > 0
	game.play.did("game")
	if result.won == true:
		game.play.did("game_won")
	if pay != Vector2i.ZERO:
		life.count("d_g_paid",pay.x)
		life.count("earned",pay.x)
		life.reward(pay.x,pay.y)
	return pay


func _show(kind: String, with: String, result: Dictionary) -> void:
	var seen: bool = game.stage.is_current() and not KINDS[kind].get("roams",false)
	game._pause("result")
	if seen:
		game.stage.make_current()     # the picture stays where the game ended
	game.avatar.position = Vector3.ZERO
	game.avatar.visible = true
	var sheet = game.sheet
	var other: String = Cast.find(with).get("name","") if with else ""
	var title: String = result.title
	if title == "":
		title = "You win" if result.won == true else ("%s wins"%other if result.won == false and other else ("Not this time" if result.won == false else "A draw"))
	sheet.open(title)
	if result.has("stars"):
		sheet.column.add_child(Kit.Stars.new(result.stars,40))
	for line: String in result.lines:
		var text: Label = sheet.label(line,18)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 430
	if result.get("record",false):
		sheet.label("New personal best",20,Kit.LIME)
	var row = sheet.row()
	row.add_child(Kit.Coin.new(28))
	Kit.text(row,"+%d"%result.pay.x,28,Kit.GOLD,true)
	Kit.text(row,"    +%d XP"%result.pay.y,22,Kit.LIME,true)
	if result.pay == Vector2i.ZERO:
		sheet.label("No more pay for this today. Playing on is for fun.",16,Kit.CORAL)
	elif int(game.profile.life.stats.get("d_g_"+kind,0)) > 2:
		sheet.label("The first two games of each kind pay in full every day.",16,Kit.MUTED)
	var buttons = sheet.row()
	sheet.button(buttons,"Again",func() -> void:
		game._play()
		again())
	sheet.button(buttons,"Games",func() -> void: open_page())
	sheet.button(buttons,"Done",game._play,true)


# ------------------------------------------------------------------- from main.gd

## True when the command was about games: "games" is the page, "game:<kind>" starts one.
func command(id: String) -> bool:
	if id == "games":
		open_page()
		return true
	if id == "lean":
		_lean()
		return true
	if id.begins_with("game:"):
		var parts := id.split(":")
		start(parts[1],parts[2] if parts.size() > 2 else "")
		return true
	return false


## The phone's back button.
func back() -> bool:
	if game.screen == "book":
		open_page()
		return true
	if busy() and (game.screen == "playing" or now.roaming and game.screen == "game" and now.get("quits_on_back") != false):
		now.leave()
		return true
	return false


## main._play() is the way back to the world from anywhere.
func leave_screen() -> void:
	_drop_book()
	if busy() and not now.over and not now.roaming and game.screen == "playing":
		game.screen = "game"
		now.leave()


## A picture was taken with the camera of the city (main.gd _photo).
func snapped() -> void:
	if busy() and now.has_method("snapped"):
		now.snapped()


func clear() -> void:
	if busy() and now.get("travels") == true and not game.net.connected:
		now.left()              # a hunt goes on in the next place
		return
	stop()
	_open_again()
	_send_home()


var _book: CanvasLayer

func _drop_book() -> void:
	if is_instance_valid(_book): _book.queue_free()
	_book = null

func open_book() -> void:
	game._pause("book")
	_book = load("res://play/book.gd").new()
	add_child(_book)
	_book.open(game.profile.life)
	_book.closed.connect(open_page)


## Every game with its line, best result and a button.
func open_page() -> void:
	_drop_book()
	game._pause("games")
	load("res://play/page.gd").open(self)
