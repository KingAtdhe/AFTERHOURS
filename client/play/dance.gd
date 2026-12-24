extends "res://play/round.gd"
## Dance battle: the other one shows moves, the player answers them on the beat, then
## leads with moves of their own. Three rounds; the people around decide how loud it gets.
const MOVES := ["dance_wave","dance_disco","dance_stomp","dance_robot"]
const NAMES := ["Wave","Disco","Stomp","Robot"]
const TINTS := [Color("4aa8c9"),Color("c0489a"),Color("d8783f"),Color("6a62cf")]
const KEYS := [KEY_D,KEY_F,KEY_J,KEY_K]
const TRACK := "res://assets/audio/music_club.ogg"
const FIRST_BEAT := preload("res://game/audio.gd").FIRST_BEAT
const BEAT := .5
const WINDOW := .26              # seconds beside the beat that still count
const LONG := [4,5,6]            # moves in each round
var own_music := true

var beat := -4.0
var round_ := 0
var part := "count"              # count, show, answer, lead, reply, end
var from := 0.0                  # beat at which this part began
var moves: Array = []            # of this part
var done: Array = []             # marks for each: null, 0 miss, 1 good, 2 perfect
var scores := [0,0]
var heat := .25                  # of the people around
var hits := 0
var chances := 0
var _next := 0
var _music := AudioStreamPlayer.new()
var _strip: Control
var _angle := 0.0
var _latency := 0.0
var _still := [0.0,0.0]
var _mine := ""


func begin() -> void:
	cast(3)
	face_off(1.7)
	var right := centre.basis.x
	var eye := clear_view(centre.origin+Vector3.UP*1.1,right,[0.0,PI],3.6,.4)
	if (eye-centre.origin).dot(right) < 0.0:
		_angle = PI
	gather(2,2.0,-right*(1.0 if _angle == 0.0 else -1.0))
	for k in 4:
		pads.add(str(k),[Vector2(330,92),Vector2(216,92),Vector2(102,92),Vector2(159,196)][k],106,NAMES[k],KEYS[k],TINTS[k])
	_strip = Control.new()
	_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_strip)
	_strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_strip.draw.connect(_paint)
	_music.stream = load(TRACK)
	_music.bus = "Music" if AudioServer.get_bus_index("Music") >= 0 else "Master"
	add_child(_music)
	_latency = AudioServer.get_output_latency()
	if game.audio.live and OS.get_environment("AFTERHOURS_TEST") != "1":   # tests keep time by the clock
		_music.play()
	Kit.place(_hint_box,Rect2(0,96,0,0),Vector2(.5,0))
	hint("Watch the moves, then tap the same ones on the beat.",7.0)
	say(["Okay, be kind.","Keep up with this!","You are going to need water."][strength])


## Beats into the track, from the sound itself when there is any.
func _time(delta: float) -> void:
	if _music.playing:
		var heard := (_music.get_playback_position()+AudioServer.get_time_since_last_mix()-_latency-FIRST_BEAT)/BEAT-4.0
		beat = heard if absf(heard-beat) > .5 else lerpf(beat+delta/BEAT,heard,.12)
	else:
		beat += delta/BEAT
	Emotes.tempo = 60.0/BEAT
	Emotes.beat = maxf(0.0,beat+4.0)


