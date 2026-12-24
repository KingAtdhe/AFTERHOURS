extends Node
## Animals that live with the player: adopting, care, trust, tricks, the ball, and
## company at home and in every place outdoors. main.gd owns one (`pets`) and calls
## enter() after each trip. Bodies and motions are in pet_body.gd, the pages in ui/pets.gd.
##
## Nothing here can go wrong: trust only grows, a pet is never ill, hungry or hurt, and
## nobody is told off for staying away.
signal petted(kind: String, trust: int)
signal arrived(kind: String)          ## the pet has come into a place
signal changed                        ## adopted, renamed, dyed, more trusting

const Body := preload("res://world/pet_body.gd")
const Kit := preload("res://ui/kit.gd")
const KINDS := {
	"cat":{"title":"Cat","price":320,"line":"Comes when it wants to. Naps on the best chair.","call":"meow","glad":"purr","walk":.62,"run":5.0,"far":5.0,
		"coats":{"":["Silver tabby",""],"orange":["Marmalade","d08a4a"],"black":["Black","2c2a2e"],"cream":["Cream","ead9bd"],"brown":["Chocolate","6f4e3a"],"blue":["Smoke blue","7f8a9b"]}},
	"dog":{"title":"Dog","price":380,"line":"Goes everywhere with you and brings back every ball.","call":"bark","glad":"pant","walk":1.0,"run":5.4,"far":9.0,
		"coats":{"":["Golden",""],"black":["Black","302d2e"],"brown":["Chestnut","7a4427"],"cream":["Cream","e6cfa6"],"grey":["Silver grey","9a9c9f"],"red":["Fox red","b5592a"]}},
	"rabbit":{"title":"Rabbit","price":260,"line":"Hops through the flat and stands up to look around.","call":"cloth","glad":"cloth","walk":.75,"run":4.6,"far":3.6,
		"coats":{"":["Wild brown",""],"white":["White","f1ece4"],"black":["Black","37322f"],"grey":["Dove grey","9aa0a8"],"cinnamon":["Cinnamon","c98a55"]}},
	"ferret":{"title":"Ferret","price":340,"level":2,"line":"A curious ribbon of fur that steals socks and chuckles.","call":"dook","glad":"dook","walk":.8,"run":4.6,"far":4.5,
		"coats":{"":["Sable",""],"champagne":["Champagne","d2a77e"],"silver":["Silver","b3b0ad"],"dark":["Dark","5b463b"],"white":["White","eee7da"]}},
	"tortoise":{"title":"Tortoise","price":300,"level":2,"line":"Never in a hurry. Loves the warm place by the window.","call":"crunch","glad":"crunch","walk":.17,"run":.30,"far":1.1,
		"coats":{"":["Honey shell",""],"olive":["Olive shell","7c7a45"],"dark":["Dark shell","5a4433"],"red":["Rust shell","9a5536"]}}}
const COLLARS := {"":["No collar",""],"red":["Red","b3302a"],"blue":["Blue","3f6592"],"green":["Green","2f6a4c"],"yellow":["Yellow","e5b23f"],"pink":["Pink","d98aa0"],"black":["Black","28272d"],"lime":["Lime","d5ff61"]}
## [points of trust, what the pet is by then].
const BONDS := [[0,"Getting to know you"],[15,"Curious about you"],[40,"A friend"],[80,"A good friend"],[140,"Inseparable"]]
## Tricks: [trust needed, title, pose]. Not every animal does every one.
const TRICKS := {"sit":[8,"Sit","sit"],"lie":[20,"Lie down","lie"],"reach":[40,"Give a paw","reach"],"belly":[80,"Roll over","belly"],"play":[30,"Play bow","play"]}
const NOT := {"tortoise":["belly","play","reach","sit"],"rabbit":["play","belly"],"ferret":[]}
const NAMES := {"cat":["Miso","Pepper","Luna","Fig","Olive"],"dog":["Biscuit","Bruno","Maple","Otis","Honey"],"rabbit":["Clover","Hazel","Thistle","Nutmeg"],"ferret":["Noodle","Pixel","Bandit","Socks"],"tortoise":["Pebble","Sheldrake","Moss","Ambrose"]}
const MAX_PETS := 5
const CELL := .2

var game
var body: Body                        ## the pet that is about, or null
var entry := {}                       ## its line in profile.pet
var mode := "free"
var _map: AStarGrid2D
var _stood := ""                      ## the layout _map was made for
var _path := PackedVector3Array()
var _pace := 0.0
var _goal := Vector3.INF
var _then: Callable
var _left := 2.0                      ## seconds until the next idea
var _trail: Array[Vector3] = []
var _walked := 0.0
var _height := 0.0                    ## what it lies or sits on
var _jump := {}
var _ball := {}
var _bar: PanelContainer
var _bar_left := 0.0
var _layer := CanvasLayer.new()
var _press := Vector2.INF
var _press_time := 0
var _rubbed := 0.0
var _heart := 0.0
var _bowl: Node3D
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_layer.layer = 8
	add_child(_layer)

# ---- owning -------------------------------------------------------------------

