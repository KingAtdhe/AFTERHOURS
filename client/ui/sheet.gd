extends CanvasLayer
const INK:=Color("10131d")
const LIME:=Color("d5ff61")
var root:=Control.new()
var column:VBoxContainer
var toast:=Label.new()
var expiry:=Timer.new()

func _ready():
	layer=10
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(toast)
	toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast.grow_horizontal=Control.GROW_DIRECTION_BOTH
	toast.position.y=98
	toast.add_theme_stylebox_override("normal",plate(INK))
	toast.add_theme_color_override("font_color",LIME)
	toast.add_theme_font_size_override("font_size",19)
	toast.hide()
	add_child(expiry)
	expiry.one_shot=true
	expiry.timeout.connect(toast.hide)
	clear()

func flash(message:String):
	toast.text=message.left(70)
	toast.reset_size()
	toast.show()
	expiry.start(2.4)
	_place_toast()

func _process(_delta:float):
	if toast.visible:
		_place_toast()

func _place_toast():
	# In the middle of what an open panel on the left leaves free, not over its buttons.
	var taken:=0.0
	if root.visible:
		for panel in root.get_children():
			if panel is PanelContainer and panel.position.x<60 and panel.size.x<root.size.x*.6:
				taken=maxf(taken,panel.position.x+panel.size.x)
	toast.position.x=(taken+root.size.x-toast.size.x)*0.5

func plate(color:Color)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=color
	s.set_corner_radius_all(18)
	s.set_content_margin_all(14)
	return s

func clear():
	root.hide()
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()

func open(title:String,bottom:=false):
	clear()
	root.show()
	var panel:=PanelContainer.new()
	root.add_child(panel)
	panel.add_theme_stylebox_override("panel",plate(Color("10131df5")))
	if bottom:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		panel.grow_horizontal=Control.GROW_DIRECTION_BOTH
		panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
		panel.offset_bottom=-12
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		panel.offset_left=34
		panel.custom_minimum_size.x=442
		panel.grow_vertical=Control.GROW_DIRECTION_BOTH
	column=VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	panel.add_child(column)
	if title!="":
		label(title,28,LIME)

func label(value:String,sz:=18,color:=Color("fff9eb"))->Label:
	var l:=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",color)
	column.add_child(l)
	return l

func row()->HBoxContainer:
	var r:=HBoxContainer.new()
	r.add_theme_constant_override("separation",8)
	column.add_child(r)
	return r

func button(parent:Control,title:String,handler:Callable,accent:=false)->Button:
	var b:=Button.new()
	b.text=title
	b.custom_minimum_size=Vector2(62,56)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_stylebox_override("normal",plate(LIME if accent else Color("272c3d")))
	b.add_theme_stylebox_override("hover",plate(Color("ecffad") if accent else Color("454c60")))
	b.add_theme_stylebox_override("pressed",plate(Color("88969d")))
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		b.add_theme_color_override(state,INK if accent else Color.WHITE)
	b.pressed.connect(handler)
	parent.add_child(b)
	return b

func field(parent:Control,value:String,hint:String,limit:int)->LineEdit:
	var f:=LineEdit.new()
	f.text=value
	f.placeholder_text=hint
	f.max_length=limit
	f.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	f.custom_minimum_size=Vector2(180,52)
	f.add_theme_font_size_override("font_size",18)
	parent.add_child(f)
	return f
