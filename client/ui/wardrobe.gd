extends CanvasLayer
const Balance := preload("res://game/balance.gd")
## The wardrobe for the authored characters: categories, pictures of the real
## items, colours, saved outfits and shopping with solo Credits. Anything can be
## tried on; only owned items are written to the profile and kept on leaving.
signal closed
signal model_wanted(id: String)
signal create_wanted
signal look_wanted(id: String)
signal turned(amount: float)
signal saved
signal notice(text: String)

const Garments := preload("res://actor/garments.gd")
const Accessories := preload("res://actor/accessories.gd")
const INK := Color("10131d")
const IVORY := Color("fff9eb")
const LIME := Color("d5ff61")
const MUTED := Color("bcbec9")
const CARD := Color("272c3d")
const TABS := {"people":"Looks", "top":"Tops", "bottom":"Bottoms", "shoes":"Shoes", "eyes":"Eyewear", "ears":"Earrings", "head":"Headwear", "neck":"Necklaces", "wrist":"Wrists", "back":"Bags", "hair":"Hair", "looks":"Outfits"}
const Looks := preload("res://actor/looks.gd")
const Person := preload("res://actor/person.gd")
const MODELS := [["me","Me"],["female","Woman"],["male","Man"],["street","Street 01"],["","Custom"]]
const LOOKS := 6
## tab -> [height the camera looks at, visible height in metres]
const FRAMING := {"eyes":[1.60,.62], "ears":[1.60,.46], "head":[1.62,.70], "neck":[1.46,.80], "hair":[1.58,.80], "wrist":[1.12,1.15], "top":[1.20,1.35], "back":[1.18,1.40], "bottom":[.62,1.50], "shoes":[.24,.95], "looks":[.92,2.05], "people":[.92,2.05]}
const PANEL := 716.0

var tab := "people"
var _profile: RefCounted
var _avatar: Node3D
var _camera: Camera3D
var _model := ""
var _me := false # a person of one's own, who can wear everything
## What the character shows right now, owned or not.
var _clothes := {}
var _worn := {}
var _dyes := {}
var _picked := ""     # the item the bar below the grid is about
var _look := -1
var _thumbs := preload("res://ui/thumbs.gd").new()
var _root := Control.new()
var _tabs := VBoxContainer.new()
var _grid := GridContainer.new()
var _scroll := ScrollContainer.new()
var _bar := HBoxContainer.new()
var _wallet := Label.new()
var _people := HBoxContainer.new()
var _cards := {}
var _view := [0.92,2.05]
var _holding := false

func setup(profile: RefCounted, avatar: Node3D, camera: Camera3D) -> void:
	_profile = profile
	_avatar = avatar
	_camera = camera
	_take_from_profile()

func _take_from_profile() -> void:
	_model = _avatar.get_model()
	_me = not _profile.person.is_empty() and _model in ["female","male"]
	_clothes = _profile.clothes.duplicate()
	_worn = _profile.worn.duplicate()
	_dyes = _profile.dyes.duplicate()
	if tab not in tabs():
		tab = tabs()[0]
	_try = ""
	_picked = _current()
	_look = -1

## Street 01 has earrings of her own; others would stay hidden in her hair.
func tabs() -> Array:
	if whole(): # face, hair and clothes are one piece
		return ["people"]
	return TABS.keys().filter(func(id): return id == "people" and _model in ["female","male"] or id != "people" and not (_model == "street" and id == "ears") and (id in Accessories.SLOTS or _model in ["female","male"] and not (_me and id == "hair")))

