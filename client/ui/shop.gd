extends CanvasLayer
## Luma: people, outfits, things to wear and furniture, with a turning 3D preview. New
## entries in the ITEMS lists appear by themselves.
signal closed
signal wear(id: String)
signal bought(id: String)
signal work
## Put this piece into the home now.
signal place(id: String)

const Kit := preload("res://ui/kit.gd")
const Balance := preload("res://game/balance.gd")
const Life := preload("res://game/life.gd")
const LocalAvatar := preload("res://actor/local_avatar.gd")
const Thumbs := preload("res://ui/thumbs.gd")
const Outfits := preload("res://actor/outfits.gd")
const Wear := preload("res://actor/whole_wear.gd")
const TABS := {"People": "res://actor/looks.gd", "Outfits": "res://actor/outfits.gd", "Extras": "res://actor/accessories.gd", "Furniture": "res://world/furniture.gd"}
const PEOPLE := {"female": "women", "male": "men"}
## Where the camera looks for each slot: height, distance, turn of the person.
const FRAMES := {"eyes": [1.60, 0.95, 0.3], "ears": [1.60, 0.95, 0.75], "head": [1.62, 1.25, 0.35], "back": [1.2, 2.3, PI], "": [0.95, 3.4, 0.0]}
static var _thumbs := {}

var profile
var model := "female"
var tab := "People"
var from_decor := false
var chosen := ""
var _tabs := {}
var _grid := GridContainer.new()
var _scroll := ScrollContainer.new()
var _empty: Label
var _cards := {}
var _credits: Label
var _flat := TextureRect.new()
var _kinds := HBoxContainer.new()
var _kind_row := ScrollContainer.new()
var _kind := ""
var _side: Panel
var _title: Label
var _price: Label
var _note: Label
var _buy: Button
var _put: Button
var _coin := Kit.Coin.new(26)
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _actor
var _thing: Node3D
var _spin := 0.0
var _turned := 0.0
var _sway := 0.0
var _drag := false
var _photo := SubViewport.new()
var _photo_camera := Camera3D.new()
var _photo_queue := []
var _photo_busy := false
var _people := Thumbs.new()   # pictures of people and outfits

static func catalog(path: String) -> Dictionary:
	if not ResourceLoader.exists(path):
		return {}
	return (load(path) as GDScript).get_script_constant_map().get("ITEMS", {})

func setup(owner_profile, current_model: String) -> void:
	profile = owner_profile
	model = current_model

func _ready() -> void:
	layer = 11
	# The city behind is covered completely, so it does not need to be drawn.
	get_viewport().disable_3d = true
	var back := ColorRect.new()
	back.color = Kit.INK
	add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_header(back)
	_build_list(back)
	_build_side(back)
	_build_photo_booth()
	add_child(_people)
	_people.ready_for.connect(func(key):
		for id: String in _cards:
			if _cards[id].get("key", "") == key and is_instance_valid(_cards[id].picture):
				_cards[id].picture.texture = _people.picture(key, {}))
	profile.life.changed.connect(_refresh)
	open_tab(tab)
	_fit_columns.call_deferred()

func _exit_tree() -> void:
	get_viewport().disable_3d = false

func _build_header(back: Control) -> void:
	var title := Kit.text(back, "Shop", 34, Kit.LIME, true)
	Kit.place(title, Rect2(36, 20, 110, 62))
	var x := 150
	for id: String in TABS:
		var btn := Kit.button(back, id, open_tab.bind(id))
		Kit.place(btn, Rect2(x, 22, 134, 58))
		_tabs[id] = btn
		x += 142
	var purse := HBoxContainer.new()
	purse.alignment = BoxContainer.ALIGNMENT_END
	purse.add_theme_constant_override("separation", 10)
	back.add_child(purse)
	Kit.place(purse, Rect2(-400, 22, 220, 58), Vector2(1, 0))
	purse.add_child(Kit.Coin.new(28))
	_credits = Kit.text(purse, "", 24, Kit.IVORY, true)
	var done := Kit.button(back, "Decorate" if from_decor else "Close", func(): closed.emit())
	Kit.place(done, Rect2(-164, 22, 128, 58), Vector2(1, 0))

