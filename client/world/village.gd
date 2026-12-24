extends "res://world/place.gd"
## Tannfell: a village in the snow, high over a valley. A square with a tall tree and
## the New Year clock, a frozen lake, warm springs, a fire and a lookout to the north.
const TIMBER := "854d33"
const BOARD := "a87859"
const SNOW := "f4f8ff"
const PINE := "2f5a3c"
const ANCHORS := {"stage":Vector3(0,0,-13.6), "countdown":Vector3(0,0,-9.5), "ice":Vector3(12.4,0,-3), "race_start":Vector3(12.4,0,3.2),
	"spar":Vector3(-3.4,0,7.6), "photo":Vector3(-1.6,0,-1.8), "fish":Vector3(16.2,0,1.0),
	"date_1":Vector3(13.6,0,-15.6), "date_2":Vector3(7.8,0,8.7), "date_3":Vector3(-7.6,0,10.6)}
const LAKE := Vector2(12.4,-3)
const LAKE_SIZE := Vector2(6.2,7.6)
const FIRE := Vector3(-8.2,0,11.6)
const SPRING := Vector3(9.4,0,12.0)
const TOWER := Vector3(6.6,0,-16.4)
var skating := false
var _count := -1.0            # seconds left in a countdown that was started by hand
var _said := 99
var _digits: Label3D
var _words: Label3D
var _blades: Array[Node3D] = []
var _lean := 0.0
var _stroke := 0.0
var _flames: Array[Node3D] = []
var _blaze := 0.0
var _sled: Node3D


func _ready() -> void:
	_begin(1231)
	water.hide()
	env.fog_enabled = true
	env.fog_density = .004
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	_land()
	_square()
	_stage()
	_lake()
	_houses()
	_hearth()
	_springs()
	_lookout()
	_run()
	_far_away()
	_woods()
	_snowfall()
	_finish()


func set_hour(value: float) -> void:
	super(value)
	# Snow throws the light back: softer shadows, and never quite dark.
	env.ambient_light_energy = env.ambient_light_energy*.86
	sun.light_energy *= .76
	fill.light_energy *= .8
	env.ambient_light_color = env.ambient_light_color.lerp(Color("bcd0ff"),.35)


static func _height(x: float, z: float) -> float:
	var out := maxf(absf(x)-20.5,maxf(z-18.0,-18.6-z))
	if out <= 0.0:
		return 0.0
	var lumps := .5*sin(x*.31+z*.17)+.4*sin(z*.43-x*.22+2.0)
	var hill := smoothstep(0.0,16.0,out)*(6.0+lumps*1.6)+smoothstep(14.0,40.0,out)*9.0
	# To the north the ground falls away into the valley.
	var valley := smoothstep(.15,.75,-z/maxf(1.0,Vector2(x,z).length()))
	return lerpf(hill,-smoothstep(0.0,30.0,out)*15.0+lumps*.4*smoothstep(0.0,6.0,out),valley)


func _land() -> void:
	_block(Vector3(0,-.5,-.5),Vector3(42,1,38))
	_paper(Rect2(-26,-26,52,52))
	# Paths where everybody walks: trodden snow with the paving showing through.
	_blot(0,Vector2(-.6,-4.2),Vector2(6.6,5.0),1.4)
	_trail(0,[Vector2(0,17),Vector2(0,9),Vector2(-.4,2),Vector2(0,-4),Vector2(0,-11)],2.6)
	_trail(0,[Vector2(-10,-8.6),Vector2(-5,-6)],2.2)
	_trail(0,[Vector2(-10,5),Vector2(-4,3),Vector2(0,1)],1.9)
	_trail(0,[Vector2(4,-3),Vector2(6.2,-3)],2.2)
	_trail(0,[Vector2(3,-10),Vector2(8,-12.6),Vector2(13,-14)],1.9)
	_trail(0,[Vector2(0,10),Vector2(-4.5,11),Vector2(-6.4,11.4)],1.7)
	_trail(0,[Vector2(0,9),Vector2(4,10.4),Vector2(6.6,11.4)],1.7)
	_blot(0,Vector2(FIRE.x,FIRE.z),Vector2(3.0,3.0),1.2)
	# Blue shade around the lake and under the eaves.
	_blot(2,LAKE,LAKE_SIZE+Vector2(1.0,1.0),1.2)
	_blot(2,Vector2(SPRING.x,SPRING.z),Vector2(3.6,2.9),1.4)
	_blot(2,Vector2(-13.8,-9),Vector2(5,6.4),1.0,4.0)
	_blot(2,Vector2(-14,5),Vector2(5,5),1.0,4.0)
	_lay_ground({"base":["snow",4.6,"d3dcea"], "first":["paving",3.4,"b9bfcc"], "second":["snow",2.0,"a9bbdc"], "third":"b0c0de", "sparkle":.9, "worn":.85},64.0,_height)
	_bound([Vector2(-20,-18.2),Vector2(20,-18.2),Vector2(20,17.6),Vector2(-20,17.6)],true)
	_range(92,46,17,{"low":"5f7382","high":"fbfcff","rock":"6d7386","line":.20,"haze":.30})
	_range(74,17,5,{"low":"33525a","high":"eef4ff","rock":"3d5a5c","line":.62,"haze":.16,"cragged":.6},[0.0,1.6])


