extends "res://play/round.gd"
## A snowball fight: two low walls of snow, two people. Hold to aim further, let go to
## throw, duck when something comes. First to five, light and friendly.
const FAR := 4.4
const GOAL := 5
const GRAVITY := 9.0
var stage := "ready"             # ready, fight, over
var time := 0.0
var score := [0,0]
var balls: Array = []            # {node, from, at, speed, who}
var snow := [3,3]
var state := ["stand","stand"]   # stand, scoop, aim, throw, duck, hit
var since := [0.0,0.0]
var charge := 0.0
var _wait := 1.8
var _down_left := 0.0
var _react := -1.0
var _ui: Control
var _threw := [false,false]
var _wish := [0.0,0.0]
var _puffs: Array = []


func begin() -> void:
	cast(2)
	face_off(FAR)
	for role in 2:
		var wall := MeshInstance3D.new()
		var parts := []
		for k in 5:
			parts.append([Props.ball(12),Props.at(Vector3((k-2)*.36,.24,0),Vector3(.50,.62,.42)),Color("eef5ff")])
			if k < 4: parts.append([Props.ball(12),Props.at(Vector3((k-1.5)*.36,.52,0),Vector3(.44,.34,.34)),Color("fafcff")])
		wall.mesh = Props.join(parts)
		set_.add_child(wall)
		wall.global_transform = Transform3D(centre.basis,people[role].place+people[role].forward()*.62)
	var right := centre.basis.x
	gather(2,2.7,right)
	view(people[0].place-people[0].forward()*2.2+right*-1.25+Vector3.UP*1.95,centre.origin+people[0].forward()*.7+Vector3.UP*.95,46.0,8.0)
	pads.add("throw",Vector2(122,118),146,"Throw",KEY_J,Color("3f8fd8"))
	pads.add("duck",Vector2(268,86),112,"Duck",KEY_K,Color("4a5670"))
	pads.add("snow",Vector2(118,268),104,"Snow",KEY_L,Color("7c93b8"))
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_ui)
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.draw.connect(_paint)
	hint("Hold Throw until the ring is green, let go. Duck when one comes.",8.0)
	for role in 2: people[role].act("")


func pressed(id: String) -> void:
	if stage != "fight": return
	match id:
		"throw":
			if state[0] == "stand" and snow[0] > 0:
				state[0] = "aim"
				since[0] = 0.0
				charge = 0.0
			elif snow[0] <= 0: word("Gather snow first",Kit.CORAL,.8)
		"duck":
			if state[0] in ["stand","aim"]: _set_state(0,"duck")
		"snow":
			if state[0] == "stand": _set_state(0,"scoop")


func released(id: String) -> void:
	if id == "throw" and state[0] == "aim": _throw(0,charge)
	elif id == "duck" and state[0] == "duck": _set_state(0,"stand")


func _set_state(who: int, what: String) -> void:
	state[who] = what
	since[who] = 0.0
	match what:
		"stand": people[who].act("")
		"duck": people[who].play("snow_duck",1.0,.14)
		"scoop":
			people[who].play("snow_scoop",1.25,.12)
			sound("snow_pack",null,-4)
		"hit":
			people[who].play("snow_splat",1.0,.05)


## power .0 to 1: .62 is right for the other one.
func _throw(who: int, power: float) -> void:
	_set_state(who,"throw")
	people[who].play("snow_throw",1.35,.10)
	_threw[who] = false
	_wish[who] = power
	snow[who] -= 1


func _let_fly(who: int) -> void:
	_threw[who] = true
	var power: float = _wish[who]
	var one: Figure = people[who]
	var from := one.place+one.forward()*.35+Vector3.UP*1.75
	var to: Vector3 = people[1-who].place+Vector3.UP*1.28
	var flight := .62
	# Too little falls short, too much goes over.
	var miss := (power-.62)*2.6
	to += one.forward()*miss*1.3+Vector3.UP*miss*.75
	var speed := (to-from)/flight+Vector3.UP*GRAVITY*flight*.5
	var ball := Props.make("snowball")
	set_.add_child(ball)
	ball.global_position = from
	balls.append({"node":ball,"at":from,"speed":speed,"who":who})
	sound("whoosh",null,2)
	if who == 0 and stage == "fight" and absf(miss) < .5:
		# They see it coming, sometimes.
		if state[1] in ["stand","aim","scoop"] and dice.randf() < [.22,.38,.55][strength]: _react = dice.randf_range(.16,.42)


func step(delta: float) -> void:
	time += delta
	for who in 2: since[who] += delta
	match stage:
		"ready":
			if time > 1.6:
				stage = "fight"
				word("Go!",Kit.LIME)
				sound("whistle",null,-4)
		"fight":
			if state[0] == "aim": charge = minf(1.0,charge+delta*.95)
			_their_turn(delta)
			if time > 120.0: _close()
		"over":
			if time > 2.5:
				end({"won":true if score[0] > score[1] else false if score[1] > score[0] else null,"score":score[0]*10-score[1]*3+20,"stars":(1+int(score[1] <= 3)+int(score[1] <= 1)) if score[0] > score[1] else 0,"lines":["%d : %d snowballs"%score],"back":false})
	for who in 2:
		match state[who]:
			"throw":
				if not _threw[who] and people[who].at >= .47: _let_fly(who)
				if since[who] > .78: _set_state(who,"stand")
			"scoop":
				if since[who] > 1.1:
					snow[who] = mini(5,snow[who]+2)
					_set_state(who,"stand")
			"hit":
				if since[who] > .95: _set_state(who,"stand")
	_fly(delta)
	bar("You   %d"%score[0],"First to %d"%GOAL,"%s   %d"%[rival_name(),score[1]])
	pads.pad("throw").off = snow[0] <= 0
	_ui.queue_redraw()


