extends RefCounted
## Shared pieces of the shop, job and reward screens, in the look of hud.gd and sheet.gd.

const INK := Color("10131d")
const PANEL := Color("1b1f2d")
const RAISED := Color("272c3d")
const IVORY := Color("fff9eb")
const LIME := Color("d5ff61")
const MUTED := Color("aeb2c4")
const CORAL := Color("ff9e74")
const GOLD := Color("ffcf66")
static var _bold: FontVariation

static func bold() -> FontVariation:
	if not _bold:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.65
	return _bold

static func box(fill: Color, radius := 18, margin := 0, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	if edge.a > 0:
		style.border_color = edge
		style.set_border_width_all(2)
	return style

static func text(parent: Node, value: String, px := 18, color := IVORY, strong := false) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	if strong:
		label.add_theme_font_override("font", bold())
	parent.add_child(label)
	return label

static func button(parent: Node, title: String, handler: Callable, accent := false, px := 19) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(60, 58)
	btn.add_theme_font_size_override("font_size", px)
	paint(btn, accent)
	btn.pressed.connect(handler)
	parent.add_child(btn)
	return btn

static func paint(btn: Button, accent: bool) -> void:
	for state: Array in [["normal", LIME if accent else RAISED], ["hover", Color("e5ff98") if accent else Color("363c51")],
			["pressed", Color("b4d95a") if accent else Color("454c60")], ["disabled", Color("222636")]]:
		btn.add_theme_stylebox_override(state[0], box(state[1], 18, 12))
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		btn.add_theme_color_override(state, INK if accent else IVORY)
	btn.add_theme_color_override("font_disabled_color", MUTED)

static func place(node: Control, rect: Rect2, anchor := Vector2.ZERO) -> void:
	node.anchor_left = anchor.x
	node.anchor_right = anchor.x
	node.anchor_top = anchor.y
	node.anchor_bottom = anchor.y
	node.offset_left = rect.position.x
	node.offset_top = rect.position.y
	node.offset_right = rect.end.x
	node.offset_bottom = rect.end.y

static func number(value: int) -> String:
	var digits := str(value)
	var result := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			result += ","
		result += digits[i]
	return result

## The Credits mark: a gold disc with the slanted A of the logo cut into it.
class Coin extends Control:
	func _init(px := 24.0) -> void:
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var span := custom_minimum_size.x
		draw_set_transform((size - custom_minimum_size) * 0.5, 0, Vector2.ONE * span / 24.0)
		draw_circle(Vector2(12, 12), 11.5, GOLD, true, -1, true)
		draw_circle(Vector2(12, 12), 8.9, Color("e0a63c"), false, 1.3, true)
		for part: Array in [[Vector2(6.6, 17), Vector2(11.4, 7), Vector2(14, 7), Vector2(9.2, 17)],
				[Vector2(13.4, 10), Vector2(15.4, 17), Vector2(12.8, 17), Vector2(11.9, 13)]]:
			draw_colored_polygon(PackedVector2Array(part), INK)

class Bar extends Control:
	var ratio := 0.0:
		set(value):
			ratio = clampf(value, 0, 1)
			queue_redraw()
	var tint := LIME
	func _init(high := 8.0) -> void:
		custom_minimum_size = Vector2(40, high)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(int(size.y / 2))
		style.bg_color = Color("3a4055")
		draw_style_box(style, Rect2(Vector2.ZERO, size))
		if ratio > 0:
			style = style.duplicate()
			style.bg_color = tint
			draw_style_box(style, Rect2(0, 0, maxf(size.x * ratio, size.y), size.y))

class Stars extends Control:
	var filled := 0
	func _init(count: int, px := 30.0) -> void:
		filled = count
		custom_minimum_size = Vector2(px * 3.5, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var span := custom_minimum_size.y
		for i in 3:
			var points := PackedVector2Array()
			for k in 10:
				var reach := span * (0.5 if k % 2 == 0 else 0.215)
				points.append(Vector2(span * (0.5 + i * 1.2), span * 0.53) + Vector2.UP.rotated(k * PI / 5) * reach)
			draw_colored_polygon(points, GOLD if i < filled else Color("3a4055"))
