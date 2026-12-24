extends CanvasLayer
## Decorating. Three pages share the tray at the bottom: Furniture (everything owned,
## with favourites, search and filters), Room (walls, floor, ceiling, curtains, window,
## light, doors) and Layouts (several arrangements, and a style for another home).
## A chosen piece opens its panel on the right: turn, size, colours, photo, copy.
signal finished
signal shop_wanted

const Furniture := preload("res://world/furniture.gd")
const Paint := preload("res://world/paint.gd")
const Style := preload("res://world/style.gd")
const INK := Color("10131d")
const PLATE := Color("10131df0")
const LIME := Color("d5ff61")
const IVORY := Color("fff9eb")
const MUTED := Color("bcbec9")
const PAGES := {"things":"Furniture","room":"Room","plans":"Layouts"}
## Tabs of the Room page. The first ones are kinds of Furniture.ITEMS.
const ROOM := {"wall":"Walls","panel":"Panels","floor":"Floor","ceiling":"Ceiling","curtain":"Curtains","view":"Window","light":"Light","door":"Doors and frames"}
const PARTS := {"f":"Fabric","k":"Cloth","w":"Wood","m":"Metal","p":"Paint"}

var _room: Node3D
var _profile: RefCounted
var _sheet: CanvasLayer
var _page := "things"
var _tab := "all"                  ## tab of the Furniture page
var _part := "wall"                ## tab of the Room page
var _side := ""                    ## one wall ("1" to "3") or all of them
var _trim := "door"
var _find := ""
var _order := "new"
var _pages := HBoxContainer.new()
var _tabs := HBoxContainer.new()
var _tab_bar := ScrollContainer.new()
var _shelf := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _swatches := HBoxContainer.new()
var _swatch_bar := ScrollContainer.new()
var _title := Label.new()
var _tools: HBoxContainer
var _more: PanelContainer
var _tray: PanelContainer
var _undo: Button
var _grid: Button
var _buy: Button
var _search: LineEdit
var _open := ""                    ## what the panel on the right shows: "", "turn", "f", "w", "m", "p", "k", "photo"
var _trying := ""
var _before := {}
var _fingers := {}
var _dragging := false
var _panned := false
var _all := false                  ## colours go to every copy of the piece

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
	_button(top,"Shop",func() -> void: shop_wanted.emit())
	_grid = _button(top,"Grid on",_on_grid)
	_undo = _button(top,"Undo",_on_undo)
	_button(top,"Turn view",func() -> void: _room.turn_view())
	_button(top,"Done",func() -> void: finished.emit(),true)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override("separation",8)
	add_child(_tools)
	_tools.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_tools.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_tools.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tools.offset_right = -24
	_tools.offset_bottom = -290
	_more = PanelContainer.new()
	_more.add_theme_stylebox_override("panel",_plate(PLATE))
	add_child(_more)
	_more.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_more.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_more.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_more.offset_right = -24
	_more.offset_bottom = -358
	_more.hide()
	_tray = PanelContainer.new()
	_tray.add_theme_stylebox_override("panel",_plate(PLATE))
	add_child(_tray)
	_tray.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_tray.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_tray.offset_left = 16
	_tray.offset_right = -16
	_tray.offset_top = -280
	_tray.offset_bottom = -10
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	_tray.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation",10)
	column.add_child(head)
	_pages.add_theme_constant_override("separation",6)
	head.add_child(_pages)
	_search = LineEdit.new()
	_search.placeholder_text = "Search my things"
	_search.max_length = 24
	_search.clear_button_enabled = true
	_search.custom_minimum_size = Vector2(250,56)
	_search.add_theme_font_size_override("font_size",18)
	_search.add_theme_stylebox_override("normal",_plate(Color("1c2030")))
	_search.add_theme_stylebox_override("focus",_plate(Color("323950")))
	_search.text_changed.connect(func(text: String) -> void:
		_find = text.strip_edges().to_lower()
		_fill_shelf())
	head.add_child(_search)
	_bar(_swatch_bar,_swatches,head)
	_swatch_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar(_tab_bar,_tabs,column)
	_bar(_scroll,_shelf,column)
	_scroll.custom_minimum_size.y = 112
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

func _bar(bar: ScrollContainer, row: HBoxContainer, parent: Control) -> void:
	bar.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bar.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	parent.add_child(bar)
	row.add_theme_constant_override("separation",6)
	bar.add_child(row)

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
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(96,58)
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

