extends CanvasLayer
## Emote picker: a grid of poses, the ones used last first. A tap outside closes it.
signal picked(id: String)
signal closed
## Another way to walk or to sit was chosen (emotes.gd STYLES).
signal styled(role: String, id: String)
const Emotes := preload("res://actor/emotes.gd")
const INK := Color("10131df5")
const IVORY := Color("fff9eb")
const LIME := Color("d5ff61")
const COLUMNS := 9
const TILE := Vector2(112,126)
## One picture per emote in catalogue order (tools/render_emotes.gd).
const SHEET := preload("res://assets/ui/emotes.webp")
const CELL := 128
## Three rows are in sight, the rest scrolls.
const HIGH := 3*126.0+2*8.0
var styles := {}

func configure(model: String, recent: Array, playing: String) -> void:
	layer = 9
	var outside := Control.new()
	add_child(outside)
	outside.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outside.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			closed.emit())
	var panel := PanelContainer.new()
	add_child(panel)
	panel.add_theme_stylebox_override("panel",_plate(INK,22,14))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -14
	# Left of the button column on the right edge.
	panel.offset_left = -68
	panel.offset_right = -68
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	panel.add_child(column)
	var bar := HBoxContainer.new()
	column.add_child(bar)
	var title := Label.new()
	title.text = "Emotes"
	title.add_theme_font_size_override("font_size",26)
	title.add_theme_color_override("font_color",LIME)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(110,56)
	close.set_meta("sound","cancel")
	_dress(close,false)
	close.pressed.connect(closed.emit)
	bar.add_child(close)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(COLUMNS*TILE.x+(COLUMNS-1)*8.0+12.0,HIGH if Emotes.available(model).size() > COLUMNS else TILE.y)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	column.add_child(scroll)
	scroll.add_child(grid)
	if model in ["female","male"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		column.add_child(row)
		for role: String in ["walk","sit"]:
			row.add_child(_way(role))
	for id: String in Emotes.ordered(model,recent):
		grid.add_child(_tile(id,id == playing))
	if model not in ["female","male"]:
		var note := Label.new()
		note.text = "Woman and Man know %d emotes. Change character in the wardrobe."%Emotes.available("female").size()
		note.add_theme_font_size_override("font_size",18)
		note.add_theme_color_override("font_color",IVORY)
		column.add_child(note)

## One button that goes through the ways to walk or to sit.
func _way(role: String) -> Button:
	var button := Button.new()
	button.name = role.capitalize()
	button.custom_minimum_size = Vector2(0,58)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dress(button,false)
	button.add_theme_color_override("font_color",IVORY)
	var show := func() -> void:
		var now: String = styles.get(role,"")
		button.text = "%s:   %s"%["Walking" if role == "walk" else "Sitting","Usual" if now == "" else Emotes.STYLES[now][0]]
	show.call()
	button.pressed.connect(func() -> void:
		var ways := Emotes.ways(role)
		var next: String = ways[(ways.find(styles.get(role,""))+1)%ways.size()]
		styled.emit(role,next)
		show.call())
	return button

func _tile(id: String, on: bool) -> Button:
	var button := Button.new()
	button.name = id
	button.custom_minimum_size = TILE
	button.mouse_filter = Control.MOUSE_FILTER_PASS   # a drag on a tile still scrolls
	_dress(button,on)
	button.pressed.connect(func(): picked.emit(id))
	var picture := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = SHEET
	var index := Emotes.ITEMS.keys().find(id)
	atlas.region = Rect2(index%6*CELL,index/6*CELL,CELL,CELL)
	picture.texture = atlas
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(picture)
	picture.position = Vector2(8,2)
	picture.size = Vector2(96,96)
	var title := Label.new()
	title.text = Emotes.ITEMS[id].title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",16)
	title.add_theme_color_override("font_color",Color("10131d") if on else IVORY)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(title)
	title.position = Vector2(0,98)
	title.size = Vector2(TILE.x,24)
	return button

func _dress(button: Button, on: bool) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size",18)
	button.add_theme_stylebox_override("normal",_plate(LIME if on else Color("272c3d"),16,0))
	button.add_theme_stylebox_override("hover",_plate(LIME if on else Color("343b50"),16,0))
	button.add_theme_stylebox_override("pressed",_plate(Color("5d667f"),16,0))

func _plate(color: Color, radius: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style
