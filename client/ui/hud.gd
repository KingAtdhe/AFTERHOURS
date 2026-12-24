extends CanvasLayer
## Navigation only. The session owns game state and decides when to hide the HUD.
signal command(id: String)

const INK := Color("10131d")
const IVORY := Color("fff9eb")
const LIME := Color("d5ff61")
const MUTED := Color("bcbec9")
const PLATE := Color("10131de6")

var _menu := Control.new()
var _game := Control.new()
var _place: Label
var _hint: Label
var _home: Button
var _city: Button
var _bold := FontVariation.new()
## Plates, icons and captions never move, so they are drawn once into this picture
## and shown as two pieces of it: 2 draw calls instead of about 70 every frame.
var _picture := SubViewport.new()
var _art := Control.new()
var _pieces: Array[TextureRect] = []
var _art_of := {}

class Glyph extends Control:
	var symbol: String
	var ink: Color

	func _line(points: PackedVector2Array) -> void:
		draw_polyline(points, ink, 1.9, true)

	func _draw() -> void:
		var scale_factor := size.x / 24.0
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * scale_factor)
		match symbol:
			"brand":
				# Slanted A cut by the horizon.
				draw_colored_polygon([Vector2(0,21),Vector2(12,3),Vector2(17,3),Vector2(5,21)],ink)
				draw_colored_polygon([Vector2(16,8),Vector2(20,21),Vector2(15,21),Vector2(13,13)],ink)
				draw_colored_polygon([Vector2(10,16),Vector2(24,16),Vector2(22,19),Vector2(8,19)],ink)
			"play", "quests":
				if symbol == "play":
					_line([Vector2(2,12),Vector2(21,12)])
				_line([Vector2(13,4),Vector2(21,12),Vector2(13,20)])
			"menu":
				for y in [6,12,18]:
					_line([Vector2(2,y),Vector2(22,y)])
			"home":
				_line([Vector2(1,11),Vector2(12,2),Vector2(23,11)])
				_line([Vector2(4,9),Vector2(4,21),Vector2(10,21),Vector2(10,15),Vector2(14,15),Vector2(14,21),Vector2(20,21),Vector2(20,9)])
			"city":
				_line([Vector2(1,21),Vector2(23,21)])
				_line([Vector2(3,21),Vector2(3,9),Vector2(10,9),Vector2(10,21)])
				_line([Vector2(10,9),Vector2(10,3),Vector2(20,3),Vector2(20,21)])
				for y in [7,11,15]:
					_line([Vector2(13,y),Vector2(17,y)])
			"wardrobe":
				draw_arc(Vector2(12,6),3,PI,2.5*PI,18,ink,1.9,true)
				_line([Vector2(12,9),Vector2(12,11),Vector2(1,18),Vector2(1,20),Vector2(23,20),Vector2(23,18),Vector2(12,11)])
			"photo":
				_line([Vector2(2,7),Vector2(7,7),Vector2(9,4),Vector2(15,4),Vector2(17,7),Vector2(22,7),Vector2(22,20),Vector2(2,20),Vector2(2,7)])
				draw_circle(Vector2(12,13),4,ink,false,1.9,true)
			"dance":
				_line([Vector2(8,17),Vector2(8,6),Vector2(21,3),Vector2(21,14)])
				_line([Vector2(8,10),Vector2(21,7)])
				for center in [Vector2(5,18),Vector2(18,15)]:
					draw_circle(center,3.7,ink,true,-1,true)
			"games":
				draw_circle(Vector2(12,12),9.5,ink,false,1.9,true)
				for dot: Vector2 in [Vector2(8.5,8.5),Vector2(15.5,8.5),Vector2(12,12),Vector2(8.5,15.5),Vector2(15.5,15.5)]:
					draw_circle(dot,1.5,ink,true,-1,true)
			"wave":
				draw_arc(Vector2(12,11),8,0,PI,24,ink,1.9,true)
				_line([Vector2(4,11),Vector2(4,6),Vector2(8,6),Vector2(8,11)])
				_line([Vector2(8,7),Vector2(8,2),Vector2(12,2),Vector2(12,10)])
				_line([Vector2(12,5),Vector2(16,5),Vector2(16,12),Vector2(19,9),Vector2(21,10),Vector2(20,12)])
				_line([Vector2(1,15),Vector2(3,19),Vector2(7,22)])
			"emotes":
				draw_circle(Vector2(12,12),9.5,ink,false,1.9,true)
				draw_arc(Vector2(12,12.5),5,0.35,PI-0.35,18,ink,1.9,true)
				for x in [8.6,15.4]:
					draw_circle(Vector2(x,9),1.35,ink,true,-1,true)
			"settings":
				for row: Array in [[5,8],[12,16],[19,10]]:
					_line([Vector2(2,row[0]),Vector2(22,row[0])])
					draw_circle(Vector2(row[1],row[0]),3.2,ink,true,-1,true)
			"shop":
				_line([Vector2(3,8),Vector2(21,8),Vector2(19.5,21),Vector2(4.5,21),Vector2(3,8)])
				draw_arc(Vector2(12,8),4.4,PI,TAU,16,ink,1.9,true)
			"online":
				for center in [Vector2(7,8),Vector2(17,8)]:
					draw_circle(center,3.4,ink,false,1.9,true)
					draw_arc(center+Vector2(0,12),5,PI,TAU,16,ink,1.9,true)