func _square() -> void:
	var tree := Vector3(-4.8,0,-5.4)
	_prop("town_tree",tree)
	_pillar(tree,1.25,4.0)
	_lamp(tree+Vector3(1.6,2.2,2.0),"ffcf8a",1.6,8.0,.15)
	_prop("gift_pile",tree+Vector3(1.75,0,.9),.4)
	_pillar(tree+Vector3(1.75,0,.9),.55,1.2)
	for spot: Array in [[Vector3(-2.5,0,2.4),PI/2],[Vector3(2.4,0,.4),-PI/2],[Vector3(-2.4,0,8.4),PI/2],[Vector3(2.4,0,-7.4),-PI/2],[Vector3(5.6,0,-6.8),PI/2],[Vector3(5.6,0,8.0),0.0],[Vector3(-9.0,0,-3.4),PI/2],[Vector3(9.6,0,-12.4),0.0]]:
		_prop("village_lamp",spot[0],spot[1])
		_pillar(spot[0],.14,3.0)
	for p: Vector3 in [Vector3(-2.5,2.5,2.4),Vector3(2.4,2.5,-7.4),Vector3(5.6,2.5,-6.8),Vector3(5.6,2.5,8.0)]:
		_lamp(p,"ffd096",1.25,6.0,0.0)
	_string_lights(Vector3(-2.5,3.0,2.4),Vector3(2.4,3.0,.4),.5,14)
	_string_lights(Vector3(2.4,3.0,.4),Vector3(-3.6,4.4,-4.6),.5,18)
	_string_lights(Vector3(2.4,3.0,-7.4),Vector3(-3.6,4.4,-6.0),.5,18)
	_prop("snowman",Vector3(4.0,0,-9.0),.5)
	_pillar(Vector3(4.0,0,-9.0),.5,1.6)
	_prop("light_deer",Vector3(-3.4,0,-10.6),.5)
	_prop("light_deer",Vector3(-4.9,0,-9.7),1.1,.72)
	_pillar(Vector3(-3.4,0,-10.6),.55,1.8)
	_pillar(Vector3(-4.9,0,-9.7),.45,1.4)
	# Two huts with sweets, cocoa and wool.
	for hut: Array in [[Vector3(-9.6,0,-.9),PI/2],[Vector3(3.9,0,14.4),PI]]:
		_prop("winter_stall",hut[0],hut[1])
		_turned_block(hut[0]+Vector3.UP*1.3,Vector3(2.7,2.6,2.0),hut[1])
		_lamp(hut[0]+Basis(Vector3.UP,hut[1])*Vector3(0,1.9,1.3),"ffbf78",1.3,4.2,.1)
	_prop("firewood",Vector3(-9.9,0,2.0),PI/2)
	_turned_block(Vector3(-9.9,.6,2.0),Vector3(1.7,1.2,.7),PI/2)


func _stage() -> void:
	# Boards at ground level, so that everybody can walk on from any side.
	for i in 21:
		_box(Vector3(-3.6+i*.36,.004,-13.7),Vector3(.35,.03,3.9),BOARD if i%4 else TIMBER)
	for x in [-3.85,3.85]:
		_box(Vector3(x,.01,-13.7),Vector3(.12,.05,4.0),TIMBER)
	_bulbs(range(24).map(func(i: int) -> Vector3: return Vector3(-3.7+i*.322,.06,-11.72)),[GLOW],.08,1.5)
	for side in [-1,1]:
		var post := Vector3(side*3.7,0,-15.5)
		_box(post+Vector3.UP*2.0,Vector3(.26,4.0,.26),TIMBER)
		_box(post+Vector3.UP*4.08,Vector3(.42,.16,.42),SNOW)
		_block(post+Vector3.UP*1.5,Vector3(.34,3.0,.34))
		_rod(post+Vector3(0,2.6,.05),post+Vector3(-side*1.1,3.75,.05),.12,TIMBER)
		_prop("club_speaker",Vector3(side*4.6,0,-14.9),-side*.35,.8)
		_block(Vector3(side*4.6,.8,-14.9),Vector3(.6,1.6,.6))
	_box(Vector3(0,3.62,-15.5),Vector3(7.7,.26,.26),TIMBER)
	# The clock of the year.
	_box(Vector3(0,2.45,-15.55),Vector3(6.4,1.75,.16),"30243f")
	_box(Vector3(0,3.36,-15.55),Vector3(6.6,.10,.26),"c08158")
	_box(Vector3(0,1.55,-15.55),Vector3(6.6,.10,.26),"c08158")
	_box(Vector3(0,3.80,-15.5),Vector3(7.9,.14,.40),SNOW)
	_block(Vector3(0,1.8,-15.6),Vector3(6.0,3.6,.3))
	var row := []
	for i in 31:
		for y in [3.36,1.55]:
			row.append(Vector3(-3.15+i*.21,y,-15.38))
	_bulbs(row,["ffd59a","ff9e74"],.075,3.0)
	_words = _sign("NEW YEAR IN",Vector3(0,3.02,-15.45),"ffcf66",.0042)
	_digits = _sign("",Vector3(0,2.24,-15.45),"fff9eb",.0085)
	_lamp(Vector3(0,3.0,-13.0),"ffd7a0",1.7,7.0,.15)
	for side in [-1,1]:
		_string_lights(Vector3(side*3.7,3.9,-15.4),Vector3(side*2.4,3.0,-7.4),.5,16)
	_prop("clock_tower",TOWER,-.35)
	_turned_block(TOWER+Vector3.UP*3,Vector3(2.7,6,2.7),-.35)
	_thing("countdown","Start the countdown",Vector3(0,0,-11.2),4.4)
	_thing("bell","Ring the tower bell",TOWER+Vector3(-.7,0,2.0),2.0)


