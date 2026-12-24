extends "res://play/round.gd"
## Fishing: cast, wait for the float to go under, strike, then keep the line neither slack
## nor too tight until the fish is there. Five casts. What was caught goes into the book
## (fish.gd). With a resident beside, the better catch of both wins.
const Fish := preload("res://play/fish.gd")
const CASTS := 5
var stage := "idle"              # idle, cast, wait, bite, fight, show, lost, over
var time := 0.0
var casts := 0
var points := 0
var catches := 0
var fresh := 0
var best := ["",0.0,0]
var id := ""
var long := 0.0
var tension := .4
var near := 0.0                  # 0 far out, 1 landed
var pull := 0.0
var danger := 0.0
var where := "river"
var luck := 0.0
var theirs := 0
var _spot := Transform3D.IDENTITY
var _wait := 3.0
var _nibble := 0.0
var _nibbles := 0
var _float: Node3D
var _line: MeshInstance3D
var _thread := ImmediateMesh.new()
var _rods: Array = []
var _at := Vector3.ZERO           # the float
var _aim := Vector3.ZERO
var _fish: Node3D
var _gauge: Control
var _card: PanelContainer
var _reel := AudioStreamPlayer.new()
var _their_wait := 9.0
var _ring := 0.0
var _level := -.45                # of the water


func begin() -> void:
	var sea: Variant = game.room.get("water")
	if sea is Node3D and sea.visible: _level = sea.global_position.y
	where = Fish.water(game.district,games.snowy())
	var spots: Array[Transform3D] = games.water()
	spots.sort_custom(func(a,b): return a.origin.distance_squared_to(game.player.global_position) < b.origin.distance_squared_to(game.player.global_position))
	_spot = spots[0]
	centre = _spot
	cast()
	var side := _spot.basis.x
	var yaw := _spot.basis.get_euler().y
	me().stand(_spot.origin,yaw)
	if rival:
		them().stand(_spot.origin+side*(-1.25 if games.free_at(_spot.origin-side*1.25) else 1.25),yaw)
	for one: Figure in people:
		var rod := Props.make("rod")
		one.hold(rod,"Right",.82,.03)
		_rods.append(rod)
		one.play("fish_wait",1.0,.3)
	_float = Props.make("float")
	set_.add_child(_float)
	_float.hide()
	_line = MeshInstance3D.new()
	_line.mesh = _thread
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1,1,1,.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line.material_override = mat
	_line.top_level = true
	set_.add_child(_line)
	_gauge = Control.new()
	_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_gauge)
	_gauge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gauge.draw.connect(_paint)
	add_child(_reel)
	_reel.stream = game.audio._stream("reel",true)
	_reel.bus = "Effects"
	pads.add("act",Vector2(132,124),158,"Cast",KEY_J,Color("3567c9"))
	hint("Tap Cast. When the float goes under, strike at once.",9.0)
	_frame(true)


func _frame(at_once := false) -> void:
	var ahead := -_spot.basis.z
	var side := _spot.basis.x
	if stage in ["show","over"]:
		# Turned to the camera, to the right of the card.
		var face := me().forward()
		view(_spot.origin+face*2.15+Vector3.UP*1.45,_spot.origin+Vector3.UP*1.20+face.cross(Vector3.UP)*.42,42.0,7.0)
		return
	var look := _spot.origin+ahead*3.4+Vector3.UP*.55
	if stage in ["wait","bite","fight"]:
		look = look.lerp(_at,.45)
	var hand := -1.0 if rival and them().place.distance_to(_spot.origin+side) < 1.0 else 1.0
	view(_spot.origin-ahead*2.15+side*hand*1.85+Vector3.UP*1.95,look,48.0 if stage != "fight" else 44.0,60.0 if at_once else 3.0)


func pressed(_id: String) -> void:
	match stage:
		"idle": _cast()
		"wait":
			word("Too early",Kit.CORAL,.8)
			sound("whoosh")
			_lose("The hook came up empty.")
		"bite": _strike()
		"show":
			if time > .8: _next()
		"lost":
			if time > .5: _next()


func _cast() -> void:
	stage = "cast"
	time = 0.0
	casts += 1
	me().play("fish_cast",1.1,.15)
	_aim = _spot.origin-_spot.basis.z*dice.randf_range(4.2,6.4)+_spot.basis.x*dice.randf_range(-1.2,1.2)
	_aim.y = _level+.02
	if where == "ice": _aim = _spot.origin-_spot.basis.z*dice.randf_range(1.4,2.0)+Vector3.UP*.02


