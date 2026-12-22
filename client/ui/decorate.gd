extends CanvasLayer
## Decorating: tray of owned furniture, finishes, and the finger on the room.
signal finished
signal shop_wanted

const Furniture := preload("res://world/furniture.gd")
const INK := Color("10131d")
const PLATE := Color("10131df0")
const LIME := Color("d5ff61")
const IVORY := Color("fff9eb")
const MUTED := Color("bcbec9")

var _room: Node3D
var _profile: RefCounted
var _sheet: CanvasLayer
var _tab := "all"
var _tabs := HBoxContainer.new()
var _shelf := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _title := Label.new()
var _tools: HBoxContainer
var _rotate: Button
var _store: Button
var _undo: Button
var _buy: Button
var _trying := ""
var _before := {}
var _fingers := {}
var _dragging := false
var _panned := false

func _ready() -> void:
	layer = 9
	var touch := Control.new()
	touch.set_meta("bleed",true)
	touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch.gui_input.connect(_gesture)
	add_child(touch)
	var name_plate := PanelContainer.new()
	name_plate.add_theme_stylebox_override("panel",_plate(PLATE))
	add_child(name_plate)
	name_plate.position = Vector2(24,22)
	name_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_font_size_override("font_size",20)
	_title.add_theme_color_override("font_color",IVORY)
	_title.custom_minimum_size = Vector2(0,36)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_plate.add_child(_title)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",10)
	add_child(top)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top.offset_right = -24
	top.offset_top = 22
	_button(top,"Furniture shop",func() -> void: shop_wanted.emit())
	_undo = _button(top,"Undo",_on_undo)
	_button(top,"Turn view",func() -> void: _room.turn_view())
	_button(top,"Done",func() -> void: finished.emit(),true)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation",10)
	add_child(_tools)
	_tools.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_tools.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tools.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tools.offset_right = -24
	_tools.offset_bottom = -222
	_rotate = _button(_tools,"Rotate",func() -> void: _room.rotate_item())
	_store = _button(_tools,"Put away",func() -> void: _room.store_item())
	_buy = _button(_tools,"",_on_buy,true)
	var tray := PanelContainer.new()
	tray.add_theme_stylebox_override("panel",_plate(PLATE))
	add_child(tray)
	tray.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tray.offset_left = 16
	tray.offset_right = -16
	tray.offset_top = -212
	tray.offset_bottom = -10
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	tray.add_child(column)
	var bar := ScrollContainer.new()
	bar.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	column.add_child(bar)
	_tabs.add_theme_constant_override("separation",6)
	bar.add_child(_tabs)
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_scroll)
	_shelf.add_theme_constant_override("separation",8)
	_scroll.add_child(_shelf)

func open(room: Node3D, profile: RefCounted, sheet: CanvasLayer) -> void:
	_room = room
	_profile = profile
	_sheet = sheet
	room.edited.connect(_refresh)
	show_tab("all")

func close() -> void:
	_drop_trial()
	if _room and _room.edited.is_connected(_refresh):
		_room.edited.disconnect(_refresh)
	queue_free()

func _plate(color: Color, radius := 16) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(12)
	return s

