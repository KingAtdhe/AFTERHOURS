extends "res://world/place.gd"
## Moonfern House: an old glasshouse in the hills where the plants give light after dark.
## A round pool with drifting candles, flowers that ring, and fireflies that come when called.
const IRON := "e9efe9"
const MOSS := "4f7a5a"
const ANCHORS := {"stage":Vector3(0,0,8.6), "photo":Vector3(8.6,0,-9.2), "date_1":Vector3(-8.4,0,6.4), "date_2":Vector3(0.0,0,2.6), "date_3":Vector3(-11.4,0,-8.6),
	"race_start":Vector3(0,0,13.4), "fish":Vector3(4.6,0,1.2), "spar":Vector3(4.4,0,9.4)}
const POOL_AT := Vector3(0,0,-3.6)
const POOL_SIZE := 5.0
const BEAM := Vector3(8.6,0,-9.2)
const BELLS := Vector3(12.4,0,3.6)
const TUNES := [[1,3,5,6,5,3,4,2],[6,5,3,5,8,6,5,3],[1,2,3,5,6,8,6,5],[3,5,6,3,2,1,2,3]]
var _flowers: Array[Node3D] = []
var _halo_of: Array[OmniLight3D] = []
var _ring_until: Array[float] = []
var _flies: MultiMesh
var _come := 0.0
var _candles: Array = []
var _tune := 0


func _ready() -> void:
	_begin(888)
	water.hide()
	env.fog_enabled = true
	env.fog_density = .006
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	_floor()
	_glass_house()
	_pool()
	_bell_bed()
	_lounge()
	_grove()
	_moonbeam()
	_waterfall()
	_green()
	_fireflies()
	_finish()


func set_hour(value: float) -> void:
	super(value)
	# Leaves and old glass keep the noon out; the glow of the plants never quite goes.
	var dark := dark_share()
	sun.light_energy *= .62
	env.ambient_light_color = env.ambient_light_color.lerp(Color("8fd0d8"),.38)
	env.ambient_light_energy = env.ambient_light_energy*lerpf(.82,1.02,dark)
	env.fog_light_color = Color("bfe0d6").lerp(Color("123040"),dark)
	for mat in _glows:
		mat.emission_energy_multiplier = lerpf(.35,1.35,dark)


static func _height(x: float, z: float) -> float:
	var r := Vector2(x,z).length()
	if Vector2(x-POOL_AT.x,z-POOL_AT.z).length() < POOL_SIZE:
		return -.8
	var out := r-19.6
	if out <= 0.0:
		return 0.0
	return -.12*smoothstep(0,1,out)+smoothstep(3.0,24.0,out)*(3.0+1.4*sin(x*.2+z*.13))+smoothstep(20.0,46.0,out)*8.0


func _corner(i: int, r := 18.6) -> Vector3:
	var a := TAU*(i+.5)/16.0
	return Vector3(sin(a)*r,0,cos(a)*r)


func _floor() -> void:
	_block(Vector3(0,-.5,0),Vector3(42,1,42))
	_paper(Rect2(-21,-21,42,42))
	for i in 40:
		var a := TAU*i/40.0
		var b := TAU*(i+1)/40.0
		_trail(0,[Vector2(sin(a),cos(a))*7.0+Vector2(0,-3.6),Vector2(sin(b),cos(b))*7.0+Vector2(0,-3.6)],2.6,.35)
	for way: Array in [[Vector2(0,18),Vector2(0,3)],[Vector2(6,.6),Vector2(10.6,3.6)],[Vector2(-5.4,1.2),Vector2(-8.6,6.8)],[Vector2(-6.6,-5.6),Vector2(-11.0,-8.4)],[Vector2(6.0,-6.8),Vector2(8.6,-9.2)],[Vector2(0,9.0),Vector2(5.4,9.6)]]:
		_trail(0,way,2.2,.35)
	_blot(0,Vector2(0,9.0),Vector2(4.2,3.4),.4)
	_blot(0,Vector2(BEAM.x,BEAM.z),Vector2(2.6,2.6),.4)
	_blot(0,Vector2(-8.8,7.4),Vector2(3.6,3.2),.5)
	_blot(2,Vector2(-12,-9),Vector2(6,6),2.0)
	_blot(2,Vector2(12.6,3.6),Vector2(3,6),2.0)
	_lay_ground({"base":["grass",2.4,"7fae98"], "first":["paving",3.2,"b9c9c6"], "second":["gravel",2.0,"9fb0a4"], "third":"6fb0a0", "worn":.35},64.0,_height,1.6,12.8)