## A save reduced to what this game knows. Trust, names and colours are all it holds.
static func sanitize(value: Variant) -> Dictionary:
	var result := {"now":0,"mine":[]}
	if not value is Dictionary or not value.get("mine") is Array:
		return result
	for one: Variant in value.mine.slice(0,MAX_PETS):
		if not one is Dictionary or not one.get("kind") is String or not KINDS.has(one.kind):
			continue
		var clean := {"kind":one.kind,"name":clean_name(one.get("name"),KINDS[one.kind].title),"coat":"","collar":"","trust":0,"with":one.get("with") is bool and one.with,"day":"","today":{}}
		if one.get("coat") is String and KINDS[one.kind].coats.has(one.coat):
			clean.coat = one.coat
		if one.get("collar") is String and COLLARS.has(one.collar):
			clean.collar = one.collar
		if typeof(one.get("trust")) in [TYPE_INT,TYPE_FLOAT] and is_finite(one.trust):
			clean.trust = clampi(int(one.trust),0,999)
		if one.get("day") is String and one.day.length() == 10 and one.get("today") is Dictionary:
			clean.day = one.day
			for key: String in ["stroke","fed","ball","walk"]:
				if typeof(one.today.get(key)) in [TYPE_INT,TYPE_FLOAT] and is_finite(one.today[key]):
					clean.today[key] = clampi(int(one.today[key]),0,999)
		result.mine.append(clean)
	if typeof(value.get("now")) in [TYPE_INT,TYPE_FLOAT] and is_finite(value.now):
		result.now = clampi(int(value.now),0,maxi(result.mine.size()-1,0))
	return result

static func clean_name(value: Variant, otherwise := "") -> String:
	var text: String = value if value is String else ""
	var kept := ""
	for letter in text.strip_edges():
		if letter.to_lower() != letter.to_upper() or letter in " -'":
			kept += letter
	kept = kept.strip_edges().left(14)
	return kept if kept else otherwise

func mine() -> Array:
	return game.profile.pet.mine

func has_pet() -> bool:
	return not mine().is_empty()

func price(kind: String) -> int:
	return 0 if not has_pet() else int(KINDS[kind].price)

## The first animal is free. Returns why not, or "".
func adopt(kind: String, title := "") -> String:
	var life = game.profile.life
	if life.paused:
		return "Adopt a pet when you are back in your own city"
	if mine().size() >= MAX_PETS:
		return "Five pets are a full house"
	if life.level() < int(KINDS[kind].get("level",1)):
		return "Opens at level %d"%KINDS[kind].level
	if life.credits < price(kind):
		return "You need %d more Credits"%(price(kind)-life.credits)
	life.credits -= price(kind)
	life.count("pets_adopted")
	mine().append({"kind":kind,"name":clean_name(title,(NAMES[kind] as Array).pick_random()),"coat":"","collar":"","trust":0,"with":true,"day":"","today":{}})
	choose(mine().size()-1)
	return ""

## Which of the pets is about; the others are at home, asleep out of sight.
func choose(index: int) -> void:
	game.profile.pet.now = clampi(index,0,maxi(mine().size()-1,0))
	changed.emit()
	enter(game.district,game.room)
	game._save()

func bond(one := entry) -> Array:
	var result: Array = BONDS[0]
	for step: Array in BONDS:
		if one.get("trust",0) >= step[0]:
			result = step
	return result

func tricks(one := entry) -> Array:
	return TRICKS.keys().filter(func(id: String) -> bool: return id not in NOT.get(one.kind,[]) and one.trust >= TRICKS[id][0])

## Trust grows by small things, a little every day; it never goes down.
func _please(what: String, gain: int, most: int) -> void:
	var day := Time.get_date_string_from_system()
	if entry.day != day:
		entry.day = day
		entry.today = {}
	var before: String = bond()[1]
	if int(entry.today.get(what,0)) < most:
		entry.trust = mini(int(entry.trust)+gain,999)
	entry.today[what] = int(entry.today.get(what,0))+1
	game.profile.life.count("pet_"+what)
	if bond()[1] != before:
		_say("%s: %s"%[entry.name,bond()[1].to_lower()])
		game.audio.play("confirm")
	changed.emit()

func _say(words: String) -> void:
	game.sheet.flash(words)

func _sound(id: String, db := -4.0) -> void:
	if body and body.is_inside_tree():
		game.audio.play(id,body.global_position,db)

# ---- coming into a place ------------------------------------------------------------

func enter(district: String, room: Node3D) -> void:
	_leave()
	if not has_pet() or game.profile.life.paused or game.net.connected or room.has_meta("visited"):
		return
	entry = mine()[game.profile.pet.now]
	var home := district == "home"
	if not home and not entry.with:
		return
	body = Body.new()
	room.add_child(body)
	body.setup(entry.kind)
	show_look()
	_trail.clear()
	_stood = ""
	_goal = Vector3.INF
	_height = 0.0
	var at: Vector3 = game.player.global_position
	mode = "free"
	if home:
		_chart()
		var came: bool = entry.with and _came
		if came:
			body.global_position = _free_near(at+Vector3(.8,0,.6))
		else:
			# At home while the player was out: up from its place and to the door.
			var from := _spots().filter(func(s: Dictionary) -> bool: return s.at.distance_to(at) > 2.5 and s.y < .3)
			body.global_position = _free_near(from.pick_random().at if from else Vector3(-2,0,-2))
			mode = "greet"
			_left = 9.0
		_show_bowl()
	else:
		body.global_position = at+Vector3(.75,0,.7)
	_came = not home
	body.global_position.y = 0.0
	body.rotation.y = atan2(at.x-body.global_position.x,at.z-body.global_position.z)
	body.plant()
	body.visible = true
	arrived.emit(entry.kind)

var _came := false                    ## it was out with the player

func _leave() -> void:
	_drop_bar()
	_ball = {}
	_bowl = null
	_jump = {}
	if is_instance_valid(body):
		body.queue_free()
	body = null

func show_look() -> void:
	if not body:
		return
	var coat: String = KINDS[entry.kind].coats[entry.coat][1]
	body.dye(Color(coat) if coat else Color(0,0,0,0))
	var band: String = COLLARS[entry.collar][1]
	body.collar(Color(band) if band else Color(0,0,0,0))

# ---- the ground at home -----------------------------------------------------------------