func step(delta: float) -> void:
	time += delta
	var act: Dictionary = pads.pad("act")
	match stage:
		"idle":
			act.title = "Cast"
			_float.hide()
		"cast":
			act.title = ""
			if time > .75 and time-delta <= .75:
				sound("cast")
				_float.show()
			if time > .75:
				var u := clampf((time-.75)/.65,0,1)
				_at = _tip(0).lerp(_aim,u)+Vector3.UP*sin(PI*u)*1.1
			if time > 1.45:
				stage = "wait"
				time = 0.0
				me().play("fish_wait",1.0,.3)
				_wait = dice.randf_range(2.2,6.8)
				_nibbles = dice.randi_range(0,2)
				_nibble = dice.randf_range(1.0,2.0)
				_ring = 1.0
				id = Fish.pick(where,preload("res://world/resident_cast.gd").part_of_day(game.room.hour),dice,luck)
				long = Fish.measure(id,dice)
		"wait":
			act.title = "Strike"
			_nibble -= delta
			if _nibble <= 0.0 and _nibbles > 0:
				_nibbles -= 1
				_nibble = dice.randf_range(.9,1.8)
				_ring = .7
				sound("tap",null,-14)
			_at = _aim+Vector3.UP*(.02*sin(clock*2.1)-(.035*_ring))
			if time > _wait:
				stage = "bite"
				time = 0.0
				_ring = 1.0
				sound("fish_splash",null,-4)
				word("Now!",Kit.LIME,.8)
				if OS.has_feature("mobile"): Input.vibrate_handheld(60)
		"bite":
			act.title = "Strike"
			_at = _aim+Vector3.DOWN*.10+Vector3(sin(clock*21.0),0,cos(clock*17.0))*.05
			if time > 1.15: _lose("It took the bait and left.")
		"fight": _fight(delta,act)
		"show":
			act.title = "Next" if casts < CASTS else "Done"
			if time > 1.05 and me().clip == "fish_show": me().rate = .0 if me().at > 1.7 else 1.0
		"lost":
			act.title = "Next" if casts < CASTS else "Done"
			if time > 2.6: _next()
	_ring = maxf(0.0,_ring-delta*1.4)
	_float.global_position = _at
	_float.visible = stage in ["cast","wait","bite","fight"] and (stage != "cast" or time > .75)
	_float.scale = Vector3.ONE*(1.0 if where == "ice" else 2.1)
	_draw_line()
	if rival: _beside(delta)
	bar("Cast %d / %d"%[clampi(casts,1,CASTS),CASTS],"%d points"%points,"%s   %d"%[rival_name(),theirs] if rival else "Book %d / %d"%[Fish.caught(game.profile.life),Fish.ITEMS.size()])
	_gauge.queue_redraw()
	_frame()


func _tip(who: int) -> Vector3:
	if who < _rods.size() and is_instance_valid(_rods[who]) and _rods[who].is_inside_tree():
		return _rods[who].global_transform*Vector3(1.835,0,0)
	return _spot.origin+Vector3.UP*2.0-_spot.basis.z


func _draw_line() -> void:
	_thread.clear_surfaces()
	if not _float.visible: return
	var from := _tip(0)
	var to := _at+Vector3.UP*.08
	var sag := .55 if stage in ["wait","bite"] else (.05+.5*(1.0-tension) if stage == "fight" else .2)
	_thread.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 13:
		var u := i/12.0
		_thread.surface_add_vertex(from.lerp(to,u)+Vector3.DOWN*sin(PI*u)*sag)
	_thread.surface_end()


func _strike() -> void:
	stage = "fight"
	time = 0.0
	tension = .45
	near = .12
	danger = 0.0
	me().play("fish_fight",1.0,.15)
	hint("Hold to reel in. Let go before the line gets too tight.",5.0)
	sound("fish_splash")