## Sixteen ribs, rings of iron and old clear panes; one door to the south.
func _glass_house() -> void:
	var ring := []
	for i in 16:
		ring.append(Vector2(_corner(i).x,_corner(i).z))
	_bound(ring,true,4.0,.4)
	var profile := [Vector2(18.6,4.6),Vector2(17.4,7.2),Vector2(14.6,9.6),Vector2(10.6,11.4),Vector2(6.0,12.5),Vector2(2.4,13.0)]
	for i in 16:
		var a := TAU*(i+.5)/16.0
		var b := TAU*(i+1.5)/16.0
		var out := Vector3(sin(a),0,cos(a))
		var next := Vector3(sin(b),0,cos(b))
		_rod(out*18.6,out*18.6+Vector3.UP*4.6,.26,IRON)
		_box(out*18.6+Vector3.UP*.25,Vector3(.6,.5,.6),"c9d2cc")
		_rod(out*18.6+Vector3.UP*4.4,out*18.6+Vector3.UP*4.75,.46,BRASS)
		for k in profile.size()-1:
			_rod(out*profile[k].x+Vector3.UP*profile[k].y,out*profile[k+1].x+Vector3.UP*profile[k+1].y,.17,IRON)
		for k in profile.size():
			_rod(out*profile[k].x+Vector3.UP*profile[k].y,next*profile[k].x+Vector3.UP*profile[k].y,.11,IRON)
		var middle := (out+next)*.5*18.6
		var turn := Basis(Vector3.UP,(a+b)*.5)
		var wide := (out*18.6).distance_to(next*18.6)
		if i != 15:
			_piece("box:brick",middle+Vector3.UP*.35,Vector3(wide,.7,.30),"b9b4b0",turn)
			_piece("box",middle+Vector3.UP*.73,Vector3(wide,.08,.42),IRON,turn)
			_piece("clear",middle+Vector3.UP*2.65,Vector3(wide-.2,3.7,.02),"ffffff",turn)
			for u in [-.25,0.0,.25]:
				_piece("box",middle+turn.x*wide*u+Vector3.UP*2.65,Vector3(.045,3.8,.05),IRON,turn)
			_piece("box",middle+Vector3.UP*3.3,Vector3(wide,.05,.05),IRON,turn)
		else:
			# The door, with a lit arch over it.
			_piece("box",middle+Vector3.UP*1.35,Vector3(2.6,2.7,.10),"2f5f5a",turn)
			_piece("clear",middle+Vector3.UP*1.75-turn.z*.06,Vector3(1.9,1.5,.04),"ffffff",turn)
			for side in [-1,1]:
				_piece("box",middle+turn.x*side*1.45+Vector3.UP*1.45,Vector3(.26,2.9,.34),IRON,turn)
				_piece("clear",middle+turn.x*side*2.6+Vector3.UP*2.3,Vector3(2.0,4.4,.02),"ffffff",turn)
			_piece("box",middle+Vector3.UP*2.95,Vector3(3.2,.24,.40),IRON,turn)
			_sign("MOONFERN HOUSE",middle+Vector3.UP*3.4-turn.z*.10,"d9fff2",.0046).rotation.y = (a+b)*.5+PI
	_rod(Vector3(0,13.0,0),Vector3(0,13.7,0),2.6,IRON)
	_rod(Vector3(0,13.7,0),Vector3(0,14.9,0),.16,BRASS)
	var dome := _lathe([Vector2(18.5,4.6),Vector2(17.3,7.2),Vector2(14.5,9.6),Vector2(10.5,11.4),Vector2(6.0,12.5),Vector2(2.4,13.0)],16,func(_s: int, _r: int) -> Color: return Color(.72,.92,.94,.10))
	var pane := StandardMaterial3D.new()
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color = Color(.70,.92,.94,.09)
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dome.surface_set_material(0,pane)
	var shell := _show(dome,Vector3.ZERO)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pool() -> void:
	var pond := ShaderMaterial.new()
	pond.shader = preload("res://world/pond.gdshader")
	pond.set_shader_parameter("shallow",Color("3fb0a8"))
	pond.set_shader_parameter("deep",Color("0c3f55"))
	pond.set_shader_parameter("calm",1.0)
	pond.set_shader_parameter("bed",Vector4(POOL_AT.x,POOL_AT.z,POOL_SIZE,POOL_SIZE))
	pond.set_shader_parameter("glow",Color("8ff0e0"))
	_skies.append(pond)
	_patch(oval(Vector2(POOL_AT.x,POOL_AT.z),Vector2.ONE*(POOL_SIZE+.05),0.0,56),.16,pond)
	_show(_lathe([Vector2(POOL_SIZE-.05,-.6),Vector2(POOL_SIZE-.05,.34),Vector2(POOL_SIZE+.10,.40),Vector2(POOL_SIZE+.36,.40),Vector2(POOL_SIZE+.42,.32),Vector2(POOL_SIZE+.42,-.1)],56,func(s: int, r: int) -> Color: return Color("cfd8d2") if r in [1,2] else (Color("9fb0aa") if s%2 else Color("a9b8b2")),.8),POOL_AT)
	_pillar(POOL_AT,POOL_SIZE+.36,2.2)
	var glow := []
	for i in 40:
		var a := TAU*i/40.0
		glow.append(POOL_AT+Vector3(sin(a)*(POOL_SIZE-.12),.20,cos(a)*(POOL_SIZE-.12)))
	_bulbs(glow,["7fe8dc","a8f0ff"],.09,.8)
	# An island with a lantern tree in the middle, lilies around it.
	_piece("leaf",POOL_AT+Vector3.UP*.1,Vector3(2.6,.6,2.4),MOSS)
	_prop("lantern_vine",POOL_AT+Vector3.UP*.34,.4,1.35)
	_prop("moss_rocks",POOL_AT+Vector3(.9,.16,.5),1.0,.62)
	_lamp(POOL_AT+Vector3(0,2.6,0),"ffb26a",1.7,8.0,.2)
	_lamp(POOL_AT+Vector3(0,.7,2.6),"6fe6dc",1.4,6.0,.2)
	for spot: Array in [[2.9,.4,.9],[3.3,1.9,.75],[2.7,3.1,.9],[3.4,4.2,.7],[3.0,5.3,.85]]:
		_prop("water_lilies",POOL_AT+Vector3(sin(spot[1])*spot[0],.155,cos(spot[1])*spot[0]),spot[1]*2.0,spot[2])
	_thing("candle","Float a candle and make a wish",POOL_AT+Vector3(0,0,6.0),2.4)


