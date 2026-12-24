extends "res://world/place.gd"
## Alderwater Park: a lake with a rowing pier, a pavilion in roses, a yard to train and
## spar in, a picnic meadow, a swing, and a meadow where a dog waits for its ball.
const PLANK := "a98268"
const POST := "854d33"
const GREENS := ["6f9a4e","5f8a45","7fa65a"]
const ANCHORS := {"spar":Vector3(-12.6,0,10.0), "fish":Vector3(5.2,0,-6.2), "race_start":Vector3(-1.4,0,13.6), "stage":Vector3(-3.0,0,5.4), "photo":Vector3(-1.4,0,-3.4),
	"date_1":Vector3(-11.6,0,-11.2), "date_2":Vector3(10.6,0,10.6), "date_3":Vector3(-4.6,0,-12.4)}
const LAKE := Vector2(8.6,-9.2)
const LAKE_SIZE := Vector2(10.2,8.0)
const PIER := Rect2(4.0,-7.0,2.4,6.8)
const PAVILION := Vector3(-11.6,0,-11.4)
const YARD := Vector3(-12.6,0,10.0)
const DOGS := Vector3(-13.4,0,-.6)
const SWING := Vector3(15.4,0,4.6)
const MEADOW := Vector3(10.4,0,10.4)
var _pond := ShaderMaterial.new()
var _boat: Node3D
var _oars: Array[Node3D] = []
var _ducks: MultiMesh
var _duck_goal := Vector2.INF
var _duck_at: Array[Vector2] = []
var _duck_way: Array[float] = []
var _duck_time := 0.0
var _dog: Node3D
var _ball: MeshInstance3D
var _throw := -1.0
var _throw_to := Vector3.ZERO
var _dog_from := Vector3.ZERO
var _seat_board: Node3D
var _push := 0.0


func _ready() -> void:
	_begin(4242)
	water.hide()
	env.fog_enabled = true
	env.fog_density = .0035
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	bulb_tints = ["ffe3b8","ffd59a"]
	_land()
	_water()
	_pier()
	_pavilion()
	_round()
	_yard()
	_meadow()
	_dog_meadow()
	_swing()
	_trees()
	_finish()


static func _shore(x: float, z: float) -> float:
	var q := (Vector2(x,z)-LAKE)/LAKE_SIZE
	var a := q.angle()
	return q.length()/(1.0+.05*(sin(a*3.0+1.0)*.5+sin(a*5.0+LAKE.x)*.3+sin(a*2.0+LAKE.y)*.4))


static func _height(x: float, z: float) -> float:
	var lake := _shore(x,z)
	if lake < 1.0:
		return -.9*smoothstep(1.0,.80,lake)
	var out := maxf(maxf(absf(x)-20.4,z-17.8),-18.6-z)
	if out <= 0.0:
		return 0.0
	var lumps := .5*sin(x*.27+z*.19)+.4*sin(z*.37-x*.21+2.0)
	return smoothstep(0.0,14.0,out)*(1.8+lumps*1.1)+smoothstep(16.0,44.0,out)*6.0


func _land() -> void:
	_block(Vector3(0,-.5,-.5),Vector3(42,1,38))
	_paper(Rect2(-24,-24,48,48))
	var way := func(points: Array, width: float) -> void: _trail(0,points,width,.45)
	way.call([Vector2(0,18),Vector2(-.6,12),Vector2(-1.2,7),Vector2(-1.6,3),Vector2(-3.4,-2.0),Vector2(-4.4,-6.4),Vector2(-6.6,-9.6),Vector2(-9.0,-11.0)],2.2)
	way.call([Vector2(-1.4,3.0),Vector2(1.6,1.6),Vector2(5.2,.6),Vector2(10.0,2.0),Vector2(14.4,2.0)],1.8)
	way.call([Vector2(-1.6,5.0),Vector2(-5.0,6.6),Vector2(-8.6,8.8)],1.8)
	way.call([Vector2(-3.0,-.6),Vector2(-7.0,-.2),Vector2(-9.6,-.4)],1.6)
	way.call([Vector2(-.8,9.6),Vector2(3.6,9.4),Vector2(7.0,10.0)],1.6)
	way.call([Vector2(-6.6,-9.6),Vector2(-5.2,-13.0),Vector2(-4.4,-15.4)],1.5)
	_blot(0,Vector2(-1.6,3.4),Vector2(3.6,3.4),.5)
	_blot(0,Vector2(PAVILION.x,PAVILION.z),Vector2(3.7,3.7),.6)
	# Reeds and shade by the water; clover where nobody mows.
	_blot(1,LAKE,LAKE_SIZE*1.02,.7)
	_blot(2,Vector2(MEADOW.x,MEADOW.z),Vector2(5.0,4.4),2.0)
	_blot(2,Vector2(DOGS.x,DOGS.z),Vector2(3.6,3.0),1.4)
	_lay_ground({"base":["grass",2.6,"ffffff"], "first":["gravel",1.6,"f6ead8"], "second":["gravel",2.2,"8d8a70"], "third":"cfe08a"},64.0,_height,1.6,12.8)
	_bound([Vector2(-20,-18.2),Vector2(20,-18.2),Vector2(20,17.4),Vector2(-20,17.4)],true)
	var kept: Array[Vector2] = []
	for p: Vector2 in oval(LAKE,LAKE_SIZE*1.04,.05,40):
		kept.append(p)
	for i in 40:
		var a := kept[i]
		var b := kept[(i+1)%40]
		if not PIER.grow(.1).has_point((a+b)*.5) and not PIER.grow(-.1).intersects(Rect2(a.min(b),(a-b).abs())):
			_bound([a,b])
	_range(94,26,9,{"low":"4c6b45","high":"7f9b62","rock":"6d7a55","line":.42,"haze":.34,"cragged":.25})
	_range(66,11,31,{"low":"3f6238","high":"6b8f4c","rock":"567a40","line":.5,"haze":.14,"cragged":.5})


