extends CanvasLayer
## Luma: everything in the three ITEMS catalogues, with a turning 3D preview.
## New entries in garments.gd, accessories.gd or furniture.gd appear by themselves.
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
const TABS := {"Clothes": "res://actor/garments.gd", "Accessories": "res://actor/accessories.gd", "Furniture": "res://world/furniture.gd"}
const PEOPLE := {"female": "Woman", "male": "Man", "street": "Street 01", "": "Custom"}
## Where the camera looks for each slot, or for one item: height, distance, turn of the character.
const FRAMES := {"top": [1.18, 2.3, 0.0], "bottom": [0.62, 2.5, 0.0], "shoes": [0.2, 1.45, 0.6], "eyes": [1.6, 0.95, 0.3],
	"head": [1.58, 1.15, 0.45], "back": [1.2, 2.1, PI], "neck": [1.42, 1.15, 0.15], "wrist": [0.94, 0.95, -1.5], "": [0.95, 3.4, 0.0],
	"long_coat": [0.98, 3.0, 0.0], "trench_coat": [0.98, 3.0, 0.0], "crossbody_bag": [1.2, 2.1, 0.0]}
static var _thumbs := {}

var profile
var model := "female"
var tab := "Clothes"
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
	profile.life.changed.connect(_refresh)
	open_tab(tab)
	_fit_columns.call_deferred()

func _exit_tree() -> void:
	get_viewport().disable_3d = false

func _build_header(back: Control) -> void:
	var title := Kit.text(back, "Shop", 34, Kit.LIME, true)
	Kit.place(title, Rect2(36, 20, 110, 62))
	var x := 156
	for id: String in TABS:
		var btn := Kit.button(back, id, open_tab.bind(id))
		Kit.place(btn, Rect2(x, 22, 150, 58))
		_tabs[id] = btn
		x += 160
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

func _show_kinds(items: Dictionary) -> void:
	for old in _kinds.get_children():
		_kinds.remove_child(old)
		old.queue_free()
	var names: Dictionary = {}
	if ResourceLoader.exists(TABS[tab]):
		names = (load(TABS[tab]) as GDScript).get_script_constant_map().get("KINDS", {})
	var used := names.keys().filter(func(kind): return items.values().any(func(entry): return entry.get("kind", "") == kind))
	_kind_row.visible = used.size() > 1
	_scroll.offset_top = 170 if _kind_row.visible else 98
	if not _kind_row.visible:
		_kind = ""
		return
	if _kind not in used:
		_kind = used[0]
	for kind: String in used:
		var btn := Kit.button(_kinds, names[kind], func():
			_kind = kind
			open_tab(tab), kind == _kind, 17)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		btn.custom_minimum_size = Vector2(76, 56)
		if kind == _kind:
			_kind_row.ensure_control_visible.call_deferred(btn)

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
	var ids := items.keys().filter(func(key): return int(items[key].get("price", 0)) > 0 and (_kind.is_empty() or items[key].get("kind", "") == _kind))
	# What the current character can wear first, then by level and price.
	ids.sort_custom(func(a, b):
		if _fits(items[a]) != _fits(items[b]):
			return _fits(items[a])
		if Balance.lock(items[a]) != Balance.lock(items[b]):
			return Balance.lock(items[a]) < Balance.lock(items[b])
		return items[a].price < items[b].price)
	_empty.text = "" if ids else "Nothing in this department yet."
	for key: String in ids:
		_add_card(key, items[key])
	chosen = ""
	select(ids[0] if ids else "")
	_refresh()

func _fits(entry: Dictionary) -> bool:
	return not entry.has("for") or model in entry["for"] and (not entry.has("person") or not profile.person.is_empty())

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
	if _icon(id):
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
		var owned: bool = life.owns(id) and count < 0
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
	var owned: bool = life.owns(chosen) and count < 0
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
		elif not _fits(entry):
			_buy.text = "Owned"
			_buy.disabled = true
			_note.text = "Made for: %s. Switch character in the Wardrobe to wear it." % _made_for(entry)
		elif _worn(chosen):
			_buy.text = "Wearing it"
			_buy.disabled = true
			_note.text = "Change your whole look in the Wardrobe."
		else:
			_buy.text = "Wear now"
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
		_note.text = _colours(entry) if _fits(entry) else "Made for: %s. Your current character cannot wear it." % _made_for(entry)
		if not _fits(entry):
			_note.add_theme_color_override("font_color", Kit.CORAL)
		elif count > 0:
			_note.text = "You have %d." % count

## The other colours come with the piece.
func _colours(entry: Dictionary) -> String:
	var names: Array = entry.get("colors", {}).keys()
	return "Also comes in %s and %s." % [", ".join(names.slice(0, -1)).to_lower(), names[-1].to_lower()] if names.size() > 1 else ""

func _made_for(entry: Dictionary) -> String:
	if entry.has("person") and profile.person.is_empty():
		return "a person of your own (Wardrobe, Create me)"
	return ", ".join(entry["for"].map(func(id): return PEOPLE.get(id, id)))

func _worn(id: String) -> bool:
	return id in profile.worn.values() or id in profile.clothes.values()

func _pressed_buy() -> void:
	var life = profile.life
	if not life.owns(chosen) or _count_of(chosen) >= 0:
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
	for who: String in entry.get("for", []):
		paths.append("res://assets/garments/%s_%s.glb" % [who, id])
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
		_actor.dress(profile.look)
	_actor.show()
	var who := model if _fits(entry) else String(entry["for"][0])
	var person: Dictionary = profile.person if who == profile.model_id else {}
	if person.is_empty() and entry.has("person"):
		person = LocalAvatar.Person.DEFAULT[who]
	if _actor.get_model() != who or _actor.person != person:
		_actor.person = person
		_actor.set_model(who)
	var clothes: Dictionary = profile.clothes.duplicate()
	var worn: Dictionary = profile.worn.duplicate()
	if tab == "Clothes":
		clothes[entry.slot] = chosen
		worn.back = ""
	else:
		worn[entry.slot] = chosen
	_actor.dress_studio(clothes, profile.dyes)
	_actor.wear(worn)
	var view: Array = FRAMES.get(chosen, FRAMES.get(entry.get("slot", ""), FRAMES[""]))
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
		if entry.has("for"):
			# A garment file holds a skinned mesh; its rest shape is the picture.
			var source := thing.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			var cloth := MeshInstance3D.new()
			cloth.mesh = source.mesh
			cloth.rotation.y = -PI / 2
			thing.free()
			thing = Node3D.new()
			thing.add_child(cloth)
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