func _home() -> bool:
	return game.district == "home"

func _chart() -> void:
	var room = game.room
	var now := str(room.save_layout())
	if now == _stood:
		return
	_stood = now
	var spec: Dictionary = room.HOMES[room.home_id]
	var area: Rect2 = spec.safe
	_map = AStarGrid2D.new()
	_map.region = Rect2i(0,0,int(area.size.x/CELL),int(area.size.y/CELL))
	_map.cell_size = Vector2.ONE*CELL
	_map.offset = area.position+Vector2.ONE*CELL*.5
	_map.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_map.update()
	var slim: float = {"dog":.17,"cat":.10,"rabbit":.10,"ferret":.08,"tortoise":.12}[entry.kind]
	var plots: Array = room._built(room.home_id)
	for row: Array in room.save_layout():
		var kind: String = room.Furniture.ITEMS[row[0]].kind
		if kind not in ["rug","wallart"] and row[0] not in ["dog_bed","dance_floor"] and not (kind == "small" and room._table_under(room.save_layout(),row) >= 0):
			plots.append(room._ground(row))
	for plot: Array in plots:
		var half: Vector2 = plot[1]+Vector2.ONE*slim
		var reach: float = half.length()
		var from: Vector2 = ((plot[0]-_map.offset-Vector2.ONE*reach)/CELL).floor()
		var to: Vector2 = ((plot[0]-_map.offset+Vector2.ONE*reach)/CELL).ceil()
		for x in range(maxi(int(from.x),0),mini(int(to.x)+1,_map.region.size.x)):
			for y in range(maxi(int(from.y),0),mini(int(to.y)+1,_map.region.size.y)):
				var off: Vector2 = (_map.get_point_position(Vector2i(x,y))-plot[0]).rotated(plot[2])
				if absf(off.x) < half.x and absf(off.y) < half.y:
					_map.set_point_solid(Vector2i(x,y))

func _cell(at: Vector3) -> Vector2i:
	return Vector2i(((Vector2(at.x,at.z)-_map.offset)/CELL).round()).clamp(Vector2i.ZERO,_map.region.size-Vector2i.ONE)

func _open_cell(at: Vector3) -> Vector2i:
	var middle := _cell(at)
	for ring in 14:
		var best := Vector2i.MAX
		var least := INF
		for x in range(-ring,ring+1):
			for y in range(-ring,ring+1):
				var cell := middle+Vector2i(x,y)
				if maxi(absi(x),absi(y)) == ring and _map.is_in_boundsv(cell) and not _map.is_point_solid(cell):
					var gap := _map.get_point_position(cell).distance_squared_to(Vector2(at.x,at.z))
					if gap < least:
						least = gap
						best = cell
		if best != Vector2i.MAX:
			return best
	return middle

func _free_near(at: Vector3) -> Vector3:
	if not _home() or not _map:
		return at
	var spot := _map.get_point_position(_open_cell(at))
	return Vector3(spot.x,0,spot.y)

func _sees(a: Vector2, b: Vector2) -> bool:
	var count := ceili(a.distance_to(b)/(CELL*.4))
	for i in range(1,count):
		var p := a.lerp(b,float(i)/count)
		if _map.is_point_solid(Vector2i(((p-_map.offset)/CELL).round()).clamp(Vector2i.ZERO,_map.region.size-Vector2i.ONE)):
			return false
	return true

func _route(to: Vector3) -> PackedVector3Array:
	var from := body.global_position
	if not _home():
		return PackedVector3Array([Vector3(to.x,0,to.z)])
	_chart()
	var line := _map.get_point_path(_open_cell(from),_open_cell(to))
	var result := PackedVector3Array()
	var i := 0
	while i < line.size()-1:
		var j := line.size()-1
		while j > i+1 and not _sees(line[i],line[j]):
			j -= 1
		result.append(Vector3(line[j].x,0,line[j].y))
		i = j
	return result

## Pleasant places in this home: beds, rugs, the window, soft seats to jump on.
func _spots() -> Array:
	var room = game.room
	var spec: Dictionary = room.HOMES[room.home_id]
	var result := [{"at":Vector3(_rng.randf_range(spec.x[0]+2,spec.x[1]-1),0,spec.z[0]+.75),"y":0.0,"pose":"sit","look":Vector3(0,1.5,-30),"why":"window"}]
	if spec.has("yard"): # the garden is theirs too
		for i in 2:
			result.append({"at":Vector3(_rng.randf_range(spec.x[0]+1,spec.x[1]-1),0,_rng.randf_range(spec.yard+1,spec.z[0]-1.6)),"y":0.0,"pose":["lie","sit","belly"][_rng.randi()%3] if entry.kind != "tortoise" else "stand","why":"grass"})
	var rows: Array = room.save_layout()
	for i in rows.size():
		var row: Array = rows[i]
		var piece: Dictionary = room.Furniture.ITEMS[row[0]]
		var at := Vector3(row[1]*.5,0,row[2]*.5)
		if row[0] == "dog_bed":
			for twice in 2:
				result.append({"at":at,"y":.10,"pose":"sleep","why":"bed"})
		elif piece.kind == "rug":
			result.append({"at":at+Vector3(_rng.randf_range(-.6,.6),0,_rng.randf_range(-.5,.5)),"y":0.0,"pose":["lie","sleep","belly"][_rng.randi()%3] if entry.kind != "tortoise" else "sleep","why":"rug"})
		elif piece.has("seats") and piece.kind in ["seat","bed"] and not piece.has("tuck") and (entry.kind in ["cat","ferret"] or entry.kind == "dog" and entry.trust >= 40):
			var seat: Array = piece.seats[_rng.randi()%piece.seats.size()]
			var there: Transform3D = room._placed(row)*Transform3D(Basis.IDENTITY,Vector3(seat[0],0,seat[2])*room._size(row))
			if room.seat_open(i,piece.seats.find(seat)):
				result.append({"at":there.origin,"y":seat[1]*room._size(row),"front":there*Vector3(0,0,.75+(1.0 if piece.kind == "bed" else 0.0)),"pose":["sleep","lie","sit"][_rng.randi()%3],"why":"seat"})
		elif row[0] == "cat_tree" and entry.kind == "cat":
			var there: Transform3D = room._placed(row)
			result.append({"at":there*Vector3(.02,0,-.08),"y":.60*room._size(row),"front":there*Vector3(0,0,.65),"pose":["sit","lie"][_rng.randi()%2],"why":"tree"})
	return result