func _bell_bed() -> void:
	for i in 8:
		var z := BELLS.z+(i-3.5)*1.25
		var x := BELLS.x+1.3-absf(i-3.5)*.22
		var flower := _one("bell_flower",Vector3(x,.02,z),-PI/2+.12*(i%3-1),.78+.05*(8-i))
		_flowers.append(flower)
		_ring_until.append(-1.0)
		var shine := _lamp(Vector3(x-.7,1.3,z),["ff9adf","c79aff"][i%2],.0,2.8,0.0)
		_halo_of.append(shine)
		_pillar(Vector3(x+.2,0,z),.35,1.6)
	for i in 5:
		_prop("moss_rocks",Vector3(BELLS.x+.1+.3*(i%2),-.05,BELLS.z-5.4+i*2.6),i*1.7,.7)
		_pillar(Vector3(BELLS.x+.1+.3*(i%2),0,BELLS.z-5.4+i*2.6),.42,.6)
	_aura(range(8).map(func(i: int) -> Vector3: return _flowers[i].position+Vector3(-.75,1.05,0)),["d884ff","ff8fd0"],2.8)
	_lamp(BELLS+Vector3(-.4,1.7,0),"d49aff",1.7,7.5,.15)
	_thing("bells","Ring the bell flowers",BELLS+Vector3(-1.5,0,0),2.8)