func step(delta: float) -> void:
	_time(delta)
	var here := beat-from
	match part:
		"count":
			if beat >= 0.0: _begin("show")
		"show":
			while _next < moves.size() and here >= _next*2:
				_dance(1,moves[_next])
				_next += 1
			if here >= moves.size()*2:
				people[1].act("")
				_begin("answer")
		"answer":
			_late(here)
			if here >= 2.0+moves.size()*2: _begin("lead")
		"lead":
			_late(here)
			if here >= 2.0+moves.size()*2: _begin("reply")
		"reply":
			while _next < moves.size() and here >= 1.0+_next*2:
				var able_: bool = dice.randf() < [.62,.76,.88][strength] and moves[_next] >= 0
				if able_: _dance(1,moves[_next])
				else: _stumble(1)
				_mark(1,2 if able_ and dice.randf() < [.3,.45,.7][strength] else int(able_),50)
				done[_next] = int(able_)*2
				_next += 1
			if here >= 2.0+moves.size()*2:
				round_ += 1
				if round_ >= 3: _close()
				else: _begin("show")
		"end":
			if here >= 7.0: _finish()
	for who in 2:
		_still[who] -= delta
		if _still[who] <= 0.0 and people[who].action != "" and part != "end":
			people[who].act("")
	heat = move_toward(heat,.25,delta*.018)
	for i in range(2,people.size()):
		people[i].avatar.look_at_point(people[1 if part in ["show","reply"] else 0].head(),.6)
	bar("You   %d"%scores[0],"Round %d / 3"%mini(round_+1,3),"%s   %d"%[rival_name(),scores[1]])
	_strip.queue_redraw()
	var who: Figure = people[1 if part in ["show","reply"] else 0]
	var side := Vector3(cos(_angle),0,-sin(_angle)).rotated(Vector3.UP,centre.basis.get_euler().y+.30*sin(clock*.35))
	var focus := centre.origin.lerp(who.place,.45)+Vector3.UP*1.02
	view(focus+side*3.55+Vector3.UP*(.42+.10*sin(clock*.5)),focus,47.0-2.5*maxf(0.0,1.0-fposmod(beat,1.0)*3.0)*heat,3.5)


func _begin(what: String) -> void:
	part = what
	from = floorf(beat+.01)
	_next = 0
	match what:
		"show":
			moves.clear()
			for k in LONG[round_]:
				var pick := dice.randi()%4
				while k > 0 and pick == moves[k-1]:
					pick = dice.randi()%4
				moves.append(pick)
			word("%s leads"%rival_name(),Kit.CORAL,1.2)
		"answer": word("Your turn",Kit.LIME,1.1)
		"lead":
			var long: int = LONG[round_]
			moves.clear()
			for k in long: moves.append(-1)
			word("Now show yours",Kit.LIME,1.1)
			if round_ == 0: hint("Any moves you like, on the beat. Change them often.",5.0)
		"reply": word("Can %s follow?"%rival_name(),Kit.CORAL,1.1)
	done.clear()
	for k in moves.size(): done.append(null)
	for k in moves.size() if what == "show" else 0:
		# What the leader shows is worth something too.
		scores[1] += roundi([26,32,38][strength]*dice.randf_range(.85,1.1))


## A place that was let pass.
func _late(here: float) -> void:
	while _next < moves.size() and here > 2.0+_next*2+WINDOW/BEAT:
		done[_next] = 0
		chances += 1
		_mark(0,0,0)
		_next += 1


func pressed(id: String) -> void:
	if part not in ["answer","lead"] or _next >= moves.size():
		return
	var move := int(id)
	var off := absf(beat-from-2.0-_next*2)*BEAT
	if off > WINDOW:
		if beat-from > 1.2:
			word("Wait for the beat",Kit.MUTED,.5)
		return
	var right := true
	if part == "answer":
		right = moves[_next] == move
	else:
		right = _next == 0 or moves[_next-1] != move
		moves[_next] = move
	chances += 1
	var mark := 0 if part == "answer" and not right else (2 if off < WINDOW*.42 else 1)
	done[_next] = mark
	if mark == 0:
		_stumble(0)
	else:
		_dance(0,move)
		hits += 1
	_mark(0,mark,50 if part == "answer" else (40 if right else 18))
	_next += 1


func _dance(who: int, move: int) -> void:
	people[who].act(MOVES[move])
	_still[who] = 1.12
	people[who].avatar.react("smile")


func _stumble(who: int) -> void:
	people[who].act("shrug")
	_still[who] = 1.0


func _mark(who: int, mark: int, worth: int) -> void:
	scores[who] += roundi(worth*[0.0,.65,1.0][mark])
	if who == 0:
		if mark: word(["","Good","Perfect"][mark],Kit.LIME if mark == 2 else Kit.IVORY,.45)
		else: word("Missed",Kit.CORAL,.45)
	heat = clampf(heat+[-.08,.035,.07][mark],0.0,1.0)
	if mark == 2 and heat > .55 and dice.randf() < .5:
		sound("crowd_ooh",null,-9+heat*6)
		for i in range(2,people.size()):
			people[i].act(["clap","cheer","dance_hands_up"][dice.randi()%(3 if heat > .75 else 2)])
	elif heat < .4:
		for i in range(2,people.size()):
			if people[i].action.begins_with("dance"): people[i].act("")


