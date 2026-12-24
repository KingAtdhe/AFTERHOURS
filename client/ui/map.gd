extends CanvasLayer
## Diagrammatic transit map. Session owns travel and closing.
signal travel(id:String)
signal closed

const INK:=Color("10131d")
const LIME:=Color("d5ff61")
const MILK:=Color("fff9eb")
const Places:=preload("res://world/places.gd")
const PICTURE:="res://assets/ui/places/%s.jpg"
static var NAMES:=_gather("title",{"downtown":"Downtown", "home":"Atelier 06", "coast":"Coastline", "roof":"Halcyon Roof"})
static var PINS:=_gather("pin",{"downtown":Vector2(470,420), "home":Vector2(760,380), "coast":Vector2(1080,520), "roof":Vector2(196,330)})
static var STOPS:=_gather("stops",{"downtown":["Café Sol","Luma","West Pier","After Dark"], "coast":["Tide Club","Coral Beach","Sun Deck"], "roof":["Glass Pool","Fire Lounge","Lantern Garden"]})
## Lines from the middle of the city to everywhere else.
const LINES:=[["downtown",Vector2(610,430),"home"],["home",Vector2(790,300),"park"],["park",Vector2(980,170),"glasshouse"],["downtown",Vector2(500,300),"village"],["downtown",Vector2(330,410),"roof"],["downtown",Vector2(600,520),"fair"],["fair",Vector2(900,600),"coast"]]

static func _gather(key:String,first:Dictionary)->Dictionary:
	for id in Places.LIST:
		var value=Places.LIST[id][key]
		first[id]=value.keys() if key=="stops" else value
	return first
var _panel:=Control.new()
var _current:=""
var _buttons:={}
var _count:=0

func _ready():
	layer=14
	var bg:=ColorRect.new()
	bg.color=Color("113848")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.offset_left=-640
	_panel.offset_right=640
	_panel.offset_top=-360
	_panel.clip_contents=true
	_panel.offset_bottom=360
	_panel.draw.connect(_paint)
	for id in PINS:
		var btn:=_button(PINS[id]-Vector2(118,117),Vector2(236,88),_go.bind(id))
		_buttons[id]=btn
		btn.add_theme_font_size_override("font_size",17)
		btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
		if ResourceLoader.exists(PICTURE%id):
			var frame:=Panel.new()
			var round:=_style(INK)
			round.shadow_size=0
			round.set_corner_radius_all(12)
			frame.add_theme_stylebox_override("panel",round)
			frame.clip_children=CanvasItem.CLIP_CHILDREN_AND_DRAW
			frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
			btn.add_child(frame)
			frame.position=Vector2(6,6)
			frame.size=Vector2(84,76)
			var picture:=TextureRect.new()
			picture.texture=load(PICTURE%id)
			picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
			picture.mouse_filter=Control.MOUSE_FILTER_IGNORE
			frame.add_child(picture)
			picture.size=frame.size
	var back:=_button(Vector2(1088,36),Vector2(145,60),closed.emit)
	back.text="Back"

func _go(id:String):
	if id==_current:
		closed.emit()
	else:
		travel.emit(id)

func _style(color:Color)->StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=color
	style.set_corner_radius_all(16)
	style.shadow_size=6
	style.shadow_offset=Vector2(0,4)
	style.shadow_color=Color(0,0,0,.24)
	return style

func _button(pos:Vector2,span:Vector2,callback:Callable)->Button:
	var btn:=Button.new()
	btn.add_theme_stylebox_override("normal",_style(INK))
	btn.add_theme_stylebox_override("hover",_style(Color("394657")))
	btn.add_theme_stylebox_override("pressed",_style(Color("597280")))
	btn.add_theme_font_size_override("font_size",19)
	btn.pressed.connect(callback)
	_panel.add_child(btn)
	btn.position=pos
	btn.size=span
	return btn

func configure(current:String,stamps:Array):
	_current=current
	_count=0
	for id in PINS:
		var subtitle:="Private apartment"
		if id in STOPS:
			var n:=0
			for stop in STOPS[id]:
				if stop in stamps:
					n+=1
			_count+=n
			subtitle="%d / %d stamps"%[n,STOPS[id].size()]
		var active:bool=id==current
		var btn:Button=_buttons[id]
		btn.text=NAMES[id]+"\n"+("You are here" if active else subtitle+"  ›")
		for state in [["normal",LIME if active else INK],["hover",LIME if active else Color("394657")],["pressed",Color("b4d95a") if active else Color("597280")]]:
			var face:=_style(state[1])
			face.content_margin_left=100
			btn.add_theme_stylebox_override(state[0],face)
		btn.add_theme_color_override("font_color",INK if active else MILK)
	_panel.queue_redraw()