func _lake() -> void:
	var ice := ShaderMaterial.new()
	ice.shader = preload("res://world/ice.gdshader")
	_skies.append(ice)
	var shore := oval(LAKE,LAKE_SIZE,.035,56)
	_patch(shore,.012,ice)
	# A bank of swept snow around it, open where the path arrives.
	for i in 74:
		var a := TAU*i/74.0
		if absf(angle_difference(a,PI)) < .34:
			continue
		var k := 1.035+.035*(sin(a*3.0+1.0)*.5+sin(a*5.0+LAKE.x)*.3+sin(a*2.0+LAKE.y)*.4)
		var p := Vector3(LAKE.x+cos(a)*LAKE_SIZE.x*k,.02,LAKE.y+sin(a)*LAKE_SIZE.y*k)
		_piece("leaf",p,Vector3(1.0,.34,.7)*_rng.randf_range(.75,1.25),SNOW,Basis(Vector3.UP,-a+PI/2+_rng.randf_range(-.3,.3)))
	_bench_at(Vector3(5.2,0,-.4),-PI/2)
	_bench_at(Vector3(5.2,0,-5.6),-PI/2)
	# A frame with skates and sleds, and a hole for fishing with its bucket.
	var rack := Vector3(6.0,0,2.4)
	for x in [-.8,.8]:
		_rod(rack+Vector3(x,0,0),rack+Vector3(x,1.35,0),.09,TIMBER)
	for y in [.55,1.25]:
		_rod(rack+Vector3(-.95,y,0),rack+Vector3(.95,y,0),.06,TIMBER)
	_piece("leaf",rack+Vector3(0,1.34,0),Vector3(2.0,.12,.16),SNOW)
	for i in 5:
		_skate(rack+Vector3(-.62+i*.31,.92,.06),["fff9eb","c0504a","2c7f86"][i%3])
	_block(rack+Vector3.UP*.7,Vector3(2.0,1.4,.3))
	var hole := Vector3(16.2,0,1.0)
	_patch(oval(Vector2(hole.x,hole.z),Vector2(.42,.38),.08,20),.02,_dark_water())
	for i in 11:
		var a := TAU*i/11.0
		_piece("leaf",hole+Vector3(cos(a)*.50,.02,sin(a)*.46),Vector3(.30,.16,.22),"dcecff",Basis(Vector3.UP,-a))
	_pillar(hole,.5,.6)
	_rod(hole+Vector3(.85,0,.2),hole+Vector3(.85,.34,.2),.32,"6b7684")
	_rod(hole+Vector3(.85,.34,.2),hole+Vector3(.85,.36,.2),.35,"9aa7b5")
	_pillar(hole+Vector3(.85,0,.2),.2,.5)


func _dark_water() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("10384a")
	mat.roughness = .05
	return mat


## A pair of skates hung up by the laces.
func _skate(p: Vector3, tint: String) -> void:
	for side in [-1,1]:
		var at := p+Vector3(side*.055,-.02*side,0)
		_piece("box",at,Vector3(.075,.17,.10),tint)
		_piece("box",at+Vector3(0,-.10,.045),Vector3(.075,.07,.20),tint)
		_piece("box",at+Vector3(0,-.155,.045),Vector3(.014,.035,.25),"b9c4d2")
	_rod(p+Vector3(0,.08,0),p+Vector3(0,.33,0),.014,"fff9eb")


func _bench_at(p: Vector3, yaw: float) -> void:
	_prop("snow_bench",p,yaw)
	_bench_seats(p,yaw,Vector2(1.7,.68),.468)