func _ready() -> void:
	layer = 9 # messages of the sheet stay on top
	add_child(_thumbs)
	_thumbs.ready_for.connect(_picture_ready)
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
	_people.add_theme_constant_override("separation",6)
	head.add_child(_people)
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(space)
	_wallet.add_theme_font_size_override("font_size",18)
	_wallet.add_theme_color_override("font_color",LIME)
	head.add_child(_wallet)
	_button(head,"Done",func(): closed.emit(),true).custom_minimum_size.x = 92
	var middle := HBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation",12)
	page.add_child(middle)
	var rail := ScrollContainer.new()
	rail.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rail.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rail.custom_minimum_size.x = 132
	middle.add_child(rail)
	_tabs.add_theme_constant_override("separation",2)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail.add_child(_tabs)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(_scroll)
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation",8)
	_grid.add_theme_constant_override("v_separation",8)
	_scroll.add_child(_grid)
	_bar.custom_minimum_size.y = 60
	_bar.add_theme_constant_override("separation",8)
	page.add_child(_bar)
	var hint := Label.new()
	hint.text = "Drag to turn"
	hint.add_theme_font_size_override("font_size",16)
	hint.add_theme_color_override("font_color",IVORY)
	hint.add_theme_color_override("font_shadow_color",Color(0,0,0,.7))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_right = -28
	hint.offset_bottom = -22
	_profile.life.changed.connect(_money)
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
	_wallet.text = "%d Credits   ·   Level %d"%[_profile.life.credits,_profile.life.level()]

func _show_all() -> void:
	_money()
	_empty(_people)
	for person in MODELS:
		if person[0] == "me":
			var own := _button(_people,"Me" if _profile.me else "Create me",_choose_model.bind("me"),_me)
			own.custom_minimum_size.x = 60
			if _me:
				_button(_people,"Edit",func(): create_wanted.emit())
		elif _avatar.model_available(person[0]):
			_button(_people,person[1],_choose_model.bind(person[0]),person[0] == _model and not _me)
	_empty(_tabs)
	for id: String in tabs():
		var made := _button(_tabs,TABS[id],open_tab.bind(id),id == tab)
		made.custom_minimum_size.y = 50 # ten of them fit without scrolling
		made.mouse_filter = Control.MOUSE_FILTER_PASS
		made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_show_grid()
	_show_bar()

func _choose_model(id: String) -> void:
	if id == "me" and _me:
		return
	if id != _model or _me or id.is_empty(): # the editable avatar has its own editor to go back to
		revert()
		model_wanted.emit(id)

## Called after the character changed.
func refresh() -> void:
	_take_from_profile()
	_dress()
	_show_all()

func open_tab(id: String) -> void:
	if _try:
		revert()
	tab = id
	_picked = _current()
	_look = -1
	_thumbs.forget()
	_scroll.scroll_vertical = 0
	_show_all()

## Is the player one of the complete looks?
func whole() -> bool:
	return _me and Person.is_whole(_profile.person,_model)

func _current() -> String:
	if tab == "people":
		return _try if _try else (_profile.person.face if whole() else "")
	if tab == "hair":
		return "hair"
	return _worn.get(tab,_clothes.get(tab,""))

static func entry(id: String) -> Dictionary:
	return Garments.ITEMS.get(id,Accessories.ITEMS.get(id,Looks.ITEMS.get(id,{})))

func _choices() -> Array:
	if tab in Accessories.SLOTS:
		return Accessories.SLOTS[tab]
	return Garments.choices(tab,_model,_me)

