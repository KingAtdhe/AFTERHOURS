extends "res://play/round.gd"
## The fashion show: a theme, a walk, a pose, and three residents with cards. What they
## say is true for the clothes (taste.gd), and their taste follows their nature.
const Taste := preload("res://play/taste.gd")
const Garments := preload("res://actor/garments.gd")
const POSES := [["stance","Classic"],["blow_kiss","Charming"],["flex","Strong"],["curtsy","Graceful"]]
var stage := "theme"             # theme, walk, pose, judge, over
var time := 0.0
var theme := "party"
var pose := ""
var worn: Array = []
var verdicts: Array = []
var total := 0
var _panel: PanelContainer
var _told := 0
var _start := Vector3.ZERO
var _seen := false
var _outfit := 0


func begin() -> void:
	var life = game.profile.life
	cast(3 if not rival else 2)
	while people.size() < 4:
		var more: Array = games.visitors().filter(func(id): return not people.slice(1).any(func(one): return one.node.person.id == id))
		add_person(games.invite(more.pick_random()))
	var keys := Taste.THEMES.keys()
	# Another theme each time, the same order for nobody.
	theme = keys[(int(life.stats.get("g_fashion",0))*3+int(life.stats.get("day",0)))%keys.size()]
	worn = Taste.pieces(game.profile,game.avatar.get_model())
	_outfit = hash(worn.map(func(one): return [one.id,one.colour]))%9_000_000
	_seen = int(life.stats.get("fashion_last",-1)) == _outfit
	var ahead := -centre.basis.z
	_start = centre.origin-ahead*1.75
	me().stand(_start,centre.basis.get_euler().y)
	for i in 3:
		var way := ahead.rotated(Vector3.UP,.42+i*.46)
		people[i+1].stand(centre.origin+way*1.95,atan2(way.x,way.z))
		people[i+1].act("")
	for k in POSES.size():
		pads.add(POSES[k][0],Vector2(112+(k%2)*122,104+(k/2)*122),112,POSES[k][1],KEY_1+k,[Color("4a5670"),Color("c0489a"),Color("d8483f"),Color("3567c9")][k])
	pads.hide()
	pads.enabled = false
	_note(Taste.THEMES[theme].title,"Three judges, thirty points. They look at pieces, colours and the theme.")
	_shoot(true)
	hint("Tap to walk",8.0)


## The judges stand on the player's left, the camera works from the right.
func _shoot(now := false) -> void:
	var ahead := -centre.basis.z
	var right := centre.basis.x
	match stage:
		"judge","over":
			var on: Vector3 = people[clampi(_told,1,3)].place if stage == "judge" else people[2].place
			var eye: Vector3 = centre.origin+right*1.35+ahead*.15+Vector3.UP*1.55
			var to: Vector3 = on.lerp(people[2].place,.5)+Vector3.UP*1.30
			# To the right of what is written about them.
			view(eye,to+Vector3.UP.cross((to-eye).normalized())*.75,48.0,3.4)
		_:
			view(centre.origin+ahead*2.35+right*.75+Vector3.UP*1.28,me().place+Vector3.UP*.98+right*(.55 if stage == "theme" else .10),43.0,60.0 if now else 3.4)


func _note(title: String, words: String) -> void:
	if is_instance_valid(_panel): _panel.queue_free()
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel",Kit.box(Color("10131df0"),22,20))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_panel)
	Kit.place(_panel,Rect2(34,-120,450,0),Vector2(0,.5))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	_panel.add_child(column)
	Kit.text(column,"Today's theme" if stage == "theme" else "The judges",17,Kit.LIME)
	Kit.text(column,title,27,Kit.IVORY,true)
	if words:
		var text := Kit.text(column,words,18,Kit.MUTED)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 410


func _input(event: InputEvent) -> void:
	if stage == "theme" and time > .6 and (event is InputEventScreenTouch and event.pressed or event is InputEventMouseButton and event.pressed or event is InputEventKey and event.pressed and event.keycode != KEY_ESCAPE):
		if not (get_viewport().gui_get_hovered_control() is Button): _go()