func _fight(delta: float, act: Dictionary) -> void:
	act.title = "Reel"
	var item: Dictionary = Fish.ITEMS[id]
	var hard: float = (.10 if item.has("find") else .30+.22*item.rare+.25*inverse_lerp(item.size[0],item.size[1],long))
	var reeling := pads.held("act")
	pull -= delta
	if pull <= -dice.randf_range(.5,1.5): pull = dice.randf_range(.35,.9)*(.7+hard)
	var tug := hard*(1.15 if pull > 0.0 else .25)
	if reeling: tension += delta*(.42+tug*.75)
	else: tension -= delta*(.62-tug*.55)
	tension = clampf(tension,0.0,1.05)
	var good := tension > .25 and tension < .82
	if reeling and tension > .20: near += delta*(.36-.12*hard)*(1.0 if good else .45)
	elif not reeling: near -= delta*(.03+.05*tug)
	near = clampf(near,0.0,1.0)
	danger = clampf(danger+delta*(1.5 if tension >= 1.0 or tension <= .02 else -1.2),0.0,1.0)
	var clip := "fish_reel" if reeling else "fish_fight"
	if me().clip != clip: me().play(clip,1.0,.16)
	if reeling and game.audio.live and not _reel.playing: _reel.play()
	_reel.stream_paused = not reeling
	_reel.volume_db = -6.0
	_at = _aim.lerp(_spot.origin-_spot.basis.z*(1.15 if where != "ice" else 1.2)+Vector3.UP*(_level+.05)*float(where != "ice"),near)+Vector3(sin(clock*3.1),0,cos(clock*2.3))*.22*(1.0-near)
	if pull > 0.0 and dice.randf() < delta*2.0: sound("fish_splash",null,-14)
	if danger >= 1.0:
		_lose("The line snapped." if tension > .5 else "The hook slipped out.")
	elif near >= 1.0: _land()


func _land() -> void:
	stage = "show"
	time = 0.0
	_reel.stop()
	var worth := Fish.worth(id,long)
	points += worth
	catches += 1
	luck = minf(1.0,luck+.2)
	var new_one := Fish.note(game.profile.life,id,long)
	fresh += int(new_one)
	if worth > best[2]: best = [id,long,worth]
	var extra := Fish.reward(game.profile.life)
	sound("fish_splash")
	sound("levelup" if new_one and Fish.ITEMS[id].rare >= 2 else "confirm",null,-4)
	_rods[0].hide()
	me().play("fish_show",1.0,.2)
	_fish = Fish.body(id,long)
	# Across both palms: along the thumb of the right hand, on its side.
	var shown := clampf(long/100.0,.10,1.05)
	# It lies along the fingers, upright on the palms, its side towards whoever looks.
	_fish.transform = Transform3D(Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT),Vector3(0,-.02,.02+shown*(.10 if Fish.ITEMS[id].has("find") else .5*float(Fish.ITEMS[id].look.tall))))
	var turn := -1.0 if rival and (them().place-_spot.origin).dot(_spot.basis.x) < 0.0 else 1.0
	me().stand(_spot.origin,_spot.basis.get_euler().y+PI*.74*turn)
	me().hold(_fish,"Right",.9,.02)
	me().avatar.react("laugh")
	_show_card(new_one,worth,extra)


func _lose(why: String) -> void:
	stage = "lost"
	time = 0.0
	_reel.stop()
	word(why,Kit.CORAL,1.8)
	me().act("shrug")
	sound("cancel")


func _next() -> void:
	if is_instance_valid(_card): _card.queue_free()
	_card = null
	if is_instance_valid(_fish): _fish.queue_free()
	_fish = null
	_rods[0].show()
	me().stand(_spot.origin,_spot.basis.get_euler().y)
	if casts >= CASTS:
		_finish()
		return
	stage = "idle"
	time = 0.0
	me().play("fish_wait",1.0,.3)


func _finish() -> void:
	stage = "over"
	var lines := ["%d catches   ·   %d new in the book"%[catches,fresh]]
	if best[0]: lines.append("Best: %s, %.1f cm"%[Fish.ITEMS[best[0]].title,best[1]])
	var won: Variant = (points > theirs if points != theirs else null) if rival else (true if catches >= 3 else null if catches else false)
	var title := "" if rival else ("A good day at the water" if catches >= 3 else "Something for the book" if catches else "They were not hungry")
	end({"won":won,"score":points,"worth":clampf(points/110.0,.15 if catches else 0.0,1.0),"lines":lines,"title":title,"stars":int(points > 25)+int(points > 70)+int(points > 130)})