func _caption(pos:Vector2,value:String,sz:int,tint:Color):
	_panel.draw_string(ThemeDB.fallback_font,pos,value,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,tint)

func _paint():
	_panel.draw_rect(Rect2(0,0,1280,720),Color("424857"))
	# Tilt the street grid and mask its edges with the shoreline.
	_panel.draw_set_transform(Vector2(500,390),-.23)
	for i in range(-10,11):
		for j in range(-10,11):
			var pos:=Vector2(i*106,j*68)
			var park:=posmod(i*2+j*3,11)==2
			var tint:=Color("306457") if park else Color("262f40")
			_panel.draw_rect(Rect2(pos,Vector2(98,60)),tint)
			if park:
				for x in 4:
					_panel.draw_circle(pos+Vector2(x*19+20,22+14*(x%2)),11,Color("417c63"))
			else:
				for x in 3:
					_panel.draw_rect(Rect2(pos+Vector2(6+x*30,6),Vector2(24,30+posmod(i*j+x*9,19))),Color("303a4d"))
	_panel.draw_set_transform(Vector2.ZERO)
	var shore:=PackedVector2Array([Vector2(0,120),Vector2(154,203),Vector2(187,342),Vector2(152,435),Vector2(208,520),Vector2(346,547),Vector2(546,522),Vector2(629,560),Vector2(682,616),Vector2(788,645),Vector2(934,618),Vector2(1084,532),Vector2(1280,474)])
	var sea:=shore.duplicate()
	sea.append_array(PackedVector2Array([Vector2(1280,720),Vector2(0,720)]))
	_panel.draw_colored_polygon(sea,Color("113848"))
	_panel.draw_polyline(shore,Color("c0ad89"),8,true)
	for k in range(1,4):
		var wave:=shore.duplicate()
		for i in wave.size():
			wave[i]+=Vector2(-maxf(0,1.0-i*.13)*k*18,k*16)
		_panel.draw_polyline(wave,Color("235462"),1.5,true)
	# The mountains to the north, with snow on them.
	for peak in [[Vector2(392,64),46],[Vector2(676,52),60],[Vector2(640,92),40],[Vector2(372,120),34]]:
		var at:Vector2=peak[0]
		var high:float=peak[1]
		_panel.draw_colored_polygon(PackedVector2Array([at+Vector2(-high,high),at,at+Vector2(high,high)]),Color("5b6478"))
		_panel.draw_colored_polygon(PackedVector2Array([at+Vector2(-high*.42,high*.42),at,at+Vector2(high*.42,high*.42),at+Vector2(high*.16,high*.34),at+Vector2(-high*.05,high*.50),at+Vector2(-high*.2,high*.32)]),Color("e8eefa"))
	for line in LINES:
		if not PINS.has(line[0]) or not PINS.has(line[2]):
			continue
		var from:Vector2=PINS[line[0]]
		var to:Vector2=PINS[line[2]]
		var route:=PackedVector2Array()
		for i in 21:
			var u:=i/20.0
			route.append(from.lerp(line[1],u).lerp((line[1] as Vector2).lerp(to,u),u))
		_panel.draw_polyline(route,INK,10,true)
		_panel.draw_polyline(route,Color("ffb894"),4,true)
	for id in PINS:
		var pt:Vector2=PINS[id]
		var color:=LIME if id==_current else MILK
		_panel.draw_line(pt,pt-Vector2(0,32),color,4,true)
		_panel.draw_circle(pt,16,INK,true,-1,true)
		_panel.draw_circle(pt,10,color,true,-1,true)
	_panel.draw_style_box(_style(INK),Rect2(38,36,327,111))
	_caption(Vector2(60,73),"A F T E R H O U R S     /     01",16,LIME)
	_caption(Vector2(58,121),"City map",35,MILK)
	_caption(Vector2(50,665),"Passport     %d / %d"%[_count,STOPS.values().reduce(func(sum,list): return sum+list.size(),0)],23,MILK)
	_caption(Vector2(49,693),"Tap a destination to travel",17,Color("aed7de"))
	_caption(Vector2(1014,682),"A Z U R E    B A Y",17,Color("77acbb"))
