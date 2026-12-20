extends "res://world/city.gd"
## Shares Downtown's instancing, architecture helpers and palm geometry only.
const WOOD="a86a46"
const LINEN="fff7dd"
const REEF="ef6146"
const AQUA="0d828b"

func _ready():
	set_process(false)
	_rng.seed=612
	add_child(_solid)
	_lagoon()
	_sand()
	_club()
	for p in [Vector3(-4,0,1),Vector3(4,0,1),Vector3(7,0,9),Vector3(-6,0,10),Vector3(-15,0,-10),Vector3(15,0,-10),Vector3(17,0,1)]:
		_palm(p,_rng.randf_range(4.4,6.1))
		_block(p+Vector3(0,1.5,0),Vector3(.58,3,.48))
	for x in [6,14]:
		for z in [-6,3]:
			_parasol(Vector3(x,0,z),REEF if x==6 else AQUA)
	_boat(Vector3(8,0,-33),REEF)
	_boat(Vector3(-25,0,-44),AQUA)
	for i in 45:
		var a:=float(i)*.143
		if absf(sin(a))<.32 and cos(a)<0: continue
		_piece("leaf",Vector3(68*sin(a),-3,72*cos(a)),Vector3(24,_rng.randf_range(9,24),23),"548a89" if i%2 else "447e88")
	_submit()

func _lagoon():
	var atmosphere:=ProceduralSkyMaterial.new()
	atmosphere.sky_top_color=Color("287fcb")
	atmosphere.sky_horizon_color=Color("cbe9ee")
	atmosphere.sky_curve=.24
	env.sky=Sky.new()
	env.sky.sky_material=atmosphere
	env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("d4e4ff")
	env.ambient_light_energy=.49
	var world:=WorldEnvironment.new()
	world.environment=env
	add_child(world)
	fill.visible=false
	add_child(fill)
	sun.rotation_degrees=Vector3(-47,51,0)
	sun.light_color=Color("ffe5c7")
	sun.light_energy=.57
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=36
	add_child(sun)
	var sea:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(350,350)
	sea.mesh=plane
	sea.position.y=-.24
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://world/lagoon.gdshader")
	sea.material_override=mat
	sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

func _sand():
	_box(Vector3(0,-.55,1),Vector3(40,1.06,28),"e5c290")
	_block(Vector3(0,-.5,1),Vector3(40,1,28))
	_piece("box",Vector3(0,-.49,-14),Vector3(40,.4,2.1),"e8bc83",Basis(Vector3.RIGHT,-.25))
	for s in [-1,1]:
		_block(Vector3(s*20,2,1),Vector3(.2,4,28))
		_block(Vector3(0,2,1+s*14),Vector3(40,4,.2))
	for i in 78:
		var z:=14.8-i*.36
		var width:=5.8 if z< -8 else 3.2
		_box(Vector3(0,-.018,z),Vector3(width,.042,.349),"c99060" if i%3 else "d29969")
		for s in [-1,1]:
			_box(Vector3(s*(width*.5-.14),.004,z),Vector3(.032,.002,.032),"725449")
	for s in [-1,1]:
		for z in [-11,-9,-6,-2,3,7,11,14]:
			var p:=Vector3(s*(2.76 if z< -8 else 1.52),0,z)
			_rod(p,p+Vector3.UP*.62,.18,WOOD)
			_rod(p+Vector3.UP*.53,p+Vector3.UP*.6,.19,LINEN)
			_block(p+Vector3.UP*.31,Vector3(.18,.62,.18))
	for i in 450:
		var x:=_rng.randf_range(-19,19)
		if absf(x)<3: continue
		_piece("leaf",Vector3(x,-.018,_rng.randf_range(-12,14)),Vector3(.12,.012,.06),"d6ae81" if i%3 else LINEN)

func _club():
	_box(Vector3(-11,-.03,-4),Vector3(11,.06,10),WOOD)
	_box(Vector3(-11,3.8,-4),Vector3(11,.28,10),LINEN)
	_box(Vector3(-11,3.59,-4),Vector3(10.6,.18,9.7),WOOD)
	for x in [-16,-6]:
		for z in [-8.5,.5]:
			_box(Vector3(x,1.8,z),Vector3(.32,3.6,.32),WOOD)
			_block(Vector3(x,1.8,z),Vector3(.32,3.6,.32))
	for i in 33:
		_box(Vector3(-16.1+i*.32,3.42,-4),Vector3(.13,.14,9.55),"854d33")
	_box(Vector3(-11,1.65,-8.4),Vector3(9.8,3.3,.24),AQUA)
	_block(Vector3(-11,1.65,-8.4),Vector3(9.8,3.3,.24))
	_sign("T I D E   /   C L U B",Vector3(-11,2.51,-8.23),LINEN)
	_box(Vector3(-11,.54,-6.8),Vector3(8,1.08,.94),REEF)
	_block(Vector3(-11,.54,-6.8),Vector3(8,1.08,.94))
	_box(Vector3(-11,1.1,-6.8),Vector3(8.15,.095,1.15),LINEN)
	for i in 42:
		_box(Vector3(-14.93+i*.19,.54,-6.32),Vector3(.073,1.06,.08),WOOD)
	for x in [-14,-12,-10,-8]:
		var p:=Vector3(x,0,-5.5)
		_rod(p,p+Vector3.UP*.7,.12,WOOD)
		_rod(p+Vector3.UP*.67,p+Vector3.UP*.8,.58,LINEN)
		_block(p+Vector3.UP*.4,Vector3(.56,.8,.56))
		_rod(p+Vector3.UP*2.7,p+Vector3.UP*3.45,.03,WOOD)
		_piece("leaf",p+Vector3.UP*2.6,Vector3(.44,.45,.44),LINEN)

func _parasol(p:Vector3,tint:String):
	_rod(p,p+Vector3.UP*2.7,.085,WOOD)
	_block(p+Vector3.UP*1.25,Vector3(.14,2.5,.14))
	for i in 7:
		var at:=p+Vector3.UP*(2.31+i*.062)
		_rod(at,at+Vector3.UP*.064,3.35-i*.47,tint if i%2==0 else LINEN)
	for s in [-1,1]:
		var q:=p+Vector3(s*.86,.22,.38)
		_box(q,Vector3(.92,.17,2.28),WOOD)
		_block(q,Vector3(.92,.44,2.28))
		_box(q+Vector3.UP*.17,Vector3(.86,.17,2.21),LINEN)
		_box(q+Vector3(0,.27,-.55),Vector3(.86,.036,.46),tint)
		_piece("box",q+Vector3(0,.44,.78),Vector3(.86,.2,.77),LINEN,Basis(Vector3.RIGHT,-.55))

func _boat(p:Vector3,tint:String):
	_piece("leaf",p,Vector3(6,1.3,2.4),LINEN)
	_rod(p,p+Vector3.UP*7,.09,WOOD)
	for i in 28:
		var w:=3.4-i*.12
		_box(p+Vector3(w*.5,1+i*.21,0),Vector3(w,.212,.04),tint if i in [3,4,5,11,12] else LINEN)
