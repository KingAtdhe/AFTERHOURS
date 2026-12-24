extends CanvasLayer
## Glue between the player and the residents of the current district: prompts to
## talk or sit, the conversation panel, and friendship in the local save.
## Friendship lives in life.stats ("friend_<id>"), gifts in life.done
## ("gift_<id>_<level>"), so profile.gd needs nothing new.

## A conversation reached its end (not when it is closed early).
signal talked(id: String)
signal friendship_changed(id: String, points: int, level: int)
signal seated(title: String)

const Cast := preload("res://world/resident_cast.gd")
const Residents := preload("res://world/residents.gd")
const Talk := preload("res://world/talk.gd")
const Mind := preload("res://world/mind.gd")
const INK := Color("10131d")
const IVORY := Color("fff9eb")
const LIME := Color("d5ff61")
## The same person warms to you again only after this many seconds.
const COOLDOWN := 75.0

var game: Node
var residents: Residents
var talking := {}
var seat := -1
var _bar := HBoxContainer.new()
var _talk: Button
var _sit: Button
var _near := {}
var _seat_near := -1
var _asked := {}          # topic titles already heard this session
var _cool := {}           # id -> seconds until friendship can grow again
var _press := Vector2.INF
var _press_time := 0
var _partner: Node3D
var _field: LineEdit      # where the player types
var _wish := ""           # what the partner does when the talk is over


func _ready() -> void:
	layer = 6
	add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_bottom = -26
	_bar.add_theme_constant_override("separation",12)
	_talk = _pill(true)
	_talk.pressed.connect(func(): if _near: start(_near.id))
	_sit = _pill(false)
	_sit.text = "Sit down"
	_sit.pressed.connect(func(): if _seat_near >= 0: sit(_seat_near))
	_bar.hide()


func _pill(accent: bool) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(190,64)
	button.add_theme_font_size_override("font_size",20)
	for state: Array in [["normal",LIME if accent else Color("10131de6")],["hover",Color("e5ff98") if accent else Color("262a38")],["pressed",Color("b4d95a") if accent else Color("404554")]]:
		var style := StyleBoxFlat.new()
		style.bg_color = state[1]
		style.set_corner_radius_all(18)
		style.set_content_margin_all(16)
		style.set_border_width_all(1)
		style.border_color = Color(IVORY,.14)
		button.add_theme_stylebox_override(state[0],style)
	for key in ["font_color","font_hover_color","font_pressed_color"]:
		button.add_theme_color_override(key,INK if accent else IVORY)
	_bar.add_child(button)
	return button


## Called after a room has been added to the game.
func enter(district: String, room: Node3D) -> void:
	_end()
	if is_instance_valid(residents):
		residents.queue_free()
	residents = null
	seat = -1
	_near = {}
	_seat_near = -1
	_bar.hide()
	if district == "home":
		_guest(room)
	if Cast.of(district).is_empty():
		return
	residents = Residents.new()
	room.add_child(residents)
	residents.alone = game.profile.life.paused
	residents.bonds = null if game.profile.life.paused else game.bonds
	residents.open(district,room,game.player)
	game.player.collision_mask |= 2


## A friend from the city who was asked along. They stay until the player leaves home.
var invited := ""

func _guest(room: Node3D) -> void:
	var person := Cast.find(invited) if invited else {}
	invited = ""
	if person.is_empty() or game.profile.life.paused or room.has_meta("visited"):
		return
	residents = Residents.new()
	room.add_child(residents)
	residents.alone = true
	residents.open("home",room,game.player)
	var one := Residents.Resident.new()
	residents.add_child(one)
	one.setup(person)
	one.left = INF
	one.greeted = 6.0
	residents.people.append(one)
	# Comfortable on the first free seat, or standing where there is room.
	one.global_position = Vector3(.9,0,2.6)
	one.facing = PI
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_instance_valid(one):
		return
	for piece in room._layout.size():
		var seats: Array = room.Furniture.ITEMS[room._layout[piece][0]].get("seats",[])
		for seat in seats.size():
			if one.state != "sitting" and room.Furniture.ITEMS[room._layout[piece][0]].kind == "seat" and room.seat_open(piece,seat):
				var pose: Transform3D = room.global_transform*room.seat_transform(piece,seat)
				var front := pose.origin-pose.basis.z*.85
				one.global_transform = Transform3D(pose.basis,Vector3(front.x,0,front.z))
				one.sit(pose)
	if one.state != "sitting":
		for at: Vector3 in [Vector3(.9,0,2.6),Vector3(-.9,0,2.6),Vector3(1.5,0,1.4),Vector3(-1.5,0,1.4)]:
			if game.together.room_at(at):
				one.global_position = at
				break
	residents.set_physics_process(true)
	residents.set_process(true)
	game.sheet.flash(person.name+" came along")


