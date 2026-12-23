extends CanvasLayer
## A person of one's own: body, face, skin, eyes, hair, make-up or beard, name.
## Same look as the wardrobe. Every change shows at once on the player's own
## character; it is written to the profile when leaving with Done.
signal closed
signal done(model: String, person: Dictionary, title: String)
signal turned(amount: float)

const Person := preload("res://actor/person.gd")
const Garments := preload("res://actor/garments.gd")
const INK := Color("10131d")
const IVORY := Color("fff9eb")
const LIME := Color("d5ff61")
const MUTED := Color("bcbec9")
const CARD := Color("272c3d")
const PANEL := 716.0
const TABS := {"body":"Body", "face":"Face", "skin":"Skin", "eyes":"Eyes", "hair":"Hair", "makeup":"Make-up", "beard":"Beard", "ink":"Tattoos", "name":"Name"}
## What a first person wears: the clothes the Studio characters came with.
## tab -> [height the camera looks at, visible height] for somebody 1.78 m tall.
const FRAMING := {"body":[.90,2.05], "skin":[1.38,.98], "name":[1.30,1.15], "hair":[1.55,.66], "face":[1.62,.42], "eyes":[1.645,.26], "makeup":[1.61,.38], "beard":[1.58,.38], "ink":[1.05,1.75]}

var tab := "body"
var model := "female"
var person := {}
var title := ""
var _others := {} # the other body's person, when switching back and forth
var _clothes := {}
var _avatar: Node3D
var _camera: Camera3D
var _first := false
var _thumbs := preload("res://ui/thumbs.gd").new()
var _root := Control.new()
var _bodies := HBoxContainer.new()
var _tabs := VBoxContainer.new()
var _page := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _bar := HBoxContainer.new()
var _cards := {}
var _view := [.90,2.05]
var _zoom := 1.0
var _touches := {}
var _spread := 0.0

## first: nothing to go back to yet, so there is no Cancel but a Skip.
func setup(profile: RefCounted, avatar: Node3D, camera: Camera3D, first := false) -> void:
	_avatar = avatar
	_camera = camera
	_first = first
	title = profile.name
	_clothes = profile.clothes.duplicate()
	model = profile.me.get("model","male" if profile.model_id == "male" else "female")
	person = Person.sanitize(profile.me.get("person",{}),model)
	if person.is_empty():
		person = Person.random(model) if first else Person.DEFAULT[model].duplicate(true)
	_show_on_avatar()

func _ready() -> void:
	layer = 9
	add_child(_thumbs)
	_thumbs.ready_for.connect(func(key):
		if _cards.has(key) and is_instance_valid(_cards[key]):
			_cards[key].texture = _thumbs.picture(key,{}))
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.gui_input.connect(_drag)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",_plate(Color("10131df5"),22,14))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 20
	panel.offset_top = 18
	panel.offset_bottom = -18
	panel.custom_minimum_size.x = PANEL-20
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation",10)
	panel.add_child(page)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation",8)
	page.add_child(head)
	_bodies.add_theme_constant_override("separation",6)
	head.add_child(_bodies)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(space)
	_button(head,"Random",_random).custom_minimum_size.x = 104
	_button(head,"Skip" if _first else "Cancel",func(): closed.emit()).custom_minimum_size.x = 92
	_button(head,"Done",_finish,true).custom_minimum_size.x = 92
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation",12)
	page.add_child(middle)
	_tabs.custom_minimum_size.x = 132
	_tabs.add_theme_constant_override("separation",4)
	middle.add_child(_tabs)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(_scroll)
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation",10)
	_scroll.add_child(_page)
	_bar.custom_minimum_size.y = 60
	_bar.add_theme_constant_override("separation",8)
	page.add_child(_bar)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation",8)
	_root.add_child(tools)
	tools.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	tools.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tools.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tools.offset_right = -24
	tools.offset_bottom = -20
	var hint := _label(tools,"Drag to turn",16)
	hint.add_theme_color_override("font_shadow_color",Color(0,0,0,.7))
	_button(tools,"−",_closer.bind(1.0/1.35))
	_button(tools,"+",_closer.bind(1.35))
	_view = FRAMING[tab].duplicate()
	_show_all()

