extends "res://play/round.gd"
## Arm wrestling at a high table. A light runs along the bar: a push counts most while it
## crosses the green part, and hardly anywhere else. The other one gathers strength and
## then drives; holding on at that moment costs less ground. Best of three.
const Strain := ["creak","cloth"]
var lean := 0.0                  # -1 lost, 1 won, of this round
var power := 1.0                 # breath of the player
var theirs := 1.0
var needle := 0.0
var drive_ := 0.0                # seconds left of their drive
var rest_ := 2.2                 # until they gather for the next one
var warn := 0.0
var holding_on := false
var wins := [0,0]
var stage := "grip"              # grip, push, over
var time := 0.0
var _speed := 1.5
var _seen := 0.0
var _bar_: Control
var _flash := 0.0
var _good := 0
var _size := 1.0
var _groan := 0.0


func begin() -> void:
	cast(2)
	face_off(.98)
	var table := Props.model("bar_table")
	if not table: table = Props.make("table")
	set_.add_child(table)
	table.global_transform = centre
	table.scale = Vector3(.76,1.0,.76)   # two people reach across it
	_size = (game.together.own_size(me().avatar)+game.together.own_size(them().avatar))*.5
	for role in 2:
		people[role].size(_size)
	var eye := clear_view(centre.origin+Vector3.UP*1.2,centre.basis.x,[0.0,PI,.5,-.5,PI-.5,PI+.5],2.2,.3)
	var way := (eye-centre.origin)*Vector3(1,0,1)
	gather(2,1.55,-way.normalized())
	view(centre.origin+(way.normalized()*2.15+centre.basis.z*.55)+Vector3.UP*1.62,centre.origin+Vector3.UP*1.22,40.0,8.0)
	pads.add("push",Vector2(122,118),146,"Push",KEY_J,Color("d8483f"))
	pads.add("hold",Vector2(268,86),112,"Hold",KEY_K,Color("3567c9"))
	_bar_ = Control.new()
	_bar_.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_bar_)
	_bar_.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bar_.draw.connect(_paint)
	hint("Push when the light is in the green. Hold while they drive.",8.0)
	say(["Be gentle with me.","Elbow stays on the table!","This will be quick."][strength])


func step(delta: float) -> void:
	time += delta
	_flash = maxf(0.0,_flash-delta)
	match stage:
		"grip":
			if time > 1.6:
				stage = "push"
				time = 0.0
				lean = 0.0
				rest_ = dice.randf_range(1.6,2.6)
				sound("whistle",null,-6)
				word("Go!",Kit.LIME,.7)
		"push": _push_on(delta)
		"over":
			if time > 1.9:
				if maxi(wins[0],wins[1]) >= 2: _finish()
				else:
					stage = "grip"
					time = 0.0
					power = 1.0
					theirs = minf(1.0,theirs+.5)
					lean = 0.0
	_seen = lerpf(_seen,lean,1.0-exp(-9.0*delta))
	var tremble := (.012+.03*absf(lean))*sin(clock*37.0)*float(stage == "push")
	# The clip is a scale: 0 s the player has lost, 2 s even, 4 s won.
	for role in 2:
		var one: Figure = people[role]
		var id := "arm_wrestle_%s_%s"%["a" if role == 0 else "b",people[1-role].avatar.get_model()]
		if stage == "over" and time > .7:
			var up: bool = (lean > 0.0) == (role == 0)
			if one.clip != "": one.act("celebrate" if up else "clap")
			continue
		if one.clip != id: one.play(id,1.0,.3)
		one.rate = 0.0
		one.at = clampf(2.0+(_seen+tremble)*1.98,.02,3.9)
	bar("You   %d"%wins[0],"First to two","%s   %d"%[rival_name(),wins[1]])
	_bar_.queue_redraw()
	view(_view.eye,_view.look,40.0-4.0*absf(_seen),3.0)
	for i in range(2,people.size()):
		people[i].avatar.look_at_point(centre.origin+Vector3.UP*1.3,.6)