func _houses() -> void:
	for house: Array in [["chalet_b",Vector3(-14.6,0,-9.2),PI/2,1.0,Vector3(9.4,5,6.6)],["chalet_a",Vector3(-14.8,0,5.4),PI/2,.95,Vector3(6.6,6,6.4)]]:
		_prop(house[0],house[1],house[2],house[3])
		_turned_block(house[1]+Vector3.UP*2.5,house[4],house[2])
	# Neighbours up the slope, out of reach.
	for house: Array in [["chalet_a",Vector3(-27,0,-4),1.9,1.0],["chalet_b",Vector3(-25,0,17),2.2,.95],["chalet_a",Vector3(-7,0,25),PI-.1,1.0],["chalet_b",Vector3(19,0,26),PI+.35,.9],["chalet_a",Vector3(28,0,9),-1.8,.95],["chalet_a",Vector3(27,0,-9),-1.4,.85]]:
		_prop(house[0],house[1]+Vector3.UP*(_height(house[1].x,house[1].z)-1.15),house[2],house[3])
	for p: Vector3 in [Vector3(-9.6,2.4,-9.2),Vector3(-10.2,2.4,5.4)]:
		_lamp(p,"ffb968",1.5,5.5,.1)
	_vapour(Vector3(-15.5,7.4,3.4),Vector3(.12,.1,.12),1.5,12,Color(.86,.89,.96,.34),.8,6.0)
	_vapour(Vector3(-26,_height(-26,-4)+7.6,-4),Vector3(.12,.1,.12),1.6,12,Color(.86,.89,.96,.3),.8,6.0)


func _hearth() -> void:
	_fire(FIRE)
	for flame in get_children().slice(-4,-1):
		_flames.append(flame)
	_bench_at(FIRE+Vector3(0,0,-2.3),0.0)
	_bench_at(FIRE+Vector3(.2,0,2.3),PI)
	var sled := FIRE+Vector3(-3.0,0,0)
	_prop("sleigh",sled,PI/2)
	_turned_block(sled+Vector3.UP*.6,Vector3(1.35,1.2,2.2),PI/2)
	for i in [-1,1]:
		_seat(sled+Vector3(-.10,.56,i*.27),-PI/2,"sleigh",sled+Vector3(1.35,0,i*.45))
	_prop("firewood",FIRE+Vector3(-.2,0,4.2),PI,.9)
	_turned_block(FIRE+Vector3(-.2,.5,4.2),Vector3(1.5,1.0,.7),PI)
	_husky = _one("husky",FIRE+Vector3(2.5,0,1.5),-2.2)
	_pillar(_husky.position,.32,.9)
	_thing("husky","Pet the sled dog",_husky.position,1.7)
	# A table laid for whoever comes in from the cold.
	var table := Vector3(-6.4,0,7.0)
	_prop("winter_table",table,0.0)
	_block(table+Vector3.UP*.45,Vector3(1.9,.9,.9))
	for side in [-1,1]:
		var bench := table+Vector3(0,0,side*1.05)
		_prop("snow_bench",bench,0.0 if side < 0 else PI)
		_block(bench+Vector3.UP*.45,Vector3(1.7,.9,.68))
		for i in [-1,1]:   # one gets in from the ends, the table is in front
			_seat(bench+Vector3(i*.43,.468,0),PI if side < 0 else 0.0,"bench",bench+Vector3(i*1.4,0,0))
	_lamp(table+Vector3(0,1.7,0),"ffc27a",1.2,4.5,.1)
	_thing("log","Put a log on the fire",FIRE,2.0)


func _springs() -> void:
	# A stone basin with a wooden edge: shoes off, feet in, coat on.
	var pond := ShaderMaterial.new()
	pond.shader = preload("res://world/pond.gdshader")
	pond.set_shader_parameter("shallow",Color("66c9c4"))
	pond.set_shader_parameter("deep",Color("1f7f8c"))
	pond.set_shader_parameter("calm",.6)
	_skies.append(pond)
	var c := Vector2(SPRING.x,SPRING.z)
	_patch(oval(c,Vector2(2.35,1.65),0.0,40),.17,pond)
	for i in 30:
		var a := TAU*i/30.0
		var p := SPRING+Vector3(cos(a)*2.55,.10,sin(a)*1.85)
		_piece("leaf",p,Vector3(.62,.46,.52)*_rng.randf_range(.8,1.15),["8d8a90","9d9691","7d7f8a"][i%3],Basis(Vector3.UP,_rng.randf()*3.0))
		if i%2 == 0:
			_piece("leaf",p+Vector3(cos(a)*.10,.20,sin(a)*.10),Vector3(.44,.12,.36),SNOW)
	for i in 3:
		var x := -1.15+i*1.15
		var p := SPRING+Vector3(x,0,-2.1+absf(x)*.12)
		_box(p+Vector3(0,.40,0),Vector3(1.05,.09,.52),BOARD)
		for side in [-1,1]:
			_box(p+Vector3(side*.40,.18,0),Vector3(.12,.36,.40),TIMBER)
		_seat(p+Vector3(0,.455,-.02),PI,"spring",p+Vector3(0,0,-.85))
		_block(p+Vector3(0,.24,0),Vector3(1.05,.48,.5))
	for i in 2:
		var p := SPRING+Vector3(-.65+i*1.3,0,2.15)
		_box(p+Vector3(0,.40,0),Vector3(1.05,.09,.52),BOARD)
		for side in [-1,1]:
			_box(p+Vector3(side*.40,.18,0),Vector3(.12,.36,.40),TIMBER)
		_seat(p+Vector3(0,.455,.02),0.0,"spring",p+Vector3(0,0,.85))
		_block(p+Vector3(0,.24,0),Vector3(1.05,.48,.5))
	var hull := _solid
	_pillar(SPRING,1.7,1.0)
	_pillar(SPRING+Vector3(-1.2,0,0),1.45,1.0)
	_pillar(SPRING+Vector3(1.2,0,0),1.45,1.0)
	assert(hull)
	for spot: Array in [[Vector3(3.3,-.1,.4),1.0,1.5],[Vector3(-3.2,-.1,.9),2.4,1.25],[Vector3(2.6,-.1,2.1),4.0,1.2]]:
		_prop("beach_rocks",SPRING+spot[0],spot[1],spot[2],"c9d2e4")
		_pillar(SPRING+spot[0]*Vector3(1,0,1),.75*spot[2]*.8,1.0)
	_vapour(SPRING+Vector3.UP*.25,Vector3(1.8,.05,1.2),1.5,26,Color(.94,.97,1.0,.26),.42,4.5)
	_prop("lantern",SPRING+Vector3(-2.2,0,-2.1),.4)
	_prop("lantern",SPRING+Vector3(2.2,0,-2.1),.4)
	_lamp(SPRING+Vector3(0,1.5,0),"ffd2a0",1.4,5.5,.05)