## The one beside has a rod too.
func _beside(delta: float) -> void:
	_their_wait -= delta*(1.0 if stage in ["cast","wait","bite","fight"] else .35)
	if _their_wait <= 0.0:
		_their_wait = dice.randf_range(9.0,16.0)*[1.3,1.0,.8][strength]
		var got: String = Fish.pick(where,"day",dice,0.0)
		var size_ := Fish.measure(got,dice)
		theirs += roundi(Fish.worth(got,size_)*.8)
		game.sheet.flash("%s has a %s, %.0f cm"%[rival_name(),Fish.ITEMS[got].title,size_])
		them().avatar.react("laugh")


func _show_card(new_one: bool, worth: int, extra: Array) -> void:
	var item: Dictionary = Fish.ITEMS[id]
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel",Kit.box(Color("10131df2"),22,18,Fish.TINT[item.rare]))
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_card)
	Kit.place(_card,Rect2(34,-150,430,0),Vector2(0,.5))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	_card.add_child(column)
	column.add_child(Fish.Picture.new(id,true,Vector2(390,120)))
	Kit.text(column,item.title,28,Kit.IVORY,true)
	Kit.text(column,"%.1f cm   ·   %s   ·   +%d"%[long,Fish.RARE[item.rare],worth],18,Fish.TINT[item.rare])
	var line := Kit.text(column,item.line,17,Kit.MUTED)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 390
	if new_one: Kit.text(column,"New in your book   ·   %d / %d"%[Fish.caught(game.profile.life),Fish.ITEMS.size()],18,Kit.LIME,true)
	if extra: Kit.text(column,"%d kinds!   +%d Credits   +%d XP"%extra,18,Kit.GOLD,true)


func _paint() -> void:
	if stage in ["wait","bite"] and not get_viewport().get_camera_3d().is_position_behind(_at):
		var spot: Vector2 = get_viewport().get_camera_3d().unproject_position(_at)
		if _ring > 0.0: _gauge.draw_arc(spot,18.0+50.0*(1.0-_ring),0,TAU,40,Color(Kit.IVORY,_ring*.8),2.5,true)
		if stage == "bite": _gauge.draw_arc(spot,34.0,0,TAU,40,Kit.LIME,5.0,true)
	if stage != "fight": return
	var tall := 330.0
	var x := _gauge.size.x-286.0
	var y := _gauge.size.y-tall-34.0
	_gauge.draw_style_box(Kit.box(Color("10131de6"),20),Rect2(x-14,y-40,58,tall+54))
	_gauge.draw_string(Kit.bold(),Vector2(x-14,y-14),"Line",HORIZONTAL_ALIGNMENT_CENTER,58,16,Kit.IVORY)
	_gauge.draw_style_box(Kit.box(Color("7a2f35"),10),Rect2(x,y,30,tall))
	_gauge.draw_style_box(Kit.box(Color("6d8f2c"),4),Rect2(x,y+tall*.18,30,tall*.57))
	_gauge.draw_style_box(Kit.box(Color("4a5670"),8),Rect2(x,y+tall*.75,30,tall*.25))
	var at := y+tall*(1.0-minf(tension,1.0))
	_gauge.draw_style_box(Kit.box(Kit.IVORY,6),Rect2(x-7,at-6,44,12))
	if danger > .1: _gauge.draw_arc(Vector2(x+15,at),30,0,TAU*danger,30,Kit.CORAL,5.0,true)
	var wide := 360.0
	var left := _gauge.size.x*.5-wide*.5-90.0
	_gauge.draw_style_box(Kit.box(Color("10131de6"),16),Rect2(left-14,_gauge.size.y-124,wide+28,44))
	_gauge.draw_style_box(Kit.box(Color("3a4055"),6),Rect2(left,_gauge.size.y-108,wide,12))
	_gauge.draw_style_box(Kit.box(Kit.LIME,6),Rect2(left,_gauge.size.y-108,maxf(12.0,wide*near),12))


func close(back := true) -> void:
	_reel.stop()
	super(back)


func demo(_delta: float, skill: float) -> void:
	match stage:
		"idle":
			if time > .3: pressed("act")
		"bite":
			if skill > .2 and time > .2: pressed("act")
		"fight":
			var want := tension < .68 if skill > .5 else true
			if want != pads.held("act"):
				if want: pads._down(9,"act")
				else: pads._up(9)
		"show","lost":
			pads._up(9)
			if time > 1.6: pressed("act")