# ---- every frame --------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_instance_valid(body) or not body.is_inside_tree():
		return
	var editing: bool = game.screen == "edit"
	body.visible = not editing and not (game.screen in ["menu","wardrobe","fitting"])
	if _bowl:
		_bowl.visible = not editing
	if not body.visible or not game.player.is_inside_tree():
		return
	var player: Vector3 = game.player.global_position
	player.y = 0.0
	_leave_trail(player)
	if _jump:
		_fly(delta)
	else:
		match mode:
			"greet": _greet(player,delta)
			"stroke": _cuddle(player,delta)
			"fetch": _fetch(delta)
			"eat": _eat(delta)
			"trick": _trick(player,delta)
			_:
				if _home() and not entry.get("follow",false): _live(player,delta)
				else: _follow(player,delta)
	body.animate(delta)
	_roll(delta)
	_heart = maxf(0.0,_heart-delta)
	if _bar:
		_bar_left -= delta
		if _bar_left <= 0.0 or game.screen != "game":
			_drop_bar()

## One step along the path. True when it has arrived.
func _step(speed: float, delta: float) -> bool:
	while not _path.is_empty() and Vector2(_path[0].x-body.global_position.x,_path[0].z-body.global_position.z).length() < (.05 if _path.size() == 1 else .16):
		_path.remove_at(0)
	if _path.is_empty():
		_pace = move_toward(_pace,0.0,8.0*delta)
		return true
	var to := _path[0]-body.global_position
	to.y = 0.0
	var turn := angle_difference(body.rotation.y,atan2(to.x,to.z))
	var quick: float = (7.0 if entry.kind != "tortoise" else 1.6)*delta
	body.rotation.y += clampf(turn,-quick,quick)*(.35+.65*minf(absf(turn),1.0))
	var goal := speed*clampf(1.25-absf(turn)*.85,.0,1.0)
	if _path.size() == 1:
		goal = minf(goal,.12+to.length()*3.2)
	_pace = move_toward(_pace,goal,(5.0 if goal > _pace else 9.0)*delta)
	# Forwards is where the head is: an animal does not walk sideways.
	var way := Vector3(sin(body.rotation.y),0,cos(body.rotation.y))
	if absf(turn) < .5:
		way = way.slerp(to.normalized(),.5).normalized()
	body.global_position += way*minf(_pace*delta,maxf(to.length(),.001))
	body.global_position.y = move_toward(body.global_position.y,_height,delta)
	return false

func _face(at: Vector3, delta: float) -> void:
	var to := at-body.global_position
	var turn := angle_difference(body.rotation.y,atan2(to.x,to.z))
	if absf(turn) > .35 or _pace > .02:
		var quick := (3.6 if entry.kind != "tortoise" else .7)*delta
		body.rotation.y += clampf(turn,-quick,quick)
	_pace = move_toward(_pace,0.0,8.0*delta)

func _go(to: Vector3, then := Callable()) -> void:
	_path = _route(to)
	_then = then
	_goal = to
	body.pose = "stand"

func _pace_of(kind: String) -> float:
	return KINDS[entry.kind][kind]

# ---- outdoors: wherever the player walked, it can walk ---------------------------------------

func _leave_trail(player: Vector3) -> void:
	if _trail.is_empty() or _trail[-1].distance_to(player) > .3:
		if not _trail.is_empty() and _trail[-1].distance_to(player) < 2.0:
			_walked += _trail[-1].distance_to(player)
		elif not _trail.is_empty(): # a jump in space: seats, spawning
			_trail.clear()
		_trail.append(player)
		if _trail.size() > 90:
			_trail.pop_front()
	if _walked > 120.0:
		_walked = 0.0
		_please("walk",1,5)