func _lounge() -> void:
	for seat: Array in [[Vector3(-10.9,0,7.2),PI/2],[Vector3(-8.9,0,10.3),PI-.1],[Vector3(-11.6,0,10.9),PI*.72]]:
		var p: Vector3 = seat[0]
		_prop("lily_throne",p+Vector3.UP*.21,seat[1],1.0)
		_show(_lathe([Vector2(.62,0),Vector2(.80,.10),Vector2(.74,.26),Vector2(.4,.32)],18,func(s: int, _r: int) -> Color: return Color("3f7a52") if s%2 else Color("356b48")),p)
		_show(_lathe([Vector2(.60,.20),Vector2(.655,.30),Vector2(.655,.40),Vector2(.61,.44),Vector2(0,.445)],24,func(_s: int, _r: int) -> Color: return Color("f0e2c8"),.9),p)
		_pillar(p,1.0,.8)
		for side in [-1,1]:
			var turn := Basis(Vector3.UP,seat[1])
			var at := p+turn*Vector3(side*.36,LILY,.42)
			_seat(at,seat[1]+PI,"lily",p+turn*Vector3(side*.42,0,1.65))
	_prop("lounge_table",Vector3(-8.6,0,7.4)+Vector3(-.4,0,.4),.4)
	_block(Vector3(-9.0,.25,7.8),Vector3(.8,.5,.8))
	_prop("lantern",Vector3(-9.0,.46,7.8),.3,.55)
	_lamp(Vector3(-9.6,1.9,8.2),"ffc6d8",1.6,6.5,.15)


const LILY := .445


func _grove() -> void:
	for item: Array in [[Vector3(-13.6,0,-5.0),.4,1.5],[Vector3(-14.4,0,-8.6),1.9,1.9],[Vector3(-12.6,0,-11.8),3.0,1.6],[Vector3(-9.2,0,-12.6),4.2,1.3],[Vector3(-14.8,0,-2.4),5.2,1.1],[Vector3(-7.6,0,-15.0),.9,1.7],[Vector3(13.6,0,-3.8),2.2,1.2],[Vector3(5.2,0,-15.2),3.6,1.4]]:
		_prop("glow_shrooms",item[0]-Vector3.UP*.04,item[1],item[2])
		_pillar(item[0],.42*item[2],1.6)
	for p: Vector3 in [Vector3(-13.2,1.3,-7.6),Vector3(-10.0,1.2,-12.0),Vector3(5.2,1.2,-14.4)]:
		_lamp(p,"5fe8f0",1.9,6.5,.25)
	_aura([Vector3(-13.6,1.3,-5.0),Vector3(-14.4,1.6,-8.6),Vector3(-12.6,1.4,-11.8),Vector3(-9.2,1.1,-12.6),Vector3(-14.8,1.0,-2.4),Vector3(-7.6,1.5,-15.0),Vector3(13.6,1.0,-3.8),Vector3(5.2,1.2,-15.2)],["58dfe8"],4.6)
	# Two stones to sit on in the middle of the light.
	for seat: Array in [[Vector3(-11.9,0,-9.9),.72],[Vector3(-9.0,0,-9.9),-.5]]:
		_show(_lathe([Vector2(.46,0),Vector2(.52,.16),Vector2(.48,.40),Vector2(.38,.455),Vector2(0,.46)],14,func(_s: int, r: int) -> Color: return Color("5f8a62") if r > 2 else Color("7c8480"),.95),seat[0])
		_pillar(seat[0],.46,.5)
		_seat(seat[0]+Vector3.UP*.46,seat[1]+PI,"stone",seat[0]+Basis(Vector3.UP,seat[1])*Vector3(0,0,.95))