func _water() -> void:
	_pond.shader = preload("res://world/pond.gdshader")
	_pond.set_shader_parameter("bed",Vector4(LAKE.x,LAKE.y,LAKE_SIZE.x,LAKE_SIZE.y))
	_pond.set_shader_parameter("calm",.85)
	_pond.set_shader_parameter("glow",Color("ffcf94"))
	_skies.append(_pond)
	_patch(oval(LAKE,LAKE_SIZE*1.0,.05,64),-.16,_pond)
	for i in 30:
		var a := TAU*i/30.0+_rng.randf_range(-.06,.06)
		var k := 1.0+.05*(sin(a*3.0+1.0)*.5+sin(a*5.0+LAKE.x)*.3+sin(a*2.0+LAKE.y)*.4)
		var p := Vector2(LAKE.x+cos(a)*LAKE_SIZE.x*k,LAKE.y+sin(a)*LAKE_SIZE.y*k)
		if PIER.grow(1.0).has_point(p):
			continue
		var in_ := (LAKE-p).normalized()
		if i%3 == 0:
			_prop("reeds",Vector3(p.x+in_.x*.45,-.35,p.y+in_.y*.45),a,_rng.randf_range(.75,1.1))
		else:
			_piece("leaf",Vector3(p.x,-.02,p.y),Vector3(.7,.42,.55)*_rng.randf_range(.6,1.2),["8d8a86","9a958c","7f7f7c"][i%3],Basis(Vector3.UP,a))
	for spot: Array in [[Vector3(1.8,-.17,-13.0),.4],[Vector3(12.8,-.17,-3.6),2.0],[Vector3(15.6,-.17,-11.6),1.2],[Vector3(.6,-.17,-8.0),3.0]]:
		_prop("water_lilies",spot[0],spot[1])
	_ducks = _herd("duck",6)
	for i in 6:
		_duck_at.append(LAKE+Vector2(cos(i*1.1+.5)*5.0,sin(i*1.1+.5)*3.6))
		_duck_way.append(i*1.3)
	_swim(0.0)
	_thing("ducks","Feed the ducks",Vector3(-1.9,0,-7.2),2.6)


func _pier() -> void:
	var middle := PIER.get_center()
	var count := roundi(PIER.size.y/.30)
	for i in count:
		_box(Vector3(middle.x,.0,PIER.end.y-(i+.5)*PIER.size.y/count),Vector3(PIER.size.x,.06,.285),PLANK if i%3 else "9c7a60")
	for side in [-1,1]:
		var x: float = middle.x+side*(PIER.size.x*.5-.06)
		_box(Vector3(x,-.12,middle.y),Vector3(.12,.2,PIER.size.y),POST)
		for i in 4:
			var p := Vector3(x,0,PIER.end.y-.6-i*1.95)
			_rod(p-Vector3.UP*1.4,p+Vector3.UP*.86,.14,POST)
			_rod(p+Vector3.UP*.86,p+Vector3.UP*.92,.17,"f3e3d0")
	_bound([Vector2(PIER.position.x,PIER.end.y-1.0),PIER.position,Vector2(PIER.end.x,PIER.position.y),Vector2(PIER.end.x,PIER.end.y-1.0)],false,2.0,.12)
	_prop("lantern",Vector3(PIER.position.x+.3,.03,PIER.position.y+.35),.3)
	_lamp(Vector3(middle.x,1.6,PIER.position.y+.8),"ffcf94",1.2,5.5,0.0)
	_boat = _one("rowing_boat",Vector3(7.4,-.40,-5.0),.05)
	for side in [-1,1]:
		var oar := Node3D.new()
		oar.position = Vector3(side*.62,.62,-.15)
		_boat.add_child(oar)
		var stick := MeshInstance3D.new()
		var pole := CylinderMesh.new()
		pole.top_radius = .022
		pole.bottom_radius = .026
		pole.height = 1.9
		pole.radial_segments = 6
		stick.mesh = pole
		stick.rotation.z = PI/2
		stick.position.x = side*.55
		var ash := StandardMaterial3D.new()
		ash.albedo_color = Color("c79a63")
		pole.material = ash
		oar.add_child(stick)
		var blade := MeshInstance3D.new()
		var flat := BoxMesh.new()
		flat.size = Vector3(.46,.02,.15)
		flat.material = ash
		blade.mesh = flat
		blade.position.x = side*1.66
		oar.add_child(blade)
		_oars.append(oar)
	_row(0.0,false)
	_float_two()
	_thing("row","Row out on the lake",Vector3(5.6,0,-5.6),2.2)


## A second boat, tied up and asleep.
func _float_two() -> void:
	var spare := _one("rowing_boat",Vector3(2.9,-.42,-4.6),PI+.12)
	spare.rotation.z = .02
	for i in 5:
		_piece("leaf",Vector3(3.4+i*.12,-.08+.02*i,-3.0-i*.02),Vector3(.14,.03,.04),"d9c39a")