func _follow(player: Vector3, delta: float) -> void:
	# Beside the player and a little ahead, where one sees the other; where there is
	# no room for that, in the player's own footsteps.
	var ahead := Vector3(-sin(game.player.facing),0,-cos(game.player.facing))
	var aside := ahead.cross(Vector3.UP)*(.62 if entry.kind != "dog" else .78)
	var walking: bool = game.player.velocity.length() > .3
	var heel := player+aside+ahead*(.55 if walking else .85)
	var beside: bool = not _home() and entry.kind != "tortoise" and body.global_position.distance_to(player) < 4.0 and _clear(player,heel) and _clear(body.global_position,heel)
	var gap := body.global_position.distance_to(player)
	var near := .95 if entry.kind != "dog" else 1.15
	if beside and (walking or _pace > .15):
		var off := body.global_position.distance_to(heel)
		if off > .12:
			_path = PackedVector3Array([heel])
			body.pose = "stand"
			_step(clampf(game.player.velocity.length()*(.85 if not walking else 1.0)+off*1.6-.2,.3,_pace_of("run")),delta)
			_left = _rng.randf_range(1.6,3.2)
			body.look = Vector3.INF
			body.wag = .5
			_trail.clear()
			return
		_path = PackedVector3Array()
		gap = 0.0
	while not _trail.is_empty() and _trail[0].distance_to(body.global_position) < .3:
		_trail.pop_front()
	if gap > 11.0 or entry.kind == "tortoise" and gap > 2.6:
		# Too far behind. A tortoise is carried the longer stretches.
		var at: Vector3 = _trail[maxi(_trail.size()-4,0)] if _trail else player+Vector3(.6,0,.6)
		body.global_position = _free_near(at)
		body.plant()
		_trail.clear()
		return
	if gap > near+.35 or (_path.size() > 0 and gap > near):
		var next: Vector3 = _trail[0] if _trail else player
		if _home():
			if _path.is_empty() or _goal.distance_to(player) > .8:
				_go(_free_near(player+(body.global_position-player).normalized()*near))
		else:
			# Shortcuts are only for free ground; otherwise it keeps to the player's own way.
			while _trail.size() > 1 and _clear(body.global_position,_trail[1]):
				_trail.pop_front()
				next = _trail[0]
			_path = PackedVector3Array([next])
		body.pose = "stand"
		_step(clampf((gap-near)*1.9,_pace_of("walk"),_pace_of("run")),delta)
		_left = _rng.randf_range(1.6,3.2)
		body.look = Vector3.INF
		body.wag = .5
	else:
		_path = PackedVector3Array()
		_left -= delta
		_face(player,delta)
		body.look = game.player.global_position+Vector3.UP*1.4 if fmod(_left,7.0) < 4.5 else Vector3.INF
		body.wag = .35
		if _left < 0.0:
			body.pose = (["sit","sit","stand","eat"] if entry.kind != "rabbit" else ["sit","reach","eat"]).pick_random() if _left > -90.0 else "lie"
			_left = _rng.randf_range(5.0,11.0)

func _clear(a: Vector3, b: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for side in [-.14,.14]:
		var off: Vector3 = (b-a).normalized().cross(Vector3.UP)*side+Vector3.UP*.16
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a+off,b+off,1,[game.player.get_rid()])).is_empty():
			return false
	return true

# ---- a life at home ------------------------------------------------------------------------------

func _live(player: Vector3, delta: float) -> void:
	if not _path.is_empty():
		body.look = Vector3.INF
		if _step(_pace_of("walk")*(1.0 if _goal.distance_to(player) > 1.5 else 1.35),delta) and _then.is_valid():
			var act := _then
			_then = Callable()
			act.call()
		return
	_left -= delta
	var close: bool = body.global_position.distance_to(player) < 2.6
	body.look = game.player.global_position+Vector3.UP*1.35 if close and body.pose != "sleep" and fmod(_left,9.0) < 5.0 else _gaze
	body.wag = (.8 if close else .1) if entry.kind == "dog" else .2
	if _left > 0.0:
		return
	_left = _rng.randf_range(12.0,30.0)
	if _height > .2:
		_hop_down()
		return
	# Something new: company, a place to rest, or a little exercise.
	var idea := _rng.randf()
	if idea < .26 and body.global_position.distance_to(player) > 1.4 and game.screen in ["game","sit"]:
		_go(player+(body.global_position-player).normalized()*.85,func() -> void:
			body.pose = ["happy","sit"].pick_random()
			_gaze = Vector3.INF
			_sound(KINDS[entry.kind].call,-9.0)
			_left = _rng.randf_range(6.0,12.0))
	elif idea < .34 and entry.kind != "tortoise":
		body.pose = "play" if "play" not in NOT.get(entry.kind,[]) else "reach"
		_left = 3.5
	else:
		var spots := _spots()
		var spot: Dictionary = spots[_rng.randi()%spots.size()]
		_go(spot.get("front",spot.at),_settle.bind(spot))

var _gaze := Vector3.INF

func _settle(spot: Dictionary) -> void:
	_gaze = spot.get("look",Vector3.INF)
	if spot.y > .2:
		if body.global_position.distance_to(Vector3(spot.at.x,0,spot.at.z)) > 2.2:
			return   # somebody put a chair in the way
		_hop(Vector3(spot.at.x,spot.y,spot.at.z),spot.pose)
	else:
		_height = spot.y
		if spot.why == "bed" and body.global_position.distance_to(spot.at) < .8:
			_path = PackedVector3Array([spot.at])
			_then = func() -> void: body.pose = spot.pose
			return
		body.pose = spot.pose
	_left = _rng.randf_range(16.0,45.0)

func _hop(to: Vector3, pose := "stand") -> void:
	var from := body.global_position
	var way := to-from
	_jump = {"from":from,"to":to,"t":0.0,"time":.34+way.length()*.16,"pose":pose,"yaw":atan2(way.x,way.z),"high":maxf(to.y,from.y)-minf(to.y,from.y)+.16}
	body.pose = "stand"

func _hop_down() -> void:
	var ahead := body.global_position
	var down := _free_near(ahead)
	_hop(down)
	_height = 0.0

func _fly(delta: float) -> void:
	# A short crouch, the leap, and the landing on all four paws.
	var turn := angle_difference(body.rotation.y,_jump.yaw)
	if absf(turn) > .12:
		body.rotation.y += clampf(turn,-7.0*delta,7.0*delta)
		return
	_jump.t += delta/_jump.time
	var t: float = clampf(_jump.t,0.0,1.0)
	body.leap = t < 1.0
	var at: Vector3 = _jump.from.lerp(_jump.to,smoothstep(0.0,1.0,t))
	at.y = lerpf(_jump.from.y,_jump.to.y,t)+sin(PI*t)*_jump.high*.55
	body.global_position = at
	if t >= 1.0:
		_height = _jump.to.y
		body.pose = _jump.pose
		body.plant()
		_jump = {}

# ---- greeting, stroking, food, tricks -------------------------------------------------------------------