func _ready() -> void:
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.65
	for root in [_menu, _game]:
		add_child(root)
		root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.set_meta("bleed",true)    # its shade reaches the edge of the glass
	_build_menu()
	_build_game()
	_build_picture()
	show_screen("menu")

func _build_picture() -> void:
	_picture.transparent_bg = true
	_picture.disable_3d = true
	_picture.size_2d_override_stretch = true
	_picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_picture)
	_picture.add_child(_art)
	for i in 2:
		var piece := TextureRect.new()
		var cut := AtlasTexture.new()
		cut.atlas = _picture.get_texture()
		piece.texture = cut
		piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# What a transparent viewport holds is already multiplied by its alpha.
		piece.material = CanvasItemMaterial.new()
		piece.material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		_game.add_child(piece)
		_game.move_child(piece,i)
		_pieces.append(piece)
	for button in _game.get_children():
		if button is Button:
			bake(button,[_place,_hint])
	get_viewport().size_changed.connect(_fit_picture)
	_game.resized.connect(_fit_picture)
	_fit_picture()

## Moves a button's plate and still children into the picture. `live` stays.
func bake(button: Button, live: Array) -> void:
	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel",button.get_theme_stylebox("normal"))
	_box(_art,plate,Rect2(button.offset_left,button.offset_top,button.offset_right-button.offset_left,button.offset_bottom-button.offset_top),Vector2(button.anchor_left,button.anchor_top))
	for child in button.get_children():
		if child not in live:
			child.reparent(plate,false)
	for state in ["normal","hover"]:
		button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	button.add_theme_stylebox_override("pressed",_pressed())
	plate.visible = button.visible
	_art_of[button] = plate
	button.visibility_changed.connect(func():
		if plate.visible != button.visible:
			plate.visible = button.visible
			_redraw())
	_redraw()

func _pressed() -> StyleBoxFlat:
	var style := _surface(Color(IVORY,.22))
	return style

func _fit_picture() -> void:
	var logical := get_viewport().get_visible_rect().size
	var inner := _game.size    # narrower than the glass beside a camera hole
	var pixels := Vector2(get_window().size)
	if logical.x < 1 or pixels.x < 1:
		return
	_picture.size = Vector2i(pixels)
	_picture.size_2d_override = Vector2i(logical)
	_art.size = inner
	var scale_by := pixels/logical
	for i in 2:
		var area: Rect2 = [Rect2(0,0,inner.x,96),Rect2(inner.x-132,96,132,inner.y-96)][i]
		_pieces[i].texture.region = Rect2(area.position*scale_by,area.size*scale_by)
		_pieces[i].position = area.position
		_pieces[i].size = area.size
	_redraw()

func _redraw() -> void:
	_picture.render_target_update_mode = SubViewport.UPDATE_ONCE

func _notification(what: int) -> void:
	# Android may drop the picture while the app is in the background.
	if what == NOTIFICATION_APPLICATION_RESUMED and _picture.is_inside_tree():
		_redraw()

func show_screen(id: String) -> void:
	_menu.visible = id == "menu"
	_game.visible = id == "game"

func status(location: String, hint: String) -> void:
	_place.text = location
	_hint.text = hint if not hint.is_empty() else "Discoveries"
	_city.visible = ["my home","'s home","apartment","home","loft","studio"].any(
		func(tag): return location.to_lower().contains(tag))
	_home.visible = not _city.visible