func _button(parent: Control, text: String, handler: Callable, accent := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(110,58)
	b.add_theme_font_size_override("font_size",18)
	_paint(b,accent)
	b.pressed.connect(handler)
	parent.add_child(b)
	return b

func _paint(b: Button, accent: bool) -> void:
	b.add_theme_stylebox_override("normal",_plate(LIME if accent else Color("272c3d")))
	b.add_theme_stylebox_override("hover",_plate(Color("ecffad") if accent else Color("394058")))
	b.add_theme_stylebox_override("pressed",_plate(Color("88969d")))
	b.add_theme_stylebox_override("disabled",_plate(Color("1c2030")))
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	b.add_theme_color_override("font_disabled_color",Color("fff9eb66"))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		b.add_theme_color_override(state,INK if accent else IVORY)

## Kinds with something to show: owned furniture, and all finishes.
func _stocked(kind: String) -> Array:
	return Furniture.ITEMS.keys().filter(func(id: String) -> bool:
		var entry: Dictionary = Furniture.ITEMS[id]
		if entry.has("stack"):
			return (entry.kind == kind or kind == "all") and Furniture.stock(_profile.life,id) > 0
		return entry.kind == kind and entry.has("finish"))

func show_tab(kind: String) -> void:
	if kind != _tab:
		_drop_trial()
	_tab = kind
	_scroll.scroll_horizontal = 0
	_refresh()

func _refresh() -> void:
	for box: Node in [_tabs,_shelf]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	var kinds := ["all"]
	for kind: String in Furniture.KINDS:
		if kind != "home" and _stocked(kind):
			kinds.append(kind)
	for kind: String in kinds:
		var chip := _button(_tabs,"My things" if kind == "all" else Furniture.KINDS[kind],show_tab.bind(kind),kind == _tab)
		chip.custom_minimum_size = Vector2(0,56)
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		if kind != _tab:
			for state in ["normal","hover"]:
				chip.add_theme_stylebox_override(state,_plate(Color("272c3d")))
	var ids := _stocked(_tab)
	ids.sort_custom(func(a: String, b: String) -> bool: return _room.spare(a) > 0 and _room.spare(b) == 0)
	for id: String in ids:
		_card(id)
	var chosen: String = _room.item_id()
	_title.text = _room.item_name() if chosen else _room.HOMES[_room.home_id].title+"   ·   Drag a piece to move it"
	_undo.disabled = not _room.can_undo()
	_rotate.visible = chosen != "" and Furniture.ITEMS[chosen].kind != "wallart" and _trying == ""
	_store.visible = chosen != "" and _trying == ""
	if chosen and Furniture.ITEMS[chosen].kind == "wallart" and _trying == "":
		_rotate.visible = true
		_rotate.text = "Next wall"
	else:
		_rotate.text = "Rotate"
	_buy.visible = _trying != ""
	if _trying:
		_buy.text = "Buy "+Furniture.ITEMS[_trying].title+"   ·   %d"%Furniture.ITEMS[_trying].price
		_title.text = "Trying "+Furniture.ITEMS[_trying].title

func _card(id: String) -> void:
	var entry: Dictionary = Furniture.ITEMS[id]
	var countable := entry.has("stack")
	var left: int = _room.spare(id) if countable else 0
	var owned := Furniture.stock(_profile.life,id) > 0
	var active: bool = id in [_room.wall_finish,_room.floor_finish]
	var card := Button.new()
	card.custom_minimum_size = Vector2(150,106)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.tooltip_text = ""
	card.add_theme_stylebox_override("normal",_plate(Color("272c3d")))
	card.add_theme_stylebox_override("hover",_plate(Color("323950")))
	card.add_theme_stylebox_override("pressed",_plate(Color("454c60")))
	card.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	if active:
		var ring := _plate(Color("272c3d"))
		ring.border_color = LIME
		ring.set_border_width_all(3)
		card.add_theme_stylebox_override("normal",ring)
	card.pressed.connect(_choose.bind(id))
	_shelf.add_child(card)
	var picture := TextureRect.new()
	picture.texture = Furniture.icon(id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.modulate.a = 1.0 if not countable or left > 0 else .4
	card.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.offset_top = 4
	picture.offset_bottom = -28
	var words := Label.new()
	words.text = entry.title
	words.clip_text = true
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_theme_font_size_override("font_size",16)
	words.add_theme_color_override("font_color",IVORY)
	card.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	words.offset_left = 6
	words.offset_right = -6
	words.offset_top = -28
	words.offset_bottom = -4
	var badge := Label.new()
	badge.text = ("×%d"%left if left > 0 else "Placed") if countable else ("In use" if active and owned else "" if owned else "Level %d"%entry.level if _profile.life.level() < int(entry.get("level",1)) else "%d"%entry.price)
	badge.add_theme_font_size_override("font_size",16)
	badge.add_theme_color_override("font_color",LIME if left > 0 or not countable else MUTED)
	badge.add_theme_color_override("font_outline_color",INK)
	badge.add_theme_constant_override("outline_size",6)
	card.add_child(badge)
	badge.position = Vector2(10,4)

func _choose(id: String) -> void:
	var entry: Dictionary = Furniture.ITEMS[id]
	if entry.has("finish"):
		_drop_trial()
		if Furniture.stock(_profile.life,id) > 0:
			_room.set_finish(id,true)
		elif _profile.life.level() < int(entry.get("level",1)):
			_sheet.flash("Opens at level %d"%entry.level)
		else:
			_before = {"wall":_room.wall_finish,"floor":_room.floor_finish}
			_trying = id
			_room.set_finish(id)
			_refresh()
	elif _room.spare(id) > 0:
		_room.add_item(id)
	else:
		# Everything is out: jump to a placed one, or say where they are.
		for i in _room.save_layout().size():
			if _room.save_layout()[i][0] == id:
				_room.select(i)
				return
		_sheet.flash("This piece is in your other home")

func _on_buy() -> void:
	var problem: String = _profile.life.buy(_trying)
	if problem:
		_sheet.flash(problem)
		return
	var id := _trying
	_trying = ""
	_room.set_finish(_before.wall if Furniture.ITEMS[id].kind == "wall" else _before.floor)
	_room.set_finish(id,true)
	_sheet.flash(Furniture.ITEMS[id].title+" is yours")

func _on_undo() -> void:
	_drop_trial()
	_room.undo()

func _drop_trial() -> void:
	if _trying:
		_trying = ""
		_room.set_finish(_before.wall)
		_room.set_finish(_before.floor)
		_refresh()

# One finger moves a piece or the view, two fingers zoom.
func _gesture(event: InputEvent) -> void:
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		var finger: int = event.index if event is InputEventScreenTouch else -1
		if event.pressed:
			_fingers[finger] = event.position
			if _fingers.size() == 1:
				_panned = false
				_dragging = _room.begin_drag(event.position)
			elif _dragging:
				_room.cancel_drag()
				_dragging = false
		else:
			_fingers.erase(finger)
			if _dragging:
				_dragging = false
				_room.end_drag()
			elif _fingers.is_empty() and not _panned:
				_room.select(-1)
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_room.zoom(.92 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.08)
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		var finger: int = event.index if event is InputEventScreenDrag else -1
		if not _fingers.has(finger):
			return
		var last: Vector2 = _fingers[finger]
		if _dragging:
			_room.drag_to(event.position)
		elif _fingers.size() == 1:
			_room.pan(last,event.position)
			_panned = true
		else:
			for other: int in _fingers:
				if other != finger:
					var gap: float = event.position.distance_to(_fingers[other])
					if gap > 20:
						_room.zoom(last.distance_to(_fingers[other])/gap)
			_panned = true
		_fingers[finger] = event.position
	else:
		return
	get_viewport().set_input_as_handled()