func _greet(player: Vector3, delta: float) -> void:
	_left -= delta
	body.wag = 1.0
	if body.global_position.distance_to(player) > 1.0 and _left > 0.0:
		if _path.is_empty() or _goal.distance_to(player) > .7:
			_go(_free_near(player+(body.global_position-player).normalized()*.8))
		_step(_pace_of("run")*.75,delta)
		return
	mode = "free"
	_path = PackedVector3Array()
	body.pose = "reach" if entry.kind in ["ferret","rabbit"] else "happy"
	_left = 5.0
	_sound(KINDS[entry.kind].call)
	_say("%s is glad to see you"%entry.name)

## Sit down with the pet. Stroking is a finger moving over it, or the button.
func cuddle() -> void:
	if not body or game.screen != "game":
		return
	_drop_bar()
	_rest_from_height()
	game._pause("pet")
	game.action = "sit_ground"
	mode = "stroke"
	_path = PackedVector3Array()
	var ahead := Vector3(sin(game.player.facing+PI),0,cos(game.player.facing+PI))
	_go(_free_near(game.player.global_position+ahead*.62))
	_frame_two()
	_cuddle_page()

func _frame_two() -> void:
	var middle: Vector3 = (game.player.global_position+_goal)*.5+Vector3.UP*.42
	var ahead: Vector3 = (_goal-game.player.global_position).normalized().cross(Vector3.UP)
	game.locals._frame(middle,ahead,[0.0,PI,.5,-.5,PI+.5,PI-.5],2.15,.24)

func _cuddle_page() -> void:
	game.sheet.open("",true)
	var row: HBoxContainer = game.sheet.row()
	game.sheet.button(row,"Stroke",stroke,true)
	for id: String in tricks():
		game.sheet.button(row,TRICKS[id][1],func() -> void:
			body.pose = TRICKS[id][2]
			_left = 5.0)
	game.sheet.button(row,"Stand up",game._play)
	game.sheet.label("Stroke %s with your finger"%entry.name if entry.trust < 40 else "%s   ·   %s"%[entry.name,bond()[1]],18)

func _cuddle(player: Vector3, delta: float) -> void:
	if game.screen != "pet":
		mode = "free"
		_left = 3.0
		game.action = ""
		return
	if not _path.is_empty():
		_step(_pace_of("walk")*1.3,delta)
		return
	_face(player,delta)
	_left -= delta
	body.look = game.avatar.global_position+Vector3.UP*.8 if body.pose != "belly" else Vector3.INF
	body.wag = 1.0 if entry.kind == "dog" else .4
	if _left < 0.0:
		body.pose = "sit" if "sit" not in NOT.get(entry.kind,[]) else "lie"
		_left = 4.0

func stroke() -> void:
	if not body:
		return
	body.pose = "belly" if entry.trust >= 80 and _rng.randf() < .3 and "belly" not in NOT.get(entry.kind,[]) else "happy"
	_left = 3.4
	_sound(KINDS[entry.kind].glad,-3.0)
	_float_hearts()
	_please("stroke",2,4)
	petted.emit(entry.kind,entry.trust)
	if game.screen == "pet":
		game.sheet.column.get_child(-1).text = "%s   ·   %s"%[entry.name,bond()[1]]

func _float_hearts() -> void:
	if _heart > 0.0:
		return
	_heart = .8
	for i in 3:
		var heart := Label3D.new()
		heart.text = "♥"
		heart.font_size = 40
		heart.pixel_size = .0011
		heart.modulate = Color("ff8f9d")
		heart.outline_size = 6
		heart.outline_modulate = Color("10131d55")
		heart.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		game.room.add_child(heart)
		heart.global_position = body.head_place()+Vector3(_rng.randf_range(-.09,.09),.09,_rng.randf_range(-.09,.09))
		var rise := heart.create_tween().set_parallel()
		rise.tween_property(heart,"position:y",heart.position.y+.28,1.1+i*.2)
		rise.tween_property(heart,"modulate:a",0.0,1.1+i*.2).set_ease(Tween.EASE_IN)
		rise.chain().tween_callback(heart.queue_free)

func _rest_from_height() -> void:
	if _height > .2:
		body.global_position = _free_near(body.global_position)
		body.plant()
		_height = 0.0

func _show_bowl() -> void:
	var room = game.room
	var spec: Dictionary = room.HOMES[room.home_id]
	var at := _free_near(Vector3(spec.kitchen.end.x+.35,0,spec.kitchen.end.y-.3))
	_bowl = Node3D.new()
	room.add_child(_bowl)
	_bowl.position = at
	var shell := CylinderMesh.new()
	shell.top_radius = .085
	shell.bottom_radius = .10
	shell.height = .055
	shell.radial_segments = 24
	shell.rings = 1
	var glaze := StandardMaterial3D.new()
	var band: String = COLLARS[entry.collar][1]
	glaze.albedo_color = Color(band) if band else Color("cfd8d2")
	glaze.roughness = .3
	shell.material = glaze
	var dish := MeshInstance3D.new()
	dish.mesh = shell
	dish.position.y = .0275
	_bowl.add_child(dish)
	var heap := SphereMesh.new()
	heap.radius = .072
	heap.height = .05
	heap.radial_segments = 16
	heap.rings = 6
	var food := StandardMaterial3D.new()
	food.albedo_color = Color("8a5a36") if entry.kind not in ["rabbit","tortoise"] else Color("6f9a4b")
	food.roughness = 1.0
	heap.material = food
	var meal := MeshInstance3D.new()
	meal.name = "Meal"
	meal.mesh = heap
	meal.position.y = .05
	meal.visible = false
	_bowl.add_child(meal)

