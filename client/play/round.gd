extends Node
## What all games have in common: the people in it, the place, camera, the bar at the top,
## one line of help, sound, the way out, and an end that leaves nothing behind. A game
## adds its rules in begin(), step() and, for tests, demo().
##
## "seated" games own the screen (game.screen is "playing"); the others ("roaming")
## happen while the player walks about and go on behind other screens.
signal finished(result: Dictionary)

const Kit := preload("res://ui/kit.gd")
const Figure := preload("res://play/figure.gd")
const Props := preload("res://play/props.gd")
const Pads := preload("res://play/pads.gd")
const Emotes := preload("res://actor/emotes.gd")

var game
var games
var kind := ""
var with := ""
var rival: Node3D                 # the resident, if there is one
var people: Array = []            # Figure: the player first, then the rival, then others
var strength := 1                 # 0 easy, 1 even, 2 strong
var temper := "calm"              # calm, lively, competitive
var roaming := false
var over := false
var alone := false               # a roaming game that hides the buttons of the city meanwhile
var clock := 0.0
var centre := Transform3D.IDENTITY  # the open place that was found
var dice := RandomNumberGenerator.new()
var set_ := Node3D.new()          # things standing about; goes with the game
var layer := CanvasLayer.new()
var ui := Control.new()
var pads := Pads.new()
var _hint: Label
var _hint_box: PanelContainer
var _hint_left := 0.0
var _word: Label
var _word_left := 0.0
var _bar: PanelContainer
var _left: Label
var _middle: Label
var _right: Label
var _veil := ColorRect.new()
var _dark := 1.0
var _shake := 0.0
var _eye := Vector3.ZERO
var _look := Vector3.ZERO
var _fov := 44.0
var _view := {}                   # what the camera is asked for
var _shown := false


func setup(session, owner_: Node, id: String, resident: Node3D) -> void:
	game = session
	games = owner_
	kind = id
	rival = resident
	with = resident.person.id if resident else ""


# ------------------------------------------------------ for the games to fill in

func begin() -> void: pass
func step(_delta: float) -> void: pass
func pressed(_id: String) -> void: pass
func released(_id: String) -> void: pass
## One moment of a player who tries: tests and pictures use it. skill 0 to 1.
func demo(_delta: float, _skill: float) -> void: pass


# ----------------------------------------------------------------------- set up

func _ready() -> void:
	process_priority = 3
	add_child(set_)
	set_.top_level = true
	layer.layer = 11
	add_child(layer)
	layer.add_child(_veil)
	_veil.color = Color("10131d")
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.visible = not roaming
	layer.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_bar()
	ui.add_child(pads)
	pads.pressed.connect(func(id: String) -> void:
		if not over: pressed(id))
	pads.released.connect(func(id: String) -> void:
		if not over: released(id))
	_word = Kit.text(ui,"",54,Kit.IVORY,true)
	_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_word.add_theme_constant_override("outline_size",14)
	_word.add_theme_color_override("font_outline_color",Kit.INK)
	Kit.place(_word,Rect2(-400,132,800,90),Vector2(.5,0))
	_hint_box = PanelContainer.new()
	_hint_box.add_theme_stylebox_override("panel",Kit.box(Color("10131de0"),16,12))
	_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_hint_box)
	_hint = Kit.text(_hint_box,"",19,Kit.IVORY)
	# Seated games have no walking stick, so the line can stand at the lower edge.
	Kit.place(_hint_box,Rect2(0,96,0,0) if roaming else Rect2(-90,-22,0,0),Vector2(.5,0.0 if roaming else 1.0))
	_hint_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint_box.grow_vertical = Control.GROW_DIRECTION_END if roaming else Control.GROW_DIRECTION_BEGIN
	_hint_box.hide()
	if rival and is_instance_valid(rival):
		var mind = rival.mind
		temper = games.temper(rival)
		strength = games.strength(kind,rival)
		mind.needs.fun = maxf(0.0,mind.needs.fun-.35)
	dice.randomize()
	begin()


