extends CanvasLayer
## The dressing room: choose a person, then outfit, colours, skin, hair, make-up, build and
## things to wear. Every tap shows at once on the player's own character; what is not
## owned is only tried on and goes back when leaving. On the very first start it comes
## before the menu (first).
signal closed
signal turned(amount: float)
signal saved
signal notice(text: String)

const Balance := preload("res://game/balance.gd")
const Accessories := preload("res://actor/accessories.gd")
const Wear := preload("res://actor/whole_wear.gd")
const Looks := preload("res://actor/looks.gd")
const Outfits := preload("res://actor/outfits.gd")
const Legs := preload("res://actor/whole_legs.gd")
const Palette := preload("res://actor/palette.gd")
const Person := preload("res://actor/person.gd")
const Data := preload("res://actor/whole_data.gd")
const Thumbs := preload("res://ui/thumbs.gd")
const INK := Color("10131d")
const IVORY := Color("fff9eb")
const LIME := Color("d5ff61")
const MUTED := Color("bcbec9")
const CARD := Color("272c3d")
const CORAL := Color("ff9e74")
const TABS := {"people":"People", "outfit":"Outfits", "legs":"Trousers", "colours":"Colours", "skin":"Skin & eyes", "hair":"Hair", "makeup":"Make-up", "build":"Build", "extras":"Extras", "looks":"My looks", "name":"Name"}
const SLOTS := {"eyes":"Glasses", "ears":"Earrings", "head":"Hats", "back":"Bags"}
const REGIONS := {"top":"Top", "under":"Second colour", "bottom":"Bottom", "shoes":"Shoes"}
const LOOKS := 6
const PANEL := 716.0
## tab -> [height the camera looks at, visible height] for somebody 1.78 m tall.
const FRAMING := {"people":[.92,2.05], "outfit":[.92,2.05], "legs":[.92,2.05], "colours":[.92,2.05], "skin":[1.50,.80], "hair":[1.58,.70], "makeup":[1.60,.52], "build":[.92,2.05], "extras":[1.60,.66], "looks":[.92,2.05], "name":[1.30,1.15]}

var tab := "people"
var first := false
var _profile: RefCounted
var _avatar: Node3D
var _camera: Camera3D
## What the character shows right now, owned or not.
var _model := "female"
var _person := {}
var _worn := {}
var _side := ""       # whose people and outfits are listed
var _shelf := ""        # which outfits: a set, "liked" or everything
var _slot := "eyes"
var _picked := ""     # the item the bar below is about
var _look := -1
var _thumbs := Thumbs.new()
var _root := Control.new()
var _head := HBoxContainer.new()
var _tabs := VBoxContainer.new()
var _page := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _bar := HBoxContainer.new()
var _wallet := Label.new()
var _cards := {}
var _view := [.92,2.05]
var _zoom := 1.0
var _touches := {}
var _spread := 0.0

func setup(profile: RefCounted, avatar: Node3D, camera: Camera3D, first_time := false) -> void:
	_profile = profile
	_avatar = avatar
	_camera = camera
	first = first_time
	_take()

func _take() -> void:
	_model = _profile.model_id
	_person = _profile.person.duplicate()
	_worn = _profile.worn.duplicate()
	_side = _model
	_picked = ""
	_look = -1

func tabs() -> Array:
	return TABS.keys()