func _chip(parent: Control, text: String, handler: Callable, active: bool) -> Button:
	var chip := _button(parent,text,handler,active)
	chip.custom_minimum_size = Vector2(0,56)
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	return chip

func _empty(box: Node) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

# ---- what there is ------------------------------------------------------------

## Kinds with something to show: owned furniture, and all finishes.
func _stocked(kind: String) -> Array:
	return Furniture.ITEMS.keys().filter(func(id: String) -> bool:
		var entry: Dictionary = Furniture.ITEMS[id]
		if entry.has("stack"):
			return (entry.kind == kind or kind == "all" or kind == "fav" and id in _favourites()) and Furniture.stock(_profile.life,id) > 0
		return entry.kind == kind and entry.kind != "home")

func _favourites() -> Array:
	var kept: Variant = _profile.homes.get("favourites",[])
	return kept if kept is Array else []

func _toggle_favourite(id: String) -> void:
	var kept := _favourites().duplicate()
	if id in kept:
		kept.erase(id)
	else:
		kept.push_front(id)
	_profile.homes["favourites"] = kept.slice(0,80)
	_refresh()

## Words a piece is found by: name, kind, set, and the colours it can take.
static func words_of(id: String) -> String:
	var entry: Dictionary = Furniture.ITEMS[id]
	return (entry.title+" "+Furniture.KINDS[entry.kind]+" "+str(entry.get("set",""))+" "+id.replace("_"," ")).to_lower()

func show_tab(kind: String) -> void:
	_drop_trial()
	if kind in ROOM:
		if _room.selected() >= 0:
			_room.select(-1)
		_page = "room"
		_part = kind
	else:
		_page = "things"
		_tab = kind
	_scroll.scroll_horizontal = 0
	_refresh()

func _show_page(id: String) -> void:
	_drop_trial()
	_page = id
	if id != "things":
		_room.select(-1)
	_scroll.scroll_horizontal = 0
	_refresh()

func _refresh() -> void:
	_empty(_pages)
	_empty(_tabs)
	for id: String in PAGES:
		_chip(_pages,PAGES[id],_show_page.bind(id),id == _page)
	_search.visible = _page == "things"
	_swatch_bar.visible = _page == "room"
	match _page:
		"things":
			var kinds := ["all"]
			if _favourites():
				kinds.append("fav")
			for kind: String in Furniture.KINDS:
				if kind != "home" and kind not in Style.KINDS and _stocked(kind):
					kinds.append(kind)
			for kind: String in kinds:
				_chip(_tabs,{"all":"My things","fav":"Favourites"}.get(kind,Furniture.KINDS.get(kind,"")),show_tab.bind(kind),kind == _tab)
			var orders := {"new":"In the tray first","name":"By name","set":"By set","here":"In this room"}
			_chip(_tabs,orders[_order],func() -> void:
				_order = orders.keys()[(orders.keys().find(_order)+1)%orders.size()]
				_refresh(),false).modulate = Color(1,1,1,.85)
		"room":
			for part: String in ROOM:
				_chip(_tabs,ROOM[part],show_tab.bind(part),part == _part)
			_fill_swatches()
		"plans":
			_chip(_tabs,"Save this layout",_save_plan,false)
			for home: String in _room.HOMES:
				if home != _room.home_id and Furniture.stock(_profile.life,"home_"+home) > 0:
					_chip(_tabs,"Copy this style to "+_room.HOMES[home].title,_copy_style.bind(home),false)
	_fill_shelf()
	_fill_tools()
	_grid.text = "Grid on" if _room.grid else "Free placing"
	_undo.disabled = not _room.can_undo()
	var chosen: String = _room.item_id()
	if _trying:
		_title.text = "Trying "+Furniture.ITEMS[_trying].title
	elif chosen:
		_title.text = _room.item_name()
	else:
		_title.text = "%s   ·   %d of %d pieces   ·   %d Credits"%[_room.HOMES[_room.home_id].title,_room.save_layout().size(),_room.MAX_PIECES,_profile.life.credits]