func _box(parent: Node, node: Control, rect: Rect2, anchor := Vector2.ZERO) -> void:
	parent.add_child(node)
	node.anchor_left = anchor.x
	node.anchor_right = anchor.x
	node.anchor_top = anchor.y
	node.anchor_bottom = anchor.y
	node.offset_left = rect.position.x
	node.offset_top = rect.position.y
	node.offset_right = rect.end.x
	node.offset_bottom = rect.end.y
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _glyph(parent: Control, id: String, x: float, y: float, span: int, color := LIME) -> void:
	var icon := Glyph.new()
	icon.symbol = id
	icon.ink = color
	_box(parent,icon,Rect2(x,y,span,span))

func _text(parent: Control, value: String, rect: Rect2, px: int, color := IVORY, bold := false) -> Label:
	var label := Label.new()
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	if bold:
		label.add_theme_font_override("font",_bold)
	_box(parent,label,rect)
	return label

func _surface(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(18)
	style.set_border_width_all(1)
	style.border_color = Color(IVORY,0.14)
	return style

func _button(parent: Control, id: String, rect: Rect2, anchor := Vector2.ZERO) -> Button:
	var btn := Button.new()
	btn.name = id.capitalize()
	_box(parent,btn,rect,anchor)
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal",_surface(LIME if id == "play" else PLATE))
	btn.add_theme_stylebox_override("hover",_surface(Color("e5ff98") if id == "play" else Color("262a38")))
	btn.add_theme_stylebox_override("pressed",_surface(Color("b4d95a") if id == "play" else Color("404554")))
	btn.pressed.connect(func(): command.emit(id))
	return btn

func _build_menu() -> void:
	var shade := TextureRect.new()
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	gradient.gradient.offsets = [0.0,0.36,0.67,1.0]
	gradient.gradient.colors = [Color(INK,0.97),Color(INK,0.76),Color(INK,0.14),Color(INK,0.0)]
	gradient.width = 512
	gradient.height = 1
	shade.texture = gradient
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_box(_menu,shade,Rect2(),Vector2.ZERO)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var content := Control.new()
	_box(_menu,content,Rect2(64,-180,510,360),Vector2(0,0.5))
	_glyph(content,"brand",0,0,54)
	_text(content,"C I T Y    L I F E",Rect2(70,4,300,48),16,LIME,true)
	var title := _text(content,"AFTERHOURS",Rect2(0,59,510,108),73,IVORY,true)
	var face := _bold.duplicate() as FontVariation
	face.spacing_glyph = 1
	face.variation_embolden = 1.05
	face.variation_transform = Transform2D(Vector2(1,0.12),Vector2(0,1),Vector2.ZERO)
	title.add_theme_font_override("font",face)
	_text(content,"Your virtual life is what you make of it.",Rect2(4,166,506,46),22)
	var play := _button(content,"play",Rect2(4,258,245,74))
	_text(play,"Enter world",Rect2(26,0,170,74),23,INK,true)
	_glyph(play,"play",188,24,26,INK)
	var settings := _button(content,"settings",Rect2(265,258,170,74))
	_glyph(settings,"settings",20,24,26,IVORY)
	_text(settings,"Settings",Rect2(60,0,104,74),20,IVORY,true)

func _build_game() -> void:
	var menu := _button(_game,"menu",Rect2(24,22,66,66))
	_glyph(menu,"menu",19,19,28,IVORY)
	var tracker := _button(_game,"quests",Rect2(100,22,380,66))
	_place = _text(tracker,"",Rect2(18,4,310,30),20,IVORY,true)
	_hint = _text(tracker,"",Rect2(18,33,320,26),16,LIME)
	_glyph(tracker,"quests",337,21,24,IVORY)
	var atlas := _button(_game,"map",Rect2(-316,22,126,66),Vector2(1,0))
	_glyph(atlas,"brand",14,18,30)
	_text(atlas,"Map",Rect2(56,0,66,66),20,IVORY,true)
	var network := _button(_game,"online",Rect2(-178,22,154,66),Vector2(1,0))
	_glyph(network,"online",18,18,30)
	_text(network,"Social",Rect2(63,0,88,66),20,IVORY,true)
	_home = _tool("home","Home",0)
	_city = _tool("city","City",0)
	_city.hide()
	_tool("wardrobe","Wardrobe",1)
	_tool("photo","Photo",2)
	_tool("emotes","Emotes",3)
	_tool("games","Games",4)
	_tool("shop","Shop",5)

func _tool(id: String, caption: String, index: int) -> Button:
	var btn := _button(_game,id,Rect2(-124,-211+88*index,100,80),Vector2(1,0.5))
	_glyph(btn,id,35,10,30)
	_text(btn,caption,Rect2(0,42,100,31),16,IVORY,true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return btn