func _pavilion() -> void:
	# The model stands on its own round step; only the columns rise above the paving.
	_prop("pavilion",PAVILION-Vector3.UP*.372)
	_patch(oval(Vector2(PAVILION.x,PAVILION.z),Vector2(3.05,3.05)),.012,"paving","efe6d6")
	for i in COLUMNS.size():
		var a: float = deg_to_rad(COLUMNS[i])
		_pillar(PAVILION+Vector3(cos(a)*1.93,0,-sin(a)*1.93),.2,3.2)
	_bench_at(PAVILION+Vector3(-.15,0,-1.25),0.0)
	_lamp(PAVILION+Vector3(0,2.6,0),"ffc79a",1.6,6.0,.1)
	var ring := []
	for i in 30:
		var a := TAU*i/30.0
		ring.append(PAVILION+Vector3(cos(a)*1.78,2.62-.10*absf(sin(a*3.0)),sin(a)*1.78))
	_bulbs(ring,["ffe3b8","ffd1c0"],.07,.6)
	for spot: Array in [[Vector3(2.9,0,1.9),.3],[Vector3(-2.6,0,2.4),1.1],[Vector3(-3.0,0,-1.9),2.2],[Vector3(2.4,0,-2.8),4.0]]:
		_prop("flower_bed",PAVILION+spot[0]*1.15,spot[1],.85)
		_pillar(PAVILION+spot[0]*1.15,.7,.5)
	_prop("rose_arch",Vector3(-7.4,0,-9.9),-2.05+PI/2)
	for side in [-1,1]:
		_pillar(Vector3(-7.4,0,-9.9)+Basis(Vector3.UP,-2.05+PI/2)*Vector3(side*.98,0,0),.24,2.4)
	_thing("lanterns","Let paper lanterns rise",PAVILION+Vector3(.6,0,1.0),2.0)


const COLUMNS := [40.0,94.0,148.0,216.0,276.0,322.0]

func _bench_at(p: Vector3, yaw: float) -> void:
	_prop("fair_bench",p,yaw)
	_bench_seats(p,yaw,Vector2(1.6,.66),.505)


## Where the paths meet: a fountain, beds of flowers, benches, a kiosk.
func _round() -> void:
	_fountain(Vector3(-1.6,0,3.4))
	for i in 4:
		var a := PI/4+i*PI/2
		if i == 0:
			continue
		_bench_at(Vector3(-1.6,0,3.4)+Vector3(sin(a)*3.6,0,cos(a)*3.6),a)
	for spot: Array in [[Vector3(-5.6,0,3.0),.2],[Vector3(-1.4,0,-1.0),1.9],[Vector3(2.6,0,4.2),3.4],[Vector3(3.0,0,7.4),.9],[Vector3(-4.6,0,9.2),2.4],[Vector3(-3.2,0,13.0),4.4],[Vector3(2.0,0,13.4),5.0]]:
		_prop("flower_bed",spot[0],spot[1],1.0 if spot[0].z < 9 else .9)
		_pillar(spot[0],.78,.5)
	for p: Vector3 in [Vector3(1.9,0,.2),Vector3(-5.2,0,-4.0),Vector3(-6.0,0,5.0),Vector3(1.0,0,11.0),Vector3(8.6,0,3.4),Vector3(-9.0,0,-7.6)]:
		_park_lamp(p)
	_bulbs(_globes,["ffe3b0"],.30,.4)
	_prop("park_kiosk",Vector3(6.6,0,5.4),PI+.25)
	_turned_block(Vector3(6.6,1.4,5.4),Vector3(2.4,2.8,2.2),.25)
	_lamp(Vector3(6.3,2.0,3.7),"ffc98a",1.1,4.0,.1)
	# A game of chess in the sun, and two bicycles nobody has locked.
	var board := Vector3(11.8,0,4.9)
	_prop("chess_table",board,.0)
	_pillar(board,.46,.9)
	for side in [-1,1]:
		_show(_lathe([Vector2(.24,0),Vector2(.26,.06),Vector2(.17,.14),Vector2(.17,.36),Vector2(.27,.42),Vector2(.27,.46),Vector2(0,.47)],16,func(_s: int, r: int) -> Color: return Color("d9cfc0") if r > 3 else Color("bfb5a6")),board+Vector3(side*.92,0,0))
		_seat(board+Vector3(side*.92,.47,0),side*PI/2,"chess",board+Vector3(side*.92,0,.95))
		_block(board+Vector3(side*.92,.24,0),Vector3(.5,.48,.5))
	for spot: Array in [[Vector3(8.9,0,4.9),.5],[Vector3(-4.7,0,15.6),1.9]]:
		_prop("park_bicycle",spot[0],spot[1])
		_turned_block(spot[0]+Vector3.UP*.5,Vector3(.5,1.0,1.7),spot[1])
	_prop("park_figure",Vector3(-9.0,0,3.6),.9)
	_show(_lathe([Vector2(1.02,0),Vector2(1.02,.10),Vector2(.97,.14),Vector2(.97,.36),Vector2(0,.37)],32,func(_s: int, r: int) -> Color: return Color("d9cfc0") if r < 2 else Color("e8dfd2")),Vector3(-9.0,0,3.6))
	_pillar(Vector3(-9.0,0,3.6),1.0,2.0)
	for side in [-1,1]:
		_box(Vector3(side*2.4,.7,17.0),Vector3(.8,1.4,.8),"efe4d6")
		_box(Vector3(side*2.4,1.44,17.0),Vector3(.96,.12,.96),STONE)
		_block(Vector3(side*2.4,1,17.0),Vector3(.9,2,.9))
		_prop("shrub",Vector3(side*2.4,1.46,17.0),side,.55)
	_sign("ALDERWATER PARK",Vector3(0,3.32,16.96),"fff1d6",.0046).rotation.y = PI
	for side in [-1,1]:
		_rod(Vector3(side*2.4,1.4,17.0),Vector3(side*2.4,3.0,17.0),.09,"33453a")
	_box(Vector3(0,3.32,17.02),Vector3(4.5,.62,.09),"2f4a3c")
	_box(Vector3(0,3.66,17.02),Vector3(4.7,.07,.14),BRASS)
	_box(Vector3(0,2.98,17.02),Vector3(4.7,.07,.14),BRASS)