func _fill_shelf() -> void:
	_empty(_shelf)
	match _page:
		"things":
			var ids := _stocked(_tab)
			if _find:
				ids = _stocked("all").filter(func(id: String) -> bool:
					return Array(_find.split(" ",false)).all(func(word: String) -> bool: return word in words_of(id)))
			match _order:
				"new": ids.sort_custom(func(a: String, b: String) -> bool: return _room.spare(a) > 0 and _room.spare(b) == 0)
				"name": ids.sort_custom(func(a: String, b: String) -> bool: return Furniture.ITEMS[a].title < Furniture.ITEMS[b].title)
				"set": ids.sort_custom(func(a: String, b: String) -> bool: return str(Furniture.ITEMS[a].get("set","zz"))+a < str(Furniture.ITEMS[b].get("set","zz"))+b)
				"here":
					var here: Array = _room.save_layout().map(func(row: Array) -> String: return row[0])
					ids = ids.filter(func(id: String) -> bool: return id in here)
			for id: String in ids:
				_card(id)
			if ids.is_empty():
				_note("Nothing found. Try another word, for example wood, lamp or terrace." if _find else "Nothing here yet.")
		"room":
			if _part in Style.KINDS:
				for id: String in _stocked(_part):
					_card(id)
			elif _part == "light":
				for id: String in Style.LIGHTS:
					_light_card(id)
			else:
				_note({"door":"The front door","frame":"Window frames","kitchen":"Kitchen fronts"}[_trim]+": choose a colour above. All colours are free.")
		"plans":
			if _room.plans.is_empty():
				_note("Save how the home looks now and come back to it at any time. Up to %d layouts for each home."%_room.MAX_PLANS)
			for i in _room.plans.size():
				_plan_card(i)

func _note(text: String) -> void:
	var words := Label.new()
	words.text = text
	words.add_theme_font_size_override("font_size",18)
	words.add_theme_color_override("font_color",MUTED)
	words.custom_minimum_size.y = 96
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shelf.add_child(words)

# ---- cards ---------------------------------------------------------------------

func _frame(active: bool, handler: Callable, wide := 150.0) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(wide,108)
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("normal",_plate(Color("272c3d")))
	card.add_theme_stylebox_override("hover",_plate(Color("323950")))
	card.add_theme_stylebox_override("pressed",_plate(Color("454c60")))
	card.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	if active:
		var ring := _plate(Color("272c3d"))
		ring.border_color = LIME
		ring.set_border_width_all(3)
		card.add_theme_stylebox_override("normal",ring)
	card.pressed.connect(handler)
	_shelf.add_child(card)
	return card

func _caption(card: Button, text: String) -> void:
	var words := Label.new()
	words.text = text
	words.clip_text = true
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_font_size_override("font_size",16)
	words.add_theme_color_override("font_color",IVORY)
	card.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	words.offset_left = 6
	words.offset_right = -6
	words.offset_top = -28
	words.offset_bottom = -4

func _badge(card: Button, text: String, color: Color) -> void:
	var badge := Label.new()
	badge.text = text
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_font_size_override("font_size",16)
	badge.add_theme_color_override("font_color",color)
	badge.add_theme_color_override("font_outline_color",INK)
	badge.add_theme_constant_override("outline_size",6)
	card.add_child(badge)
	badge.position = Vector2(10,4)

func _in_use(id: String) -> bool:
	var entry: Dictionary = Furniture.ITEMS[id]
	var style: Dictionary = _room.style
	match entry.kind:
		"wall":
			return _room.wall_of(int(_side)) == id if _side else _room.wall_finish == id and not style.has("walls")
		"panel":
			var panels: Dictionary = style.get("panel",{})
			var here: Array = [_side] if _side else _room.HOMES[_room.home_id].walls.map(func(wall: int) -> String: return str(wall))
			return here.all(func(side: String) -> bool: return panels.get(side,"panel_none") == id)
		"floor": return _room.floor_finish == id
		"ceiling": return style.get("ceiling","ceiling_plain") == id
		"curtain": return style.get("curtain","curtain_linen") == id
		"view": return style.get("view","view_own") == id
	return false