func _build_list(back: Control) -> void:
	back.add_child(_scroll)
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_left = 32
	_scroll.offset_top = 98
	_scroll.offset_right = -452
	_scroll.offset_bottom = -20
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 12
	_scroll.add_child(_grid)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_scroll.resized.connect(_fit_columns)
	back.add_child(_kind_row)
	_kind_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_kind_row.offset_left = 32
	_kind_row.offset_top = 94
	_kind_row.offset_right = -452
	_kind_row.offset_bottom = 164
	_kind_row.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_kind_row.scroll_deadzone = 12
	_kind_row.add_child(_kinds)
	_kinds.add_theme_constant_override("separation", 8)
	_empty = Kit.text(back, "", 20, Kit.MUTED)
	Kit.place(_empty, Rect2(40, 110, 600, 60))

func _fit_columns() -> void:
	_grid.columns = maxi(2, int((_scroll.size.x - 8) / 194))

func _build_side(back: Control) -> void:
	var side := Panel.new()
	_side = side
	side.add_theme_stylebox_override("panel", Kit.box(Kit.PANEL, 24))
	back.add_child(side)
	side.anchor_left = 1
	side.anchor_right = 1
	side.anchor_bottom = 1
	side.offset_left = -436
	side.offset_right = -36
	side.offset_top = 98
	side.offset_bottom = -20
	var frame := SubViewportContainer.new()
	frame.stretch = true
	side.add_child(frame)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 10
	frame.offset_top = 10
	frame.offset_right = -10
	frame.offset_bottom = -220
	frame.gui_input.connect(_drag_view)
	frame.add_sibling(_flat)
	_flat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_flat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flat.offset_bottom = -220
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	frame.add_child(_view)
	_studio(_view, Kit.PANEL)
	_camera.fov = 34
	_view.add_child(_camera)
	_title = Kit.text(side, "", 25, Kit.IVORY, true)
	Kit.place(_title, Rect2(22, -212, 360, 36), Vector2(0, 1))
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	side.add_child(_coin)
	Kit.place(_coin, Rect2(22, -171, 26, 26), Vector2(0, 1))
	_price = Kit.text(side, "", 21, Kit.GOLD, true)
	Kit.place(_price, Rect2(56, -175, 320, 34), Vector2(0, 1))
	_note = Kit.text(side, "", 16, Kit.MUTED)
	Kit.place(_note, Rect2(22, -140, 356, 52), Vector2(0, 1))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buy = Kit.button(side, "", _pressed_buy, true, 21)
	_put = Kit.button(side, "Place it", func(): place.emit(chosen), false, 19)
	Kit.place(_put, Rect2(240, -76, 140, 60), Vector2(0, 1))

func _studio(view: Node, color: Color) -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = color
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("e8e6ff")
	world.environment.ambient_light_energy = 0.75
	view.add_child(world)
	for lamp: Array in [[Vector3(-32, -38, 0), "fff0dd", 0.95], [Vector3(-12, 140, 0), "c9d8ff", 0.5]]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = lamp[0]
		light.light_color = Color(lamp[1])
		light.light_energy = lamp[2]
		view.add_child(light)