## Something nice was done together; it counts like a short talk.
func shared(id: String) -> void:
	if Cast.find(id).is_empty() or _cool.get(id,0.0) > 0.0:
		return
	_cool[id] = COOLDOWN
	game.profile.life.count("friend_"+id,1)
	friendship_changed.emit(id,points(id),level(id))


func resident_near(at: Vector3) -> Dictionary:
	return residents.resident_near(at) if is_instance_valid(residents) else {}


func points(id: String) -> int:
	return int(game.profile.life.stats.get("friend_"+id,0))


func level(id: String) -> int:
	return Cast.level(points(id))


func _process(delta: float) -> void:
	if _bar.get_parent() == self and game.play._prompts.is_inside_tree():
		# One column with the job offers, so that nothing covers anything.
		remove_child(_bar)
		_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		game.play._dock.add_child(_bar)
		game.play._dock.move_child(_bar,game.play._prompts.get_index())
	for id: String in _cool:
		_cool[id] = maxf(0.0,_cool[id]-delta)
	if not is_instance_valid(residents):
		return
	if not talking.is_empty() and game.screen != "talk":
		_end()
	if seat >= 0 and game.screen != "sit":
		residents.taken.erase(seat)
		seat = -1
	residents.limit = game.quality.people()
	residents.doing = game.action
	_raise()
	if residents.tags != (game.screen == "game"):
		residents.tags = game.screen == "game"
		residents._rank = 0.0
	var free: bool = game.screen == "game" and game.player.is_on_floor() and not game.together.holds() and not game.games.holds()
	_near = residents.resident_near(game.player.position) if free else {}
	_seat_near = residents.seat_near(game.player.position) if free else -1
	_talk.visible = not _near.is_empty()
	_sit.visible = _seat_near >= 0
	if _near:
		_talk.text = "Talk to "+_near.name
	_bar.visible = free and (_talk.visible or _sit.visible)


# A short tap on a resident starts a conversation; drags still turn the camera.
func _input(event: InputEvent) -> void:
	if not is_instance_valid(residents) or game.screen != "game":
		_press = Vector2.INF
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press = event.position if not get_viewport().gui_get_hovered_control() else Vector2.INF
			_press_time = Time.get_ticks_msec()
		elif _press.is_finite():
			if _press.distance_to(event.position) < 14.0 and Time.get_ticks_msec()-_press_time < 320:
				tap(event.position)
			_press = Vector2.INF


func tap(at: Vector2) -> bool:
	var one: Node3D = residents.resident_at(at)
	if not one:
		return false
	if one.global_position.distance_to(game.player.global_position) > 3.6:
		game.sheet.flash("Walk closer to talk to "+one.person.name)
		return false
	return start(one.person.id)


# --------------------------------------------------------------------- seats
func sit(index: int) -> void:
	if index < 0 or residents.taken.has(index) or game.link.seat_taken(game.room.global_transform*game.room.seat_pose(index).origin):
		return
	residents.taken[index] = "player"
	var pose: Transform3D = game.room.global_transform*game.room.seat_pose(index)
	game._pause("sit")
	seat = index
	game.player.facing = pose.basis.get_euler().y
	game.avatar.global_transform = pose
	game.action = "sit"
	_frame(pose.origin+Vector3.UP*.86,-pose.basis.z,[0.0,.5,-.5,.95,-.95,1.4,-1.4],2.9,.45)
	game.sheet.open("",true)
	game.sheet.button(game.sheet.row(),"Stand up",game._play,true)
	seated.emit(game.room.seats[index].title)