func _card(id: String) -> void:
	var entry: Dictionary = Furniture.ITEMS[id]
	var countable := entry.has("stack")
	var left: int = _room.spare(id) if countable else 0
	var owned := Furniture.stock(_profile.life,id) > 0
	var active := not countable and _in_use(id)
	var card := _frame(active or id == _trying,_choose.bind(id))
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
	_caption(card,entry.title)
	if countable:
		_badge(card,"×%d"%left if left > 0 else "Placed",LIME if left > 0 else MUTED)
		var star := Button.new()
		star.text = "★" if id in _favourites() else "☆"
		star.flat = true
		star.focus_mode = Control.FOCUS_NONE
		star.mouse_filter = Control.MOUSE_FILTER_PASS
		star.add_theme_font_size_override("font_size",26)
		star.add_theme_color_override("font_color",LIME if id in _favourites() else MUTED)
		star.add_theme_color_override("font_outline_color",INK)
		star.add_theme_constant_override("outline_size",6)
		star.custom_minimum_size = Vector2(56,56)
		card.add_child(star)
		star.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		star.offset_left = -52
		star.offset_top = -8
		star.pressed.connect(_toggle_favourite.bind(id))
	else:
		_badge(card,"In use" if active and owned else "Yours" if owned and int(entry.price) > 0 else "" if owned else "Level %d"%entry.level if _profile.life.level() < int(entry.get("level",1)) else "%d"%entry.price,LIME if not owned or active else MUTED)

func _light_card(id: String) -> void:
	var data: Dictionary = Style.LIGHTS[id]
	var active: bool = _room.style.get("light","") == id
	var card := _frame(active,func() -> void: _room.set_style("light",id))
	var glow := Panel.new()
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tone := Color(data.get("own","ffe0c0"))
	var disc := _plate(tone,30)
	disc.shadow_color = Color(Color(data.spots[0]) if data.has("spots") else tone,.55)
	disc.shadow_size = 12
	if data.has("spots"):
		disc.border_color = Color(data.spots[1])
		disc.set_border_width_all(6)
	glow.add_theme_stylebox_override("panel",disc)
	card.add_child(glow)
	glow.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	glow.offset_left = -22
	glow.offset_right = 22
	glow.offset_top = 20
	glow.offset_bottom = 64
	_caption(card,data.title)

# ---- colours of the room ---------------------------------------------------------

func _swatch(parent: Control, colour: Variant, title: String, active: bool, handler: Callable) -> void:
	var dot := Button.new()
	dot.tooltip_text = title
	dot.focus_mode = Control.FOCUS_NONE
	dot.mouse_filter = Control.MOUSE_FILTER_PASS
	dot.custom_minimum_size = Vector2(56,56)
	var face := StyleBoxFlat.new()
	face.bg_color = colour if colour is Color else Color("272c3d")
	face.set_corner_radius_all(28)
	face.border_color = LIME if active else Color("fff9eb44")
	face.set_border_width_all(5 if active else 2)
	for state in ["normal","hover","pressed"]:
		dot.add_theme_stylebox_override(state,face)
	dot.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	if not colour is Color:
		dot.text = "—"
		dot.add_theme_color_override("font_color",IVORY)
	dot.pressed.connect(func() -> void:
		handler.call()
		_sheet.flash(title))
	parent.add_child(dot)