func _park_lamp(p: Vector3) -> void:
	_rod(p,p+Vector3.UP*.3,.20,"2f4a3c")
	_rod(p,p+Vector3.UP*2.7,.075,"2f4a3c")
	_rod(p+Vector3.UP*2.68,p+Vector3.UP*2.74,.30,"2f4a3c")
	_globes.append(p+Vector3.UP*2.92)
	_rod(p+Vector3.UP*3.08,p+Vector3.UP*3.14,.24,"2f4a3c")
	_pillar(p,.14,3.0)
	_lamp(p+Vector3.UP*2.75,"ffd8a4",2.0,8.0,0.0)


var _globes: Array = []


func _yard() -> void:
	# Soft mats in a frame, a bamboo screen, a post and a bag to train on.
	for x in 5:
		for z in 5:
			var edge := x in [0,4] or z in [0,4]
			_box(YARD+Vector3((x-2)*1.2,.008,(z-2)*1.2),Vector3(1.18,.03,1.18),"2f7f86" if edge else ("d9705c" if (x+z)%2 else "e08a72"))
	for side in [-1,1]:
		_box(YARD+Vector3(side*3.1,.02,0),Vector3(.12,.06,6.3),POST)
		_box(YARD+Vector3(0,.02,side*3.1),Vector3(6.3,.06,.12),POST)
	var screen := YARD+Vector3(-4.9,0,0)
	for i in 46:
		var z := -4.6+i*.2
		_rod(screen+Vector3(.03*sin(i*2.3),0,z),screen+Vector3(.03*sin(i*2.3),2.0+.14*sin(i*1.7),z),.13,["b9a468","a8935a","c7b27a"][i%3])
	for h in [.5,1.6]:
		_rod(screen+Vector3(.10,h,-4.7),screen+Vector3(.10,h,4.6),.07,POST)
	_block(screen+Vector3.UP,Vector3(.3,2.0,9.4))
	_prop("spar_dummy",YARD+Vector3(-3.9,0,-2.0),PI/2)
	_pillar(YARD+Vector3(-3.9,0,-2.0),.5,1.8)
	_prop("punch_bag",YARD+Vector3(-3.7,0,1.6),PI/2)
	_pillar(YARD+Vector3(-3.7,0,1.6),.6,2.0)
	_bench_at(YARD+Vector3(.8,0,4.3),PI)
	_bench_at(YARD+Vector3(0,0,-4.3),0.0)
	# Two paper banners and a gong.
	for side in [-1,1]:
		var p := YARD+Vector3(3.9,0,side*3.7)
		_rod(p,p+Vector3.UP*2.9,.08,POST)
		_rod(p+Vector3.UP*2.75,p+Vector3(-.62,2.75,0),.05,POST)
		_piece("box",p+Vector3(-.32,1.85,0),Vector3(.52,1.7,.02),"d9705c" if side < 0 else "2f7f86")
		_piece("box",p+Vector3(-.32,1.85,0),Vector3(.30,.30,.03),"fff1d6",Basis(Vector3.BACK,PI/4))
		_pillar(p,.12,2.8)
	var gong := YARD+Vector3(3.4,0,-4.5)
	for side in [-1,1]:
		_rod(gong+Vector3(side*.55,0,0),gong+Vector3(side*.55,1.6,0),.10,POST)
	_rod(gong+Vector3(-.75,1.6,0),gong+Vector3(.75,1.6,0),.12,POST)
	_rod(gong+Vector3(0,1.0,-.03),gong+Vector3(0,1.0,.03),.86,"c9973f")
	_rod(gong+Vector3(0,1.0,.03),gong+Vector3(0,1.0,.07),.28,"e0b45c")
	_block(gong+Vector3.UP*.8,Vector3(1.4,1.6,.3))
	_lamp(YARD+Vector3(0,3.0,0),"ffd8b0",1.7,7.5,0.0)
	_thing("gong","Strike the gong",gong+Vector3(0,0,.6),1.9)
	_thing("train","Train at the post",YARD+Vector3(-3.0,0,-1.4),1.7)