func _show_grid() -> void:
	_empty(_grid)
	_cards.clear()
	match tab:
		"people":
			for id: String in Looks.ITEMS:
				var made := Looks.person(id)
				_card("person:"+id,{"kind":"person","model":Looks.ITEMS[id].model,"person":made,"frame":"people"},Looks.ITEMS[id].title,_tag(id),_current() == id,_try_look.bind(id))
		"hair":
			for color: String in [""]+Garments.HAIR.keys():
				_card("hair:%s:%s"%[_model,color],{"kind":"hair","model":_model,"color":color},color if color else "Natural","",_dyes.get("hair","") == color,_dye.bind("hair",color))
		"looks":
			for i in _profile.looks.size():
				var look: Dictionary = _profile.looks[i]
				_card("look:"+JSON.stringify(look)+(JSON.stringify(_profile.person) if _me else ""),{"kind":"look","look":look,"person":_profile.person if _me and look.model == _model else {}},"Outfit %d"%(i+1),"",_look == i,_wear_look.bind(i))
			if _profile.looks.size() < LOOKS:
				_card("",{},"Save this look","",false,_save_look)
		_:
			for id: String in _choices():
				var worn := _current() == id
				if id.is_empty():
					if tab in Accessories.SLOTS:
						_card("",{},"None","",worn,_pick.bind(id))
					elif _me:
						_card("bare:%s:%s"%[tab,JSON.stringify(_profile.person)],{"kind":"person","model":_model,"person":_profile.person,"frame":tab},"Barefoot" if tab == "shoes" else "Base layer","",worn,_pick.bind(id))
					else:
						_card("own:%s:%s"%[_model,tab],{"kind":tab,"model":_model},"Original","",worn,_pick.bind(id))
					continue
				var color: String = _dyes.get(id,"")
				var request := {"kind":"prop","id":id} if tab in Accessories.SLOTS else {"kind":"garment","model":_model,"id":id,"color":color}
				_card("%s:%s:%s"%[_model if request.kind == "garment" else "",id,color],request,entry(id).title,_tag(id),worn,_pick.bind(id))

func _tag(id: String) -> String:
	if _profile.life.owns(id):
		return ""
	if _profile.life.level() < Balance.lock(entry(id)):
		return "Level %d"%Balance.lock(entry(id))
	return "%d"%int(entry(id).price)

func _card(key: String, request: Dictionary, title: String, tag: String, chosen: bool, handler: Callable) -> void:
	var card := Button.new()
	card.custom_minimum_size = Vector2(124,152)
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_filter = Control.MOUSE_FILTER_PASS # lets a finger scroll the grid from a card
	card.tooltip_text = title
	for state in ["normal","hover","pressed"]:
		card.add_theme_stylebox_override(state,_plate(CARD if state == "normal" else CARD.lightened(.1),14,8,LIME if chosen else Color.TRANSPARENT))
	card.pressed.connect(handler)
	_grid.add_child(card)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(image)
	image.position = Vector2(9,8)
	image.size = Vector2(106,102)
	if key:
		image.texture = _thumbs.picture(key,request)
		_cards[key] = image
	else:
		var sign := _label(card,"+" if tab == "looks" else "–",40,MUTED)
		sign.position = Vector2(0,28)
		sign.size = Vector2(124,60)
		sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var name := _label(card,title,14,LIME if chosen else IVORY)
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.position = Vector2(4,108)
	name.set_deferred("size",Vector2(116,40)) # once it may wrap, or a long name keeps its full width
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name.add_theme_constant_override("line_spacing",-3)
	if tag:
		var price := _label(card,tag,14,INK)
		price.add_theme_stylebox_override("normal",_plate(IVORY if tag.is_valid_int() else MUTED,9,4))
		price.position = Vector2(8,8)

func _picture_ready(key: String) -> void:
	if _cards.has(key) and is_instance_valid(_cards[key]):
		_cards[key].texture = _thumbs.picture(key,{})

var _try := "" # a complete look tried on, not yet taken

func _try_look(id: String) -> void:
	_try = id
	if _profile.life.owns(id):
		look_wanted.emit(id)
		return
	_avatar.person = Looks.person(id)
	_avatar.set_model(Looks.ITEMS[id].model)
	_show_grid()
	_show_bar()