func _fill_swatches() -> void:
	_empty(_swatches)
	var style: Dictionary = _room.style
	var palette := func(list: Dictionary, now: String, key: String, side := "") -> void:
		_swatch(_swatches,null,"As it came",now == "",func() -> void: _room.set_style(key,"",side))
		for id: String in list:
			_swatch(_swatches,Color(list[id][1]),list[id][0],now == id,func() -> void: _room.set_style(key,id,side))
	match _part:
		"wall","panel":
			_chip(_swatches,"All walls",_pick_side.bind(""),_side == "")
			for wall: int in _room.HOMES[_room.home_id].walls:
				_chip(_swatches,Style.SIDES[str(wall)],_pick_side.bind(str(wall)),_side == str(wall))
			var key := "wall_paint" if _part == "wall" else "panel_paint"
			var paints: Dictionary = style.get(key,{})
			palette.call(Style.WALLS,paints.get(_side if _side else str(_room.HOMES[_room.home_id].walls[0]),""),key,_side)
		"floor","ceiling":
			palette.call(Style.WALLS,style.get(_part+"_paint",""),_part+"_paint")
		"curtain":
			palette.call(Paint.FABRICS,style.get("curtain_paint",""),"curtain_paint")
		"view":
			for id: String in Style.SEASONS:
				_chip(_swatches,Style.SEASONS[id][0] if id else "Season as it is",func() -> void: _room.set_style("season",id),style.get("season","") == id)
		"light":
			_button(_swatches,"Darker",func() -> void: _room.set_style("level",clampi(int(style.get("level",100))-15,Style.LEVEL[0],Style.LEVEL[1])))
			var level := Label.new()
			level.text = "%d %%"%int(style.get("level",100))
			level.add_theme_font_size_override("font_size",18)
			level.custom_minimum_size = Vector2(64,56)
			level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_swatches.add_child(level)
			_button(_swatches,"Brighter",func() -> void: _room.set_style("level",clampi(int(style.get("level",100))+15,Style.LEVEL[0],Style.LEVEL[1])))
			for id: String in Style.TONES:
				_swatch(_swatches,Color(Style.TONES[id][1]) if id else null,Style.TONES[id][0],style.get("tone","") == id,func() -> void: _room.set_style("tone",id))
		"door":
			for id: String in ["door","frame","kitchen"]:
				_chip(_swatches,{"door":"Door","frame":"Window frames","kitchen":"Kitchen"}[id],func() -> void:
					_trim = id
					_refresh(),_trim == id)
			_swatch(_swatches,null,"As it came",style.get(_trim,"") == "",func() -> void: _room.set_style(_trim,""))
			for part: String in ["w","p","m"]:
				var list: Dictionary = Paint.colours(part)
				for id: String in list:
					_swatch(_swatches,Color(list[id][1]),list[id][0],style.get(_trim,"") == part+":"+id,func() -> void: _room.set_style(_trim,part+":"+id))

func _pick_side(side: String) -> void:
	_drop_trial()
	_side = side
	if side:
		_room.face_wall(int(side))
	_refresh()

# ---- one piece ---------------------------------------------------------------------

func _fill_tools() -> void:
	_empty(_tools)
	var chosen: String = _room.item_id()
	if _trying:
		_buy = _button(_tools,"Buy "+Furniture.ITEMS[_trying].title+"   ·   %d"%Furniture.ITEMS[_trying].price,_on_buy,true)
		_button(_tools,"No, thanks",func() -> void: _drop_trial())
		_more.hide()
		return
	if chosen == "":
		_more.hide()
		return
	var hung: bool = Furniture.ITEMS[chosen].kind == "wallart"
	_button(_tools,"Next wall" if hung else "Rotate",func() -> void: _room.rotate_item())
	_button(_tools,"Size and place" if not hung else "Size and height",_show.bind("turn"),_open == "turn")
	for part: String in PARTS:
		if part in Furniture.parts(chosen) or part == "k" and "f" in Furniture.parts(chosen) and not Furniture.ITEMS[chosen].has("rug"):
			_button(_tools,PARTS[part],_show.bind(part),_open == part)
	if Furniture.ITEMS[chosen].has("picture"):
		_button(_tools,"My photos",_show.bind("photo"),_open == "photo")
	_button(_tools,"Another" if _room.spare(chosen) > 0 else "Buy another   ·   %d"%int(Furniture.ITEMS[chosen].price),_double)
	_button(_tools,"Put away",func() -> void: _room.store_item())
	_fill_more()

func _show(what: String) -> void:
	_open = "" if _open == what else what
	_fill_tools()

func _double() -> void:
	var id: String = _room.item_id()
	if _room.spare(id) < 1:
		var problem: String = _profile.life.buy(id)
		if problem:
			_sheet.flash(problem)
			return
	_room.double_item()