func _plate(color: Color, radius := 14, margin := 8, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = color
	plate.set_corner_radius_all(radius)
	plate.set_content_margin_all(margin)
	if edge.a > 0:
		plate.border_color = edge
		plate.set_border_width_all(3)
	return plate

func _button(parent: Control, text: String, handler: Callable, accent := false) -> Button:
	var made := Button.new()
	made.text = text
	made.custom_minimum_size = Vector2(56,56)
	made.focus_mode = Control.FOCUS_NONE
	made.add_theme_font_size_override("font_size",17)
	made.add_theme_stylebox_override("normal",_plate(LIME if accent else CARD))
	made.add_theme_stylebox_override("hover",_plate(LIME.lightened(.3) if accent else CARD.lightened(.12)))
	made.add_theme_stylebox_override("pressed",_plate(MUTED))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		made.add_theme_color_override(state,INK if accent else IVORY)
	made.pressed.connect(handler)
	parent.add_child(made)
	return made

func _label(parent: Control, text: String, size := 16, color := IVORY) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override("font_size",size)
	made.add_theme_color_override("font_color",color)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(made)
	return made

func _empty(box: Node) -> void:
	for old in box.get_children():
		box.remove_child(old)
		old.queue_free()

func tabs() -> Array:
	if Person.is_whole(person,model): # face, hair and clothes are one piece
		return ["name"]
	return TABS.keys().filter(func(id): return id != ("beard" if model == "female" else "makeup"))

func _show_all() -> void:
	_empty(_bodies)
	for one in [["female","Woman"],["male","Man"]]:
		_button(_bodies,one[1],choose_body.bind(one[0]),one[0] == model).custom_minimum_size.x = 84
	_empty(_tabs)
	for id: String in tabs():
		_button(_tabs,TABS[id],open_tab.bind(id),id == tab).alignment = HORIZONTAL_ALIGNMENT_LEFT
	_show_page()

func open_tab(id: String) -> void:
	tab = id
	_zoom = 1.0
	_thumbs.forget()
	_scroll.scroll_vertical = 0
	_show_all()

func choose_body(id: String) -> void:
	if id == model:
		return
	_others[model] = person
	model = id
	person = _others.get(id,Person.random(id))
	if tab not in tabs():
		tab = "face"
	_changed()
	_show_all()

## Any choice goes through here and is checked like a saved one.
func choose(key: String, value: Variant) -> void:
	var wanted := person.duplicate(true)
	wanted[key] = value
	person = Person.sanitize(wanted,model)
	_changed()
	_show_page()

func _tune(value: float, index: int) -> void:
	person.tune[index] = clampi(int(value),-5,5)
	_changed()

func _random() -> void:
	var keep := title
	person = Person.random(model,person.face)
	title = keep
	_changed()
	_show_page()

func _changed() -> void:
	person = Person.sanitize(person,model)
	_show_on_avatar()

func first_clothes() -> Dictionary:
	return Person.first_clothes(model,person)

func _outfit() -> Dictionary:
	var result := _clothes.duplicate()
	var first := first_clothes()
	for slot: String in first:
		if result.get(slot,"") == "" or not Garments.wearable(result[slot],model,true):
			result[slot] = "" if slot == "bottom" and Garments.ITEMS.get(result.get("top",""),{}).has("whole") else first[slot]
	return result

func _show_on_avatar() -> void:
	_avatar.clothes = _outfit()
	_avatar.person = person.duplicate(true)
	_avatar.set_model(model)

func _finish() -> void:
	done.emit(model,person.duplicate(true),Person.clean_name(title))

## What each page offers. Pictures are taken of this very person.
func _show_page() -> void:
	_empty(_page)
	_empty(_bar)
	_cards.clear()
	match tab:
		"body":
			var grid := _grid(4)
			for id: String in Person.SHAPES:
				_card(grid,Person.SHAPES_HIS.get(id,Person.SHAPES[id]) if model == "male" else Person.SHAPES[id],person.shape == id,choose.bind("shape",id),{"shape":id},"figure")
			_slider(_page,"Height",person.height,-3,3,func(value): choose_quietly("height",int(value)),"Shorter","Taller")
			_note("Figure and height","Clothes, seats and moves follow")
		"face":
			var grid := _grid(4)
			for id: String in Person.FACES[model].keys().filter(func(face): return not Person.FACES[model][face].has("whole")):
				_card(grid,Person.FACES[model][id].title,person.face == id,choose.bind("face",id),{"face":id},"face")
			for i in Person.TUNES.size():
				_slider(_page,Person.TUNES[i],person.tune[i],-5,5,_tune.bind(i),"","",true)
			_note(Person.FACES[model][person.face].title,"Pick a face, then fine-tune it")
			_button(_bar,"Reset sliders",choose.bind("tune",[0,0,0,0,0,0]))
		"skin":
			var grid := _grid(5)
			for i in Person.SKIN.size():
				_swatch(grid,Color(Person.SKIN[i][0]),Person.SKIN_NAMES[i],person.skin == i,choose.bind("skin",i))
			var kinds := _grid(4)
			for id: String in Person.MARKS:
				_card(kinds,Person.MARKS[id].title,person.marks == id,choose.bind("marks",id),{"marks":id},"face")
			_note(Person.SKIN_NAMES[person.skin],Person.MARKS[person.marks].title)
		"ink":
			var grid := _grid(4)
			for id: String in Person.INK:
				_card(grid,Person.INK[id].title,person.ink == id,choose.bind("ink",id),{"ink":id},"ink_"+id if id != "" else "body")
			_label(_page,"Nail polish",18)
			var colors := _grid(6)
			for id: String in Person.NAILS:
				_swatch(colors,Color(Person.NAILS[id]) if id != "" else Color(Person.SKIN[person.skin][3]),id if id != "" else "None",person.nails == id,choose.bind("nails",id))
			_note(Person.INK[person.ink].title,"Free, change it whenever you like")
		"eyes":
			var grid := _grid(5)
			for id: String in Person.EYES:
				_swatch(grid,Color(Person.EYES[id][0]).lerp(Color(Person.EYES[id][1]),.45),Person.EYE_NAMES[id],person.eyes == id,choose.bind("eyes",id))
			_slider(_page,"Eye size",person.tune[4],-5,5,_tune.bind(4),"","",true)
			_note(Person.EYE_NAMES[person.eyes],"Colour and size")
		"hair":
			var grid := _grid(4)
			for id: String in Person.HAIR:
				if model in Person.HAIR[id]["for"]:
					_card(grid,Person.HAIR[id].title,person.hair == id,choose.bind("hair",id),{"hair":id},"hair")
			_dots(Person.TINTS,person.tint,func(id): choose("tint",id))
		"makeup","beard":
			var grid := _grid(4)
			var list: Dictionary = Person.MAKEUP if tab == "makeup" else Person.BEARDS
			for id: String in list:
				_card(grid,list[id].title,person[tab] == id,choose.bind(tab,id),{tab:id},"face")
			if tab == "beard":
				_dots(Person.TINTS,person.tint,func(id): choose("tint",id))
			else:
				_note(list[person[tab]].title,"Free, change it whenever you like")
		"name":
			_label(_page,"What should people call you?",20)
			var field := LineEdit.new()
			field.text = title
			field.max_length = 16
			field.placeholder_text = "Up to 16 letters"
			field.custom_minimum_size.y = 64
			field.add_theme_font_size_override("font_size",22)
			field.add_theme_color_override("font_color",IVORY)
			field.add_theme_color_override("font_placeholder_color",MUTED)
			field.add_theme_color_override("caret_color",LIME)
			for state in ["normal","focus"]:
				field.add_theme_stylebox_override(state,_plate(CARD,14,14,LIME if state == "focus" else Color.TRANSPARENT))
			field.text_changed.connect(func(value): title = value)
			_page.add_child(field)
			_note("Your name","Stays on this device")

## Without rebuilding the page, so a slider keeps the finger.
func choose_quietly(key: String, value: Variant) -> void:
	person[key] = value
	_changed()

func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	_page.add_child(grid)
	return grid

func _card(grid: Control, text: String, chosen: bool, handler: Callable, change: Dictionary, frame: String) -> void:
	var card := _tile(grid,Vector2(124,146),text,chosen,handler)
	var shown := person.duplicate(true)
	shown.merge(change,true)
	if frame == "body" or frame.begins_with("ink"):
		shown.hair = "bun" if model == "female" else "buzz"
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(image)
	image.position = Vector2(9,6)
	image.size = Vector2(106,108)
	var key := "me:%s:%s:%s"%[model,frame,JSON.stringify(shown)]
	image.texture = _thumbs.picture(key,{"kind":"person","model":model,"person":shown,"frame":frame})
	_cards[key] = image

func _tile(grid: Control, size: Vector2, text: String, chosen: bool, handler: Callable) -> Button:
	var tile := Button.new()
	tile.custom_minimum_size = size
	tile.focus_mode = Control.FOCUS_NONE
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	tile.tooltip_text = text
	for state in ["normal","hover","pressed"]:
		tile.add_theme_stylebox_override(state,_plate(CARD if state == "normal" else CARD.lightened(.1),14,8,LIME if chosen else Color.TRANSPARENT))
	tile.pressed.connect(handler)
	grid.add_child(tile)
	var name := _label(tile,text,16,LIME if chosen else IVORY)
	name.position = Vector2(2,size.y-30)
	name.size = Vector2(size.x-4,26)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.clip_text = true
	return tile

func _swatch(grid: Control, color: Color, text: String, chosen: bool, handler: Callable) -> void:
	var tile := _tile(grid,Vector2(97,112),text,chosen,handler)
	tile.draw.connect(func():
		tile.draw_circle(Vector2(48.5,44),31,Color(IVORY,.25),true,-1,true)
		tile.draw_circle(Vector2(48.5,44),29,color,true,-1,true))

func _slider(parent: Control, text: String, value: int, low: int, high: int, handler: Callable, less := "", more := "", middle := false) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 56
	row.add_theme_constant_override("separation",12)
	parent.add_child(row)
	var name := _label(row,text,17)
	name.custom_minimum_size.x = 110
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name.size_flags_vertical = Control.SIZE_FILL
	if less:
		_label(row,less,16,MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 1
	slider.value = value
	slider.tick_count = 3 if middle else high-low+1
	slider.ticks_on_borders = true
	slider.focus_mode = Control.FOCUS_NONE
	slider.scrollable = false
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_FILL
	var rail := _plate(CARD.lightened(.12),5,0)
	rail.content_margin_top = 5
	rail.content_margin_bottom = 5
	slider.add_theme_stylebox_override("slider",rail)
	var full := rail.duplicate()
	full.bg_color = LIME.darkened(.25)
	slider.add_theme_stylebox_override("grabber_area",full)
	slider.add_theme_stylebox_override("grabber_area_highlight",full)
	slider.add_theme_icon_override("grabber",_knob())
	slider.add_theme_icon_override("grabber_highlight",_knob())
	slider.value_changed.connect(handler)
	row.add_child(slider)
	if more:
		_label(row,more,16,MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER

static var _knob_picture: ImageTexture
static func _knob() -> ImageTexture:
	if not _knob_picture:
		var image := Image.create(34,34,false,Image.FORMAT_RGBA8)
		for y in 34:
			for x in 34:
				var far := Vector2(x-16.5,y-16.5).length()
				image.set_pixel(x,y,Color(LIME if far < 12.0 else INK,clampf(16.5-far,0,1)))
		_knob_picture = ImageTexture.create_from_image(image)
	return _knob_picture

func _note(text: String, below: String) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation",0)
	_bar.add_child(box)
	_label(box,text,19)
	_label(box,below,16,MUTED)

func _dots(colors: Dictionary, current: String, handler: Callable) -> void:
	for id: String in colors:
		var dot := Button.new()
		dot.custom_minimum_size = Vector2(48,58)
		dot.focus_mode = Control.FOCUS_NONE
		dot.tooltip_text = id
		for state in ["normal","hover","pressed"]:
			dot.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		dot.draw.connect(func():
			var middle := dot.size/2
			dot.draw_circle(middle,21,LIME if id == current else Color(IVORY,.28),true,-1,true)
			dot.draw_circle(middle,18,INK,true,-1,true)
			dot.draw_circle(middle,16,Color(colors[id]),true,-1,true))
		dot.pressed.connect(handler.bind(id))
		_bar.add_child(dot)

func _closer(factor: float) -> void:
	_zoom = clampf(_zoom*factor,.45,3.2)

## One finger turns, two fingers or the wheel zoom.
func _drag(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		_spread = 0.0
	elif event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() == 2:
			var ends := _touches.values()
			var now: float = ends[0].distance_to(ends[1])
			if _spread > 0.0:
				_closer(now/_spread)
			_spread = now
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_closer(1.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.1)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _touches.size() < 2:
		turned.emit(event.relative.x*.011)

## Keeps the person in the free part of the screen.
func _process(delta: float) -> void:
	var tall: float = 1.0+person.height*Person.STEP
	var goal: Array = FRAMING[tab]
	var high: float = goal[0]*tall-(.0 if model == "female" else .012)
	var span: float = goal[1]/_zoom
	if span > 1.9:
		high = .92
	elif span > goal[1]: # zooming out keeps the feet above the edge
		high = lerpf(high,.92,clampf((span-goal[1])/(1.9-goal[1]),0,1))
	var step := 1.0-exp(-9.0*delta)
	_view = [lerpf(_view[0],high,step),lerpf(_view[1],minf(span,2.3),step)]
	var size := _root.size
	var distance := 3.0
	_camera.fov = rad_to_deg(2.0*atan(_view[1]/2.0/distance))
	var wide: float = _view[1]*size.x/maxf(size.y,1.0)
	var aside: float = (PANEL+size.x)/2.0/size.x-.5
	var at: Vector3 = _avatar.global_position
	_camera.global_transform = Transform3D(Basis.IDENTITY,at+Vector3(-aside*wide,_view[0],distance))
	preload("res://game/stage.gd").hold(self,_camera.global_position,_avatar.global_position)