func _show_bar() -> void:
	_empty(_bar)
	if tab == "people":
		var id := _current()
		if id.is_empty():
			_text("Complete looks","Face, hair and outfit made as one. Tap somebody to be them")
			return
		var owned: bool = _profile.life.owns(id)
		var locked: bool = _profile.life.level() < Balance.lock(entry(id))
		_text(entry(id).title,"This is you   ·   change any time" if owned else ("Trying on   ·   from level %d"%Balance.lock(entry(id)) if locked else "Trying on"))
		if owned:
			_button(_bar,"Make my own person",func(): create_wanted.emit())
		else:
			_button(_bar,"Buy   %d"%int(entry(id).price),_buy,not locked).custom_minimum_size.x = 112
		return
	if tab == "looks":
		if _look >= 0:
			_text("Outfit %d"%(_look+1),"Worn now")
			_button(_bar,"Save over it",_replace_look)
			_button(_bar,"Delete",_delete_look)
		else:
			_text("Saved outfits","%d of %d   ·   clothes, colours, hair and accessories"%[_profile.looks.size(),LOOKS])
		return
	if tab == "hair":
		_text("Hair colour","Free, change it whenever you like")
		return
	if _picked.is_empty():
		_text("Plain base layer" if _me and tab in ["top","bottom"] else "Barefoot" if _me and tab == "shoes" else "The outfit it came with" if tab in ["top","bottom","shoes"] else "Nothing worn here","Tap an item to try it on")
		return
	var item := entry(_picked)
	var owned: bool = _profile.life.owns(_picked)
	var locked: bool = _profile.life.level() < Balance.lock(item)
	_text(item.title,"Yours" if owned else ("Trying on   ·   from level %d"%Balance.lock(item) if locked else "Trying on"))
	if tab == "neck" and Accessories.hides_neck(_clothes.get("top","")) and _model in ["female","male"]:
		_empty(_bar)
		_text(item.title,"Hidden under the %s"%String(entry(_clothes.top).title).to_lower())
	var palette := Garments.palette(_picked)
	if not palette.is_empty():
		for color: String in [""]+palette.keys():
			_dot(Color(item.cloth) if color.is_empty() else Color(palette[color]),color if color else "Original",_dyes.get(_picked,"") == color,_dye.bind(_picked,color))
	if not owned:
		var buy := _button(_bar,"Buy   %d"%int(item.price),_buy,not locked)
		buy.custom_minimum_size.x = 112

func _text(title: String, below: String) -> void:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation",0)
	_bar.add_child(box)
	_label(box,title,19).clip_text = true
	_label(box,below,16,MUTED).clip_text = true

func _dot(color: Color, title: String, chosen: bool, handler: Callable) -> void:
	var dot := Button.new()
	dot.custom_minimum_size = Vector2(50,56)
	dot.focus_mode = Control.FOCUS_NONE
	dot.tooltip_text = title
	for state in ["normal","hover","pressed"]:
		dot.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	dot.draw.connect(func():
		var middle := dot.size/2
		dot.draw_circle(middle,21,LIME if chosen else Color(IVORY,.28),true,-1,true)
		dot.draw_circle(middle,18,INK,true,-1,true)
		dot.draw_circle(middle,16,color,true,-1,true))
	dot.pressed.connect(handler)
	_bar.add_child(dot)

func _pick(id: String) -> void:
	if tab in Accessories.SLOTS:
		_worn[tab] = id
	else:
		_clothes[tab] = id
	_picked = id
	_apply()

func _dye(id: String, color: String) -> void:
	if color.is_empty():
		_dyes.erase(id)
	else:
		_dyes[id] = color
	_apply()

## Shows the choice on the character and keeps the owned part of it.
func _apply() -> void:
	_dress()
	_keep()
	_show_grid()
	_show_bar()

func _dress() -> void:
	_avatar.wear(_worn)
	_avatar.dress_studio(_clothes,_dyes)

func _keep() -> void:
	for pair in [[_clothes,_profile.clothes],[_worn,_profile.worn]]:
		for slot: String in pair[0]:
			if _profile.life.owns(pair[0][slot]):
				pair[1][slot] = pair[0][slot]
	for id: String in _profile.dyes.keys()+_dyes.keys():
		if id == "hair" or _profile.life.owns(id):
			if _dyes.has(id):
				_profile.dyes[id] = _dyes[id]
			else:
				_profile.dyes.erase(id)
	saved.emit()

