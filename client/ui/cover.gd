extends CanvasLayer
## Covers the picture while a place is built. Behind it the whole place is drawn once,
## so that shaders are compiled and textures uploaded before the player looks around
## instead of stuttering at every new corner.
const INK := Color("10131d")
const IVORY := Color("fff9eb")
const LIME := Color("d5ff61")
const TITLES := {"downtown":"Downtown", "home":"Your home", "coast":"Coastline", "roof":"Halcyon Roof"}

const Places := preload("res://world/places.gd")

var busy := false
var _back := ColorRect.new()
var _title := Label.new()
var _bar := ColorRect.new()
var _picture := TextureRect.new()
var _eye := Camera3D.new()


func _ready() -> void:
	layer = 100
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_back.color = INK
	add_child(_back)
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.modulate = Color(.42,.42,.48)
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(_picture)
	_picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size",34)
	_title.add_theme_color_override("font_color",IVORY)
	_back.add_child(_title)
	_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_title.offset_left = -400
	_title.offset_right = 400
	_title.offset_top = -40
	_title.offset_bottom = 12
	var mark = preload("res://ui/hud.gd").Glyph.new()
	mark.symbol = "brand"
	mark.ink = LIME
	_back.add_child(mark)
	mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	mark.offset_left = -27
	mark.offset_right = 27
	mark.offset_top = -106
	mark.offset_bottom = -52
	_bar.color = LIME
	_back.add_child(_bar)
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_bar.offset_top = 30
	_bar.offset_bottom = 36
	add_child(_eye)
	_fill(0.0)


func _fill(share: float) -> void:
	_bar.offset_left = -130
	_bar.offset_right = -130+260*share


## Runs `build` behind the cover. `game` is main.gd.
func ride(game: Node, place: String, build := func(): pass) -> void:
	if DisplayServer.get_name() == "headless" or OS.get_environment("AFTERHOURS_TEST") == "1":
		build.call()
		return
	if busy:
		return
	busy = true
	_title.text = TITLES.get(place,Places.LIST[place].title if Places.has(place) else "AFTERHOURS")
	var path := "res://assets/ui/places/%s.jpg"%place
	_picture.texture = load(path) if ResourceLoader.exists(path) else null
	_fill(.12)
	_back.modulate.a = 1.0
	show()
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	build.call()
	_fill(.45)
	await get_tree().process_frame
	await _look_around(game)
	# Residents dress one per frame; people should not pop in.
	var crowd: Node = game.locals.residents
	var end := Time.get_ticks_msec()+1500
	while is_instance_valid(crowd) and not crowd.alone and not crowd.is_physics_processing() and Time.get_ticks_msec() < end:
		_fill(minf(.95,_bar.offset_right/260.0+.5+.02))
		await get_tree().process_frame
	_fill(1.0)
	await get_tree().process_frame
	var fade := create_tween()
	fade.tween_property(_back,"modulate:a",0.0,.25)
	await fade.finished
	hide()
	busy = false


## One look from high above takes in every material of the place.
func _look_around(game: Node) -> void:
	var before := get_viewport().get_camera_3d()
	var zoom := get_viewport().scaling_3d_scale
	get_viewport().scaling_3d_scale = .25
	_eye.fov = 80
	_eye.far = 400
	for view: Array in [[Vector3(0,34,16),Vector3(0,0,-8)],[Vector3(0,9,22),Vector3(0,2,-10)]]:
		_eye.look_at_from_position(view[0],view[1])
		_eye.make_current()
		await RenderingServer.frame_post_draw
		_fill(_bar.offset_right/260.0+.5+.1)
	get_viewport().scaling_3d_scale = zoom
	if is_instance_valid(before):
		before.make_current()
	elif is_instance_valid(game.player):
		game.player.camera.make_current()
