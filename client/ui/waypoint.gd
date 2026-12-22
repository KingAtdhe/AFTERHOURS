extends Node3D
## A place to go: a ring and light column in the world, and a pointer at the edge
## of the screen while the place is out of view.
const Kit := preload("res://ui/kit.gd")
var goal := Vector3.ZERO
var title := ""
var walker: Node3D
var _layer := CanvasLayer.new()
var _mark := Control.new()
var _clock := 0.0
var _ring := MeshInstance3D.new()

func _ready() -> void:
	top_level = true
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.82
	torus.rings = 40
	torus.ring_segments = 6
	torus.material = _light(Color(Kit.LIME, 0.9))
	_ring.mesh = torus
	_ring.position.y = 0.06
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	var beam := CylinderMesh.new()
	beam.top_radius = 0.74
	beam.bottom_radius = 0.74
	beam.height = 2.6
	beam.radial_segments = 32
	beam.rings = 0
	beam.cap_top = false
	beam.cap_bottom = false
	var fade := Gradient.new()
	fade.colors = [Color(Kit.LIME, 0.0), Color(Kit.LIME, 0.34)]
	var ramp := GradientTexture2D.new()
	ramp.gradient = fade
	ramp.width = 4
	ramp.height = 64
	ramp.fill_from = Vector2(0, 0)
	ramp.fill_to = Vector2(0, 0.5)
	var glow := _light(Color.WHITE)
	glow.albedo_texture = ramp
	beam.material = glow
	var column := MeshInstance3D.new()
	column.mesh = beam
	column.position.y = 1.3
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(column)
	_layer.layer = 0
	_layer.set_meta("bleed",true)
	add_child(_layer)
	_layer.add_child(_mark)
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mark.draw.connect(_paint)
	global_position = goal

func _light(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	return mat

func aim(place: Vector3, caption: String) -> void:
	goal = place
	title = caption
	if is_inside_tree():
		global_position = goal

func distance() -> float:
	return Vector2(walker.global_position.x - goal.x, walker.global_position.z - goal.z).length()

func shown(value: bool) -> void:
	visible = value
	_layer.visible = value

func _process(delta: float) -> void:
	_clock += delta
	_ring.scale = Vector3.ONE * (1.0 + 0.07 * sin(_clock * 4.0))
	if _layer.visible:
		_mark.queue_redraw()

func _paint() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or not is_instance_valid(walker):
		return
	var above := goal + Vector3.UP * 2.75
	var inner := Rect2(Vector2(250, 120), _mark.size - Vector2(250 + 190, 120 + 210))
	var point := camera.unproject_position(above)
	var behind := camera.is_position_behind(above)
	var center := inner.get_center()
	if behind:
		point = center - (point - center)
		if absf(point.y - center.y) < 200:
			point.y = center.y + 1000
	var outside := behind or not inner.has_point(point)
	var words := "%s  ·  %d m" % [title, roundi(distance())]
	var wide := ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 26
	if outside:
		var ray := point - center
		if ray.length() < 1:
			ray = Vector2.DOWN
		var reach := minf(inner.size.x * 0.5 / maxf(absf(ray.x), 0.01), inner.size.y * 0.5 / maxf(absf(ray.y), 0.01))
		point = center + ray * minf(reach, 1.0)
		var tip := ray.normalized()
		var side := tip.orthogonal()
		# Just past the edge of the caption, whichever way it points.
		var from := point + tip * (minf(wide * 0.5 / maxf(absf(tip.x), 0.01), 18 / maxf(absf(tip.y), 0.01)) + 6)
		_mark.draw_colored_polygon(PackedVector2Array([from + tip * 20, from + side * 13, from - side * 13]), Kit.LIME)
	_mark.draw_style_box(Kit.box(Color("10131de6"), 16), Rect2(point - Vector2(wide / 2, 18), Vector2(wide, 36)))
	_mark.draw_string(ThemeDB.fallback_font, point + Vector2(-wide / 2, 6), words, HORIZONTAL_ALIGNMENT_CENTER, wide, 17, Kit.IVORY)