## Puts the still camera on the clearest side of a point.
func _frame(focus: Vector3, forward: Vector3, angles: Array, reach: float, rise: float) -> void:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var best := -INF
	var place := focus+forward*reach
	forward.y = 0
	forward = forward.normalized()
	for i in angles.size():
		var way: Vector3 = (forward.rotated(Vector3.UP,angles[i])*reach+Vector3.UP*rise)
		var ray := PhysicsRayQueryParameters3D.create(focus+forward*.45+Vector3.UP*.35,focus+way,1,[game.player.get_rid()])
		var hit := space.intersect_ray(ray)
		var share := 1.0
		if hit:
			share = clampf(((hit.position-focus).length()-.25)/way.length(),.15,1.0)
		if share-.06*i > best:
			best = share-.06*i
			place = focus+way*share
	game.stage.fov = 46
	game.stage.look_at_from_position(place,focus)
	game.stage.make_current()


# -------------------------------------------------------------- conversations
func start(id: String) -> bool:
	if not is_instance_valid(residents) or game.screen != "game":
		return false
	for one in residents.people:
		if one.person.id == id and one.state != "rising":
			_partner = one
	if not _partner or _partner.person.id != id:
		return false
	var person: Dictionary = _partner.person
	talking = person
	# What they were just saying over their head is how the talk begins.
	var spoken: String = _partner.words.text if _partner.speaking() and not residents._talks(_partner) else ""
	_partner.busy = true
	_partner.greet = 0.0
	_partner.set_near(false)
	game._pause("talk")
	game.action = ""
	var me: Vector3 = game.player.global_position
	var them := _partner.global_position
	them.y = 0
	# Step back a little when standing inside the other's space.
	var gap := me-them
	gap.y = 0
	var way: Vector3 = gap.normalized() if gap.length() > .05 else -_partner.global_basis.z
	game.player.facing = atan2(way.x,way.z)
	game.avatar.position = Vector3.ZERO
	if gap.length() < .95:
		var spot: Vector3 = them+way*1.05
		if residents.walkable(spot):
			game.player.global_position = Vector3(spot.x,me.y,spot.z)
			me = game.player.global_position
	var middle := (me+them)*.5+Vector3.UP*(1.04 if _partner.state != "sitting" else .86)
	var side := way.cross(Vector3.UP).normalized()
	_frame(middle,side,[0.0,PI,.45,-.45,PI-.45,PI+.45],2.75,.28)
	var part := Cast.part_of_day(game.room.hour)
	var line: String = person.hello[part]
	if _partner.state == "sitting":
		line = person.doing.sit
	elif _partner.action == "dance":
		line = person.doing.dance
	elif level(id) >= 2 and randf() < .5:
		line = person.friend
	_wish = ""
	var mind: Mind = _partner.mind
	var kept := mind.know()
	# Who has met the player before greets them as somebody they know.
	if spoken:
		line = spoken
	elif kept.talks > 0 and mind.chance(.75):
		line = Talk.remark(mind,_world())
	else:
		mind.asked = ""
	kept.talks += 1
	kept.seen = Mind.day()
	if kept.name == "" and kept.talks <= 2 and not mind.asked and _partner.state != "sitting" and not line.contains("?"):
		mind.asked = "name"
		line += " I don't think I know your name yet?"
	Mind.save()
	_menu(line)
	return true