func _meadow() -> void:
	for spot: Array in [[Vector3(-1.6,0,-1.0),.3,["d9705c","fff1d6"]],[Vector3(2.7,0,.6),-.4,["2f7f86","fff1d6"]],[Vector3(-.6,0,3.2),1.2,["8f7bc4","fff1d6"]]]:
		var p: Vector3 = MEADOW+spot[0]
		var turn := Basis(Vector3.UP,spot[1])
		for x in 6:
			for z in 5:
				_piece("box",p+turn*Vector3((x-2.5)*.36,.012,(z-2.0)*.36),Vector3(.36,.024,.36),spot[2][(x+z)%2],turn)
		_prop("picnic_set",p+turn*Vector3(.45,.02,.25),spot[1]+.6,.85)
	_thing("picnic","Sit down for a picnic",MEADOW+Vector3(-1.6,0,-1.0),1.7)
	_thing("picnic_2","Sit down for a picnic",MEADOW+Vector3(2.7,0,.6),1.7)


func _dog_meadow() -> void:
	# A low fence with an open side, hurdles, a tunnel and a hut.
	var c := DOGS
	for line: Array in [[Vector3(-5.2,0,-3.6),Vector3(-5.2,0,3.4)],[Vector3(-5.2,0,-3.6),Vector3(2.4,0,-3.6)],[Vector3(-5.2,0,3.4),Vector3(1.6,0,3.4)]]:
		var a: Vector3 = c+line[0]
		var b: Vector3 = c+line[1]
		var count := roundi(a.distance_to(b)/1.6)
		for i in count+1:
			var p := a.lerp(b,float(i)/count)
			_rod(p,p+Vector3.UP*.72,.09,"efe4d6")
		for h in [.3,.6]:
			_rod(a+Vector3.UP*h,b+Vector3.UP*h,.06,"efe4d6")
		_block((a+b)*.5+Vector3.UP*.5,(b-a).abs()+Vector3(.14,1.0,.14))
	for i in 2:
		var p := c+Vector3(-3.4+i*2.2,0,-2.3)
		for side in [-1,1]:
			_rod(p+Vector3(0,0,side*.5),p+Vector3(0,.62,side*.5),.07,"fff1d6")
			_pillar(p+Vector3(0,0,side*.5),.1,.7)
		_rod(p+Vector3(0,.40,-.5),p+Vector3(0,.40,.5),.05,["d9705c","2f7f86"][i])
		_block(p+Vector3.UP*.3,Vector3(.12,.6,1.0))
	var hoop := c+Vector3(-3.2,0,2.3)
	for i in 9:
		for k in 8:
			var a := PI*k/8.0
			var b := PI*(k+1)/8.0
			_rod(hoop+Vector3((i-4)*.22,sin(a)*.42,cos(a)*.42),hoop+Vector3((i-4)*.22,sin(b)*.42,cos(b)*.42),.10,["2f7f86","fff1d6"][i%2])
	_block(hoop+Vector3.UP*.3,Vector3(2.0,.6,.95))
	_prop("sleeping_dog",c+Vector3(-4.3,0,-.4),1.2)
	_pillar(c+Vector3(-4.3,0,-.4),.35,.5)
	_dog = _one("running_dog",c+Vector3(-.6,0,.4),-1.0)
	_ball = MeshInstance3D.new()
	var round := SphereMesh.new()
	round.radius = .055
	round.height = .11
	round.radial_segments = 12
	round.rings = 6
	var felt := StandardMaterial3D.new()
	felt.albedo_color = Color("d5ff61")
	round.material = felt
	_ball.mesh = round
	_ball.position = c+Vector3(.1,.055,.7)
	add_child(_ball)
	_thing("ball","Throw the ball for Biscuit",c+Vector3(.6,0,.4),2.8)


func _swing() -> void:
	var p := SWING
	for side in [-1,1]:
		for k in [-1,1]:
			_rod(p+Vector3(side*1.5,0,k*.75),p+Vector3(side*1.35,2.7,0),.13,POST)
		_pillar(p+Vector3(side*1.45,0,0),.62,2.6)
	_rod(p+Vector3(-1.65,2.7,0),p+Vector3(1.65,2.7,0),.17,POST)
	_seat_board = _moving(p+Vector3(0,2.66,0),func() -> void:
		for i in 5:
			_box(Vector3(0,-2.14,-.22+i*.11),Vector3(1.7,.035,.10),PLANK)
		for i in 3:
			_box(Vector3(0,-1.96+i*.17,.32+i*.03),Vector3(1.7,.10,.03),PLANK)
		for side in [-1,1]:
			_rod(Vector3(side*.85,0,0),Vector3(side*.85,-2.13,-.24),.03,"d9c39a")
			_rod(Vector3(side*.85,0,0),Vector3(side*.85,-1.62,.38),.03,"d9c39a")
			_box(Vector3(side*.85,-2.13,.05),Vector3(.06,.06,.62),POST))
	var vine := []
	for i in 15:
		vine.append(p+Vector3(-1.5+i*.214,2.80,0))
		_piece("leaf",p+Vector3(-1.5+i*.214,2.76+.05*sin(i*2.0),.03*sin(i*3.0)),Vector3(.34,.22,.28),GREENS[i%3])
	_bulbs(vine,["ffe3b8"],.06,.6)
	_thing("swing","Swing for a while",p+Vector3(0,0,-1.2),2.2)