## The chips above the list: women and men, the sets of outfits, or kinds of furniture.
func _show_kinds(items: Dictionary) -> void:
	for old in _kinds.get_children():
		_kinds.remove_child(old)
		old.queue_free()
	var names: Dictionary = {}
	match tab:
		"People": names = {"female": "Women", "male": "Men"}
		"Outfits": names = {"": "All"}.merged(Outfits.SETS)
		"Furniture": names = (load(TABS[tab]) as GDScript).get_script_constant_map().get("KINDS", {})
	var used := names.keys().filter(func(kind): return kind == "" or items.keys().any(func(id): return _in_kind(id, items[id], kind)))
	_kind_row.visible = used.size() > 1
	_scroll.offset_top = 170 if _kind_row.visible else 98
	if not _kind_row.visible:
		_kind = ""
		return
	if _kind not in used:
		_kind = model if tab == "People" else used[0]
	for kind: String in used:
		var btn := Kit.button(_kinds, names[kind], func():
			_kind = kind
			open_tab(tab), kind == _kind, 17)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.custom_minimum_size = Vector2(76, 56)
		if kind == _kind:
			_kind_row.ensure_control_visible.call_deferred(btn)

func _in_kind(_id: String, entry: Dictionary, kind: String) -> bool:
	if kind == "":
		return tab != "Outfits" or model in entry["for"]
	match tab:
		"People": return entry.model == kind
		"Outfits": return entry.set == kind and model in entry["for"]
	return entry.get("kind", "") == kind

func open_tab(id: String) -> void:
	tab = id
	for name: String in _tabs:
		Kit.paint(_tabs[name], name == id)
	for card: Node in _grid.get_children():
		_grid.remove_child(card)
		card.queue_free()
	_cards.clear()
	_scroll.scroll_vertical = 0
	var items := catalog(TABS[id])
	_show_kinds(items)
	var ids := items.keys().filter(func(key): return int(items[key].get("price", 0)) > 0 and _in_kind(key, items[key], _kind))
	# What the current character can wear first, then by level and price.
	ids.sort_custom(func(a, b):
		if _fits(items[a], a) != _fits(items[b], b):
			return _fits(items[a], a)
		if Balance.lock(items[a]) != Balance.lock(items[b]):
			return Balance.lock(items[a]) < Balance.lock(items[b])
		return items[a].price < items[b].price)
	_empty.text = "" if ids else "Nothing in this department yet."
	for key: String in ids:
		_add_card(key, items[key])
	chosen = ""
	select(ids[0] if ids else "")
	_refresh()

## Can the player's person of now use it? Another person of theirs perhaps can.
func _fits(entry: Dictionary, id := "") -> bool:
	if entry.get("slot", "") == "legs":
		return model in entry["for"] and Thumbs.Legs.fits(id, profile.person.face, profile.person.outfit)
	if entry.get("slot", "") in ["", "outfit"]:
		return not entry.has("for") or model in entry["for"] and not (entry.slot == "outfit" and profile.person.face in Outfits.STAYS)
	return id == "" or Wear.fits(id, String(profile.person.face).substr(2))

func _owns(id: String) -> bool:
	return profile.owns_outfit(id) if Outfits.ITEMS.has(id) else profile.life.owns(id)

func _add_card(id: String, entry: Dictionary) -> void:
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.custom_minimum_size = Vector2(182, 206)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Lets a drag that starts on a card scroll the list.
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.pressed.connect(select.bind(id))
	_grid.add_child(card)
	var picture := TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.offset_top = 8
	picture.offset_bottom = -66
	var title := Kit.text(card, entry.title, 17, Kit.IVORY, true)
	title.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	title.offset_left = 14
	title.offset_right = -10
	title.offset_top = -64
	title.offset_bottom = -36
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var coin := Kit.Coin.new(18)
	card.add_child(coin)
	Kit.place(coin, Rect2(14, -31, 18, 18), Vector2(0, 1))
	var state := Kit.text(card, "", 17, Kit.GOLD, true)
	state.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	state.offset_left = 38
	state.offset_top = -36
	state.offset_bottom = -8
	_cards[id] = {"button": card, "picture": picture, "coin": coin, "state": state}
	if tab in ["People", "Outfits"]:
		var request: Dictionary = Thumbs.request_for(id, model, profile.person)
		_cards[id].key = Thumbs.key_for(request)
		picture.texture = _people.picture(_cards[id].key, request)
	elif _icon(id):
		picture.texture = _icon(id)
	elif _thumbs.has(id):
		picture.texture = _thumbs[id]
	else:
		_photo_queue.append(id)