func _panel(line: String) -> void:
	var sheet = game.sheet
	sheet.open("",true)
	sheet.column.custom_minimum_size.x = 780
	var top = sheet.row()
	var title := Label.new()
	title.text = talking.name
	title.add_theme_font_size_override("font_size",26)
	title.add_theme_color_override("font_color",LIME)
	top.add_child(title)
	var job := Label.new()
	job.text = "   City resident   ·   "+talking.job
	job.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	job.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	job.add_theme_font_size_override("font_size",16)
	job.add_theme_color_override("font_color",Color("bcbec9"))
	top.add_child(job)
	var mood := Label.new()
	var now := level(talking.id)
	mood.text = Cast.TITLES[now]+("   %d / %d"%[points(talking.id),Cast.LEVELS[now]] if now < Cast.LEVELS.size() else "")
	mood.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mood.add_theme_font_size_override("font_size",16)
	mood.add_theme_color_override("font_color",LIME)
	top.add_child(mood)
	var text: Label = sheet.label(line,21)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(780,58)
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if is_instance_valid(_partner):
		_partner.voice(line)

func _world() -> Dictionary:
	var result: Dictionary = residents.world(_partner)
	result["level"] = level(talking.id)
	return result

## Three things to say with one tap, for everybody who does not want to type.
func _hint_row() -> void:
	var hints := Talk.hints(_partner.mind,_world())
	if hints.is_empty():
		return
	var row = game.sheet.row()
	for hint: String in hints:
		var button: Button = game.sheet.button(row,hint,say.bind(hint))
		button.add_theme_font_size_override("font_size",17)
		button.add_to_group("hint")


## The greeting and what can be talked about now: at most two topics and a hello.
func _menu(line: String) -> void:
	_panel(line)
	_hint_row()
	_ask_row()
	var row = game.sheet.row()
	var open := _topics().slice(0,1)
	for topic: Dictionary in open:
		game.sheet.button(row,"Ask: "+topic.title,_topic.bind(topic),topic == open[0])
	game.sheet.button(row,"Do something",_together_page)
	game.sheet.button(row,"Just saying hi",_finish.bind(1,talking.bye))


## The line to type in: they answer whatever is said, as well as they can.
func _ask_row() -> void:
	var row = game.sheet.row()
	_field = game.sheet.field(row,"","Say anything to %s..."%talking.name,120)
	_field.name = "Say"
	_field.text_submitted.connect(func(_text): _send())
	game.sheet.button(row,"Say it",_send,true).size_flags_horizontal = Control.SIZE_SHRINK_END

func _send() -> void:
	if is_instance_valid(_field) and _field.text.strip_edges():
		say(_field.text)

## The player's own words, and the answer of the person in front of them.
func say(text: String) -> void:
	if talking.is_empty() or not is_instance_valid(_partner):
		return
	text = text.strip_edges().left(120)
	var id: String = talking.id
	var mind: Mind = _partner.mind
	var typed := is_instance_valid(_field) and _field.has_focus()
	var reply := Talk.answer(mind,text,_world())
	Mind.save()
	if reply.act:
		_partner.gesture(reply.act)
	if reply.do in ["follow","stay","sit","dance","date","challenge","gift","favour","couple"]:
		_wish = reply.do
	if reply.get("rude",false):
		game.bonds.insulted(id)
	elif reply.get("sweet",false):
		game.bonds.flirted(id)
	elif reply.get("peace",false):
		game.bonds.make_peace(id)
	var before := level(id)
	if reply.worth > 0 and _cool.get(id,0.0) <= 0.0:
		_cool[id] = COOLDOWN
		game.profile.life.count("friend_"+id,reply.worth)
	_panel(reply.say)
	if reply.react:
		_partner.avatar.react(reply.react)
	var mine: Label = game.sheet.label("You: "+text,16,Color("bcbec9"))
	mine.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mine.custom_minimum_size.x = 780
	game.sheet.column.move_child(mine,1)
	_gifts(id,before)
	if level(id) != before or reply.worth > 0:
		friendship_changed.emit(id,points(id),level(id))
	if reply.do != "bye":
		if not typed: # the keyboard needs the room
			_hint_row()
		_ask_row()
	var row = game.sheet.row()
	if reply.do != "bye":
		for topic: Dictionary in _topics().slice(0,1):
			game.sheet.button(row,"Ask: "+topic.title,_topic.bind(topic))
	var way: String = {"follow":"Come on, then","dance":"Let's dance","sit":"Let's sit","stay":"Okay","date":"Choose a place","challenge":"Choose a game","gift":"Choose a present","favour":"Go on","couple":"Ask properly"}.get(_wish,"See you around")
	if reply.do != "bye":
		game.sheet.button(row,"Do something",_together_page)
	game.sheet.button(row,way,_open_page.bind(_wish) if _wish in PAGES else _leave_talk,reply.do != "")
	if typed and reply.do != "bye":
		_field.grab_focus()

