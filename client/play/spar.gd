extends "res://play/round.gd"
## A friendly sparring match on a mat: bow, touch gloves, best of three rounds, shake
## hands. The rules are in bout.gd; here are the bodies, the camera and the feeling.
const Bout := preload("res://play/bout.gd")
const GAP := 1.38                 # metres between the two in their guard
const LUNGE := .25                # and how far a strike carries somebody forward
const RED := Color("ff7a66")
const BLUE := Color("7fb0ff")

var bout := Bout.new()
var foe := Bout.Mind.new()
var stage := "bow"                # bow, touch, fight, down, up, bow_out, shake, cheer
var time := 0.0
var _side := 1.0                  # which side the camera is on
var _punch := 0.0                 # the camera leans in when something lands
var _push := [0.0,0.0]            # metres each one was moved back
var _near := [0.0,0.0]            # and how far they lunge now
var _turn := 0.0                  # the two circle slowly
var _bars: Control
var _alert: Label3D               # over the head of somebody who winds up
var _sparks: CPUParticles3D
var _slow := 0.0
var _cheered := false
var _lines := {}


func begin() -> void:
	cast(2)
	var mat := Props.make("mat")
	set_.add_child(mat)
	mat.global_transform = centre
	foe.setup(bout,1,strength,temper)
	bout.happened.connect(_happened)
	face_off(GAP+.35)
	for one: Figure in [me(),them()]:
		one.play("spar_bow",1.0,.3)
	_alert = Label3D.new()
	_alert.text = "!"
	_alert.font_size = 120
	_alert.pixel_size = .0032
	_alert.outline_size = 30
	_alert.modulate = Kit.GOLD
	_alert.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_alert.no_depth_test = true
	_alert.hide()
	set_.add_child(_alert)
	_sparks = _stars()
	set_.add_child(_sparks)
	_bars = Control.new()
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_bars)
	_bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bars.draw.connect(_paint)
	# The player stands on the left of the picture.
	var right := centre.basis.x
	var eye := clear_view(centre.origin+Vector3.UP*1.1,right,[0.0,PI],3.3,.35)
	_side = 1.0 if (eye-centre.origin).dot(right) > 0.0 else -1.0
	gather(2,1.95,-right*_side)
	for i in range(2,people.size()):
		people[i].act("")
	pads.add("strike",Vector2(118,112),132,"Strike",KEY_J,Color("d8483f"))
	pads.add("heavy",Vector2(248,176),104,"Heavy",KEY_K,Color("9c3b63"))
	pads.add("guard",Vector2(266,66),104,"Guard",KEY_L,Color("3567c9"))
	pads.add("dodge",Vector2(100,244),104,"Dodge",KEY_SPACE,Color("4a5670"))
	hint("Guard stops quick strikes. Dodge the heavy one. Then it is your turn.",9.0)
	_camera(true)


func _stars() -> CPUParticles3D:
	var burst := CPUParticles3D.new()
	burst.emitting = false
	burst.one_shot = true
	burst.amount = 14
	burst.lifetime = .34
	burst.explosiveness = 1.0
	burst.direction = Vector3.UP
	burst.spread = 180
	burst.gravity = Vector3(0,-3,0)
	burst.initial_velocity_min = 1.4
	burst.initial_velocity_max = 2.8
	burst.scale_amount_min = .5
	burst.scale_amount_max = 1.2
	var dot := QuadMesh.new()
	dot.size = Vector2(.045,.045)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color("ffe9a8")
	dot.material = mat
	burst.mesh = dot
	return burst


# ---------------------------------------------------------------------- buttons

func pressed(id: String) -> void:
	if stage in ["bow","touch"] and time > .5:
		_touch() if stage == "bow" else _fight()
		return
	match id:
		"strike": bout.strike(0)
		"heavy": bout.heavy(0)
		"dodge": bout.dodge(0)
		"guard": bout.guard(0,true)


func released(id: String) -> void:
	if id == "guard":
		bout.guard(0,false)


# ------------------------------------------------------------------- the course

func _touch() -> void:
	stage = "touch"
	time = 0.0
	face_off(1.16)
	for role in 2:
		for side: String in ["Right","Left"]:
			people[role].hold(Props.glove(side,Color("3f7be8") if role == 0 else Color("e0483c")),side,.0,.0)
		people[role].play("fist_bump_a_"+people[1-role].avatar.get_model(),1.15,.25)
	say(["Go easy on me!","Ready when you are.","Show me what you have."][strength])