func _trees() -> void:
	var willow := Vector3(-3.2,0,-10.6)
	_prop("willow",willow,.4,.95,"b7c795")
	_pillar(willow,.42,3.0)
	for spot: Array in [["park_oak",Vector3(16.6,0,13.6),1.0],["park_oak",Vector3(5.2,0,14.6),.85],["park_oak",Vector3(-17.0,0,4.4),.9],["park_oak",Vector3(-17.4,0,-7.6),1.0],["park_oak",Vector3(-7.6,0,14.8),.9],["blossom_tree",Vector3(-7.6,0,-4.8),1.0],["blossom_tree",Vector3(-15.6,0,-15.4),1.05],["blossom_tree",Vector3(2.4,0,8.9)*Vector3(1,1,1.25),.85],["blossom_tree",Vector3(17.6,0,-.6),.95],["blossom_tree",Vector3(-7.8,0,-15.6),.95],["willow",Vector3(16.9,0,-17.0),.8]]:
		_prop(spot[0],spot[1],spot[1].x,spot[2],"c3cda2" if spot[0] == "park_oak" else ("b7c795" if spot[0] == "willow" else ""))
		_pillar(spot[1],.4*spot[2],3.0)
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < 58 and tries < 900:
		tries += 1
		var a := _rng.randf()*TAU
		var p := Vector2(sin(a),cos(a))*_rng.randf_range(24,47)
		if maxf(absf(p.x),absf(p.y)) < 22.6 or placed.any(func(q: Vector2) -> bool: return q.distance_to(p) < 4.2) or (p.y > 18 and absf(p.x) < 4.0):
			continue
		placed.append(p)
		var kind: String = ["park_oak","park_oak","blossom_tree","park_oak"][placed.size()%4]
		_prop(kind+"_far",Vector3(p.x,_height(p.x,p.y)-.2,p.y),_rng.randf()*TAU,_rng.randf_range(.75,1.2),"c3cda2" if kind == "park_oak" else "")
	for i in 60:
		var a := TAU*i/60.0
		var p := Vector2(sin(a)*24.0,cos(a)*22.0).clamp(Vector2(-21.4,-19.8),Vector2(21.4,18.9))
		if absf(p.x) < 3.2 and p.y > 10:
			continue
		_prop("shrub_far",Vector3(p.x,-.1,p.y),i*1.7,_rng.randf_range(.8,1.15))
	# Tufts and small flowers in the grass, drawn as one.
	for i in 260:
		var p := Vector2(_rng.randf_range(-19,19),_rng.randf_range(-17.5,16.8))
		if _shore(p.x,p.y) < 1.06 or Rect2(-16.4,6.4,7.4,7.4).has_point(p) or p.distance_to(Vector2(-1.6,3.4)) < 4.4 or p.distance_to(Vector2(PAVILION.x,PAVILION.z)) < 3.8 or absf(p.x+1.0) < 1.8 and p.y > 0:
			continue
		_piece("leaf",Vector3(p.x,.05,p.y),Vector3(.075,.04,.075)*_rng.randf_range(.7,1.3),["fff9eb","ffd36b","e8a3c4","c9b6f0"][i%4])
	for item: Array in [[-30,60,13,22],[-12,66,16,30],[8,62,12,25],[26,60,14,19],[44,52,12,24],[-48,50,14,20],[58,34,12,27],[-60,30,13,23]]:
		_piece("boxfar",Vector3(item[0],item[3]*.5,item[1]),Vector3(item[2],item[3],11),"f3e6da")


# ------------------------------------------------------------------ things to do
func _do_row() -> void:
	var start := Vector2(7.4,-5.0)
	var seconds := 38.0
	var line := Curve2D.new()
	var spots := [start,Vector2(9.6,-4.2),Vector2(14.4,-5.6),Vector2(16.0,-9.2),Vector2(13.4,-13.4),Vector2(8.6,-14.4),Vector2(3.6,-12.8),Vector2(1.6,-9.6),Vector2(3.8,-8.4),Vector2(6.8,-7.8),start]
	for i in spots.size():
		var before: Vector2 = spots[maxi(i-1,0)]
		var after: Vector2 = spots[mini(i+1,spots.size()-1)]
		line.add_point(spots[i],-(after-before)*.2,(after-before)*.2)
	var long := line.get_baked_length()
	var place := func(t: float) -> Transform3D:
		var u := smoothstep(0.0,1.0,t/seconds)*.35+t/seconds*.65
		var here := line.sample_baked(long*u)
		var ahead := line.sample_baked(minf(long*u+.7,long))
		var way := ahead-here if ahead.distance_to(here) > .05 else Vector2(0,1)
		return Transform3D(Basis(Vector3.UP,atan2(way.x,way.y)),Vector3(here.x,-.40+.02*sin(t*1.7),here.y))
	var sits := func(t: float, z: float, turned: bool) -> Transform3D:
		var boat: Transform3D = place.call(t)
		_boat.transform = Transform3D(boat.basis*Basis(Vector3.BACK,.015*sin(t*1.3)),boat.origin)
		return Transform3D(boat.basis*Basis(Vector3.UP,0.0 if turned else PI),boat*Vector3(0,.07,z))
	_last_stroke = -1
	ride("On the lake",seconds,func(t: float) -> Transform3D:
		_row(t*1.5,true)
		if int(t*1.5/TAU+.35) != _last_stroke:
			_last_stroke = int(t*1.5/TAU+.35)
			_sound("oar",_boat.global_position)
		return sits.call(t,-.35,true),
		func(t: float) -> Array:
			var boat: Transform3D = place.call(t)
			var a := -2.3+t*.055
			return [boat.origin+Vector3(sin(a)*4.6,1.75,cos(a)*4.6),boat.origin+Vector3.UP*.75],
		"sit",func(t: float) -> Transform3D: return sits.call(t,.62,false),func():
			_boat.transform = Transform3D(Basis(Vector3.UP,.05),Vector3(7.4,-.40,-5.0))
			_row(0.0,false))