func _fill_more() -> void:
	_empty(_more)
	var chosen: String = _room.item_id()
	var parts := Furniture.parts(chosen)
	var possible: bool = _open == "turn" or _open == "photo" and Furniture.ITEMS[chosen].has("picture") or _open in parts and _open != "" or _open == "k" and "f" in parts
	_more.visible = possible
	if not possible:
		return
	# On the other side of the screen than the piece itself.
	var left: bool = _room.item_on_screen().x > get_viewport().get_visible_rect().size.x*.52
	_more.set_anchors_preset(Control.PRESET_BOTTOM_LEFT if left else Control.PRESET_BOTTOM_RIGHT)
	_more.grow_horizontal = Control.GROW_DIRECTION_END if left else Control.GROW_DIRECTION_BEGIN
	_more.offset_left = 24 if left else -24
	_more.offset_right = 24 if left else -24
	_more.offset_top = -358
	_more.offset_bottom = -358
	var row: Array = _room.item_row()
	var said: Dictionary = _room.more(row)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	_more.add_child(column)
	match _open:
		"turn":
			var hung: bool = Furniture.ITEMS[chosen].kind == "wallart"
			if hung:
				_slider(column,"Height",-90,130,5,said.get("h",0),"%d cm",func(value: int) -> void: _room.lift_item(value))
			else:
				_slider(column,"Direction",0,355,5,_room.item_degrees(),"%d°",func(value: int) -> void: _room.turn_item(value))
			var sizes: Vector2i = Furniture.sizes(chosen)
			_slider(column,"Size",sizes.x,sizes.y,1,said.get("s",100),"%d %%",func(value: int) -> void: _room.size_item(value))
			var pad := HBoxContainer.new()
			pad.add_theme_constant_override("separation",8)
			column.add_child(pad)
			for move: Array in [["◀",-1,0],["▲",0,-1],["▼",0,1],["▶",1,0]]:
				_button(pad,move[0],func() -> void: _room.nudge(Vector2(move[1],move[2]))).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		"photo":
			_photos(column)
		_:
			var list: Dictionary = Paint.colours(_open)
			var grid := GridContainer.new()
			grid.columns = 9
			grid.add_theme_constant_override("h_separation",6)
			grid.add_theme_constant_override("v_separation",6)
			column.add_child(grid)
			if _open == "k":
				grid.columns = 5
				_chip(grid,"As it came",func() -> void: _room.paint_item("k","",_all),not said.has("k"))
				for id: String in list:
					_chip(grid,list[id][0],func() -> void: _room.paint_item("k",id,_all),said.get("k","") == id)
			else:
				_swatch(grid,null,"As it came",not said.has(_open),func() -> void: _room.paint_item(_open,"",_all))
				for id: String in list:
					_swatch(grid,Color(list[id][1]),list[id][0],said.get(_open,"") == id,func() -> void: _room.paint_item(_open,id,_all))
			_chip(column,"For every "+Furniture.ITEMS[chosen].title.to_lower()+" here" if _all else "Only for this piece",func() -> void:
				_all = not _all
				_fill_more(),_all)