func _fight() -> void:
	stage = "fight"
	time = 0.0
	face_off(GAP)
	_push = [0.0,0.0]
	for role in 2:
		people[role].play("spar_guard",1.0,.25)
	bout.fight()
	sound("ring_bell")
	word("Round %d"%bout.round_,Kit.LIME)


func step(delta: float) -> void:
	time += delta
	if _slow > 0.0:
		_slow -= delta
	match stage:
		"bow":
			if time > 1.95: _touch()
		"touch":
			if time > .7 and time-delta <= .7: sound("block",null,-4)
			if time > 1.7: _fight()
		"fight":
			var now := delta*(.35 if _slow > 0.0 else 1.0)
			if me().frozen <= 0.0 and them().frozen <= 0.0:
				foe.advance(now)
				bout.advance(now)
		"down":
			if time > 1.15 and them().clip != "":
				for role in 2:
					if people[role].clip == "spar_down" and people[role].ended:
						people[role].play("spar_floor",1.0,.3)
			if time > 2.7:
				stage = "up"
				time = 0.0
				for role in 2:
					if people[role].clip in ["spar_floor","spar_down"]:
						people[role].play("spar_up",1.15,.3)
		"up":
			if time > 1.45:
				bout.next()
				if bout.phase == "done": _shake_hands()
				else: _fight()
		"shake":
			if time > 2.75:
				_celebrate()
		"cheer":
			if time > 2.5:
				_finish()
	for role in 2:
		_push[role] = lerpf(_push[role],0.0,1.0-exp(-1.7*delta))
	if stage in ["fight","down","up"]:
		_turn += delta*.10
		_stand()
	_alert.visible = stage == "fight" and bout.sides[1].state == "heavy" and not bout.sides[1].landed
	if _alert.visible:
		_alert.global_position = them().head()+Vector3.UP*(.42+.04*sin(clock*18.0))
	for i in range(2,people.size()):
		people[i].avatar.look_at_point(centre.origin+Vector3.UP*1.2,1.0)
	_camera(false)
	_bars.queue_redraw()
	for role in 2:
		bout.sides[role].shown = lerpf(bout.sides[role].shown,bout.sides[role].balance,1.0-exp(-7.0*delta))
	pads.pad("heavy").off = bout.sides[0].stamina < .14
	pads.pad("dodge").off = bout.sides[0].stamina < .10
	bar()


func _stand() -> void:
	var turn := Basis(Vector3.UP,.5*sin(_turn*2.0))*centre.basis
	for role in 2:
		var k := 1.0 if role == 0 else -1.0
		var side = bout.sides[role]
		var in_ := 0.0
		if stage == "fight" and Bout.MOVES.has(side.state):
			var move: Dictionary = Bout.MOVES[side.state]
			in_ = smoothstep(move.lands*.45,move.lands*.96,side.time)*(1.0-smoothstep(move.lands+.10,move.ends+.06,side.time))
		_near[role] = lerpf(_near[role],in_*LUNGE,.6)
		people[role].stand(centre.origin+turn*Vector3(0,.0,k*(GAP*.5+_push[role]-_near[role])),turn.get_euler().y+(0.0 if role == 0 else PI))


func _camera(at_once: bool) -> void:
	_punch = move_toward(_punch,0.0,.016*2.6)
	var middle: Vector3 = (people[0].place+people[1].place)*.5
	var turn := Basis(Vector3.UP,.32*sin(_turn*2.0))*centre.basis
	var side: Vector3 = turn.x*_side
	# A little behind the player, so that the other's face is seen.
	var back: Vector3 = turn.z*.62
	var reach := 3.05-_punch*.42
	if stage in ["down","up"]: reach = 3.0
	elif stage in ["bow","touch"]: reach = 3.5
	elif stage in ["shake","cheer"]: reach = 2.75
	var look: Vector3 = middle+Vector3.UP*(1.06 if stage != "down" else .74)
	view(middle+(side+back).normalized()*reach+Vector3.UP*(1.42 if stage != "down" else 1.15),look,46.0-_punch*5.0,60.0 if at_once else 5.5)