var _last_stroke := -1
func _row(phase: float, out: bool) -> void:
	for i in _oars.size():
		var side := -1.0 if i == 0 else 1.0
		_oars[i].rotation = Vector3(0,side*(.55*sin(phase) if out else 1.35),-side*(.30+.16*cos(phase) if out else .02))


func _do_ducks() -> void:
	_duck_goal = Vector2(-.2,-7.6) if game.player.position.x < 2.0 else Vector2(game.player.position.x,game.player.position.z).move_toward(LAKE,3.0)
	_duck_time = 16.0
	_sound("cloth")
	game.player.facing = atan2(-(_duck_goal.x-game.player.position.x),-(_duck_goal.y-game.player.position.z))
	for i in 9:
		_later(.25+i*.08,func():
			var crumb := MeshInstance3D.new()
			var bit := BoxMesh.new()
			bit.size = Vector3(.045,.03,.045)
			var crust := StandardMaterial3D.new()
			crust.albedo_color = Color("e6c58d")
			bit.material = crust
			crumb.mesh = bit
			var from: Vector3 = game.player.position+Vector3.UP*1.2
			crumb.position = from
			add_child(crumb)
			var to := Vector3(_duck_goal.x+_rng.randf_range(-.8,.8),-.15,_duck_goal.y+_rng.randf_range(-.8,.8))
			var fly := create_tween()
			fly.tween_method(func(u: float): crumb.position = from.lerp(to,u)+Vector3.UP*1.1*sin(u*PI),0.0,1.0,.8)
			fly.tween_interval(7.0+_rng.randf()*4.0)
			fly.tween_callback(crumb.queue_free))
	game.play.did("ducks")


func _swim(delta: float) -> void:
	_duck_time -= delta
	for i in _duck_at.size():
		var goal: Vector2
		if _duck_time > 0.0 and _duck_goal.is_finite():
			goal = _duck_goal+Vector2(cos(i*1.05),sin(i*1.05))*(.55+.12*i)
		else:
			var a := _clock*.05*(1.0+.2*(i%3))+i*1.35
			goal = LAKE+Vector2(cos(a)*(5.8-.5*(i%3)),sin(a)*(4.2-.4*(i%2)))+Vector2(sin(_clock*.21+i),cos(_clock*.17+i*2.0))*.8
			if PIER.grow(1.1).has_point(goal):
				goal += (LAKE-goal).normalized()*1.8
		var to := goal-_duck_at[i]
		var speed := minf(to.length()*.8,1.15 if _duck_time > 0.0 else .42)
		if to.length() > .05:
			_duck_at[i] += to.normalized()*speed*delta
			_duck_way[i] = lerp_angle(_duck_way[i],atan2(to.x,to.y),1.0-exp(-3.0*delta))
		var peck := .35*maxf(0.0,sin(_clock*2.6+i*1.9)) if _duck_time > 0.0 and to.length() < .6 else 0.0
		_ducks.set_instance_transform(i,Transform3D(Basis(Vector3.UP,_duck_way[i])*Basis(Vector3.RIGHT,peck).scaled(Vector3.ONE*(.95+.08*(i%2))),Vector3(_duck_at[i].x,-.26+.012*sin(_clock*2.0+i),_duck_at[i].y)))


func _do_ball() -> void:
	if _throw >= 0.0:
		return
	_throw = 0.0
	_dog_from = _dog.position
	_throw_to = DOGS+Vector3(-3.9+_rng.randf()*2.2,.055,-1.2+_rng.randf()*2.2)
	game.player.facing = atan2(-(_throw_to.x-game.player.position.x),-(_throw_to.z-game.player.position.z))
	_sound("bark",_dog.global_position)
	game.play.did("ball")


## Out, a bark, and back with the ball in the mouth.
func _fetch(delta: float) -> void:
	_throw += delta
	var hand: Vector3 = game.player.position+Vector3.UP*1.3 if game else DOGS+Vector3(1,1.3,.4)
	if _throw < 1.0:
		_ball.position = hand.lerp(_throw_to,_throw)+Vector3.UP*1.5*sin(_throw*PI)
	var out := clampf((_throw-.35)/1.7,0,1)
	var home := clampf((_throw-2.5)/2.2,0,1)
	var back := DOGS+Vector3(-.6,0,.4)
	var to := Vector3(_throw_to.x,0,_throw_to.z)
	var at := _dog_from.lerp(to,smoothstep(0,1,out)) if home <= 0.0 else to.lerp(back,smoothstep(0,1,home))
	var way := (to-_dog_from) if home <= 0.0 else (back-to)
	if way.length() > .1:
		_dog.rotation.y = lerp_angle(_dog.rotation.y,atan2(way.x,way.z),1.0-exp(-9.0*delta))
	var running := (out > 0.0 and out < 1.0) or (home > 0.0 and home < 1.0)
	_dog.position = at+Vector3.UP*(.10*absf(sin(_throw*11.0)) if running else 0.0)
	_dog.rotation.x = .12*sin(_throw*11.0) if running else 0.0
	if _throw > 2.2:
		_ball.position = _dog.position+_dog.basis*Vector3(0,.42,.47)
	if _throw > 5.0:
		_throw = -1.0
		_ball.position = back+Vector3(.25,.055,.5)
		_dog.rotation.x = 0.0
		_sound("bark",_dog.global_position)