func select(id: String) -> void:
	if id == chosen and id:
		return
	chosen = id
	_show_preview()
	_refresh()

func _refresh() -> void:
	var life = profile.life
	_credits.text = Kit.number(life.credits)
	for id: String in _cards:
		var entry: Dictionary = Life.item(id)
		var card: Dictionary = _cards[id]
		var count := _count_of(id)
		var owned: bool = _owns(id) and count < 0
		var locked: bool = not owned and life.level() < Balance.lock(entry)
		card.coin.visible = not owned and not locked
		card.state.offset_left = 38 if card.coin.visible else 14
		card.state.text = "Owned" if owned else ("Level %d" % Balance.lock(entry) if locked else Kit.number(entry.price))
		card.state.add_theme_color_override("font_color", Kit.LIME if owned else (Kit.CORAL if locked else Kit.GOLD))
		if count > 0:
			card.state.text += "   ·   have %d" % count
		var edge := Kit.LIME if id == chosen else Color.TRANSPARENT
		card.button.add_theme_stylebox_override("normal", Kit.box(Kit.PANEL, 18, 0, edge))
		card.button.add_theme_stylebox_override("hover", Kit.box(Color("222738"), 18, 0, edge))
		card.button.add_theme_stylebox_override("pressed", Kit.box(Kit.RAISED, 18, 0, edge))
	var entry: Dictionary = Life.item(chosen) if chosen else {}
	_side.visible = not entry.is_empty()
	if entry.is_empty():
		return
	var need := Balance.lock(entry)
	var short: int = int(entry.price) - life.credits
	_title.text = entry.title
	var count := _count_of(chosen)
	var owned: bool = _owns(chosen) and count < 0
	_coin.visible = not owned
	_price.offset_left = 56 if _coin.visible else 22
	_price.text = Kit.number(entry.price) if _coin.visible else "Owned"
	_note.add_theme_color_override("font_color", Kit.MUTED)
	_buy.disabled = false
	_put.visible = count > 0 and tab == "Furniture"
	Kit.place(_buy, Rect2(20, -76, 210 if _put.visible else 360, 60), Vector2(0, 1))
	if owned:
		if tab == "Furniture":
			_buy.text = "Move in from My homes" if entry.get("kind", "") == "home" else "Use it at home"
			_buy.disabled = entry.get("kind", "") == "home"
			_note.text = "Yours to keep."
		elif not _fits(entry, chosen):
			_buy.text = "Owned"
			_buy.disabled = true
			_note.text = _why_not(entry)
		elif _worn(chosen):
			_buy.text = "This is you" if tab == "People" else "Wearing it"
			_buy.disabled = true
			_note.text = "Colours, hair and more in the Wardrobe."
		else:
			_buy.text = "Be %s" % entry.title if tab == "People" else "Wear now"
			_note.text = "Yours to keep."
	elif life.level() < need:
		_buy.text = "Reach level %d" % need
		_buy.disabled = true
		_note.text = "You are level %d. Jobs and tasks give experience." % life.level()
	elif short > 0:
		_buy.text = "Earn Credits"
		_note.add_theme_color_override("font_color", Kit.CORAL)
		_note.text = "You need %s more Credits." % Kit.number(short)
	else:
		_buy.text = "Buy another" if count > 0 else "Buy"
		_note.text = _about(entry) if _fits(entry, chosen) else _why_not(entry)
		if not _fits(entry, chosen):
			_note.add_theme_color_override("font_color", Kit.CORAL)
		elif count > 0:
			_note.text = "You have %d." % count

