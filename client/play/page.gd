extends RefCounted
## The page with all games. It opens from the city screen, the journal and results.
const Kit := preload("res://ui/kit.gd")
static var _scroll := 0


static func open(games: Node) -> void:
	var game = games.game
	var sheet = game.sheet
	sheet.open("")
	var panel: PanelContainer = sheet.root.get_child(0)
	panel.custom_minimum_size.x = 760
	var top: HBoxContainer = sheet.row()
	Kit.text(top,"Games",28,Kit.LIME,true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var life = game.profile.life
	Kit.text(top,"%d won   ·   %d played"%[_sum(life,"_won"),_sum(life,"")],17,Kit.MUTED)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(740,500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	sheet.column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8)
	scroll.add_child(list)
	var later := []
	for kind: String in games.KINDS:
		if games.KINDS[kind].has("snow") and not games.snowy():
			later.append(kind)
			continue
		_card(games,list,kind)
	for kind: String in later:
		_card(games,list,kind)
	scroll.get_v_scroll_bar().value_changed.connect(func(value: float) -> void: _scroll = int(value))
	var keep := _scroll
	scroll.set_deferred("scroll_vertical",keep)
	sheet.button(sheet.column,"Back",game._play)


static func _sum(life, tail: String) -> int:
	var total := 0
	for kind: String in preload("res://play/games.gd").KINDS:
		total += int(life.stats.get("g_"+kind+tail,0))
	return total


static func _card(games: Node, list: Control, kind: String) -> void:
	var item: Dictionary = games.KINDS[kind]
	var life = games.game.profile.life
	var reason: String = games.why_not(kind)
	var card := PanelContainer.new()
	card.name = kind
	card.add_theme_stylebox_override("panel",Kit.box(Kit.PANEL,14,10))
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	list.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(row)
	row.add_child(Mark.new(item.mark,reason != ""))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(words)
	Kit.text(words,item.title,20,Kit.IVORY if reason == "" else Kit.MUTED,true)
	var line := Kit.text(words,item.line if reason == "" else reason,16,Kit.MUTED if reason == "" else Kit.CORAL)
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var played := int(life.stats.get("g_"+kind,0))
	var record := "about %d min   ·   %s"%[item.minutes,"with a resident" if item.with else "alone"]
	if played:
		record = "played %d"%played
		if int(life.stats.get("g_%s_won"%kind,0)):
			record += "   ·   won %d"%int(life.stats["g_%s_won"%kind])
		if games.best(kind) and item.has("best"):
			record += "   ·   best "+item.best%(games.best(kind)*item.get("unit",1))
	Kit.text(words,record,16,Kit.GOLD if played else Kit.MUTED)
	if item.has("extra"):
		var more := Kit.button(row,item.extra[0],func() -> void: games.call(item.extra[1]),false,17)
		more.custom_minimum_size = Vector2(110,58)
		more.mouse_filter = Control.MOUSE_FILTER_PASS
	var button := Kit.button(row,"Play",func() -> void: games.start(kind),reason == "",18)
	button.name = "Play"
	button.custom_minimum_size = Vector2(104,58)
	button.disabled = reason != ""
	button.mouse_filter = Control.MOUSE_FILTER_PASS


## A small drawing for each game.
class Mark extends Control:
	var what := ""
	var dim := false
	func _init(id: String, grey: bool) -> void:
		what = id
		dim = grey
		custom_minimum_size = Vector2(64,64)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _line(points: Array, ink: Color, wide := 3.0) -> void:
		draw_polyline(PackedVector2Array(points),ink,wide,true)

	func _draw() -> void:
		draw_style_box(Kit.box(Kit.RAISED,16),Rect2(Vector2(0,(size.y-64)/2),Vector2(64,64)))
		draw_set_transform(Vector2(0,(size.y-64)/2),0,Vector2.ONE)
		var ink := Kit.MUTED if dim else Kit.LIME
		var warm := Kit.MUTED if dim else Kit.CORAL
		match what:
			"glove":
				draw_circle(Vector2(34,27),14,warm,true,-1,true)
				draw_circle(Vector2(20,31),7,warm,true,-1,true)
				draw_rect(Rect2(25,40,19,11),ink)
			"dance":
				draw_circle(Vector2(32,14),5,ink,true,-1,true)
				_line([Vector2(16,18),Vector2(26,26),Vector2(38,26),Vector2(48,12)],ink)
				_line([Vector2(32,24),Vector2(32,38),Vector2(22,52)],ink)
				_line([Vector2(32,38),Vector2(44,46),Vector2(42,54)],ink)
			"arm":
				_line([Vector2(10,48),Vector2(54,48)],warm,4)
				_line([Vector2(18,46),Vector2(30,20)],ink,6)
				_line([Vector2(46,46),Vector2(34,20)],warm,6)
				draw_circle(Vector2(32,18),8,ink,true,-1,true)
			"hand":
				draw_circle(Vector2(28,38),11,ink,true,-1,true)
				_line([Vector2(24,30),Vector2(18,12)],ink,6)
				_line([Vector2(33,29),Vector2(42,12)],ink,6)
			"race":
				_line([Vector2(18,12),Vector2(18,54)],ink,3)
				for k in 8:
					if (k/4+k)%2 == 0:
						draw_rect(Rect2(20+(k%4)*8,13+(k/4)*9,8,9),ink)
				draw_rect(Rect2(20,13,32,18),ink,false,2)
			"fish":
				draw_colored_polygon(PackedVector2Array([Vector2(10,32),Vector2(22,22),Vector2(36,22),Vector2(46,31),Vector2(56,22),Vector2(54,32),Vector2(56,43),Vector2(46,34),Vector2(36,42),Vector2(22,42)]),ink)
				draw_circle(Vector2(20,30),2.4,Kit.INK,true,-1,true)
			"chest":
				draw_rect(Rect2(14,30,36,20),warm)
				draw_arc(Vector2(32,30),18,PI,TAU,20,warm,4,true)
				draw_rect(Rect2(28,28,8,10),ink)
			"dress":
				draw_colored_polygon(PackedVector2Array([Vector2(26,12),Vector2(38,12),Vector2(37,28),Vector2(48,52),Vector2(16,52),Vector2(27,28)]),ink)
			"snow":
				for k in 3:
					var way := Vector2.UP.rotated(k*PI/3)*20
					_line([Vector2(32,32)-way,Vector2(32,32)+way],ink)
			"photo":
				draw_rect(Rect2(12,20,40,28),ink,false,3)
				draw_circle(Vector2(32,34),8,ink,false,3,true)
				draw_rect(Rect2(25,14,14,6),ink)
			"question":
				draw_string(Kit.bold(),Vector2(0,48),"?",HORIZONTAL_ALIGNMENT_CENTER,64,46,ink)
			"board":
				for k in 9:
					draw_circle(Vector2(16+(k%3)*16,16+(k/3)*16),6,[ink,warm,Kit.MUTED][[0,2,1,1,0,2,0,1,0][k]],true,-1,true)