func _lookout() -> void:
	var c := Vector3(14.4,0,-15.4)
	for i in 14:
		_box(c+Vector3(0,.004,-2.3+i*.36),Vector3(6.4,.03,.35),BOARD if i%4 else TIMBER)
	_rail(c+Vector3(-3.2,0,-2.5),c+Vector3(3.2,0,-2.5),5)
	_rail(c+Vector3(3.2,0,-2.5),c+Vector3(3.2,0,2.4),4)
	for x in [-3.2,0.0,3.2]:
		_piece("leaf",c+Vector3(x,1.07,-2.5),Vector3(.24,.12,.24),SNOW)
	_prop("telescope",c+Vector3(1.5,0,-1.5),PI)
	_pillar(c+Vector3(1.5,0,-1.5),.35,1.5)
	_bench_at(c+Vector3(-1.2,0,-.2),PI)
	_prop("lantern",c+Vector3(2.7,0,1.9),.3)
	_prop("lantern",c+Vector3(-2.8,0,-2.0),.3)
	_lamp(c+Vector3(.4,2.2,-.4),"ffcf94",1.1,5.0,0.0)
	_thing("telescope","Look through the telescope",c+Vector3(1.5,0,-.8),1.9)


## The sled run: down the slope in the south-east, and home between the firs.
const RUN := [Vector2(30,30),Vector2(27,33.5),Vector2(21,34),Vector2(15,31.5),Vector2(10.5,30),Vector2(6.4,27.5),Vector2(6.0,23.5),Vector2(8.4,20.6),Vector2(7.2,17.0),Vector2(2.2,16.2)]
var _course := Curve3D.new()

func _run() -> void:
	for i in RUN.size():
		var p: Vector2 = RUN[i]
		var before: Vector2 = RUN[maxi(i-1,0)]
		var after: Vector2 = RUN[mini(i+1,RUN.size()-1)]
		var way := (after-before)*.22
		var rise := func(q: Vector2) -> Vector3: return Vector3(q.x,_height(q.x,q.y)+.10,q.y)
		var here: Vector3 = rise.call(p)
		_course.add_point(here,rise.call(p-way)-here,rise.call(p+way)-here)
	var length := _course.get_baked_length()
	# Two grooves in the snow and small red flags show the way.
	for i in int(length/.7):
		var t := _course.sample_baked_with_rotation(i*.7)
		for side in [-1,1]:
			_piece("box",t.origin+t.basis.x*side*.24-Vector3.UP*.06,Vector3(.09,.05,.74),"b9cbea",t.basis)
		if i%6 == 0:
			var foot := t.origin+t.basis.x*(1.1 if i%12 else -1.1)-Vector3.UP*.3
			_rod(foot,foot+Vector3.UP*1.1,.03,"fff9eb")
			_piece("box",foot+Vector3(.12,.98,0),Vector3(.24,.16,.02),"e0483f")
	_sled = _one("sled",Vector3(2.4,0,15.4),PI/2+.3)
	_pillar(Vector3(2.4,0,15.4),.5,.6)
	_thing("sled","Ride the sled run",Vector3(1.4,0,14.8),2.2)


## What the telescope finds: a hut on the far slope with its lamps on, and the city by
## the bay, small and glittering at the end of the valley.
const HUT := Vector3(-27,-7.4,-46)