## Where the moon falls through the roof: a ring of flowers around a shaft of light.
func _moonbeam() -> void:
	var beam := MeshInstance3D.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = .8
	shaft.bottom_radius = 1.7
	shaft.height = 11.0
	shaft.radial_segments = 24
	shaft.rings = 0
	shaft.cap_top = false
	shaft.cap_bottom = false
	beam.mesh = shaft
	beam.position = BEAM+Vector3.UP*5.5
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/moonbeam.gdshader")
	beam.material_override = mat
	add_child(beam)
	for i in 26:
		var a := TAU*i/26.0
		if absf(angle_difference(a,-.75)) < .5:
			continue
		var p := BEAM+Vector3(sin(a)*2.5,.06,cos(a)*2.5)
		_piece("leaf",p,Vector3(.46,.24,.40)*_rng.randf_range(.8,1.2),"4f8a6a",Basis(Vector3.UP,a))
		_piece("leaf",p+Vector3(0,.16,0),Vector3(.17,.13,.17),["f4fbff","bfe8ff","e6d4ff"][i%3])
	_lamp(BEAM+Vector3(0,2.4,0),"cfe6ff",1.8,5.5,.25)
	_vapour(BEAM+Vector3.UP*1.8,Vector3(1.0,1.6,1.0),.05,26,Color("eaf6ff"),.12,6.0)
	_thing("photo","Pose in the moonbeam",BEAM,2.2)


func _waterfall() -> void:
	var p := Vector3(0,0,-15.4)
	for i in 34:
		var a := lerpf(-1.25,1.25,_rng.randf())
		var y := _rng.randf()*3.4
		var at := p+Vector3(sin(a)*(4.4-y*.45),y,-1.2+cos(a)*(1.5-y*.34))
		_piece("leaf",at,Vector3(1.7,1.15,1.3)*_rng.randf_range(.7,1.25),["6e7c7c","7b8886","5e6c6c"][i%3],Basis(Vector3.UP,_rng.randf()*3.0))
		if i%2:
			_piece("leaf",at+Vector3(0,.42,.12),Vector3(1.2,.34,.95)*_rng.randf_range(.7,1.1),[MOSS,"5f8f66"][i%4/2],Basis(Vector3.UP,_rng.randf()*3.0))
	_block(p+Vector3(0,1.4,-.9),Vector3(8.2,2.8,2.6))
	for k in 3:
		var sheet := MeshInstance3D.new()
		var fall := CylinderMesh.new()
		fall.top_radius = .55-.1*k
		fall.bottom_radius = .75-.1*k
		fall.height = 3.1
		fall.radial_segments = 24
		fall.rings = 0
		fall.cap_top = false
		fall.cap_bottom = false
		var falling := ShaderMaterial.new()
		falling.shader = preload("res://world/fountain.gdshader")
		falling.set_shader_parameter("falling",1.0)
		fall.material = falling
		sheet.mesh = fall
		sheet.position = p+Vector3((k-1)*.85,1.55,.25)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sheet)
	var foot := ShaderMaterial.new()
	foot.shader = preload("res://world/pond.gdshader")
	foot.set_shader_parameter("shallow",Color("58c4bc"))
	foot.set_shader_parameter("deep",Color("1a5f6a"))
	foot.set_shader_parameter("calm",.2)
	foot.set_shader_parameter("glow",Color("8ff0e0"))
	_skies.append(foot)
	_patch(oval(Vector2(p.x,p.z+1.0),Vector2(2.6,1.3),.04,30),.05,foot)
	for i in 13:
		var a := lerpf(-1.75,1.75,i/12.0)
		_piece("leaf",p+Vector3(sin(a)*2.7,.06,1.0+cos(a)*1.4),Vector3(.6,.36,.5),["6e7c7c","7b8886"][i%2],Basis(Vector3.UP,a))
	_pillar(p+Vector3(0,0,.9),1.9,1.0)
	_vapour(p+Vector3(0,.3,1.0),Vector3(1.4,.1,.6),1.0,14,Color(.86,.98,1.0,.18),.3,3.4)
	_lamp(p+Vector3(0,1.6,2.0),"7fe8e8",1.5,6.0,.25)
	_bench_at(Vector3(-3.6,0,-12.6),2.5)
	_bench_at(Vector3(3.6,0,-12.6),-2.5)


func _bench_at(p: Vector3, yaw: float) -> void:
	_prop("fair_bench",p,yaw)
	_bench_seats(p,yaw,Vector2(1.6,.66),.505)