## At home the bowl is filled, on the way there is something from the pocket.
func feed() -> void:
	if not body:
		return
	_drop_bar()
	_rest_from_height()
	_sound("kibble")
	mode = "eat"
	_left = 6.0
	if _bowl:
		_bowl.get_node("Meal").visible = true
		_bowl.get_node("Meal").scale = Vector3.ONE
		var to := body.global_position-_bowl.position
		to.y = 0
		_go(_free_near(_bowl.position+(to.normalized() if to.length() > .1 else Vector3.RIGHT)*_mouth()))
	else:
		_path = PackedVector3Array()

## How far the mouth is in front of the middle of the animal while it eats.
func _mouth() -> float:
	return {"cat":.34,"dog":.60,"rabbit":.24,"ferret":.34,"tortoise":.20}[entry.kind]

func _eat(delta: float) -> void:
	if not _path.is_empty():
		_step(_pace_of("run")*.6,delta)
		return
	if _bowl:
		_face(_bowl.position,delta)
	else:
		_face(game.player.global_position,delta)
	body.look = Vector3.INF
	var before := _left
	_left -= delta
	body.pose = "eat"
	body.mouth = 1.0
	if _bowl:
		_bowl.get_node("Meal").scale = Vector3.ONE*clampf(_left/6.0,.05,1.0)
	if int(before/2.2) != int(_left/2.2):
		_sound("crunch",-6.0)
	if _left <= 0.0:
		body.mouth = 0.0
		mode = "free"
		body.pose = "happy"
		_left = 4.0
		if _bowl:
			_bowl.get_node("Meal").hide()
		_please("fed",3,2)
		_float_hearts()

func trick(id: String) -> void:
	if not body or id not in tricks():
		return
	_drop_bar()
	_rest_from_height()
	mode = "trick"
	entry["trick"] = id
	_left = 7.0
	_path = PackedVector3Array()
	if body.global_position.distance_to(game.player.global_position) > 1.7:
		_go(_free_near(game.player.global_position+(body.global_position-game.player.global_position).normalized()*1.05))

func _trick(player: Vector3, delta: float) -> void:
	if not _path.is_empty():
		_step(_pace_of("run")*.6,delta)
		return
	_face(player,delta)
	body.look = game.player.global_position+Vector3.UP*1.4
	body.pose = TRICKS[entry.trick][2]
	body.wag = .7
	_left -= delta
	if _left < 0.0:
		mode = "free"
		_left = 2.0
		body.pose = "stand"
		entry.erase("trick")

# ---- the ball --------------------------------------------------------------------------------------------

func throw_ball() -> void:
	if not body or game.screen != "game":
		return
	_drop_bar()
	_rest_from_height()
	if _ball:
		_ball.node.queue_free()
	var node := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = .034 if entry.kind != "dog" else .042
	sphere.height = sphere.radius*2.0
	sphere.radial_segments = 16
	sphere.rings = 8
	var felt := StandardMaterial3D.new()
	felt.albedo_color = Color("d6ee4f")
	felt.roughness = .9
	sphere.material = felt
	node.mesh = sphere
	game.room.add_child(node)
	var way := Vector3(-sin(game.player.facing),0,-cos(game.player.facing))
	node.global_position = game.player.global_position+way*.35+Vector3.UP*1.35
	var far: float = KINDS[entry.kind].far*(.55 if _home() else 1.0)
	_ball = {"node":node,"speed":way*far*.85+Vector3.UP*2.1,"held":false,"r":sphere.radius,"time":0.0,"played":0}
	game.action = "point"
	game.wave_time = 1.1
	mode = "fetch"
	_left = 25.0
	body.pose = "play" if "play" not in NOT.get(entry.kind,[]) else "stand"

func _roll(delta: float) -> void:
	if _ball.is_empty() or not is_instance_valid(_ball.node):
		return
	_ball.time += delta
	var node: MeshInstance3D = _ball.node
	if _ball.held:
		node.global_position = body.nose_place()+Vector3.DOWN*_ball.r*.5
		return
	if (_ball.speed as Vector3).length() < .02:
		return
	_ball.speed.y -= 9.8*delta
	var from := node.global_position
	var to: Vector3 = from+_ball.speed*delta
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var flat := Vector3(to.x-from.x,0,to.z-from.z)
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from,from+flat+flat.normalized()*_ball.r,1,[game.player.get_rid()])) if flat.length() > .0001 else {}
	if wall:
		_ball.speed = _ball.speed.bounce(wall.normal)*.55
		to = from
	var floor_ := space.intersect_ray(PhysicsRayQueryParameters3D.create(to+Vector3.UP*.3,to+Vector3.DOWN*(_ball.r+.02),1,[game.player.get_rid()]))
	var ground: float = floor_.position.y if floor_ else 0.0
	if to.y < ground+_ball.r:
		to.y = ground+_ball.r
		if _ball.speed.y < -.6:
			game.audio.play("ball",to,clampf(-12.0-_ball.speed.y*2.0,-14.0,0.0))
			_ball.speed.y *= -.52
		else:
			_ball.speed.y = 0.0
		_ball.speed.x *= .82 if _ball.speed.y else exp(-1.4*delta)
		_ball.speed.z *= .82 if _ball.speed.y else exp(-1.4*delta)
	node.global_position = to
	node.rotate(Vector3.UP.cross(flat).normalized() if flat.length() > .0001 else Vector3.RIGHT,flat.length()/_ball.r)