func _go() -> void:
	stage = "walk"
	time = 0.0
	if is_instance_valid(_panel): _panel.queue_free()
	_hint_box.hide()


func pressed(id: String) -> void:
	if stage != "pose" or pose: return
	pose = id
	time = 0.0
	me().act(id)
	sound("camera")
	sound("crowd_ooh",null,-8)
	pads.hide()


func step(delta: float) -> void:
	time += delta
	match stage:
		"theme":
			if time > 8.0: _go()
		"walk":
			var goal := centre.origin
			var left := goal-me().place
			if left.length() > .03 and time < 8.0:
				me().place += left.limit_length(1.05*delta)
				me().walk(1.05)
			else:
				stage = "pose"
				time = 0.0
				me().act("")
				pads.show()
				pads.enabled = true
				hint("Strike a pose",5.0)
		"pose":
			if pose == "" and time > 6.0: pressed("stance")
			if pose and time > 2.6: _judge()
		"judge":
			var turn := int(time/3.4)
			if turn >= 3 and time > 11.0:
				stage = "over"
				time = 0.0
				sound("crowd_cheer",null,-4)
				if total >= 22: me().show_cup()
				else: me().act("celebrate" if total >= 18 else "bow")
				for i in 3:
					people[i+1].let_go()
					people[i+1].act("clap")
			elif turn >= _told and _told < 3: _tell(_told)
		"over":
			if time > 2.6: _finish()
	if over: return
	for i in _told:
		if people[i+1].clip == "card_up" and people[i+1].at > 1.4: people[i+1].rate = 0.0   # it stays up
	for i in 3: people[i+1].avatar.look_at_point(me().head(),.6)
	bar("",Taste.THEMES[theme].title if stage != "theme" else "","%d points"%total if stage in ["judge","over"] else "")
	_shoot()


func _judge() -> void:
	stage = "judge"
	time = 0.0
	_told = 0
	var used := []
	for i in 3:
		var one: Node3D = people[i+1].node
		var verdict := Taste.judge(theme,worn,one.mind.nature,games.temper(one),pose,_seen,used)
		used.append(verdict.why)
		verdict["name"] = one.person.name
		verdicts.append(verdict)
	me().act("")
	me().stand(centre.origin,centre.basis.get_euler().y)


func _tell(i: int) -> void:
	_told = i+1
	var verdict: Dictionary = verdicts[i]
	var one: Figure = people[i+1]
	total += verdict.score
	var board := Props.make("card")
	var number := Label3D.new()
	number.text = str(verdict.score)
	number.font_size = 110
	number.pixel_size = .00115
	number.modulate = Color("242239")
	number.outline_size = 0
	number.position = Vector3(0,.31,.0055)
	board.add_child(number)
	# The stick runs along the fingers; the number looks where the palm looks.
	one.hold(board,"Right",.95,.02)
	one.play("card_up",1.0,.2)
	one.node.voice(verdict.why)
	sound("tap" if verdict.score < 8 else "confirm")
	var lines := ""
	for k in i+1: lines += "%s   %d\n%s\n"%[verdicts[k].name,verdicts[k].score,verdicts[k].why]
	_note("%d points"%total,lines.strip_edges())


func _finish() -> void:
	game.profile.life.stats["fashion_last"] = _outfit
	var lines := []
	for verdict: Dictionary in verdicts: lines.append("%s, %d: %s"%[verdict.name,verdict.score,verdict.why])
	end({"won":total >= 18,"score":total*10,"worth":clampf((total-6)/20.0,.15,1.0),"stars":int(total >= 14)+int(total >= 20)+int(total >= 26),"title":"%d of 30 points"%total,"lines":lines,"back":false})


func demo(_delta: float, skill: float) -> void:
	if stage == "theme" and time > 1.0: _go()
	elif stage == "pose" and pose == "" and time > .5: pressed("stance" if skill > .5 else "flex")
