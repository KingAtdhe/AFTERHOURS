extends CanvasLayer
## The collection: every kind that was caught, with its best size, and the shadow of those
## still missing with a hint where and when they bite.
signal closed
const Kit := preload("res://ui/kit.gd")
const Fish := preload("res://play/fish.gd")
const WHERE := {"river":"City water","sea":"Coast","ice":"Under the ice","":"Any water"}


func open(life: RefCounted) -> void:
	layer = 12
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",Kit.box(Color("10131df7"),24,20))
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,24)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	panel.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation",18)
	column.add_child(top)
	Kit.text(top,"Fishing book",30,Kit.LIME,true)
	var count := Fish.caught(life)
	var ahead := Fish.STEPS.filter(func(step): return step[0] > count)
	Kit.text(top,"%d of %d kinds"%[count,Fish.ITEMS.size()]+("   ·   %d Credits at %d"%[ahead[0][1],ahead[0][0]] if ahead else "   ·   complete"),18,Kit.IVORY).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var button := Kit.button(top,"Close",func() -> void: closed.emit())
	button.custom_minimum_size.x = 120
	button.set_meta("sound","cancel")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",10)
	scroll.add_child(grid)
	for id: String in Fish.ITEMS:
		grid.add_child(_card(life,id))


func _card(life: RefCounted, id: String) -> Control:
	var item: Dictionary = Fish.ITEMS[id]
	var many := int(life.stats.get("fish_"+id,0))
	var card := PanelContainer.new()
	card.name = id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(212,158)
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel",Kit.box(Kit.PANEL,16,10,Color(Fish.TINT[item.rare],.55) if many else Color.TRANSPARENT))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",2)
	card.add_child(column)
	var picture := Fish.Picture.new(id,many > 0,Vector2(180,72))
	column.add_child(picture)
	var title := Kit.text(column,item.title if many else "?",17,Kit.IVORY if many else Kit.MUTED,true)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if many:
		Kit.text(column,"%.1f cm   ·   %d caught"%[int(life.stats.get("fishmm_"+id,0))/10.0,many],16,Fish.TINT[item.rare])
	else:
		Kit.text(column,"%s%s"%[WHERE[item.where],", "+item.when if item.when else ""],16,Kit.MUTED)
	return card