func _far_away() -> void:
	_prop("chalet_b",HUT,.5,.8)
	_lamp(HUT+Vector3(1.0,2.4,3.6),"ffb968",2.4,9.0,.1)
	_vapour(HUT+Vector3(-3.0,6.4,.6),Vector3(.1,.1,.1),1.3,10,Color(.86,.89,.96,.3),.8,6.0)
	for i in 30:
		var x := lerpf(-26,30,i/29.0)+_rng.randf_range(-1,1)
		var high := (5.0+9.0*exp(-pow((x-6)/14.0,2.0)))*_rng.randf_range(.6,1.15)
		_piece("boxfar",Vector3(x*.8,-14.8+high*.5,-62-_rng.randf()*6.0),Vector3(_rng.randf_range(1.6,3.0),high,2.0),["fff4ea","e9dfe0","d8d8e2"][i%3])
	_box(Vector3(0,-14.9,-60),Vector3(90,.3,16),"5d7893")


func _woods() -> void:
	var placed: Array[Vector2] = []
	var tries := 0
	while placed.size() < 74 and tries < 900:
		tries += 1
		var a := _rng.randf()*TAU
		var r := _rng.randf_range(23,50)
		var p := Vector2(sin(a),cos(a))*r
		if maxf(absf(p.x),absf(p.y)) < 21.6 or (p.y < -10 and absf(p.x) < 17):
			continue
		if placed.any(func(q: Vector2) -> bool: return q.distance_to(p) < 3.0):
			continue
		if [Vector2(-27,-4),Vector2(-25,17),Vector2(-7,25),Vector2(19,26),Vector2(28,9),Vector2(27,-9)].any(func(q: Vector2) -> bool: return q.distance_to(p) < 6.8):
			continue
		if _course.get_closest_point(Vector3(p.x,_height(p.x,p.y),p.y)).distance_to(Vector3(p.x,_height(p.x,p.y),p.y)) < 2.6:
			continue
		placed.append(p)
		_prop("snow_fir",Vector3(p.x,_height(p.x,p.y)-.25,p.y),_rng.randf()*TAU,_rng.randf_range(.8,1.45))
	for p: Vector3 in [Vector3(-18.6,0,-1.6),Vector3(-18.4,0,11.4),Vector3(-17.6,0,16.0),Vector3(-13.0,0,16.4),Vector3(16.8,0,15.8),Vector3(18.6,0,10.4),Vector3(18.6,0,-11.4),Vector3(-7.4,0,-15.6),Vector3(-10.8,0,-16.8),Vector3(-17.4,0,-16.6),Vector3(14.2,0,7.4)]:
		_prop("snow_fir",p-Vector3.UP*.12,p.x,_rng.randf_range(.55,.85))
		_pillar(p,.8,3.0)
	# A fence with snow on it along the edge, and drifts against it.
	for line: Array in [[Vector3(-19.4,0,-17.2),Vector3(-19.4,0,-14.4)],[Vector3(-19.4,0,-3.6),Vector3(-19.4,0,1.4)],[Vector3(-19.4,0,9.4),Vector3(-19.4,0,17.0)],[Vector3(-19.4,0,17.0),Vector3(-.6,0,17.0)],[Vector3(9.4,0,17.0),Vector3(19.4,0,17.0)],[Vector3(19.4,0,17.0),Vector3(19.4,0,-12.4)],[Vector3(-19.4,0,-17.4),Vector3(-4.6,0,-17.4)],[Vector3(8.8,0,-17.6),Vector3(11.0,0,-17.6)]]:
		var a: Vector3 = line[0]
		var b: Vector3 = line[1]
		var count := maxi(1,roundi(a.distance_to(b)/2.1))
		for i in count+1:
			var p := a.lerp(b,float(i)/count)
			_rod(p,p+Vector3.UP*.95,.13,TIMBER)
			_piece("leaf",p+Vector3.UP*.96,Vector3(.24,.16,.24),SNOW)
			if i%2:
				_piece("leaf",p-Vector3.UP*.05,Vector3(2.0,_rng.randf_range(.3,.6),.9),SNOW,Basis(Vector3.UP,atan2(b.x-a.x,b.z-a.z)+PI/2))
		for h in [.42,.76]:
			_rod(a+Vector3.UP*h,b+Vector3.UP*h,.07,TIMBER)


# ------------------------------------------------------------------ things to do
func on_ice(p: Vector3) -> bool:
	return ((Vector2(p.x,p.z)-LAKE)/LAKE_SIZE).length() < .98


func offers(at: Vector3) -> Array:
	if skating:
		return [["do:skates","Take the skates off"]]
	var list := super(at)
	if on_ice(at) or Vector2(at.x-6.3,at.z+3.0).length() < 2.0 or Vector2(at.x-6.0,at.z-3.2).length() < 1.6:
		list.push_front(["do:skates","Put skates on"])
	return list.slice(0,2)


func _open(id: String) -> bool:
	return _count < 0.0 if id == "countdown" else true


func _do_skates() -> void:
	skating = not skating
	_sound("cloth")
	if skating and not on_ice(game.player.position):
		game.player.position = Vector3(8.2,0,-3)
		game.player.facing = -PI/2
	game.sheet.flash("Push the stick and glide. Big turns look best." if skating else "Back in your boots")
	stride = .40 if skating else 1.0
	game.player.grip = .11 if skating else 1.0
	for blade in _blades:
		if is_instance_valid(blade):
			blade.queue_free()
	_blades.clear()
	if not skating:
		game.avatar.position = Vector3.ZERO
		return
	var bones: Skeleton3D = null
	for one: Skeleton3D in game.avatar.find_children("*","Skeleton3D",true,false):
		if one.is_visible_in_tree():
			bones = one
	if not bones:
		return
	# The figure one builds from parts has no feet of its own, only shins.
	for part: String in ["foot","knee"]:
		for i in bones.get_bone_count():
			if bones.get_bone_name(i).to_lower().contains(part) and _blades.size() < 2:
				_blades.append(_blade(bones,i))


