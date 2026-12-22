extends CanvasLayer
## Short reward cards under the HUD and one banner for a new level. They never
## take touches, and wait while another screen is open.
const Kit := preload("res://ui/kit.gd")
var ready_to_show := func() -> bool: return true
var _queue := []
var _cards := VBoxContainer.new()
var _banner: Control

func _ready() -> void:
	layer = 9
	add_child(_cards)
	Kit.place(_cards, Rect2(100, 100, 360, 0))
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cards.add_theme_constant_override("separation", 8)

func gain(title: String, credits: int, xp: int) -> void:
	_queue.append({"title": title, "credits": credits, "xp": xp})

func level(value: int, gift: int, unlocked: PackedStringArray) -> void:
	_queue.append({"level": value, "gift": gift, "unlocked": unlocked})

func clear() -> void:
	_queue.clear()

func _process(_delta: float) -> void:
	visible = ready_to_show.call()
	if not visible or _queue.is_empty():
		return
	if _queue[0].has("level"):
		if not is_instance_valid(_banner):
			_show_level(_queue.pop_front())
	elif _cards.get_child_count() < 3:
		_show_gain(_queue.pop_front())

func _show_gain(entry: Dictionary) -> void:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", Kit.box(Color("10131de6"), 16, 12))
	_cards.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var title := Kit.text(row, entry.title, 17)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if entry.credits:
		row.add_child(Kit.Coin.new(20))
		Kit.text(row, "+%d" % entry.credits, 19, Kit.GOLD, true)
	if entry.xp:
		Kit.text(row, "+%d XP" % entry.xp, 17, Kit.LIME, true)
	_fade(card, 2.8)

func _show_level(entry: Dictionary) -> void:
	var card := PanelContainer.new()
	_banner = card
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", Kit.box(Color("10131df0"), 24, 20, Kit.LIME))
	add_child(card)
	Kit.place(card, Rect2(0, 156, 0, 0), Vector2(0.5, 0))
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.custom_minimum_size.x = 400
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)
	Kit.text(column, "Level %d" % entry.level, 38, Kit.LIME, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	row.add_child(Kit.Coin.new(22))
	Kit.text(row, "+%d" % entry.gift, 20, Kit.GOLD, true)
	if not entry.unlocked.is_empty():
		var names: String = ", ".join(entry.unlocked.slice(0, 2))
		if entry.unlocked.size() > 2:
			names += " and %d more" % (entry.unlocked.size() - 2)
		Kit.text(column, "New in the shop: " + names, 17).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fade(card, 3.6)

func _fade(card: Control, hold: float) -> void:
	card.modulate.a = 0
	var tween := card.create_tween()
	tween.tween_property(card, "modulate:a", 1.0, 0.2)
	tween.tween_interval(hold)
	tween.tween_property(card, "modulate:a", 0.0, 0.35)
	tween.tween_callback(card.queue_free)