func _green() -> void:
	for item: Array in [[Vector3(-15.0,0,3.2),1.35],[Vector3(-13.8,0,13.6*.8),1.2],[Vector3(-5.6,0,14.6),1.3],[Vector3(5.4,0,14.8),1.35],[Vector3(12.0,0,12.0),1.45],[Vector3(15.6,0,-1.8),1.25],[Vector3(12.6,0,-13.0),1.4],[Vector3(8.2,0,-14.8),1.15],[Vector3(-11.0,0,-14.4),1.3],[Vector3(-16.0,0,-6.6),1.2],[Vector3(8.4,0,10.8),1.0],[Vector3(-5.4,0,-14.2),1.05]]:
		_prop("giant_fern",item[0]-Vector3.UP*.05,item[0].x*2.0,item[1],"")
		_pillar(item[0],.26,3.0)
		_piece("leaf",item[0],Vector3(1.3,.34,1.3),MOSS)
	for item: Array in [[Vector3(-3.4,0,13.0),1.0],[Vector3(3.6,0,13.0),2.0],[Vector3(9.8,0,-5.6),3.0],[Vector3(-9.6,0,2.2),.3],[Vector3(8.0,0,6.6),4.1],[Vector3(12.6,0,-8.0),2.6]]:
		_prop("moss_rocks",item[0],item[1],.9)
		_pillar(item[0],.7,.6)
	_owl = _one("moon_owl",Vector3(9.8,.40,-5.6),-.6)
	_thing("owl","Say hello to the owl",Vector3(9.8,0,-5.6),2.0)
	_prop("potting_bench",Vector3(9.4,0,14.4),PI+.5)
	_turned_block(Vector3(9.4,.7,14.4),Vector3(1.7,1.4,.8),.5)
	_lamp(Vector3(9.0,1.6,13.4),"ffc58a",1.0,3.6,.1)
	for item: Array in [[Vector3(-14.6,0,7.2),.6],[Vector3(14.4,0,9.0),2.6],[Vector3(10.6,0,-15.0),1.2]]:
		_prop("lantern_vine",item[0],item[1],1.1)
		_pillar(item[0],.3,2.4)
	_aura([Vector3(-14.6,1.9,7.2),Vector3(14.4,1.9,9.0),Vector3(10.6,1.9,-15.0),POOL_AT+Vector3(0,2.7,0)],["ffa24a"],5.0)
	_path_lights()
	for i in 14:
		var a := TAU*i/14.0+.2
		if absf(angle_difference(a,0.0)) < .3:
			continue
		_prop("shrub_far",Vector3(sin(a)*17.2,-.05,cos(a)*17.2),i*1.3,.95,"7fc0ac")
	# Vines hang from the ribs, each with a few lights in it.
	var drops := []
	for i in 16:
		var a := TAU*(i+.5)/16.0
		for k in 2:
			var r: float = [14.6,10.6][k]
			var top := Vector3(sin(a)*r,[9.6,11.4][k],cos(a)*r)
			var long := _rng.randf_range(2.2,4.6)
			_rod(top,top-Vector3.UP*long,.035,"3f6b4c")
			for q in int(long*2.2):
				_piece("leaf",top-Vector3.UP*(q+.6)*.45+Vector3(.07*sin(q*2.0),0,.07*cos(q*2.0)),Vector3(.26,.12,.16),[MOSS,"5f9a70"][q%2],Basis(Vector3.UP,q*1.4))
			drops.append(top-Vector3.UP*(long+.08))
			if k:
				drops.append(top-Vector3.UP*long*.5)
	_bulbs(drops,["9ff2e4","d7b6ff","ffe0a8"],.16,.5)
	_range(88,30,3,{"low":"24483f","high":"3f6f5c","rock":"2f5548","line":.5,"haze":.30,"cragged":.6})
	var placed := 0
	for i in 60:
		var a := TAU*i/60.0+_rng.randf()*.08
		var r := _rng.randf_range(26,44)
		var p := Vector3(sin(a)*r,0,cos(a)*r)
		if absf(p.x) < 3 and p.z > 0:
			continue
		p.y = _height(p.x,p.z)-.3
		_prop("park_oak_far",p,i*1.7,_rng.randf_range(.8,1.35),"6f9a86")
		placed += 1