func _happened(what: String, who: int, data: Dictionary) -> void:
	var one: Figure = people[who]
	var other: Figure = people[1-who]
	var spot := (one.place+other.place)*.5+Vector3.UP*1.30
	match what:
		"move":
			var move: Dictionary = Bout.MOVES[data.move]
			one.play(move.clip,data.pace,.09)
			sound("whoosh_heavy" if data.move == "heavy" else "whoosh",null,-2)
		"rest":
			one.play("spar_block" if data.block else "spar_guard",1.0,.18)
		"block":
			one.play("spar_block",1.0,.07)
		"dodge":
			one.play("spar_dodge_r" if data.way > 0 else "spar_dodge_l",1.0,.07)
			sound("cloth")
		"hit":
			var strong: bool = data.move == "heavy"
			one.play("spar_reel" if bout.sides[who].state == "reel" else "spar_hit",1.0,.05)
			_push[who] = minf(_push[who]+(.34 if strong else .10),.42)
			_impact(spot,.115 if strong else .06,.055 if strong else .022,1.0 if strong else .45)
			sound("punch_heavy" if strong else "punch")
			if strong or data.chain >= 3:
				sound("crowd_ooh",null,-5)
				_watchers("cheer" if strong else "clap")
			if who == 1:
				if data.open and strong: word("What an opening",Kit.LIME)
				elif data.chain >= 3: word("%d in a row"%data.chain,Kit.LIME,.7)
				elif strong: word("Strong",Kit.LIME,.7)
			one.avatar.react("surprise")
		"blocked":
			one.play("spar_blocked",1.0,.04)
			_push[who] = minf(_push[who]+.07,.42)
			_impact(spot,.035,.012,.15)
			sound("block")
		"broken":
			one.play("spar_reel",1.0,.05)
			_push[who] = minf(_push[who]+.30,.42)
			_impact(spot,.09,.045,.8)
			sound("punch_heavy",null,-3)
			word("Guard broken" if who == 1 else "Dodge the heavy one",Kit.LIME if who == 1 else Kit.CORAL)
		"perfect":
			one.play("spar_blocked",1.0,.04)
			other.play("spar_hit",.62,.06)
			_impact(spot,.12,.03,.7)
			_slow = .22
			sound("block",null,3)
			sound("confirm",null,-6)
			word("Perfect guard" if who == 0 else "They saw it coming",Kit.LIME if who == 0 else Kit.CORAL)
		"missed":
			one.play("spar_hit",.60,.16)
			_slow = .16
			word("Now!" if who == 1 else "Missed",Kit.LIME if who == 1 else Kit.CORAL,.7)
		"puff":
			one.play("spar_puff",1.1,.2)
			word("Catch your breath" if who == 0 else "%s is out of breath"%rival_name(),Kit.CORAL if who == 0 else Kit.LIME)
		"down":
			stage = "down"
			time = 0.0
			one.play("spar_down",1.0,.06)
			other.play("spar_guard",1.0,.3)
			_impact(spot,.16,.05,1.0)
			_push[who] = .30
			sound("mat_fall",null,2)
			sound("ring_bell")
			sound("crowd_cheer",null,-6)
			_watchers("cheer")
			one.avatar.react("laugh")
			var mine := who == 1
			word(("Time! " if data.time else "")+("Your round" if mine else "%s takes the round"%rival_name()),Kit.LIME if mine else Kit.CORAL,1.8)
			say(["Ha! Good one!","Ow, my pride!","Well done!"].pick_random() if mine else ["Up you get!","You had me worried.","Nice try!"].pick_random())


func _impact(spot: Vector3, pause: float, amount: float, lean: float) -> void:
	for one: Figure in [me(),them()]:
		one.freeze(pause)
	shake(amount)
	_punch = maxf(_punch,lean)
	_sparks.global_position = spot
	_sparks.amount = 8 if amount < .03 else 18
	_sparks.restart()
	_sparks.emitting = true
	if amount > .04 and OS.has_feature("mobile"):
		Input.vibrate_handheld(30)


func _watchers(what: String) -> void:
	for i in range(2,people.size()):
		var one: Figure = people[i]
		one.act("")
		one.avatar.react("laugh")
		if dice.randf() < .75:
			one.act(what)


func _shake_hands() -> void:
	stage = "shake"
	time = 0.0
	_push = [0.0,0.0]
	pads.hide()
	for role in 2:
		people[role].let_go()
	centre.basis = Basis(Vector3.UP,people[0].yaw)
	face_off(1.02)
	var size: float = (game.together.own_size(me().avatar)+game.together.own_size(them().avatar))*.5
	for role in 2:
		people[role].size(size)
		people[role].play("handshake_a_"+people[1-role].avatar.get_model(),1.0,.3)
	say("Good fight. Really.")