## A steel runner under one foot, level with the ground whatever the bone looks like.
func _blade(bones: Skeleton3D, bone: int) -> Node3D:
	var hold := BoneAttachment3D.new()
	bones.add_child(hold)
	hold.bone_idx = bone
	var runner := MeshInstance3D.new()
	var steel := BoxMesh.new()
	steel.size = Vector3(.012,.045,.27)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("cfd9e6")
	mat.metallic = .8
	mat.roughness = .25
	steel.material = mat
	runner.mesh = steel
	hold.add_child(runner)
	var rest := bones.global_transform*bones.get_bone_global_rest(bone)
	var ground := Transform3D(Basis(Vector3.UP,game.avatar.global_rotation.y),Vector3(rest.origin.x,game.avatar.global_position.y-.022,rest.origin.z)-Basis(Vector3.UP,game.avatar.global_rotation.y).z*.055)
	runner.transform = rest.affine_inverse()*ground
	return hold


func _do_countdown() -> void:
	_count = 10.99
	_said = 11
	game.sheet.flash("Ten seconds...")
	for one in _crowd():
		if one.grounded():
			one.look_to = Vector3(0,0,-15)


func _crowd() -> Array:
	return game.locals.residents.people if game and is_instance_valid(game.locals.residents) else []


func _do_bell() -> void:
	_sound("bell",TOWER+Vector3.UP*4)
	for one in _crowd():
		if one.global_position.distance_to(TOWER) < 14.0 and one.state == "stay" and not one.busy:
			one.look_to = TOWER
			_later(2.5,func(): if is_instance_valid(one): one.look_to = Vector3.INF)


func _do_log() -> void:
	_blaze = 1.0
	_sound("log",FIRE+Vector3.UP*.5)
	var sparks := _vapour(FIRE+Vector3.UP*.7,Vector3(.25,.1,.25),.07,46,Color("ffb35c"),2.2,1.6)
	sparks.one_shot = true
	sparks.preprocess = 0.0
	sparks.explosiveness = .6
	_later(2.5,sparks.queue_free)
	game.play.did("log")


var _husky: Node3D
var _wag := 0.0
func _do_husky() -> void:
	_wag = 1.0
	_sound("bark",_husky.position)
	game.player.facing = atan2(-(_husky.position.x-game.player.position.x),-(_husky.position.z-game.player.position.z))
	if game.avatar.has_method("react"):
		game.avatar.react("smile")
	game.sheet.flash(["Frost leans against your knee.","Frost gives you a paw.","Frost would like you to go on."][_rng.randi()%3])
	game.play.did("husky")


func _do_telescope() -> void:
	var from := Vector3(15.9,1.55,-17.2)
	var looks := [HUT+Vector3(0,3.2,0),Vector3(-10,-9.0,-64),Vector3(9,-7.0,-64),Vector3(52,16,-84)]
	ride("Valley view",16.0,func(_t: float) -> Transform3D: return Transform3D(Basis(Vector3.UP,0.0),Vector3(15.9,0,-16.1)),
		func(t: float) -> Array:
			var u := clampf(t/16.0,0,.999)*3.0
			game.stage.fov = lerpf(11.0,17.0,clampf(u,0,1))
			var to: Vector3 = (looks[int(u)] as Vector3).lerp(looks[int(u)+1],smoothstep(0,1,fposmod(u,1.0)))
			return [from,to],"",Callable(),Callable(),"Step back")


func _do_sled() -> void:
	var length := _course.get_baked_length()
	var seconds := 9.5
	var at := func(t: float) -> Transform3D:
		var u := t/seconds
		return _course.sample_baked_with_rotation(length*(u*u*.55+u*.45 if u < 1.0 else 1.0)-(0.0 if u < 1.0 else .01))
	ride("Sled run",seconds,func(t: float) -> Transform3D:
		var here: Transform3D = at.call(t)
		_sled.global_transform = Transform3D(here.basis,here.origin-Vector3.UP*.04)
		return Transform3D(here.basis,here.origin+here.basis.y*(-.12)+here.basis.z*.05),
		func(t: float) -> Array:
			var here: Transform3D = at.call(t)
			var eye := here.origin+here.basis.z*3.4+Vector3.UP*1.9+here.basis.x*.8
			eye.y = maxf(eye.y,_height(eye.x,eye.z)+.7)
			return [eye,here.origin+Vector3.UP*.75-here.basis.z*1.5],
		"sit",Callable(),func():
			game.play.did("trips")
			_sled.transform = Transform3D(Basis(Vector3.UP,PI/2+.3),Vector3(2.4,0,15.4))
			game.player.position = Vector3(1.2,0,14.6))


