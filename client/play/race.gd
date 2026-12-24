extends "res://play/round.gd"
## A race on foot through gates in the place where one is. The way is made on the ground
## residents know, so every gate can be reached; the other one runs the same way.
const Waypoint := preload("res://ui/waypoint.gd")
const REACH := 1.5
const GATES := 6
const RUN := 4.65
var gates: Array[Vector3] = []
var index := 0                   # the player's next gate
var theirs := 0
var stage := "walk"              # walk, ready, run, over
var time := 0.0
var holding := true
var runner := 0.0                # their speed now
var line := PackedVector3Array()
var _mark: Node3D
var _nodes: Array = []
var _count := 3
var _finish_time := 0.0
var _last := Vector3.ZERO
var _burst := 0.0
var _limit := INF


func _init() -> void:
	roaming = true
	alone = true


func begin() -> void:
	if not _lay_out():
		hint("There is no room for a race here",3.0)
		leave.call_deferred()
		return
	cast()
	var start := gates[0]
	var way := (gates[1]-start).normalized()
	var side := way.cross(Vector3.UP)
	var yaw := atan2(-way.x,-way.z)
	for role in 2:
		people[role].stand(start+side*(.55 if role else -.55),yaw)
		people[role].play("race_ready",1.0,.25)
	game.player._orbit_yaw = yaw
	game.player._boom.rotation.y = yaw
	for i in range(1,gates.size()):
		var gate := Props.make("gate")
		set_.add_child(gate)
		var ahead := (gates[mini(i+1,gates.size()-1)]-gates[i-1])
		gate.global_transform = Transform3D(Basis(Vector3.UP,atan2(ahead.x,ahead.z)),gates[i])
		_nodes.append(gate)
	_mark = Waypoint.new()
	_mark.walker = game.player
	_mark.aim(gates[1],"Gate 1")
	add_child(_mark)
	stage = "ready"
	index = 1
	theirs = 1
	hint("Run through every gate. Push the stick all the way.",6.0)


## Six points far apart that can be walked to, and back near the start for the finish.
func _lay_out() -> bool:
	var crowd = game.locals.residents
	if not is_instance_valid(crowd) or not crowd.grid:
		return false
	var spots: Array[Vector3] = []
	for spot in games.anchors(["race_start"]): spots.append(spot.origin)
	var from: Vector3 = spots[0] if spots else Vector3(game.player.global_position.x,0,game.player.global_position.z)
	var cell: Vector2i = crowd._open_cell(from)
	if cell == Vector2i.MAX: return false
	var here: Vector2 = crowd.grid.get_point_position(cell)
	gates = [Vector3(here.x,0,here.y)]
	var region: Rect2i = crowd.grid.region
	for wanted in GATES:
		var best := Vector3.INF
		var most := -INF
		for k in 26:
			var id := Vector2i(dice.randi_range(region.position.x,region.end.x-1),dice.randi_range(region.position.y,region.end.y-1))
			if crowd.grid.is_point_solid(id): continue
			var flat: Vector2 = crowd.grid.get_point_position(id)
			var at := Vector3(flat.x,0,flat.y)
			var gap := at.distance_to(gates.back())
			if gap < 6.0 or gap > 15.0 or not games.free_at(at) or not _wide(at): continue
			var worth := 0.0
			for old in gates: worth += minf(at.distance_to(old),9.0)
			worth -= absf(gap-9.0)
			if worth > most and crowd._route(gates.back(),at).size() > 1:
				most = worth
				best = at
		if best.is_finite(): gates.append(best)
	return gates.size() >= 4


func _wide(at: Vector3) -> bool:
	for k in 6:
		if not games.free_at(at+Vector3(sin(k*TAU/6),0,cos(k*TAU/6))*1.05): return false
	return true


func _process(delta: float) -> void:
	# Behind another screen the race waits.
	if game.screen in ["game"]: super(delta)
	if is_instance_valid(_mark): _mark.shown(game.screen == "game")
	ui.visible = game.screen == "game"