func _push_on(delta: float) -> void:
	needle += delta*_speed
	power = minf(1.0,power+delta*(.10 if holding_on else .17))
	theirs = minf(1.0,theirs+delta*.06)
	rest_ -= delta
	if rest_ <= .55 and warn <= 0.0 and drive_ <= 0.0:
		warn = .55
		word("%s takes a breath"%rival_name(),Kit.CORAL,.55)
	warn -= delta
	if rest_ <= 0.0:
		drive_ = dice.randf_range(.9,1.5)
		rest_ = drive_+dice.randf_range(1.7,3.2)*[1.25,1.0,.8][strength]
		sound("creak",null,-2)
	var force: float = [.075,.105,.135][strength]
	if drive_ > 0.0:
		drive_ -= delta
		theirs = maxf(.25,theirs-delta*.16)
		force *= 3.1
		shake(.006)
	force *= .55+.45*theirs
	if holding_on:
		force *= .28
		power = maxf(0.0,power-delta*.12)
	lean -= force*delta*(1.0+.25*absf(minf(0.0,lean)))
	_groan -= delta
	if absf(lean) > .6 and _groan <= 0.0:
		_groan = 1.6
		sound("creak",null,-8)
	if absf(lean) >= 1.0:
		var mine := lean > 0.0
		lean = signf(lean)
		wins[0 if mine else 1] += 1
		stage = "over"
		time = 0.0
		holding_on = false
		shake(.03)
		sound("mat_fall",null,-4)
		sound("crowd_cheer",null,-6)
		word("Down it goes!" if mine else "%s has it"%rival_name(),Kit.LIME if mine else Kit.CORAL,1.6)
		say("Ha! Strong!" if mine else "Again?")


## Where the light is on the bar, 0 to 1 and back, and how good that is.
func spot() -> float:
	return .5+.5*sin(needle*TAU*.5)

func fine() -> float:
	return absf(spot()-_target())

func _target() -> float:
	return .5+.30*sin(floorf(needle*.5+.25)*2.4)


func pressed(id: String) -> void:
	if stage != "push": return
	if id == "hold":
		holding_on = true
		return
	if holding_on: return
	var off := fine()
	var gain := .20 if off < .07 else (.115 if off < .15 else .02)
	if drive_ > 0.0: gain *= .55
	lean += gain*(.45+.55*power)
	power = maxf(0.0,power-(.09 if off < .15 else .16))
	_flash = .22
	if off < .15:
		_good += 1
		_speed = minf(2.3,_speed+.035)
		sound("cloth",null,-3)
		shake(.009)
	else:
		sound("error",null,-10)


func released(id: String) -> void:
	if id == "hold": holding_on = false


func _finish() -> void:
	var won: bool = wins[0] > wins[1]
	end({"won":won,"score":wins[0]*100+_good*5,"stars":(2+int(wins[1] == 0)) if won else 0,"lines":["Rounds   %d : %d"%wins,"%d good pushes"%_good],"back":false})


func _paint() -> void:
	if stage == "over": return
	var wide := 420.0
	var x := _bar_.size.x*.5-wide*.5-60.0
	var y := _bar_.size.y-150.0
	_bar_.draw_style_box(Kit.box(Color("10131de6"),20),Rect2(x-18,y-16,wide+36,84))
	_bar_.draw_style_box(Kit.box(Color("3a4055"),9),Rect2(x,y,wide,24))
	var middle := x+wide*_target()
	_bar_.draw_style_box(Kit.box(Color("6d8f2c"),8),Rect2(maxf(x,middle-wide*.15),y,minf(wide*.30,x+wide-maxf(x,middle-wide*.15)),24))
	_bar_.draw_style_box(Kit.box(Kit.LIME,6),Rect2(middle-wide*.07,y,wide*.14,24))
	_bar_.draw_circle(Vector2(x+wide*spot(),y+12),17 if _flash <= 0.0 else 21,Kit.IVORY,true,-1,true)
	_bar_.draw_string(Kit.bold(),Vector2(x,y+54),"Breath",HORIZONTAL_ALIGNMENT_LEFT,80,16,Kit.MUTED)
	_bar_.draw_style_box(Kit.box(Color("3a4055"),4),Rect2(x+72,y+43,wide-72,9))
	_bar_.draw_style_box(Kit.box(Kit.GOLD if power > .3 else Kit.CORAL,4),Rect2(x+72,y+43,maxf(8.0,(wide-72)*power),9))
	if drive_ > 0.0 or warn > 0.0:
		_bar_.draw_style_box(Kit.box(Color(Kit.CORAL,.9),14),Rect2(x+wide*.5-105,y-62,210,38))
		_bar_.draw_string(Kit.bold(),Vector2(x+wide*.5-105,y-36),"Hold on!",HORIZONTAL_ALIGNMENT_CENTER,210,19,Kit.INK)


var _demo_wait := 0.0
func demo(delta: float, skill: float) -> void:
	if stage != "push": return
	_demo_wait -= delta
	if skill > .5:
		if (drive_ > 0.0) != holding_on:
			if drive_ > 0.0: pressed("hold")
			else: released("hold")
		elif not holding_on and fine() < .06 and _demo_wait <= 0.0 and power > .15:
			pressed("push")
			_demo_wait = .3
	elif skill > .2 and _demo_wait <= 0.0:
		pressed("push")
		_demo_wait = .7