## Little caps of light along both sides of every path.
func _path_lights() -> void:
	var caps := []
	for way: Array in [[Vector2(0,17.4),Vector2(0,12.6),1.35],[Vector2(7.4,1.2),Vector2(10.4,3.2),1.3],[Vector2(-5.8,2.0),Vector2(-7.4,4.6),1.3],[Vector2(-7.4,-6.2),Vector2(-10.6,-8.2),1.3]]:
		var a: Vector2 = way[0]
		var b: Vector2 = way[1]
		var side := (b-a).normalized().orthogonal()*float(way[2])
		var count := maxi(2,roundi(a.distance_to(b)/.95))
		for i in count+1:
			for k in [-1,1]:
				var p: Vector2 = a.lerp(b,float(i)/count)+side*k
				caps.append(Vector3(p.x,.17,p.y))
	for i in 34:
		var a := TAU*i/34.0
		var p := Vector2(POOL_AT.x,POOL_AT.z)+Vector2(sin(a),cos(a))*8.55
		if absf(p.x) < 1.7 and p.y > 0 or p.distance_to(Vector2(7.0,1.0)) < 1.6 or p.distance_to(Vector2(-5.9,2.0)) < 1.6 or p.distance_to(Vector2(-7.2,-6.0)) < 1.6 or p.distance_to(Vector2(6.8,-7.6)) < 1.7 or p.y < -11.4:
			continue
		caps.append(Vector3(p.x,.17,p.y))
	for p: Vector3 in caps:
		_rod(p-Vector3.UP*.17,p,.035,"b7a9d9")
	_bulbs(caps,["7ff0e4","9fe8ff","c9b0ff"],.15,.5)


const FLIES := 70
func _fireflies() -> void:
	var speck := QuadMesh.new()
	speck.size = Vector2.ONE
	var shine := ShaderMaterial.new()
	shine.shader = preload("res://world/halo.gdshader")
	shine.set_shader_parameter("speed",.5)
	shine.set_shader_parameter("power",1.6)
	speck.material = shine
	_flies = MultiMesh.new()
	_flies.transform_format = MultiMesh.TRANSFORM_3D
	_flies.use_colors = true
	_flies.mesh = speck
	_flies.instance_count = FLIES
	for i in FLIES:
		_flies.set_instance_color(i,Color(["e8ff9a","ffe48a","b8ffd8"][i%3]))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _flies
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-20,-1,-20),Vector3(40,16,40))
	add_child(node)
	_buzz()
	_thing("flies","Call the fireflies",Vector3(0,0,9.0),3.0)


## Each one has a round of its own through the house; called, they circle the player.
func _buzz() -> void:
	var dark := .25+.75*dark_share()
	for i in FLIES:
		var t := _clock*(.10+.05*(i%5))+i*2.4
		var r := 5.0+11.0*fposmod(i*.618,1.0)
		var wild := Vector3(sin(t)*r+sin(t*2.3)*1.2,1.0+2.2*fposmod(i*.37,1.0)+.6*sin(_clock*.7+i),cos(t*.9)*r)
		var at := wild
		if _come > 0.0 and game:
			var a := _clock*(1.1+.3*(i%4))+i*TAU/FLIES*3.0
			var near: Vector3 = game.player.position+Vector3(sin(a)*(.8+.5*(i%3)),.35+1.9*fposmod(i*.29+_clock*.12,1.0),cos(a)*(.8+.5*(i%3)))
			at = wild.lerp(near,_come)
		var blink := .55+.45*sin(_clock*(1.6+.2*(i%7))+i*3.0)
		_flies.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*.20*dark*blink),at))


# ------------------------------------------------------------------ things to do
var _calling := 0.0
func _do_flies() -> void:
	_calling = 14.0
	_sound("note_6")
	game.action = "stance"
	game.wave_time = 6.0
	game.sheet.flash("Hold still for a moment")
	game.play.did("fireflies")


var _owl: Node3D
var _watch := 0.0
func _do_owl() -> void:
	_watch = 9.0
	_sound("note_1",_owl.position)
	_later(.5,func(): _sound("note_2",_owl.position))
	game.sheet.flash(["The owl turns its head, very slowly.","The owl has seen everything. It says nothing.","One slow blink. That's a yes."][_rng.randi()%3])
	game.play.did("owl")