func _close() -> void:
	part = "end"
	from = beat
	var winner := 0 if scores[0] > scores[1] else 1 if scores[1] > scores[0] else -1
	pads.hide()
	for who in 2:
		people[who].act("celebrate" if who == winner else "clap" if winner >= 0 else "bow")
	for i in range(2,people.size()): people[i].act("cheer")
	sound("crowd_cheer")
	word("You own the floor" if winner == 0 else "%s takes it"%rival_name() if winner == 1 else "Both of you!",Kit.LIME if winner == 0 else Kit.CORAL,3.0)


func _finish() -> void:
	_music.stop()
	var share := hits/float(maxi(chances,1))
	end({"won":true if scores[0] > scores[1] else false if scores[1] > scores[0] else null,"score":scores[0],"stars":int(share > .5)+int(share > .75)+int(share > .92),
		"lines":["%d : %d points"%scores,"%d of %d moves on the beat"%[hits,chances]],"back":false})


func close(back := true) -> void:
	_music.stop()
	Emotes.beat = -1.0
	super(back)


func _paint() -> void:
	if part in ["count","end"]:
		return
	var here := beat-from
	var count := moves.size()
	var lead := 0.0 if part == "show" else 1.0 if part == "reply" else 2.0
	var cell := 84.0
	var left := _strip.size.x*.5-count*cell*.5
	var top := _strip.size.y-118.0
	left = minf(left,_strip.size.x-420.0-count*cell) if part in ["answer","lead"] else left
	left = maxf(left,26.0)
	_strip.draw_style_box(Kit.box(Color("10131de6"),22),Rect2(left-14,top-14,count*cell+28,cell+28))
	for k in count:
		var box := Rect2(left+k*cell+5,top+5,cell-10,cell-10)
		var known: bool = moves[k] >= 0 and (part != "show" or k < _next)
		var fill: Color = TINTS[moves[k]] if known else Kit.RAISED
		if part == "answer" and done[k] == null: fill = Color(fill,.55)
		if done[k] == 0: fill = Color("4a2a33")
		_strip.draw_style_box(Kit.box(fill,16,0,Kit.LIME if done[k] == 2 else Kit.IVORY if done[k] == 1 else Color.TRANSPARENT),box)
		if known:
			_strip.draw_string(Kit.bold(),box.position+Vector2(0,43),NAMES[moves[k]],HORIZONTAL_ALIGNMENT_CENTER,box.size.x,16,Kit.IVORY)
		# A ring that closes on the beat.
		var due := lead+k*2-here
		if part in ["answer","lead"] and done[k] == null and due < 2.0 and due > -.6:
			_strip.draw_arc(box.get_center(),30.0+34.0*maxf(0.0,due),0,TAU,40,Color(Kit.LIME,clampf(1.4-due*.6,0,1)),4.0,true)
	# How loud the people are.
	var x := 30.0
	_strip.draw_style_box(Kit.box(Color("10131de6"),14),Rect2(x-8,20,176,62))
	_strip.draw_string(Kit.bold(),Vector2(x+4,44),"Crowd",HORIZONTAL_ALIGNMENT_LEFT,150,17,Kit.IVORY)
	_strip.draw_style_box(Kit.box(Color("3a4055"),5),Rect2(x+4,56,152,11))
	_strip.draw_style_box(Kit.box(Kit.GOLD,5),Rect2(x+4,56,maxf(10.0,152*heat),11))


func demo(_delta: float, skill: float) -> void:
	if part in ["answer","lead"] and _next < moves.size() and skill > .2:
		var off := (beat-from-2.0-_next*2)*BEAT
		if off > -.02 and off < WINDOW and (skill > .5 or _next%2 == 0):
			pressed(str(moves[_next] if part == "answer" else (_next+round_)%4))
