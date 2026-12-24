extends Control
## Round buttons for a game, for as many fingers as there are, and for keys. Every pad is
## {id, at (from the lower right corner), size, title, sign, key, tint}.
signal pressed(id: String)
signal released(id: String)

const Kit := preload("res://ui/kit.gd")
var pads: Array[Dictionary] = []
var enabled := true
var _fingers := {}          # finger -> id
var _flash := {}            # id -> seconds left of the light after a press


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func add(id: String, at: Vector2, size_ := 104.0, title := "", key := KEY_NONE, tint := Kit.RAISED) -> void:
	pads.append({"id":id,"at":at,"size":size_,"title":title,"key":key,"tint":tint,"load":1.0,"off":false})
	queue_redraw()


func pad(id: String) -> Dictionary:
	for one in pads:
		if one.id == id:
			return one
	return {}


func held(id: String) -> bool:
	return id in _fingers.values()


func centre(one: Dictionary) -> Vector2:
	return size-one.at


func _find(point: Vector2) -> String:
	for one in pads:
		if (point-global_position).distance_to(centre(one)) < one.size*.5+12.0:
			return one.id
	return ""


func _down(finger: int, id: String) -> void:
	_fingers[finger] = id
	_flash[id] = .16
	queue_redraw()
	pressed.emit(id)


func _up(finger: int) -> void:
	if _fingers.has(finger):
		var id: String = _fingers[finger]
		_fingers.erase(finger)
		queue_redraw()
		if not held(id):
			released.emit(id)


func let_go() -> void:
	for finger: int in _fingers.keys():
		_up(finger)


func _input(event: InputEvent) -> void:
	if not enabled or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var id := _find(event.position)
			if id:
				_down(event.index,id)
				get_viewport().set_input_as_handled()
		else:
			_up(event.index)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed:
			var id := _find(event.position)
			if id:
				_down(-1,id)
				get_viewport().set_input_as_handled()
		else:
			_up(-1)
	elif event is InputEventKey and not event.echo:
		for one in pads:
			if one.key != KEY_NONE and one.key == event.keycode:
				if event.pressed: _down(-10-pads.find(one),one.id)
				else: _up(-10-pads.find(one))
				get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		let_go()


func _process(delta: float) -> void:
	for id: String in _flash.keys():
		_flash[id] -= delta
		if _flash[id] <= 0.0:
			_flash.erase(id)
	queue_redraw()


func _draw() -> void:
	for one in pads:
		var middle := centre(one)
		var radius: float = one.size*.5
		var on := held(one.id) or _flash.has(one.id)
		var fill: Color = one.tint
		if one.off:
			fill = Color(Kit.PANEL,.75)
		elif on:
			fill = fill.lightened(.35)
		draw_circle(middle+Vector2(0,4),radius,Color(0,0,0,.30),true,-1,true)
		draw_circle(middle,radius*(.94 if on else 1.0),Color(fill,.92),true,-1,true)
		draw_arc(middle,radius-2.5,0,TAU,48,Color(Kit.IVORY,.18),2.0,true)
		if one.load < 1.0:
			draw_arc(middle,radius-4,-PI/2,-PI/2+TAU*one.load,48,Kit.LIME,4.0,true)
		var ink: Color = Kit.INK if fill.get_luminance() > .5 else Kit.IVORY
		var px := 20 if one.size >= 100 else 17
		draw_string(Kit.bold(),middle+Vector2(-radius,px*.36),one.title,HORIZONTAL_ALIGNMENT_CENTER,radius*2,px,Color(ink,.45 if one.off else 1.0))