func _about(entry: Dictionary) -> String:
	match tab:
		"People": return "Face, hair and outfit. Skin, hair, make-up and colours can be changed."
		"Outfits": return "For all your %s, in any colour you like." % PEOPLE[entry["for"][0]]
	return ""

func _why_not(entry: Dictionary) -> String:
	if entry.get("slot", "") == "legs":
		return "For clothes that hang over the waist: a hoodie, a sweater, a jacket."
	if entry.get("slot", "") == "outfit":
		if model in entry["for"]:
			return "%s always keeps the hood on. Others can wear it." % Life.item(profile.person.face).title
		return "For %s. Choose one of them in the Wardrobe." % PEOPLE[entry["for"][0]]
	return "%s cannot wear it, another person can." % Life.item(profile.person.face).title

func _worn(id: String) -> bool:
	return id in profile.worn.values() or profile.person.outfit == id or profile.person.legs == id or profile.person.face == id or (Outfits.ITEMS.has(id) and profile.person.outfit == "" and String(profile.person.face).substr(2) == id.substr(2))

func _pressed_buy() -> void:
	var life = profile.life
	if not _owns(chosen) or _count_of(chosen) >= 0:
		if life.level() >= Balance.lock(Life.item(chosen)) and life.credits < int(Life.item(chosen).price):
			work.emit()
			return
		if life.buy(chosen).is_empty():
			bought.emit(chosen)
	elif tab == "Furniture":
		place.emit(chosen)
	else:
		wear.emit(chosen)
	_refresh()