func _celebrate() -> void:
	stage = "cheer"
	time = 0.0
	_turn = 0.0
	# The winner turns to the camera with the cup, the other one steps aside.
	var side: Vector3 = centre.basis.x*_side
	var apart := centre.basis.z
	for role in 2:
		var k := 1.0 if role == 0 else -1.0
		var to: Vector3 = side*1.0+apart*(.25 if role == bout.winner else -k*.9)
		people[role].stand(centre.origin+apart*k*(.55 if role == bout.winner else .85)-side*(0.0 if role == bout.winner else .25),atan2(-to.x,-to.z))
	people[bout.winner].show_cup()
	people[1-bout.winner].act("clap")
	_watchers("clap")
	sound("crowd_cheer",null,-3)
	word("You win" if bout.winner == 0 else "%s wins"%rival_name(),Kit.LIME if bout.winner == 0 else Kit.CORAL,2.2)


func _finish() -> void:
	var won := bout.winner == 0
	var mine = bout.sides[0]
	var score: int = roundi(mine.wins*300+mine.balance*2+bout.landed_hits*10+bout.perfect*40) if won else bout.landed_hits*10+bout.perfect*40
	end({"won":won,"score":score,"lines":["Rounds   %d : %d"%[mine.wins,bout.sides[1].wins],"%d clean hits   ·   %d perfect guards"%[bout.landed_hits,bout.perfect]],
		"stars":(1+int(bout.sides[1].wins == 0)+int(bout.perfect >= 2)) if won else 0,"back":false})


# --------------------------------------------------------------------- the bars

func _paint() -> void:
	var wide := _bars.size.x
	var middle := wide*.5
	var shown := stage in ["fight","down","up","touch"]
	if not shown:
		return
	var span := minf(360.0,middle-190.0)
	for who in 2:
		var side = bout.sides[who]
		var out := -1.0 if who == 0 else 1.0
		var x := middle-64.0-span if who == 0 else middle+64.0
		var tint := BLUE if who == 0 else RED
		_bars.draw_style_box(Kit.box(Color("10131de6"),14),Rect2(x-10,16,span+20,58))
		var title := "You" if who == 0 else rival_name()
		_bars.draw_string(Kit.bold(),Vector2(x,37),title,HORIZONTAL_ALIGNMENT_LEFT if who == 0 else HORIZONTAL_ALIGNMENT_RIGHT,span,18,Kit.IVORY)
		for k in Bout.NEEDED:
			var dot := Vector2(x+span-10-k*22 if who == 0 else x+10+k*22,31)
			_bars.draw_circle(dot,7,Kit.LIME if side.wins > k else Color("3a4055"),true,-1,true)
		_bars.draw_style_box(Kit.box(Color("3a4055"),6),Rect2(x,43,span,13))
		var long: float = span*clampf(side.shown/100.0,0,1)
		if long > 6.0:
			_bars.draw_style_box(Kit.box(Kit.IVORY,6),Rect2(x+(span-long if who == 0 else 0.0),43,long,13))
		long = span*clampf(side.balance/100.0,0,1)
		if long > 6.0:
			_bars.draw_style_box(Kit.box(tint,6),Rect2(x+(span-long if who == 0 else 0.0),43,long,13))
		long = span*.72*clampf(side.stamina,0,1)
		_bars.draw_style_box(Kit.box(Color("3a4055"),3),Rect2(x+(span*.28 if who == 0 else 0.0),61,span*.72,6))
		if long > 3.0:
			_bars.draw_style_box(Kit.box(Kit.GOLD,3),Rect2(x+(span-long if who == 0 else 0.0),61,long,6))
	_bars.draw_circle(Vector2(middle,45),40,Color("10131de6"),true,-1,true)
	_bars.draw_string(Kit.bold(),Vector2(middle-40,54),str(ceili(maxf(0.0,bout.left))),HORIZONTAL_ALIGNMENT_CENTER,80,27,Kit.IVORY)


# ------------------------------------------------------------------- by itself

var _plan := 0.0
func demo(delta: float, skill: float) -> void:
	if stage != "fight":
		return
	var mine = bout.sides[0]
	var other = bout.sides[1]
	_plan -= delta
	var coming: bool = Bout.MOVES.has(other.state) and not other.landed
	if coming and skill > .5:
		var to_go: float = (Bout.MOVES[other.state].lands-other.time)/other.pace
		if other.state == "heavy" and to_go < .22 and mine.state != "dodge": bout.dodge(0)
		elif other.state != "heavy" and to_go < .15 and not mine.blocking: bout.guard(0,true)
		return
	if mine.blocking:
		bout.guard(0,false)
	if skill > .2 and _plan <= 0.0 and mine.stamina > .3:
		if other.state in ["open","puff","block"]: bout.heavy(0)
		else: bout.strike(0)
		_plan = .1 if skill > .5 else 1.4