const PAGES := ["date","challenge","gift","favour","couple"]

func _together_page() -> void:
	var id: String = talking.id
	_done_talking(id)
	game.bonds.open_with(id)

## What was agreed in the talk opens straight away.
func _open_page(what: String) -> void:
	var id: String = talking.id
	_done_talking(id)
	match what:
		"date": game.bonds.open_date(id)
		"challenge": game.bonds.open_challenge(id)
		"gift": game.bonds.open_gifts(id)
		"favour": game.bonds.open_favour(id)
		"couple": game.bonds._answer(id,game.bonds.no_couple(id),"couple")

func _done_talking(id: String) -> void:
	game.profile.life.count("talks")
	game._save()
	talked.emit(id)

func _leave_talk() -> void:
	var id: String = talking.get("id","")
	game.profile.life.count("talks")
	game._save()
	game._play()
	if id:
		talked.emit(id)

## The panel rises above the on-screen keyboard while somebody types.
func _raise() -> void:
	if talking.is_empty() or not is_instance_valid(_field):
		return
	var up := 0.0
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		up = DisplayServer.virtual_keyboard_get_height()/float(maxi(DisplayServer.window_get_size().y,1))*game.sheet.root.size.y
	var panel := _field.get_parent().get_parent().get_parent() as PanelContainer
	if panel:
		panel.offset_bottom = -12.0-up

func _topics() -> Array:
	var now := level(talking.id)
	var fresh: Array = []
	var heard: Array = []
	for topic: Dictionary in talking.talk:
		if topic.need <= now:
			(heard if _asked.has(talking.id+topic.title) else fresh).append(topic)
	fresh.reverse()
	return (fresh+heard).slice(0,2)


func _topic(topic: Dictionary) -> void:
	_asked[talking.id+topic.title] = true
	_panel(topic.say)
	var row = game.sheet.row()
	for reply: Array in topic.ask:
		game.sheet.button(row,reply[0],_finish.bind(reply[2],reply[1]))
	game.sheet.button(row,"I have to go",game._play)


## The resident's answer ends the exchange: friendship, gift, and a way on.
func _finish(worth: int, line: String) -> void:
	var id: String = talking.id
	var life = game.profile.life
	var before := level(id)
	if _cool.get(id,0.0) <= 0.0:
		_cool[id] = COOLDOWN
		life.count("friend_"+id,worth)
	life.count("talks")
	var now := level(id)
	_panel(line)
	_gifts(id,before)
	game._save()
	var row = game.sheet.row()
	if line != talking.bye:
		game.sheet.button(row,"Ask something else",_menu.bind("Sure. What else?"))
	game.sheet.button(row,"See you around",game._play,true)
	friendship_changed.emit(id,points(id),now)
	talked.emit(id)


func _gifts(id: String, before: int) -> void:
	var life = game.profile.life
	for step in range(before+1,level(id)+1):
		var gift := "gift_%s_%d"%[id,step]
		if not life.done.has(gift):
			life.done[gift] = true
			life.reward(Cast.GIFTS[step-1],15)
			var note: Label = game.sheet.label("%s is glad to know you   ·   gift of %d Credits"%[talking.name,Cast.GIFTS[step-1]],18,LIME)
			note.name = "Gift"

func _end() -> void:
	talking = {}
	_field = null
	if is_instance_valid(_partner):
		_partner.busy = false
		_partner.greeted = 40.0
		_partner.left = maxf(_partner.left,3.0)
		_partner.mind.spoke = 40.0
		if _wish and is_instance_valid(residents):
			residents.wish(_partner,_wish)
	_wish = ""
	_partner = null