func _fly(delta: float) -> void:
	for ball: Dictionary in balls.duplicate():
		ball.speed.y -= GRAVITY*delta
		var before: Vector3 = ball.at
		ball.at += ball.speed*delta
		ball.node.global_position = ball.at
		var other: int = 1-ball.who
		var body: Figure = people[other]
		var flat := Vector2(ball.at.x-body.place.x,ball.at.z-body.place.z)
		var low: bool = state[other] == "duck"
		var tall := 1.0 if low else 1.82
		if flat.length() < .36 and ball.at.y < tall and ball.at.y > .25 and not (low and true) and stage == "fight":
			score[ball.who] += 1
			_burst(ball.at)
			sound("snow_hit")
			_set_state(other,"hit")
			shake(.02 if other == 0 else .008)
			body.avatar.react("laugh")
			word(["Got them!","Right on!","What a throw!"].pick_random() if ball.who == 0 else ["Brrr!","Cold!","Right in the coat!"].pick_random(),Kit.LIME if ball.who == 0 else Kit.CORAL,.8)
			if score[ball.who] >= GOAL: _close()
			_remove(ball)
		elif ball.at.y < .06 or low and flat.length() < .75 and ball.at.y < .75:
			_burst(before)
			sound("snow_hit",ball.at,-9)
			_remove(ball)


func _remove(ball: Dictionary) -> void:
	balls.erase(ball)
	ball.node.queue_free()


func _burst(at: Vector3) -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.amount = 22
	puff.lifetime = .6
	puff.explosiveness = 1.0
	puff.spread = 180
	puff.initial_velocity_min = .5
	puff.initial_velocity_max = 1.7
	puff.gravity = Vector3(0,-3.5,0)
	puff.mesh = SphereMesh.new()
	puff.mesh.radius = .018
	puff.mesh.height = .036
	puff.mesh.radial_segments = 6
	puff.mesh.rings = 3
	puff.mesh.material = Props.plain().duplicate()
	puff.mesh.material.albedo_color = Color("f6fbff")
	set_.add_child(puff)
	puff.global_position = at
	puff.emitting = true
	_puffs.append(puff)
	if _puffs.size() > 6: _puffs.pop_front().queue_free()


func _their_turn(delta: float) -> void:
	if _react >= 0.0:
		_react -= delta
		if _react < 0.0 and state[1] in ["stand","scoop"]:
			_set_state(1,"duck")
			_down_left = dice.randf_range(.6,1.1)
	if state[1] == "duck":
		_down_left -= delta
		if _down_left <= 0.0: _set_state(1,"stand")
		return
	if state[1] != "stand": return
	_wait -= delta
	if _wait > 0.0: return
	_wait = dice.randf_range(1.0,2.3)*[1.35,1.0,.72][strength]*(.8 if temper == "lively" else 1.0)
	if snow[1] <= 0 or snow[1] < 3 and dice.randf() < .25: _set_state(1,"scoop")
	else:
		# Their aim is as good as they are, and worse at somebody who hides.
		_throw(1,.62+dice.randfn(0.0,[.17,.12,.075][strength]))


func _close() -> void:
	stage = "over"
	time = 0.0
	var mine: bool = score[0] > score[1]
	people[0].act("celebrate" if mine else "clap")
	people[1].act("clap" if mine else "celebrate")
	state = ["over","over"]
	pads.hide()
	sound("crowd_cheer",null,-5)


func _paint() -> void:
	if stage != "fight": return
	var x := _ui.size.x*.5-130.0
	for k in 5:
		_ui.draw_circle(Vector2(x+k*34,_ui.size.y-104),12,Color("f6fbff") if k < snow[0] else Color("3a4055"),true,-1,true)
	if state[0] == "aim":
		var at := pads.centre(pads.pad("throw"))
		var good := absf(charge-.62) < .10
		_ui.draw_arc(at,90,-PI/2,-PI/2+TAU*charge,48,Kit.LIME if good else Kit.IVORY,9.0,true)
		_ui.draw_arc(at,90,-PI/2+TAU*.52,-PI/2+TAU*.72,20,Color(Kit.LIME,.55),14.0,true)
	for ball: Dictionary in balls:
		if ball.who == 1 and state[0] != "duck":
			_ui.draw_string(Kit.bold(),Vector2(_ui.size.x*.5-260,190),"Duck!",HORIZONTAL_ALIGNMENT_CENTER,400,40,Kit.CORAL)


func demo(_delta: float, skill: float) -> void:
	if stage != "fight" or skill < .2: return
	var coming := balls.any(func(ball): return ball.who == 1)
	if skill > .5:
		if coming and state[0] in ["stand","aim"]: pressed("duck")
		elif not coming and state[0] == "duck": released("duck")
	if state[0] == "stand" and not coming: pressed("snow" if snow[0] <= 0 else "throw")
	elif state[0] == "aim" and charge >= .60: released("throw")