func _do_swing() -> void:
	_push = 1.0
	var at := func(_t: float, x: float) -> Transform3D:
		return Transform3D(Basis(_seat_board.basis),_seat_board.transform*Vector3(x,-2.115-.409,.0))
	ride("On the swing",30.0,func(t: float) -> Transform3D: return at.call(t,-.38),func(t: float) -> Array:
		var a := PI+.75*sin(t*.12+.3)
		return [SWING+Vector3(sin(a)*3.6,1.55,cos(a)*3.6),SWING+Vector3(0,1.0,0)],"sit",func(t: float) -> Transform3D: return at.call(t,.38))


func _do_picnic() -> void:
	_sit_on_grass(MEADOW+Vector3(-1.9,0,-1.25),.3)

func _do_picnic_2() -> void:
	_sit_on_grass(MEADOW+Vector3(2.45,0,.35),-.4)

func _sit_on_grass(p: Vector3, yaw: float) -> void:
	game.player.position = p
	game.player.velocity = Vector3.ZERO
	game.player.facing = yaw+PI*.85
	if "sit_ground" in preload("res://actor/emotes.gd").available(game.avatar.get_model()):
		game.action = "sit_ground"
		game.wave_time = INF
	game.sheet.flash("Walk to get up")
	game.play.did("picnic")


func _do_gong() -> void:
	_sound("bell",YARD+Vector3(3.4,1.0,-4.5))
	if game and is_instance_valid(game.locals.residents):
		for one in game.locals.residents.people:
			if one.global_position.distance_to(YARD) < 9.0 and one.state == "stay" and not one.busy:
				one.gesture("bow")


func _do_train() -> void:
	# A set of guards and bows in front of the post; the camera walks around it.
	var stand := YARD+Vector3(-3.0,0,-2.0)
	ride("At the post",12.0,func(t: float) -> Transform3D:
		var phase := int(t/3.0)
		game.action = ["bow","stance","stretch","thumbs_up"][mini(phase,3)]
		game.wave_time = INF
		return Transform3D(Basis(Vector3.UP,PI/2),stand),
		func(t: float) -> Array:
			var a := .4+t*.10
			return [stand+Vector3(cos(a)*3.0,1.35,sin(a)*3.0),stand+Vector3(-.3,1.0,0)],"bow",Callable(),Callable(),"Stop")


func _do_lanterns() -> void:
	game.play.did("lanterns")
	_sound("cloth")
	for i in 14:
		_later(i*.32,func():
			var lamp := MeshInstance3D.new()
			lamp.mesh = _lantern_mesh()
			var at := PAVILION+Vector3(_rng.randf_range(-3.4,3.4),.6,_rng.randf_range(2.6,5.0))
			lamp.position = at
			add_child(lamp)
			var rise := create_tween()
			var drift := Vector3(_rng.randf_range(2.0,9.0),_rng.randf_range(11.0,19.0),_rng.randf_range(-9.0,-2.0))
			rise.tween_property(lamp,"position",at+drift,17.0+_rng.randf()*5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			rise.parallel().tween_property(lamp,"rotation:y",2.0,18.0)
			rise.tween_property(lamp,"scale",Vector3.ONE*.01,1.5)
			rise.tween_callback(lamp.queue_free))


static var _paper_lantern: ArrayMesh
func _lantern_mesh() -> ArrayMesh:
	if not _paper_lantern:
		_paper_lantern = _lathe([Vector2(.15,0),Vector2(.21,.12),Vector2(.23,.30),Vector2(.17,.46),Vector2(0,.50)],10,func(_s: int, r: int) -> Color: return [Color("ffb45c"),Color("ffc67a"),Color("ffd9a0"),Color("ffe6c0")][r])
		var mat := _paper_lantern.surface_get_material(0) as StandardMaterial3D
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _paper_lantern


func _process(delta: float) -> void:
	super(delta)
	_swim(delta)
	if _throw >= 0.0:
		_fetch(delta)
	elif _dog:
		_dog.rotation.z = .03*sin(_clock*9.0)*maxf(0.0,sin(_clock*.6))
	var on_it: bool = _trip.get("title","") == "On the swing"
	_push = move_toward(_push,1.0 if on_it else .08,delta*.35)
	if _seat_board:
		_seat_board.rotation.x = .30*_push*sin(_clock*2.05)


func hangouts() -> Array:
	return _spots([[-11.0,-9.6,.6,"idle","garden"],[-12.8,-9.7,-.4,"idle","garden"],[-1.7,-4.6,-1.3,"idle","view"],[-2.2,-8.0,-1.5,"idle","view"],[5.0,-6.0,.2,"idle","pier"],[5.4,-3.4,-1.2,"idle","pier"],
		[-11.4,9.4,1.4,"idle","walk"],[-13.8,10.8,-1.6,"idle","walk"],[7.8,8.4,-2.4,"idle","garden"],[13.8,9.4,1.2,"idle","garden"],[-10.6,-1.0,1.4,"idle","walk"],[-11.6,1.2,1.9,"idle","walk"],
		[2.4,1.6,-.6,"idle","plaza"],[-4.8,1.0,.6,"idle","plaza"],[5.4,3.2,2.9,"idle","terrace"],[-.8,14.6,.2,"dance","plaza"],[13.0,2.6,-1.2,"idle","walk"]])+_seat_hangouts()