func _slider(parent: Control, title: String, low: int, high: int, step: int, now: int, shape: String, change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	parent.add_child(row)
	var words := Label.new()
	words.text = title
	words.custom_minimum_size = Vector2(84,56)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.add_theme_font_size_override("font_size",18)
	row.add_child(words)
	var slide := HSlider.new()
	slide.min_value = low
	slide.max_value = high
	slide.step = step
	slide.value = now
	slide.custom_minimum_size = Vector2(300,56)
	slide.focus_mode = Control.FOCUS_NONE
	var dot := GradientTexture2D.new()
	dot.width = 36
	dot.height = 36
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(.5,.5)
	dot.fill_to = Vector2(1,.5)
	dot.gradient = Gradient.new()
	dot.gradient.offsets = PackedFloat32Array([0,.90,1])
	dot.gradient.colors = PackedColorArray([LIME,LIME,Color(LIME,0)])
	for state in ["grabber","grabber_highlight"]:
		slide.add_theme_icon_override(state,dot)
	var line := _plate(Color("394058"),5)
	line.set_content_margin_all(5)
	slide.add_theme_stylebox_override("slider",line)
	row.add_child(slide)
	var number := Label.new()
	number.text = shape%now
	number.custom_minimum_size = Vector2(76,56)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.add_theme_font_size_override("font_size",18)
	row.add_child(number)
	slide.value_changed.connect(func(value: float) -> void: number.text = shape%int(value))
	slide.drag_ended.connect(func(changed: bool) -> void:
		if changed: change.call(int(slide.value)))

## Pictures taken with the camera of the game, newest first, or the print as it came.
func _photos(column: Control) -> void:
	var files := Array(DirAccess.get_files_at("user://")).filter(func(file: String) -> bool: return _room.own_photo(file))
	files.sort()
	files.reverse()
	var bar := ScrollContainer.new()
	var row := HBoxContainer.new()
	bar.custom_minimum_size = Vector2(560,104)
	_bar(bar,row,column)
	_chip(row,"The print",func() -> void: _room.paint_item("photo",""),not _room.more(_room.item_row()).has("photo")).custom_minimum_size.y = 96
	if files.is_empty():
		var words := Label.new()
		words.text = "Take photos with the camera in the game,\nthen hang them here."
		words.add_theme_font_size_override("font_size",18)
		words.add_theme_color_override("font_color",MUTED)
		row.add_child(words)
	for file: String in files.slice(0,24):
		var image := Image.load_from_file("user://"+file)
		if not image:
			continue
		image.resize(int(96.0*image.get_width()/image.get_height()),96,Image.INTERPOLATE_BILINEAR)
		var card := TextureButton.new()
		card.texture_normal = ImageTexture.create_from_image(image)
		card.mouse_filter = Control.MOUSE_FILTER_PASS
		card.pressed.connect(func() -> void: _room.paint_item("photo",file))
		row.add_child(card)

# ---- layouts --------------------------------------------------------------------------

func _save_plan() -> void:
	if _room.save_plan("Layout %d"%(_room.plans.size()+1)):
		_sheet.flash("This layout is kept")
	else:
		_sheet.flash("All %d places are in use. Overwrite one of them"%_room.MAX_PLANS)

func _plan_card(at: int) -> void:
	var plan: Dictionary = _room.plans[at]
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel",_plate(Color("272c3d")))
	_shelf.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	card.add_child(row)
	var words := Label.new()
	words.text = "%s\n%d pieces"%[plan.name,plan["items"].size()]
	words.add_theme_font_size_override("font_size",18)
	words.custom_minimum_size = Vector2(110,60)
	row.add_child(words)
	_button(row,"Use",func() -> void:
		var missing: int = _room.use_plan(at)
		_sheet.flash("%s   ·   %d pieces are in use elsewhere"%[plan.name,missing] if missing else plan.name),true)
	_button(row,"Overwrite",func() -> void:
		_room.save_plan(plan.name,at)
		_sheet.flash("%s now holds what you see"%plan.name))
	_button(row,"Delete",func() -> void:
		_room.plans.remove_at(at)
		_refresh())

func _copy_style(home: String) -> void:
	var there: Dictionary = _profile.homes.get(home,{})
	var look: Dictionary = _room.look()
	there.wall = look.wall
	there.floor = look.floor
	there.style = look.style
	if not there.has("items"):
		there["items"] = _room.starter_layout() if home == "atelier" else []
	_profile.homes[home] = there
	_sheet.flash("%s has this style now"%_room.HOMES[home].title)

# ---- choosing and buying -----------------------------------------------------------------

func _apply(id: String, record: bool) -> void:
	var kind: String = Furniture.ITEMS[id].kind
	match kind:
		"wall": _room.set_style("walls",id,_side,record)
		"panel": _room.set_style("panel",id if id != "panel_none" else "",_side,record)
		"floor": _room.set_style("floor",id,"",record)
		_: _room.set_style(kind,id if int(Furniture.ITEMS[id].price) > 0 or id == "curtain_none" else "","",record)

func _choose(id: String) -> void:
	var entry: Dictionary = Furniture.ITEMS[id]
	if not entry.has("stack"):
		_drop_trial()
		if Furniture.stock(_profile.life,id) > 0:
			_apply(id,true)
		elif _profile.life.level() < int(entry.get("level",1)):
			_sheet.flash("Opens at level %d"%entry.level)
		else:
			# Live preview: it is on the wall before it is paid for.
			_before = _room.look()
			_trying = id
			_apply(id,false)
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
	_restore(_before)
	_apply(id,true)
	_sheet.flash(Furniture.ITEMS[id].title+" is yours")

func _on_undo() -> void:
	_drop_trial()
	_room.undo()

func _on_grid() -> void:
	_room.grid = not _room.grid
	_sheet.flash("Pieces snap to the grid" if _room.grid else "Free placing, to 5 centimetres")
	_refresh()

func _restore(look: Dictionary) -> void:
	_room.wall_finish = look.wall
	_room.floor_finish = look.floor
	_room.style = look.style.duplicate(true)
	_room.apply_style()

func _drop_trial() -> void:
	if _trying:
		_trying = ""
		_restore(_before)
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
				_tools.visible = not _dragging
				_more.visible = _more.visible and not _dragging
			elif _dragging:
				_room.cancel_drag()
				_dragging = false
		else:
			_fingers.erase(finger)
			_tools.visible = true
			if _dragging:
				_dragging = false
				_room.end_drag()
				_fill_more()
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