func _do_bells() -> void:
	var tune: Array = TUNES[_tune%TUNES.size()]
	_tune += 1
	for i in tune.size():
		_later(.12+i*.34,_ring.bind(tune[i]-1))
	game.play.did("bells")


func _ring(i: int) -> void:
	_ring_until[i] = _clock+1.5
	_sound("note_%d"%(i+1),_flowers[i].position+Vector3.UP)


func _do_photo() -> void:
	pose_for(BEAM,.754,BEAM+Vector3(-3.1,1.45,-3.3),BEAM+Vector3.UP*1.05,46.0)


func _do_candle() -> void:
	game.play.did("wish")
	_sound("note_%d"%(1+_rng.randi()%5))
	var out: Vector3 = (game.player.position-POOL_AT)*Vector3(1,0,1)
	out = out.normalized() if out.length() > .1 else Vector3(0,0,1)
	var cup := MeshInstance3D.new()
	cup.mesh = _lathe([Vector2(.10,0),Vector2(.15,.03),Vector2(.17,.10),Vector2(.14,.10),Vector2(.05,.06),Vector2(.045,.15),Vector2(0,.15)],12,func(_s: int, r: int) -> Color: return Color("fff1d6") if r > 3 else Color("ff9fc0"))
	cup.position = POOL_AT+out*(POOL_SIZE-.35)+Vector3.UP*.16
	add_child(cup)
	_bulbs([Vector3(0,.20,0)],["ffc870"],.10,.0,cup)
	_halos.back()[0].visible = true
	_halos.back()[1].set_shader_parameter("power",1.0)
	_candles.append([cup,atan2(out.x,out.z),POOL_SIZE-.35,_clock])
	if _candles.size() > 9:
		var old: Array = _candles.pop_front()
		_drop(old[0])
	game.sheet.flash("Your wish is on its way")


func _drop(cup: Node3D) -> void:
	_halos = _halos.filter(func(halo: Array) -> bool: return not cup.is_ancestor_of(halo[0]))
	cup.queue_free()


func _process(delta: float) -> void:
	super(delta)
	_calling = maxf(0.0,_calling-delta)
	_come = move_toward(_come,1.0 if _calling > 0.0 else 0.0,delta*.45)
	_buzz()
	_watch = maxf(0.0,_watch-delta)
	if _owl:
		var to := -.6+.25*sin(_clock*.23)
		if _watch > 0.0 and game:
			to = atan2(game.player.position.x-_owl.position.x,game.player.position.z-_owl.position.z)
		_owl.rotation.y = lerp_angle(_owl.rotation.y,to,1.0-exp(-1.6*delta))
	for i in _flowers.size():
		var ringing := clampf(_ring_until[i]-_clock,0.0,1.5)/1.5
		_flowers[i].rotation.z = .16*ringing*sin(_clock*13.0)+.015*sin(_clock*.9+i)
		_halo_of[i].light_energy = 2.6*ringing
	for one: Array in _candles:
		var age: float = _clock-one[3]
		one[1] += delta*.055
		var r: float = lerpf(one[2],2.35+.25*sin(one[3]),smoothstep(0.0,24.0,age))
		(one[0] as Node3D).position = POOL_AT+Vector3(sin(one[1])*r,.155+.008*sin(_clock*1.6+one[3]),cos(one[1])*r)


func hangouts() -> Array:
	return _spots([[-2.4,3.0,.5,"idle","pool"],[2.6,2.8,-.6,"idle","pool"],[-6.4,-1.4,-1.5,"idle","pool"],[6.6,-2.6,1.6,"idle","pool"],[10.2,1.6,-1.6,"idle","garden"],[10.2,5.6,-1.5,"idle","garden"],[-10.6,-7.0,1.0,"idle","garden"],
		[-9.6,-11.2,2.6,"idle","garden"],[1.6,10.0,2.4,"dance","plaza"],[-1.4,9.6,-2.2,"dance","plaza"],[4.6,9.4,1.2,"idle","plaza"],[-7.6,5.6,.6,"idle","walk"],[1.2,-11.4,.1,"idle","view"],[-1.6,-11.2,-.2,"idle","view"],[6.8,-8.2,-2.2,"idle","view"],[.6,14.2,.2,"idle","walk"]])+_seat_hangouts()