func _fetch(delta: float) -> void:
	_left -= delta
	if _ball.is_empty() or _left < 0.0:
		_end_fetch(false)
		return
	var target: Vector3 = _ball.node.global_position
	target.y = 0.0
	var player: Vector3 = game.player.global_position
	body.wag = 1.0
	if _ball.held:
		if body.global_position.distance_to(player) < 1.0:
			_ball.held = false
			_ball.speed = Vector3(sin(body.rotation.y),0,cos(body.rotation.y))*.5
			_end_fetch(true)
			return
		if _path.is_empty() or _goal.distance_to(player) > .8:
			_go(_free_near(player+(body.global_position-player).normalized()*.8) if _home() else player)
		_step(_pace_of("run")*.7,delta)
		return
	if _ball.time < .55: # it watches the arm first
		_face(target,delta)
		body.look = _ball.node.global_position
		return
	var reach := _mouth()
	if body.global_position.distance_to(target) > reach+.10:
		if _path.is_empty() or _goal.distance_to(target) > .25:
			_go(target)
			if _home() and _goal.distance_to(_free_near(target)) > .9:
				_end_fetch(false)
				return
		body.look = _ball.node.global_position
		_step(_pace_of("run"),delta)
		if _path.size() == 1 and body.global_position.distance_to(target) < reach+.12:
			_path = PackedVector3Array()
		return
	# Cats and rabbits play with it first; the slow and the shy only touch it.
	var games: int = {"cat":2,"ferret":1,"rabbit":2,"tortoise":2}.get(entry.kind,0)
	if _ball.played < games:
		_ball.played += 1
		body.pose = "play" if entry.kind != "tortoise" else "eat"
		_ball.speed = (Vector3(sin(body.rotation.y),0,cos(body.rotation.y)).rotated(Vector3.UP,_rng.randf_range(-.7,.7)))*(1.7 if entry.kind != "tortoise" else .5)+Vector3.UP*.7
		_path = PackedVector3Array()
		return
	if entry.kind == "tortoise":
		_end_fetch(true)
		return
	_ball.held = true
	_path = PackedVector3Array()

func _end_fetch(well: bool) -> void:
	mode = "free"
	_path = PackedVector3Array()
	_left = 4.0
	body.pose = "sit" if "sit" not in NOT.get(entry.kind,[]) else "stand"
	if _ball and is_instance_valid(_ball.node):
		var node: Node3D = _ball.node
		get_tree().create_timer(6.0).timeout.connect(func() -> void:
			if is_instance_valid(node) and (_ball.is_empty() or _ball.node != node or mode != "fetch"):
				node.queue_free()
				if _ball and _ball.node == node:
					_ball = {})
	if well:
		_sound(KINDS[entry.kind].call,-6.0)
		_please("ball",1,6)
		_say("%s brought the ball back"%entry.name if entry.kind != "tortoise" else "%s has touched the ball. That is a lot of sport"%entry.name)
	else:
		_say("%s lost sight of the ball"%entry.name)

# ---- tapping it -----------------------------------------------------------------------------------------------

## Is this point of the screen on the pet? Also stops the tap from reaching the sofa under it.
func hit(point: Vector2) -> bool:
	if not is_instance_valid(body) or not body.visible or game.screen not in ["game","pet"]:
		return false
	var camera := get_viewport().get_camera_3d()
	if not camera or body.global_position.distance_to(game.player.global_position) > 9.0:
		return false
	var from := camera.project_ray_origin(point)
	var to := from+camera.project_ray_normal(point)*20.0
	var long: float = {"cat":.24,"dog":.42,"rabbit":.18,"ferret":.24,"tortoise":.16}[entry.kind]
	var way := Vector3(sin(body.rotation.y),0,cos(body.rotation.y))
	var middle := body.global_position+Vector3.UP*long*.75
	var near := Geometry3D.get_closest_points_between_segments(from,to,middle-way*long,middle+way*long)
	return near[0].distance_to(near[1]) < long*.62+.07

func _input(event: InputEvent) -> void:
	if not is_instance_valid(body) or game.screen not in ["game","pet"]:
		_press = Vector2.INF
		return
	if event is InputEventScreenDrag or event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if game.screen == "pet" and hit(event.position):
			_rubbed += event.relative.length()
			if _rubbed > 260.0:
				_rubbed = 0.0
				stroke()
		return
	if event is InputEventScreenTouch or event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed:
			_press = event.position
			_press_time = Time.get_ticks_msec()
		elif _press.is_finite():
			if _press.distance_to(event.position) < 18.0 and Time.get_ticks_msec()-_press_time < 450 and game.screen == "game" and not get_viewport().gui_get_hovered_control() and hit(event.position):
				open_bar()
			_press = Vector2.INF

## What one can do with the pet right now.
func open_bar() -> void:
	_drop_bar()
	_bar_left = 9.0
	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel",Kit.box(Color("10131df0"),22,12))
	_layer.add_child(_bar)
	Kit.place(_bar,Rect2(0,-132,0,0),Vector2(.5,1))
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	_bar.add_child(column)
	Kit.text(column,"%s   ·   %s"%[entry.name,bond()[1]],19,Kit.LIME,true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	column.add_child(row)
	Kit.button(row,"Stroke",cuddle,true)
	Kit.button(row,"Feed" if _bowl else "Treat",feed)
	Kit.button(row,"Ball",throw_ball)
	for id: String in tricks():
		Kit.button(row,TRICKS[id][1],trick.bind(id))
	if _home():
		Kit.button(row,"Come with me" if not entry.get("follow",false) else "Do as you like",func() -> void:
			if entry.get("follow",false): entry.erase("follow")
			else: entry.follow = true
			_height = 0.0
			_rest_from_height()
			_path = PackedVector3Array()
			_drop_bar())
	Kit.button(row,"More",func() -> void:
		_drop_bar()
		load("res://ui/pets.gd").care(game,game.profile.pet.now))

func _drop_bar() -> void:
	if _bar:
		_bar.queue_free()
	_bar = null