func unpaid() -> Array:
	return (_clothes.values()+_worn.values()).filter(func(id): return not _profile.life.owns(id))

func _buy() -> void:
	if tab == "people":
		var trouble: String = _profile.life.buy(_try)
		notice.emit(trouble if trouble else "Yours now   /   %s"%entry(_try).title)
		if not trouble:
			look_wanted.emit(_try)
		return
	var problem: String = _profile.life.buy(_picked)
	if problem:
		notice.emit(problem)
		return
	notice.emit("Yours now   /   %s"%entry(_picked).title)
	_apply()

## Gives back everything that was only tried on.
func revert() -> void:
	if _try:
		_try = ""
		_avatar.person = _profile.person.duplicate(true)
		_avatar.set_model(_profile.model_id)
	_clothes = _profile.clothes.duplicate()
	_worn = _profile.worn.duplicate()
	_dyes = _profile.dyes.duplicate()
	_dress()

func _current_look() -> Dictionary:
	var kept := {}
	for id: String in _dyes:
		if id == "hair" or id in _clothes.values():
			kept[id] = _dyes[id]
	return {"model":_model,"clothes":_clothes.duplicate(),"worn":_worn.duplicate(),"dyes":kept}

func _store_look(index: int) -> void:
	if index >= LOOKS:
		return
	if not unpaid().is_empty():
		notice.emit("Buy or take off %s first"%entry(unpaid()[0]).title)
		return
	if index < _profile.looks.size():
		_profile.looks[index] = _current_look()
	else:
		_profile.looks.append(_current_look())
	_look = index
	saved.emit()
	_show_grid()
	_show_bar()
	notice.emit("Outfit %d saved"%(index+1))

func _save_look() -> void:
	_store_look(_profile.looks.size())

func _replace_look() -> void:
	_store_look(_look)

func _delete_look() -> void:
	_profile.looks.remove_at(_look)
	_look = -1
	saved.emit()
	_show_grid()
	_show_bar()

func _wear_look(index: int) -> void:
	var look: Dictionary = _profile.looks[index]
	if look.model != _model:
		if not _avatar.model_available(look.model):
			notice.emit("This character is unavailable")
			return
		model_wanted.emit(look.model)
	_clothes = look.clothes.duplicate()
	_worn = look.worn.duplicate()
	if look.dyes.has("hair"):
		_dyes.hair = look.dyes.hair
	else:
		_dyes.erase("hair")
	for id: String in _clothes.values():
		if look.dyes.has(id):
			_dyes[id] = look.dyes[id]
		else:
			_dyes.erase(id)
	tab = "looks"
	_look = index
	_dress()
	_keep()
	_show_all()

func _drag(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_holding = event.pressed
	elif event is InputEventMouseMotion and _holding:
		turned.emit(event.relative.x*.011)

## Keeps the character in the free part of the screen, closer for small things.
func _process(delta: float) -> void:
	var goal: Array = FRAMING[tab]
	var step := 1.0-exp(-9.0*delta)
	for i in 2:
		_view[i] = lerpf(_view[i],goal[i],step)
	var size := _root.size
	var distance := 3.0
	_camera.fov = rad_to_deg(2.0*atan(_view[1]/2.0/distance))
	var wide: float = _view[1]*size.x/maxf(size.y,1.0)
	var aside: float = (PANEL+size.x)/2.0/size.x-.5
	var at: Vector3 = _avatar.global_position
	_camera.global_transform = Transform3D(Basis.IDENTITY,at+Vector3(-aside*wide,_view[0],distance))
	preload("res://game/stage.gd").hold(self,_camera.global_position,_avatar.global_position)