func step(delta: float) -> void:
	time += delta
	match stage:
		"ready":
			game.player.active = false
			game.player.camera.make_current()
			if time > 1.0 and _count > 0:
				time = 0.0
				word(str(_count),Kit.IVORY,.8)
				sound("tap")
				_count -= 1
			elif time > 1.0:
				stage = "run"
				time = 0.0
				word("Go!",Kit.LIME)
				sound("whistle")
				holding = false
				_let_player_go()
				_aim_rival()
		"run":
			_player_gate()
			if stage == "run": _rival_runs(delta)
			if stage == "run" and time > 150.0: _done(false)
	bar("Gate %d / %d"%[mini(index,gates.size()-1),gates.size()-1],_clock(time if stage != "ready" else 0.0),("%s   %d"%[rival_name(),mini(theirs,gates.size()-1)]))


static func _clock(seconds: float) -> String:
	return "%d:%04.1f"%[int(seconds)/60,fmod(seconds,60.0)]


## The player is their own master again; the figure only stays in the list for the end.
func _let_player_go() -> void:
	var mine: Figure = people[0]
	mine.release(false)
	people[0] = null
	game.player.active = true


func _player_gate() -> void:
	var at: Vector3 = game.player.global_position
	at.y = 0
	if at.distance_to(gates[index]) < REACH:
		_nodes[index-1].hide()
		index += 1
		sound("confirm")
		if index >= gates.size():
			_done(true)
			return
		_mark.aim(gates[index],"Finish" if index == gates.size()-1 else "Gate %d"%index)


func _aim_rival() -> void:
	var one: Figure = people[1]
	line = game.locals.residents._route(one.place,gates[theirs]) if is_instance_valid(game.locals.residents) else PackedVector3Array([gates[theirs]])
	if line.is_empty(): line = PackedVector3Array([gates[theirs]])


func _rival_runs(delta: float) -> void:
	var one: Figure = people[1]
	# Even strong ones have weak moments; who is far ahead takes it easier.
	_burst -= delta
	if _burst <= 0.0:
		_burst = dice.randf_range(1.2,3.0)
		_limit = RUN*[.80,.90,.975][strength]*dice.randf_range(.92,1.05)
	var lead := theirs-index
	var goal := _limit*(.90 if lead > 1 else 1.05 if lead < -1 else 1.0)
	if line.is_empty():
		if one.place.distance_to(gates[theirs]) < REACH+.3:
			theirs += 1
			if theirs >= gates.size():
				_done(false)
				return
		_aim_rival()
	var to := line[0]-one.place
	to.y = 0
	if to.length() < .30:
		line.remove_at(0)
		return
	var want := atan2(-to.x,-to.z)
	var off := absf(angle_difference(one.yaw,want))
	one.yaw = lerp_angle(one.yaw,want,1.0-exp(-9.0*delta))
	runner = move_toward(runner,goal*(1.0-.55*minf(off,1.2)),delta*9.0)
	one.place += to.limit_length(runner*delta)
	one.walk(runner)


func _done(won: bool) -> void:
	stage = "over"
	_finish_time = time
	sound("crowd_cheer" if won else "crowd_ooh")
	var medal := 1+int(time < gates.size()*3.4)+int(time < gates.size()*2.7)
	var long := 0.0
	for i in range(1,gates.size()): long += gates[i].distance_to(gates[i-1])
	end({"won":won,"score":roundi(long/maxf(time,1.0)*100.0) if won else 0,"stars":medal if won else 0,
		"lines":["Your time   %s"%_clock(time) if won else "You passed %d of %d gates"%[index-1,gates.size()-1]],"back":false})


func close(back := true) -> void:
	people = people.filter(func(one): return one != null)
	if is_instance_valid(_mark):
		_mark.queue_free()
	super(back)
	game.player.active = game.screen == "game"


func demo(delta: float, skill: float) -> void:
	if stage != "run": return
	if skill > .5:
		var at: Vector3 = game.player.global_position
		var to := gates[index]-at
		to.y = 0
		game.player.global_position += to.limit_length(delta*9.0)  # tests are not stopped by benches