func _ready() -> void:
	layer = 9 # messages of the sheet stay on top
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
	_head.add_theme_constant_override("separation",8)
	page.add_child(_head)
	var title := _label(_head,"Who do you want to be?" if first else "Dressing room",22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wallet.add_theme_font_size_override("font_size",18)
	_wallet.add_theme_color_override("font_color",LIME)
	_head.add_child(_wallet)
	_button(_head,"Random",random).custom_minimum_size.x = 100
	_button(_head,"Start" if first else "Done",func(): closed.emit(),true).custom_minimum_size.x = 92
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation",12)
	page.add_child(middle)
	var rail := ScrollContainer.new()
	rail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rail.custom_minimum_size.x = 136
	middle.add_child(rail)
	_tabs.add_theme_constant_override("separation",3)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail.add_child(_tabs)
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
	_label(tools,"Drag to turn",16).add_theme_color_override("font_shadow_color",Color(0,0,0,.7))
	_button(tools,"−",_closer.bind(1.0/1.35))
	_button(tools,"+",_closer.bind(1.35))
	_profile.life.changed.connect(_money)
	_view = FRAMING[tab].duplicate()
	_show_all()

# ------------------------------------------------------------ pieces of the screen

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
	made.add_theme_stylebox_override("disabled",_plate(Color(CARD,.5)))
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

func _money() -> void:
	_wallet.text = "%d Credits"%_profile.life.credits

func _show_all() -> void:
	_money()
	_empty(_tabs)
	for id: String in tabs():
		var made := _button(_tabs,TABS[id],open_tab.bind(id),id == tab)
		made.custom_minimum_size.y = 50 # all of them fit without scrolling
		made.mouse_filter = Control.MOUSE_FILTER_PASS
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_show_page()

func open_tab(id: String) -> void:
	tab = id
	_zoom = 1.0
	_picked = ""
	_look = -1
	_side = _model
	_thumbs.forget()
	_scroll.scroll_vertical = 0
	_show_all()

func _chips(choices: Dictionary, current: String, handler: Callable) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",6)
	row.add_theme_constant_override("v_separation",6)
	_page.add_child(row)
	for id: String in choices:
		var chip := _button(row,choices[id],handler.bind(id),id == current)
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		chip.custom_minimum_size.x = 60

func _grid(columns := 4) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	_page.add_child(grid)
	return grid

## The base of a card: a tile with a name, and in the corner a price or a heart.
func _tile(grid: Control, size: Vector2, title: String, chosen: bool, handler: Callable, tag := "", liked := false) -> Button:
	var card := Button.new()
	card.custom_minimum_size = size
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_filter = Control.MOUSE_FILTER_PASS # lets a finger scroll the page from a card
	card.tooltip_text = title
	for state in ["normal","hover","pressed"]:
		card.add_theme_stylebox_override(state,_plate(CARD if state == "normal" else CARD.lightened(.1),14,8,LIME if chosen else Color.TRANSPARENT))
	card.pressed.connect(handler)
	grid.add_child(card)
	var name := _label(card,title,14 if title.length() > 12 else 16,LIME if chosen else IVORY)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.position = Vector2(4,size.y-44)
	name.set_deferred("size",Vector2(size.x-8,40))
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name.add_theme_constant_override("line_spacing",-3)
	if tag:
		var price := _label(card,tag,14,INK)
		price.add_theme_stylebox_override("normal",_plate(IVORY if tag.is_valid_int() else MUTED,9,4))
		price.position = Vector2(7,7)
		price.z_index = 1
	if liked:
		card.draw.connect(func(): _heart(card,Vector2(size.x-18,18),8.0,CORAL))
	return card

static func _heart(on: Control, at: Vector2, size: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 24:
		var t := TAU*i/24.0
		points.append(at+Vector2(16.0*pow(sin(t),3),-(13.0*cos(t)-5.0*cos(2.0*t)-2.0*cos(3.0*t)-cos(4.0*t)))*size/16.0)
	on.draw_colored_polygon(points,color)

func _card(grid: Control, request: Dictionary, title: String, chosen: bool, handler: Callable, id := "") -> void:
	var card := _tile(grid,Vector2(126,166),title,chosen,handler,_tag(id),id in _profile.favourites)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(image)
	image.position = Vector2(8,8)
	image.size = Vector2(110,114)
	var key := Thumbs.key_for(request)
	image.texture = _thumbs.picture(key,request)
	_cards[key] = image

func _sign(grid: Control, sign: String, title: String, chosen: bool, handler: Callable) -> void:
	var card := _tile(grid,Vector2(126,166),title,chosen,handler)
	var mark := _label(card,sign,40,MUTED)
	mark.position = Vector2(0,36)
	mark.size = Vector2(126,60)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## A row of colours with its name; "" is the colour it was made in.
func _dots(title: String, colours: Dictionary, current: String, handler: Callable, original: Color, only := []) -> void:
	_label(_page,title+("   ·   "+current if current else ""),17,IVORY)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation",2)
	row.add_theme_constant_override("v_separation",2)
	_page.add_child(row)
	for id: String in [""]+colours.keys():
		if id and only and not id in only:
			continue
		var dot := Button.new()
		dot.custom_minimum_size = Vector2(56,56)
		dot.focus_mode = Control.FOCUS_NONE
		dot.mouse_filter = Control.MOUSE_FILTER_PASS
		dot.tooltip_text = id if id else "As made"
		for state in ["normal","hover","pressed"]:
			dot.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		var color := original if id == "" else Color(colours[id])
		dot.draw.connect(func():
			var middle := dot.size/2
			dot.draw_circle(middle,25,LIME if id == current else Color(IVORY,.25),true,-1,true)
			dot.draw_circle(middle,22,INK,true,-1,true)
			dot.draw_circle(middle,20,color,true,-1,true)
			if id == "": # as made: a small mark in the middle
				dot.draw_circle(middle,5,Color(IVORY,.9) if color.get_luminance() < .5 else INK,true,-1,true))
		dot.pressed.connect(handler.bind(id))
		row.add_child(dot)

func _note(title: String, below: String) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation",0)
	_bar.add_child(box)
	_label(box,title,19).clip_text = true
	_label(box,below,16,MUTED).clip_text = true

# ------------------------------------------------------------------- the pages

static func entry(id: String) -> Dictionary:
	for list: Dictionary in [Looks.ITEMS,Outfits.ITEMS,Accessories.ITEMS]:
		if list.has(id):
			return list[id]
	return {}

func owns(id: String) -> bool:
	return id == "" or (_profile.owns_outfit(id) if Outfits.ITEMS.has(id) else _profile.life.owns(id))

func _tag(id: String) -> String:
	if owns(id):
		return ""
	if _profile.life.level() < Balance.lock(entry(id)):
		return "Level %d"%Balance.lock(entry(id))
	return "%d"%int(entry(id).price)

## Whose clothes are on now: "bella" for somebody in what they came with.
func _clothes_of() -> String:
	return _person.outfit.trim_prefix("o_") if _person.outfit else String(_person.face).substr(2)

func _show_page() -> void:
	_empty(_page)
	_empty(_bar)
	_cards.clear()
	var data: Dictionary = Data.COLOURS.get(String(_person.face).substr(2),{})
	match tab:
		"people":
			_chips({"female":"Women","male":"Men"},_side,func(id):
				_side = id
				_show_page())
			var grid := _grid()
			for id: String in _sorted(Looks.ITEMS.keys().filter(func(id): return Looks.ITEMS[id].model == _side)):
				_card(grid,Thumbs.request_for(id,_model,{}),Looks.ITEMS[id].title,_person.face == id,choose_person.bind(id),id)
			_item_bar(_person.face,"%s in their own clothes"%entry(_person.face).title if _person.outfit == "" else "%s   ·   wears %s"%[entry(_person.face).title,entry(_person.outfit).title.to_lower()])
		"outfit":
			var sets := {"":"All"}
			if _profile.favourites.any(func(id): return Outfits.fits(id,_model)):
				sets["liked"] = "Favourites"
			for id: String in Outfits.SETS:
				if Outfits.ITEMS.values().any(func(one): return one.set == id and one.slot == "outfit" and _model in one["for"]):
					sets[id] = Outfits.SETS[id]
			if not sets.has(_shelf):
				_shelf = ""
			_chips(sets,_shelf,func(id):
				_shelf = id
				_show_page())
			var grid := _grid()
			if _shelf == "":
				_card(grid,{"kind":"person","model":_model,"person":_plain_clothes(""),"frame":"outfit"},"Own clothes",_person.outfit == "",choose_outfit.bind(""))
			for id: String in _sorted(Outfits.ITEMS.keys().filter(func(id): return Outfits.fits(id,_model,_person.face))):
				if id.substr(2) == String(_person.face).substr(2) or (_shelf == "liked" and not id in _profile.favourites) or (_shelf and _shelf != "liked" and Outfits.ITEMS[id].set != _shelf):
					continue
				_card(grid,Thumbs.request_for(id,_model,_person),Outfits.ITEMS[id].title,_person.outfit == id,choose_outfit.bind(id),id)
			if _person.outfit:
				_item_bar(_person.outfit,entry(_person.outfit).title)
			else:
				_note("Own clothes",("%s never takes the hood off. Everybody else can change"%entry(_person.face).title) if _person.face in Outfits.STAYS else "What %s was made with"%entry(_person.face).title)
		"legs":
			var under: Array = _sorted(Legs.choices(_person.face,_person.outfit))
			if under.is_empty():
				_label(_page,"These clothes end at the waist, so other trousers would not fit.\nChoose something that hangs over it under Outfits: a hoodie, a sweater,\na jacket, a shirt or a tunic.",18)
				_note("Trousers","For clothes that hang over the waist")
			else:
				var grid := _grid()
				_card(grid,{"kind":"person","model":_model,"person":_with_legs(""),"frame":"outfit"},"As they came",_person.legs == "",choose_legs.bind(""))
				for id: String in under:
					_card(grid,{"kind":"person","model":_model,"person":_with_legs(id),"frame":"outfit"},_legs_title(id),_person.legs == id,choose_legs.bind(id),id)
				if _person.legs:
					_item_bar(_person.legs,_legs_title(_person.legs)+("" if owns(_person.legs) or entry(_person.legs).slot == "legs" else ", with the whole outfit"))
				else:
					_note("Trousers and shoes","Of all your outfits, under these clothes")
		"colours":
			var body := _clothes_of()
			var own: Dictionary = Data.COLOURS.get(body,{}).duplicate()
			var lower: String = _person.legs.trim_prefix("o_")
			for part: String in ["bottom","shoes"]:
				if lower and Data.COLOURS[lower].has(part):
					own[part] = Data.COLOURS[lower][part]
			for part: String in REGIONS:
				if own.has(part):
					var title: String = "Dress" if part == "top" and not own.has("bottom") else REGIONS[part]
					_dots(title,Palette.CLOTH,_person[part],choose.bind(part),Palette.shown(Palette.vec(own[part])),Palette.PRINT if part in Person.Whole.PRINTS.get(lower if lower and part in ["bottom","shoes"] else body,[]) else [])
			_note("Colours of the clothes","Free, change them whenever you like")
			_button(_bar,"As made",func():
				for part: String in REGIONS:
					_person[part] = ""
				_changed())
		"skin":
			_dots("Skin",Palette.SKIN,_person.skin,choose.bind("skin"),Palette.shown(Palette.vec(data.face)))
			_dots("Eyes",Palette.EYES,_person.eyes,choose.bind("eyes"),Color("6b5a4c"))
			_note("Skin and eyes","Free, change them whenever you like")
		"hair":
			if data.has("hair"):
				var scarf: bool = _person.face.substr(2) in Palette.SCARF
				_dots("Headscarf" if scarf else "Hair",Palette.hair_of(_person.face.substr(2)),_person.hair,choose.bind("hair"),Palette.shown(Palette.vec(data.hair)))
			if _person.face.substr(2) in Palette.SCARF:
				_note("Colour of the headscarf","It is worn with every outfit")
			else:
				_note("Colour of the hair","Brows go along with natural colours")
		"makeup":
			_dots("Lips",Palette.LIPS,_person.lips,choose.bind("lips"),Color("b98276"))
			_dots("Eyelids",Palette.LIDS,_person.lids,choose.bind("lids"),Color("c9a58e"))
			_dots("Cheeks",Palette.CHEEKS,_person.cheeks,choose.bind("cheeks"),Color("d0a08a"))
			_note("Make-up","Free, for everybody")
			_button(_bar,"None",func():
				for part: String in ["lips","lids","cheeks"]:
					_person[part] = ""
				_changed())
		"build":
			var grid := _grid()
			for id: String in Looks.BUILDS:
				var shown := _person.duplicate()
				shown.build = id
				_card(grid,{"kind":"person","model":_model,"person":shown,"frame":"body"},Looks.BUILDS[id],_person.build == id,choose.bind(id,"build"))
			_label(_page,"Height",17)
			_height()
			_note("Build and height","Clothes, seats and moves follow")
		"extras":
			_chips(SLOTS,_slot,func(id):
				_slot = id
				_picked = ""
				_show_page())
			var head := String(_person.face).substr(2)
			var choices: Array = Accessories.SLOTS[_slot].filter(func(id): return Wear.fits(id,head))
			if choices.size() < 2:
				if _slot == "head" and _person.face.substr(2) in Palette.SCARF:
					_label(_page,"%s wears her headscarf. Its colour is under Hair."%entry(_person.face).title,18)
				else:
					_label(_page,{"eyes":"%s already wears glasses.","ears":"The hair of %s covers the ears.","head":"No hat sits well on %s."}.get(_slot,"%s cannot wear this.")%entry(_person.face).title,17,MUTED)
				_note(SLOTS[_slot],"Another person can wear them")
				return
			var grid := _grid()
			_sign(grid,"–","None",_worn[_slot] == "",choose_extra.bind(""))
			for id: String in _sorted(choices.slice(1)):
				_card(grid,{"kind":"prop","id":id},entry(id).title,_worn[_slot] == id,choose_extra.bind(id),id)
			if _worn[_slot]:
				_item_bar(_worn[_slot],entry(_worn[_slot]).title)
			else:
				_note(SLOTS[_slot],"Tap one to try it on")
		"looks":
			var grid := _grid()
			for i in _profile.looks.size():
				var look: Dictionary = _profile.looks[i]
				_card(grid,{"kind":"person","model":look.model,"person":look.person,"worn":look.worn,"frame":"body"},"Look %d"%(i+1),_look == i,wear_look.bind(i))
			if _profile.looks.size() < LOOKS:
				_sign(grid,"+","Save this look",false,save_look)
			if _look >= 0:
				_note("Look %d"%(_look+1),"You wear it now")
				_button(_bar,"Save over it",func(): _store(_look))
				_button(_bar,"Delete",delete_look)
			else:
				_note("My looks","%d of %d   ·   person, clothes, colours and extras"%[_profile.looks.size(),LOOKS])
		"name":
			_label(_page,"What should people call you?",20)
			var field := LineEdit.new()
			field.text = _profile.name
			field.max_length = 16
			field.placeholder_text = "Up to 16 letters"
			field.custom_minimum_size.y = 64
			field.add_theme_font_size_override("font_size",22)
			field.add_theme_color_override("font_color",IVORY)
			field.add_theme_color_override("font_placeholder_color",MUTED)
			field.add_theme_color_override("caret_color",LIME)
			for state in ["normal","focus"]:
				field.add_theme_stylebox_override(state,_plate(CARD,14,14,LIME if state == "focus" else Color.TRANSPARENT))
			field.text_changed.connect(func(value): _profile.name = Person.clean_name(value))
			field.focus_exited.connect(func(): saved.emit())
			_page.add_child(field)
			_note("Your name","Stays on this device")

## Free and owned ones first, then by price.
func _sorted(ids: Array) -> Array:
	var order := ids.duplicate()
	order.sort_custom(func(a, b):
		if owns(a) != owns(b):
			return owns(a)
		return int(entry(a).price) < int(entry(b).price) if entry(a).price != entry(b).price else ids.find(a) < ids.find(b))
	return order

func _with_legs(id: String) -> Dictionary:
	var mixed := _person.duplicate()
	mixed.legs = id
	mixed.bottom = ""
	mixed.shoes = ""
	return mixed

## Many outfits are named after their upper part: here the trousers are meant.
func _legs_title(id: String) -> String:
	return entry(id).get("lower",entry(id).title)

func choose_legs(id: String) -> void:
	_person = _with_legs(id)
	_changed()

func _plain_clothes(outfit: String) -> Dictionary:
	var plain := _person.duplicate()
	plain.legs = ""
	plain.outfit = outfit
	for part: String in REGIONS:
		plain[part] = ""
	return plain

## Name, state, heart and price of the thing that is on now.
func _item_bar(id: String, title: String) -> void:
	_picked = id
	var item := entry(id)
	var have := owns(id)
	var locked: bool = _profile.life.level() < Balance.lock(item)
	_note(title,"Yours" if have else ("Trying on   ·   from level %d"%Balance.lock(item) if locked else "Trying on   ·   %d Credits"%int(item.price)))
	var liked: bool = id in _profile.favourites
	var heart := _button(_bar,"",func(): favour(id))
	heart.tooltip_text = "Favourite"
	heart.draw.connect(func(): _heart(heart,heart.size/2,13.0,CORAL if liked else Color(IVORY,.35)))
	if not have:
		var buy := _button(_bar,"Buy",buy_picked,true)
		buy.custom_minimum_size.x = 96
		buy.disabled = locked

func favour(id: String) -> void:
	if id in _profile.favourites:
		_profile.favourites.erase(id)
	else:
		_profile.favourites.append(id)
	saved.emit()
	_show_page()

func _height() -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 56
	row.add_theme_constant_override("separation",12)
	_page.add_child(row)
	_label(row,"Shorter",16,MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var slider := HSlider.new()
	slider.min_value = -3
	slider.max_value = 3
	slider.step = 1
	slider.value = _person.height
	slider.tick_count = 7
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
	slider.value_changed.connect(func(value): # the page stays, so the finger keeps the knob
		_person.height = int(value)
		_show_on_avatar()
		_keep())
	row.add_child(slider)
	_label(row,"Taller",16,MUTED).size_flags_vertical = Control.SIZE_SHRINK_CENTER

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

# ------------------------------------------------------------------- choosing

## Another person arrives as they were made; height and build come along.
func choose_person(id: String) -> void:
	var before := _person
	_model = Looks.ITEMS[id].model
	_side = _model
	_person = Looks.person(id)
	_person.height = before.height
	_person.build = before.build
	if Outfits.fits(before.outfit,_model,id) and before.outfit.substr(2) != id.substr(2):
		_person.outfit = before.outfit
		for part: String in REGIONS:
			_person[part] = before[part]
	if Legs.fits(before.legs,id,_person.outfit):
		_person.legs = before.legs
	_worn = Wear.clean(_worn,id.substr(2))
	_changed()

func choose_outfit(id: String) -> void:
	_person = _plain_clothes(id)
	_changed()

## A colour or a build. The value comes first, so that rows of dots can call it.
func choose(value: String, key: String) -> void:
	_person[key] = value
	_changed()

func choose_extra(id: String) -> void:
	_worn[_slot] = id
	_changed()

## Somebody new from what one owns and what is free.
func random() -> void:
	var mine: Array = Looks.ITEMS.keys().filter(func(id): return owns(id) and id != _person.face)
	var id: String = mine.pick_random() if mine else _person.face
	_model = Looks.ITEMS[id].model
	_side = _model
	_person = Looks.person(id)
	_person.build = Looks.BUILDS.keys().pick_random()
	_person.height = randi_range(-2,2)
	var clothes: Array = Outfits.ITEMS.keys().filter(func(o): return Outfits.fits(o,_model,id) and owns(o) and o.substr(2) != id.substr(2) and not (o in Outfits.BARE and id.substr(2) in Palette.SCARF))
	if clothes and randf() < .6:
		_person.outfit = clothes.pick_random()
	var under: Array = Legs.choices(id,_person.outfit).filter(func(o): return owns(o) and not (o in Outfits.BARE and id.substr(2) in Palette.SCARF))
	if under and randf() < .4:
		_person.legs = under.pick_random()
	if randf() < .7:
		_person.hair = Palette.CLOTH.keys().pick_random() if id.substr(2) in Palette.SCARF else Palette.NATURAL.pick_random() if randf() < .75 else Palette.HAIR.keys().pick_random()
	if randf() < .5:
		_person.eyes = Palette.EYES.keys().pick_random()
	if randf() < .5:
		_person.lips = Palette.LIPS.keys().pick_random() if _model == "female" else ""
	var prints: Array = Person.Whole.PRINTS.get(_clothes_of(),[])
	for part: String in REGIONS:
		if randf() < .5:
			_person[part] = (Palette.PRINT if part in prints else Palette.CLOTH.keys()).pick_random()
	_worn = Accessories.EMPTY.duplicate()
	for slot: String in SLOTS:
		var things: Array = Accessories.SLOTS[slot].slice(1).filter(func(t): return owns(t) and Wear.fits(t,id.substr(2)))
		if things and randf() < .4:
			_worn[slot] = things.pick_random()
	_changed()

func _changed() -> void:
	_person = Person.sanitize(_person,_model)
	_look = -1
	_show_on_avatar()
	_keep()
	_show_page()

func _show_on_avatar() -> void:
	_avatar.person = _person.duplicate()
	_avatar.worn = _worn.duplicate()
	_avatar.set_model(_model)

## Writes the owned part of what is shown to the profile.
func _keep() -> void:
	if not owns(_person.face):
		return
	var kept := _person.duplicate()
	if not owns(kept.outfit):
		kept.outfit = _profile.person.outfit if _profile.model_id == _model and _profile.person.outfit.substr(2) != kept.face.substr(2) else ""
		for part: String in REGIONS:
			kept[part] = _profile.person[part] if _profile.model_id == _model and _profile.person.outfit == kept.outfit and _profile.person.face == kept.face else ""
	if not owns(kept.legs) or not Legs.fits(kept.legs,kept.face,kept.outfit):
		kept.legs = ""
	_profile.model_id = _model
	_profile.person = kept
	for slot: String in _worn:
		if owns(_worn[slot]):
			_profile.worn[slot] = _worn[slot]
	saved.emit()

func unpaid() -> Array:
	return ([_person.face,_person.outfit,_person.legs]+_worn.values()).filter(func(id): return not owns(id))

func buy_picked() -> void:
	var problem: String = _profile.life.buy(_picked)
	if problem:
		notice.emit(problem)
		return
	notice.emit("Yours now   /   %s"%entry(_picked).title)
	_keep()
	_show_page()

## Gives back everything that was only tried on.
func revert() -> void:
	_take()
	_show_on_avatar()

func refresh() -> void:
	_take()
	_show_on_avatar()
	_show_all()

# ------------------------------------------------------------------ saved looks

func save_look() -> void:
	_store(_profile.looks.size())

func _store(index: int) -> void:
	if index >= LOOKS:
		return
	if not unpaid().is_empty():
		notice.emit("Buy or take off %s first"%entry(unpaid()[0]).title)
		return
	var look := {"model":_model,"person":_person.duplicate(),"worn":_worn.duplicate()}
	if index < _profile.looks.size():
		_profile.looks[index] = look
	else:
		_profile.looks.append(look)
	_look = index
	saved.emit()
	_show_page()
	notice.emit("Look %d saved"%(index+1))

func delete_look() -> void:
	_profile.looks.remove_at(_look)
	_look = -1
	saved.emit()
	_show_page()

func wear_look(index: int) -> void:
	var look: Dictionary = _profile.looks[index]
	_model = look.model
	_person = Person.sanitize(look.person,_model)
	_worn = Accessories.sanitize(look.worn)
	_show_on_avatar()
	_keep()
	_look = index
	_show_page()

# ------------------------------------------------------------------- the camera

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

## Keeps the person in the free part of the screen, closer for small things.
func _process(delta: float) -> void:
	var tall: float = 1.0+_person.height*Person.STEP
	var goal: Array = [1.12,1.55] if tab == "extras" and _slot == "back" else FRAMING[tab]
	var high: float = goal[0]*tall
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