func _build_bar() -> void:
	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel",Kit.box(Color("10131de6"),18,10))
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_bar)
	Kit.place(_bar,Rect2(0,20,0,62),Vector2(.5,0))
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(row)
	_left = Kit.text(row,"",20,Kit.LIME,true)
	_middle = Kit.text(row,"",24,Kit.IVORY,true)
	_right = Kit.text(row,"",20,Kit.CORAL,true)
	_bar.hide()
	var leave := Kit.button(ui,"Leave",func() -> void: leave())
	leave.name = "Leave"
	leave.set_meta("sound","cancel")
	Kit.place(leave,Rect2(-150,20,126,62),Vector2(1,0))


## For games that go on while the player walks about: a small card on the left instead of
## the bar at the top, so that the buttons of the city stay free.
func card(title: String, wide := 390.0) -> VBoxContainer:
	_bar.hide()
	ui.get_node("Leave").hide()
	var panel := PanelContainer.new()
	panel.name = "Card"
	panel.add_theme_stylebox_override("panel",Kit.box(Color("10131de6"),18,14))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(panel)
	Kit.place(panel,Rect2(24,100,wide,0))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",6)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(top)
	Kit.text(top,title,20,Kit.LIME,true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var stop := Kit.button(top,"Leave",func() -> void: leave(),false,17)
	stop.set_meta("sound","cancel")
	stop.custom_minimum_size = Vector2(92,56)
	return column


func bar(left := "", middle := "", right := "") -> void:
	_left.text = left
	_middle.text = middle
	_right.text = right
	for label: Label in [_left,_middle,_right]:
		label.visible = label.text != ""
	_bar.visible = left+middle+right != ""


func hint(words: String, seconds := 6.0) -> void:
	_hint.text = words
	_hint_box.visible = words != ""
	_hint_box.reset_size()
	_hint_left = seconds


func word(words: String, color := Kit.IVORY, seconds := .9) -> void:
	_word.text = words
	_word.add_theme_color_override("font_color",color)
	_word.modulate.a = 1.0
	_word_left = seconds
	_word.pivot_offset = _word.size*.5
	_word.scale = Vector2.ONE*1.25


func sound(id: String, at: Variant = null, db := 0.0) -> void:
	game.audio.play(id,at,db)


func rival_name() -> String:
	return rival.person.name if is_instance_valid(rival) else "They"


func say(line: String) -> void:
	if is_instance_valid(rival):
		rival.voice(line)


# ---------------------------------------------------------------------- people

## The player and the rival join; the others are watching. Returns their figures.
func cast(watching := 0) -> void:
	var me := Figure.new()
	me.setup(game,game.player,true)
	people.append(me)
	if rival:
		add_person(rival)
	if watching > 0 and is_instance_valid(game.locals.residents):
		var room_for: int = mini(watching,maxi(0,mini(game.quality.people(),5)-int(rival != null)))
		var near: Array = game.locals.residents.people.filter(func(one): return one != rival and not one.busy and not one.held)
		near.sort_custom(func(a,b): return a.global_position.distance_squared_to(centre.origin) < b.global_position.distance_squared_to(centre.origin))
		for one in near.slice(0,room_for):
			add_person(one)


func add_person(who: Node3D) -> Figure:
	var one := Figure.new()
	one.setup(game,who,false)
	people.append(one)
	return one


func me() -> Figure:
	return people[0]


func them() -> Figure:
	return people[1]


## Two people facing each other around the centre.
func face_off(gap: float) -> void:
	for role in 2:
		var side := -1.0 if role == 0 else 1.0
		people[role].stand(centre.origin+centre.basis*Vector3(0,0,-side*gap*.5),centre.basis.get_euler().y+(0.0 if role == 0 else PI))


## Those who watch stand in an arc beyond the middle, where the camera sees them.
func gather(from: int, radius: float, towards: Vector3) -> void:
	var count := people.size()-from
	for i in count:
		var angle := (i-(count-1)*.5)*.62
		var way := towards.rotated(Vector3.UP,angle).normalized()
		var spot := centre.origin+way*radius
		for closer in 6:
			if games.free_at(spot):
				break
			spot = centre.origin+way*(radius-.18*(closer+1))
		people[from+i].stand(spot,atan2(way.x,way.z))


# ---------------------------------------------------------------------- camera

func view(eye: Vector3, look: Vector3, fov := 44.0, ease_ := 6.0) -> void:
	_view = {"eye":eye,"look":look,"fov":fov,"ease":ease_}
	if not _shown:
		_shown = true
		_eye = eye
		_look = look
		_fov = fov


func shake(amount: float) -> void:
	_shake = maxf(_shake,amount)


## The clearest place for the camera around a point: at one of these angles from a direction.
func clear_view(focus: Vector3, forward: Vector3, angles: Array, reach: float, rise: float) -> Vector3:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	forward.y = 0
	forward = forward.normalized()
	var best := -INF
	var place := focus+forward*reach+Vector3.UP*rise
	for i in angles.size():
		var way: Vector3 = forward.rotated(Vector3.UP,angles[i])*reach+Vector3.UP*rise
		var ray := PhysicsRayQueryParameters3D.create(focus+way*.12,focus+way,1,[game.player.get_rid()])
		var hit := space.intersect_ray(ray)
		var share := clampf(((hit.position-focus).length()-.25)/way.length(),.2,1.0) if hit else 1.0
		if share-.04*i > best:
			best = share-.04*i
			place = focus+way*share
	return place


func _film(delta: float) -> void:
	if roaming or _view.is_empty() or game.screen != "playing":
		return
	var share := 1.0-exp(-_view.ease*delta)
	_eye = _eye.lerp(_view.eye,share)
	_look = _look.lerp(_view.look,share)
	_fov = lerpf(_fov,_view.fov,share)
	_shake = maxf(0.0,_shake-delta*maxf(_shake*7.0,.02))
	var jitter := Vector3(sin(clock*71.0),sin(clock*83.0+1.0),sin(clock*67.0+2.0))*_shake
	game.stage.fov = _fov
	game.stage.look_at_from_position(_eye+jitter,_look+jitter*.6)
	if not game.stage.is_current():
		game.stage.make_current()


# ------------------------------------------------------------------------ time

func _process(delta: float) -> void:
	if over:
		return
	if with != "" and not is_instance_valid(rival):
		games.lost_rival()
		return
	if not roaming and game.screen != "playing":
		leave()               # something else took the screen
		return
	if alone and game.screen == "game":
		game.hud.show_screen("hidden")
		game.play._dock_layer.hide()
	tick(minf(delta,.1))


## One moment. Tests call it directly to play faster.
func tick(delta: float) -> void:
	clock += delta
	if _dark > 0.0:
		_dark = maxf(0.0,_dark-delta*3.2)
		_veil.color.a = _dark
		_veil.visible = _dark > 0.0 and not roaming
	if _hint_left > 0.0:
		_hint_left -= delta
		if _hint_left <= 0.0:
			_hint_box.hide()
	if _word_left > 0.0:
		_word_left -= delta
		_word.scale = _word.scale.lerp(Vector2.ONE,1.0-exp(-16.0*delta))
		_word.modulate.a = clampf(_word_left*4.0,0,1)
		if _word_left <= 0.0:
			_word.text = ""
	step(delta)
	if over:
		return
	for one: Figure in people:
		if one:
			one.step(delta)
	_film(delta)


# ------------------------------------------------------------------------- end

## The player has had enough: nothing is won and nothing is lost.
func leave() -> void:
	end({"won":null,"score":0,"done":false})


func end(result: Dictionary) -> void:
	if over:
		return
	over = true
	pads.enabled = false
	result.merge({"won":null,"score":0,"done":true,"lines":[],"title":""})
	finished.emit(result)


## Everybody goes back to where they were. Called once, by games.gd.
func close(back := true) -> void:
	over = true
	for one: Figure in people:
		one.release(back)       # the list stays: the step that ended the game may still read it
	set_.hide()
	if alone:
		game.play._dock_layer.show()
		if game.screen == "game": game.hud.show_screen("game")