static var forced_date := {}
## Seconds to the next New Year, or 0 in its first six days.
static func new_year_in() -> int:
	var now: Dictionary = forced_date if forced_date else Time.get_datetime_dict_from_system()
	if now.month == 1 and now.day <= 6:
		return 0
	return int(Time.get_unix_time_from_datetime_dict({"year":now.year+1,"month":1,"day":1,"hour":0,"minute":0,"second":0})-Time.get_unix_time_from_datetime_dict(now))


func _tell_time() -> void:
	var left := new_year_in()
	if left == 0:
		_words.text = "HAPPY NEW YEAR"
		var now: Dictionary = forced_date if forced_date else Time.get_datetime_dict_from_system()
		_digits.text = "✦  %d  ✦"%now.year
		return
	_words.text = "NEW YEAR IN"
	var days := left/86400
	if days > 0:
		_digits.text = "%d DAY%s  %02d:%02d"%[days,"" if days == 1 else "S",left%86400/3600,left%3600/60]
		_digits.pixel_size = .0074
	else:
		_digits.text = "%02d:%02d:%02d"%[left/3600,left%3600/60,left%60]
		_digits.pixel_size = .0092
		if left <= 11 and _count < 0.0 and game:
			_count = left+.9
			_said = left+1


var _second := 0.0
func _process(delta: float) -> void:
	super(delta)
	_second -= delta
	if _count >= 0.0:
		_count -= delta
		var number := int(_count)
		if number < _said:
			_said = number
			if number > 0:
				_words.text = "ALL TOGETHER"
				_digits.text = str(number)
				_digits.pixel_size = .0105
				_sound("tap")
		if _count < 1.0:
			_count = -1.0
			_second = 9.0
			_words.text = "HAPPY NEW YEAR"
			_digits.text = "✦ ✦ ✦"
			_sound("bell",TOWER+Vector3.UP*4)
			_sound("cheer")
			fireworks(Vector3(0,16,-34),16,10.0)
			_confetti(Vector3(0,.4,-13.2))
			for one in _crowd():
				if one.state == "stay" and not one.busy:
					one.look_to = Vector3.INF
					one.gesture("cheer")
					one.greet = 2.6
			if game:
				game.play.did("countdown")
	elif _second <= 0.0:
		_second = 1.0
		_tell_time()
	_wag = move_toward(_wag,0.0,delta*.4)
	if _husky:
		_husky.rotation = Vector3(0,-2.2+.10*_wag*sin(_clock*9.0),.05*_wag*sin(_clock*13.0))
		_husky.position.y = .05*_wag*absf(sin(_clock*9.0))
	_blaze = move_toward(_blaze,0.0,delta/14.0)
	for i in _flames.size():
		if is_instance_valid(_flames[i]):
			_flames[i].scale = Vector3.ONE*(1.0+.55*_blaze)
			_flames[i].position.y = .82+.28*_blaze
	if skating and game:
		_skate_on(delta)
	beds = {}
	if skating and game and game.screen == "game":
		beds["skate"] = clampf(game.player.velocity.length()/4.0,0,1)*.8
	elif _trip and _trip.get("title") == "Sled run":
		beds["skate"] = .7


func _skate_on(delta: float) -> void:
	if game.screen != "game":
		return
	if not on_ice(game.player.position):
		_do_skates()
		return
	var speed: float = Vector2(game.player.velocity.x,game.player.velocity.z).length()
	_stroke += delta*(1.6+speed*.35)
	var heading: Vector3 = Basis(Vector3.UP,game.player.facing).x
	var across: float = game.player.velocity.dot(heading)
	_lean = lerpf(_lean,clampf(-across*.09,-.22,.22)+.075*sin(_stroke*2.2)*clampf(speed/2.5,0,1),1.0-exp(-6.0*delta))
	game.avatar.rotation.z = _lean
	game.avatar.rotation.x = -.05*clampf(speed/3.0,0,1)
	game.avatar.position.y = .045


func hangouts() -> Array:
	return _spots([[-2.2,-9.2,-.4,"idle","plaza"],[1.6,-9.8,.2,"idle","plaza"],[-2.0,-1.8,1.0,"idle","plaza"],[-1.2,-12.9,PI,"dance","plaza"],[1.4,-13.2,PI,"dance","plaza"],
		[10.4,-5.2,2.0,"idle","walk"],[13.6,-1.6,-1.0,"dance","walk"],[12.0,1.6,.4,"idle","walk"],[15.2,-5.6,1.2,"idle","walk"],[-7.6,-1.2,PI/2,"idle","terrace"],[3.4,12.4,PI,"idle","terrace"],
		[-6.0,10.4,1.1,"idle","fire"],[-6.2,13.2,2.0,"idle","fire"],[12.0,-16.6,0.0,"idle","view"],[17.0,-15.6,-.6,"idle","view"],[-9.2,-8.2,-PI/2,"idle","terrace"],[6.0,10.2,-2.2,"idle","garden"]])+_seat_hangouts()