func _drag_view(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_drag = event.pressed
	elif event is InputEventMouseMotion and _drag:
		_spin += event.relative.x * 0.011

## The node to show for an item on its own, or null. Furniture may bring its own
## builder: `static func build(id) -> Node3D` (also accepted: preview, visual, make).
static func piece(id: String) -> Node3D:
	var furniture := "res://world/furniture.gd"
	if catalog(furniture).has(id):
		var script := load(furniture) as GDScript
		var names := script.get_script_method_list().map(func(method): return method.name)
		for builder in ["build", "preview", "visual", "make"]:
			if builder in names:
				var made: Variant = script.call(builder, id)
				if made is Node3D:
					return made
	var entry := Life.item(id)
	var paths := []
	for key in ["scene", "asset", "model", "path"]:
		if entry.get(key) is String:
			paths.append_array([entry[key], "res://assets/furniture/%s.glb" % entry[key], "res://assets/props/%s.glb" % entry[key]])
	paths.append_array(["res://assets/props/%s.glb" % id, "res://assets/furniture/%s.glb" % id])
	for path: String in paths:
		if path.begins_with("res://") and ResourceLoader.exists(path, "PackedScene"):
			return (load(path) as PackedScene).instantiate() as Node3D
	return null

## How many of a countable piece are owned, or -1 for things bought once.
func _count_of(id: String) -> int:
	if not Life.item(id).has("stack"):
		return -1
	var script := load(TABS.Furniture) as GDScript
	if "stock" in script.get_script_method_list().map(func(method): return method.name):
		return script.call("stock", profile.life, id)
	return int(profile.life.stats.get("have_" + id, 0))

func _icon(id: String) -> Texture2D:
	if tab != "Furniture":
		return null
	var script := load(TABS.Furniture) as GDScript
	if "icon" in script.get_script_method_list().map(func(method): return method.name):
		return script.call("icon", id)
	return null

func _show_preview() -> void:
	if is_instance_valid(_thing):
		_thing.free()
	_thing = null
	_spin = 0
	_turned = 0
	if _actor:
		_actor.hide()
	_flat.texture = null
	if chosen.is_empty():
		return
	var entry: Dictionary = Life.item(chosen)
	if tab == "Furniture":
		# Homes and finishes are shown by their picture, wall pieces from the front.
		_thing = null if entry.get("kind", "") in ["home", "wall", "floor", "panel", "ceiling", "curtain", "view"] and _icon(chosen) else piece(chosen)
		var solid: bool = _thing != null and (_thing is MeshInstance3D or not _thing.find_children("*", "MeshInstance3D", true, false).is_empty())
		_flat.texture = null if solid else _icon(chosen)
		if _thing and not solid:
			_thing.free()
			_thing = null
		if _thing:
			_view.add_child(_thing)
			_frame(_camera, _thing, 1.3)
		return
	if not _actor:
		_actor = LocalAvatar.new()
		_view.add_child(_actor)
	_actor.show()
	var request: Dictionary = Thumbs.request_for(chosen, model, profile.person)
	var worn: Dictionary = profile.worn.duplicate()
	if request.kind == "person":
		worn.back = ""
		_actor.person = request.person
	else:
		worn[entry.slot] = chosen
		request.model = profile.model_id
		_actor.person = profile.person.duplicate()
		if not _fits(entry, chosen): # shown on somebody who can wear it
			_actor.person = load("res://actor/looks.gd").person("w_amara" if model == "female" else "w_dante")
	_actor.worn = worn
	_actor.set_model(request.model)
	var view: Array = FRAMES.get(entry.get("slot", ""), FRAMES[""])
	_turned = view[2]
	_camera.position = Vector3(0, view[0] + 0.12, -view[1])
	_camera.look_at(Vector3(0, view[0], 0))

static func _frame(camera: Camera3D, thing: Node3D, room: float) -> void:
	var bounds := AABB()
	var first := true
	var meshes := thing.find_children("*", "MeshInstance3D", true, false)
	if thing is MeshInstance3D:
		meshes.append(thing)
	for mesh: MeshInstance3D in meshes:
		if not mesh.mesh:
			continue
		var place := mesh.transform
		var up := mesh.get_parent()
		while up is Node3D and mesh != thing and up != thing.get_parent():
			place = (up as Node3D).transform * place
			up = up.get_parent()
		var box := place * mesh.mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	if first:
		return
	var center := bounds.get_center()
	var reach := maxf(bounds.size.length() * 0.5, 0.05) * room / sin(deg_to_rad(camera.fov * 0.5))
	camera.position = center + Vector3(0.45, 0.42, 1).normalized() * reach
	camera.look_at(center)

func _process(delta: float) -> void:
	_sway += delta
	if is_instance_valid(_thing):
		if not _drag:
			_spin += delta * 0.35
		_thing.rotation.y = _spin if Life.item(chosen).get("kind", "") != "wallart" else sin(_spin * 2.0) * 0.6
	elif _actor and _actor.visible:
		# A slow half turn each way, so the front stays in view; dragging turns further.
		_actor.rotation.y = _turned + _spin + sin(_sway * 0.7) * 0.45
		_actor.animate(0, "", delta)
	if not _photo_busy and not _photo_queue.is_empty() and DisplayServer.get_name() != "headless":
		_take_picture(_photo_queue.pop_front())

## Card pictures are rendered once per item, one at a time, and kept for the session.
func _build_photo_booth() -> void:
	_photo.size = Vector2i(320, 260)
	_photo.own_world_3d = true
	_photo.transparent_bg = false
	_photo.msaa_3d = Viewport.MSAA_4X
	_photo.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_photo)
	_studio(_photo, Kit.PANEL)
	_photo_camera.fov = 28
	_photo.add_child(_photo_camera)

func _take_picture(id: String) -> void:
	_photo_busy = true
	var thing := piece(id)
	if thing:
		var entry: Dictionary = Life.item(id)
		_photo.add_child(thing)
		_frame(_photo_camera, thing, 0.95)
		_photo.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		_thumbs[id] = ImageTexture.create_from_image(_photo.get_texture().get_image())
		thing.free()
		if _cards.has(id):
			_cards[id].picture.texture = _thumbs[id]
	_photo_busy = false
