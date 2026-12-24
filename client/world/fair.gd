extends "res://world/place.gd"
## Merrylight Quay: a funfair on a wooden pier, with a big wheel over the bay, a
## carousel, a catwalk, stalls and a paper moon to be photographed with.
const DECK := "c99060"
const DARK := "854d33"
const CORAL := "f0745c"
const TEAL := "1f8f8c"
const MILKY := "fff1d6"
const GOLD := "d8a24a"
const ANCHORS := {"stage":Vector3(-9.6,0,7.4), "runway":Vector3(-15.6,0,7.4), "wheel":Vector3(-8.0,0,-9.4), "carousel":Vector3(9.4,0,-1.4), "fish":Vector3(15.4,0,-15.9),
	"spar":Vector3(2.4,0,9.6), "race_start":Vector3(0,0,14.2), "photo":Vector3(1.6,0,-13.4), "date_1":Vector3(-1.8,0,-15.6), "date_2":Vector3(6.2,0,10.4), "date_3":Vector3(-17.2,0,-6.4)}
const HUB := Vector3(-8.0,8.9,-14.2)
const REACH := 7.4
const CABINS := 10
const TURN := 52.0              # seconds for one round of the wheel
const RING := Vector3(9.4,0,-6.6)
const HORSES := 9
const SPIN := 15.0
const LUCK := [5,10,15,5,20,5,10,40]
var _wheel: Node3D
var _cabins: MultiMesh
var _roofs: MultiMesh
var _round: Node3D
var _horses: MultiMesh
var _angle := 0.0
var _whirl := 0.0
var _boats: Array = []
var _disc: Node3D
var _disc_at := 0.0
var _disc_goal := 0.0
var _beams: Array = []
var _show_left := 0.0


func _ready() -> void:
	_begin(77)
	bulb_tints = ["ffd59a","ff9e8a","ffe9b8","9fe3dc"]
	water.position.y = -1.7
	(water.mesh as PlaneMesh).size = Vector2(420,420)
	_deck()
	_middle()
	_gate()
	_big_wheel()
	_carousel()
	_catwalk()
	_stalls()
	_teacups()
	_striker()
	_moon()
	_corner()
	_harbour()
	_finish()


func _deck() -> void:
	_block(Vector3(0,-.5,-.5),Vector3(40,1,37))
	# Planks in fields that change direction, on a dark frame over the water.
	for fx in 4:
		for fz in 4:
			var corner := Vector2(-19.4+fx*9.7,-18.6+fz*9.05)
			_zone_boards(corner,Vector2(9.7,9.05),(fx+fz)%2 == 0)
	_box(Vector3(0,-.42,-.5),Vector3(39.2,.5,36.6),"4a4560")
	for x in range(-18,19,6):
		for z in [-18.2,-12.0,-6.0,0.0,6.0,12.0]:
			if absf(x) > 17 or z < -17:
				_rod(Vector3(x,-4,z),Vector3(x,-.1,z),.42,DARK)
	var west := [Vector3(-19.1,0,-18.4),Vector3(-19.1,0,17.2)]
	var north := [Vector3(-19.1,0,-18.4),Vector3(19.1,0,-18.4)]
	var east := [Vector3(19.1,0,-18.4),Vector3(19.1,0,17.2)]
	for side: Array in [west,north,east]:
		_railing(side[0],side[1])
	_bound([Vector2(19.1,17.2),Vector2(-19.1,17.2)])
	for p: Vector3 in [Vector3(-3.2,0,2.4),Vector3(4.6,0,.4),Vector3(-3.2,0,-8.4),Vector3(3.6,0,-15.2),Vector3(-16.6,0,-7.6),Vector3(13.6,0,8.2),Vector3(3.4,0,13.0),Vector3(-5.6,0,12.8),Vector3(17.6,0,-10.8)]:
		_prop("fair_lamp",p,p.x*.7)
		_pillar(p,.16,3.0)
	for p: Vector3 in [Vector3(-3.2,2.9,2.4),Vector3(4.6,2.9,.4),Vector3(-3.2,2.9,-8.4),Vector3(-16.6,2.9,-7.6),Vector3(3.4,2.9,13.0)]:
		_lamp(p,"ffcf94",1.35,7.5,0.0)
	for line: Array in [[Vector3(-3.2,3.3,2.4),Vector3(4.6,3.3,.4)],[Vector3(4.6,3.3,.4),Vector3(-3.2,3.3,-8.4)],[Vector3(-3.2,3.3,-8.4),Vector3(3.6,3.3,-15.2)],[Vector3(-3.2,3.3,2.4),Vector3(3.4,3.3,13.0)],[Vector3(3.4,3.3,13.0),Vector3(13.6,3.3,8.2)],[Vector3(-3.2,3.3,2.4),Vector3(-5.6,3.3,12.8)],[Vector3(4.6,3.3,.4),Vector3(13.6,3.3,8.2)]]:
		_string_lights(line[0],line[1],.7,roundi(line[0].distance_to(line[1])*2.2))
	for seat: Array in [[Vector3(-1.8,0,-17.5),0.0],[Vector3(6.6,0,-17.5),0.0],[Vector3(-18.2,0,-3.2),PI/2],[Vector3(-3.4,0,6.6),PI/2]]:
		_bench_at(seat[0],seat[1]+PI if seat[0].z < -17 else seat[1])


func _zone_boards(corner: Vector2, size: Vector2, across: bool) -> void:
	# Every field is a batch of its own, so that the lamps near it are the ones it gets.
	var kept := _batches
	_batches = {}
	var long := size.x if across else size.y
	var count := roundi((size.y if across else size.x)/.30)
	for i in count:
		var at := (i+.5)*(size.y if across else size.x)/count
		var p := Vector3(corner.x+long*.5,-.03,corner.y+at) if across else Vector3(corner.x+at,-.03,corner.y+long*.5)
		_box(p,Vector3(long-.03,.06,.285) if across else Vector3(.285,.06,long-.03),["a87859","b98a66","a98268","9c7a60"][_rng.randi()%4])
	_submit()
	_batches = kept


## The middle of the pier: a round bed of flowers under a lamp, with benches around it.
func _middle() -> void:
	var p := Vector3(.4,0,-4.6)
	_show(_lathe([Vector2(1.75,0),Vector2(1.80,.42),Vector2(1.68,.50),Vector2(1.52,.50),Vector2(1.48,.36),Vector2(0,.40)],28,func(s: int, r: int) -> Color: return Color("4b3a34") if r > 3 else (Color(GOLD) if r in [1,2] else Color(TEAL if s%4 else "f3e3d0"))),p)
	_pillar(p,1.75,1.6)
	_prop("fair_lamp",p+Vector3.UP*.35,.4,1.15)
	for i in 150:
		var a := _rng.randf()*TAU
		var r := sqrt(_rng.randf())*1.4
		var at := p+Vector3(cos(a)*r,.46+.10*_rng.randf(),sin(a)*r)
		_piece("leaf",at,Vector3(.24,.20,.24)*_rng.randf_range(.8,1.3),["5f8f52","4f7f4a"][i%2])
		if i%2:
			_piece("leaf",at+Vector3(0,.12,0),Vector3(.13,.10,.13),["ff8f7c","ffd36b","fff1d6","c9a4ff","ff6f8f"][i%5])
	for i in 4:
		var a := PI/4+i*PI/2
		_bench_at(p+Vector3(sin(a)*2.9,0,cos(a)*2.9),a)
	_lamp(p+Vector3(0,3.6,0),"ffd29a",1.7,7.5,0.0)


func _railing(a: Vector3, b: Vector3) -> void:
	var count := roundi(a.distance_to(b)/2.2)
	_block((a+b)*.5+Vector3.UP,(b-a).abs()+Vector3(.2,2,.2))
	for i in count+1:
		var p := a.lerp(b,float(i)/count)
		_rod(p,p+Vector3.UP*1.05,.13,"f3e3d0")
		_rod(p+Vector3.UP*1.05,p+Vector3.UP*1.14,.19,TEAL)
		if i:
			var q := a.lerp(b,float(i-1)/count)
			_rod(p+Vector3.UP*.2,q+Vector3.UP*.92,.035,"f3e3d0")
			_rod(p+Vector3.UP*.92,q+Vector3.UP*.2,.035,"f3e3d0")
	for h in [.2,.96]:
		_rod(a+Vector3.UP*h,b+Vector3.UP*h,.07,DARK if h > .5 else "f3e3d0")


func _bench_at(p: Vector3, yaw: float) -> void:
	_prop("fair_bench",p,yaw)
	_bench_seats(p,yaw,Vector2(1.6,.66),.505)


func _gate() -> void:
	# The way in: two towers, a bow of bulbs, and the name.
	for side in [-1,1]:
		var p := Vector3(side*4.4,0,16.2)
		_box(p+Vector3.UP*2.0,Vector3(1.1,4.0,1.1),"efe4d6")
		_block(p+Vector3.UP*2.0,Vector3(1.2,4.0,1.2))
		for h in [.25,1.4,2.6,3.9]:
			_box(p+Vector3.UP*h,Vector3(1.22,.16,1.22),TEAL if h != 2.6 else CORAL)
		_show(_lathe([Vector2(.95,0),Vector2(.62,.55),Vector2(.30,.95),Vector2(.05,1.5)],12,func(s: int, _r: int) -> Color: return Color(CORAL if s%2 else MILKY)),p+Vector3.UP*4.0)
		_rod(p+Vector3.UP*5.4,p+Vector3.UP*6.3,.05,GOLD)
		_piece("box",p+Vector3(.28,6.08,0),Vector3(.52,.30,.02),TEAL)
	var bow := []
	for i in 41:
		var u := i/40.0
		bow.append(Vector3(lerpf(-3.9,3.9,u),3.9+1.5*sin(u*PI),16.2))
	for i in 40:
		_rod(bow[i],bow[i+1],.22,TEAL)
		_rod(bow[i]-Vector3.UP*.95,bow[i+1]-Vector3.UP*.95,.10,GOLD)
	_bulbs(bow.map(func(p: Vector3) -> Vector3: return p+Vector3(0,.16,-.10))+bow.map(func(p: Vector3) -> Vector3: return p+Vector3(0,-.95,-.10)),["ffd59a","ff9e8a"],.11,2.4)
	for i in 10:
		var u := (i+.5)/10.0
		var letter := _sign("MERRYLIGHT"[i],Vector3(lerpf(3.3,-3.3,u),3.32+1.45*sin((.075+u*.85)*PI),16.10),MILKY,.0062)
		letter.rotation = Vector3(0,PI,(u-.5)*-.75)
		letter.outline_size = 18
		letter.outline_modulate = Color("8c3b34")
	_prop("ticket_booth",Vector3(7.2,0,15.2),PI)
	_pillar(Vector3(7.2,0,15.2),1.25,3.0)
	_lamp(Vector3(6.8,2.2,13.6),"ffc98a",1.2,4.5,.1)
	_prop("balloons",Vector3(-6.6,0,15.4),.5)
	_pillar(Vector3(-6.6,0,15.4),.4,2.0)


# ---------------------------------------------------------------------- big wheel
func _big_wheel() -> void:
	for side in [-1,1]:
		for foot in [-3.9,3.9]:
			var base := Vector3(HUB.x+foot,0,HUB.z+side*1.5)
			_rod(base,Vector3(HUB.x,HUB.y,HUB.z+side*1.05),.34,MILKY)
			_rod(base,base+Vector3.UP*.4,.8,TEAL)
			_pillar(base,.5,2.4)
		_rod(Vector3(HUB.x-2.05,4.2,HUB.z+side*1.29),Vector3(HUB.x+2.05,4.2,HUB.z+side*1.29),.18,GOLD)
	_wheel = _moving(HUB,func() -> void:
		_rod(Vector3(0,0,-1.3),Vector3(0,0,1.3),.62,GOLD)
		for side in [-1,1]:
			_rod(Vector3(0,0,side*.86),Vector3(0,0,side*.98),2.0,CORAL)
			for i in 40:
				var a := TAU*i/40.0
				var b := TAU*(i+1)/40.0
				for r: Array in [[REACH,.16,TEAL],[REACH*.62,.09,MILKY]]:
					_rod(Vector3(sin(a),-cos(a),0)*r[0]+Vector3(0,0,side*.86),Vector3(sin(b),-cos(b),0)*r[0]+Vector3(0,0,side*.86),r[1],r[2])
			for i in CABINS*2:
				var a := TAU*i/(CABINS*2.0)
				_rod(Vector3(0,0,side*.9),Vector3(sin(a),-cos(a),0)*REACH+Vector3(0,0,side*.86),.10 if i%2 else .07,MILKY if i%2 else GOLD)
		for i in CABINS:
			var a := TAU*i/CABINS
			var p := Vector3(sin(a),-cos(a),0)*REACH
			_rod(p-Vector3(0,0,.9),p+Vector3(0,0,.9),.12,GOLD))
	var rim := []
	var arms := []
	for side in [-1,1]:
		for i in 80:
			var a := TAU*i/80.0
			rim.append(Vector3(sin(a),-cos(a),0)*(REACH+.02)+Vector3(0,0,side*.98))
		for i in CABINS*2:
			for k in 7:
				var a := TAU*i/(CABINS*2.0)
				arms.append(Vector3(sin(a),-cos(a),0)*(1.3+k*.86)+Vector3(0,0,side*.99))
	_bulbs(rim,["ffd59a","ffd59a","ff8f7c","ffd59a","8fe0da"],.15,1.0,_wheel)
	_bulbs(arms,["fff1d6","ff9e8a"],.11,2.2,_wheel)
	# Ten open cabins that stay upright, in three colours.
	var tub := _lathe([Vector2(.0,-2.02),Vector2(.60,-2.02),Vector2(.80,-1.75),Vector2(.86,-1.28),Vector2(.90,-1.22),Vector2(.84,-1.22),Vector2(.80,-1.30),Vector2(.74,-1.70),Vector2(.0,-1.72)],18,func(s: int, r: int) -> Color: return Color("c08158") if r > 5 else (Color(GOLD) if r in [3,4] else (Color.WHITE if s%6 > 1 else Color("ffe9c4"))))
	var roof := _lathe([Vector2(1.02,-.40),Vector2(.98,-.30),Vector2(.55,-.10),Vector2(.06,.02)],18,func(s: int, _r: int) -> Color: return Color.WHITE if s%2 else Color("fff1d6"))
	_cabins = _copies(tub,CABINS)
	_roofs = _copies(roof,CABINS)
	var paints := ["f0745c","1f8f8c","e8b04e","8f7bc4"]
	for i in CABINS:
		_cabins.set_instance_color(i,Color(paints[i%4]).lightened(.12))
		_roofs.set_instance_color(i,Color(paints[i%4]).lightened(.12))
	var posts := _herd_of_posts()
	_posts = posts
	_turn_wheel()
	# Where one gets on.
	for i in 9:
		_box(Vector3(HUB.x,.012,HUB.z+2.3+i*.30),Vector3(3.4,.03,.285),DARK if i%2 else "a87859")
	for x in [-1.8,1.8]:
		_rod(Vector3(HUB.x+x,0,HUB.z+2.2),Vector3(HUB.x+x,.95,HUB.z+2.2),.10,GOLD)
		_rod(Vector3(HUB.x+x,.92,HUB.z+2.2),Vector3(HUB.x+x,.92,HUB.z+4.7),.07,CORAL)
		_rod(Vector3(HUB.x+x,0,HUB.z+4.7),Vector3(HUB.x+x,.95,HUB.z+4.7),.10,GOLD)
		_block(Vector3(HUB.x+x,.5,HUB.z+3.45),Vector3(.14,1.0,2.6))
	_block(Vector3(HUB.x,1.2,HUB.z),Vector3(9.4,2.4,3.4))
	_lamp(Vector3(HUB.x,3.2,HUB.z+3.4),"ffc98a",1.7,8.0,.1)
	_lamp(Vector3(HUB.x,9.0,HUB.z+3.2),"ffb48a",1.4,9.0,0.0)
	_thing("wheel","Ride the big wheel",HUB*Vector3(1,0,1)+Vector3(0,0,4.6),2.6)


var _posts: MultiMesh
func _herd_of_posts() -> MultiMesh:
	var pole := CylinderMesh.new()
	pole.top_radius = .025
	pole.bottom_radius = .025
	pole.height = .98
	pole.radial_segments = 6
	pole.rings = 0
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(GOLD)
	brass.roughness = .35
	pole.material = brass
	return _copies(pole,CABINS*4,false)


func _copies(mesh: Mesh, count: int, colored := true) -> MultiMesh:
	if colored:
		pass
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = colored
	batch.mesh = mesh
	batch.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	add_child(node)
	return batch


func _cabin_at(i: int, angle: float) -> Vector3:
	var a := angle+TAU*i/CABINS
	return HUB+Vector3(sin(a),-cos(a),0)*REACH


func _turn_wheel() -> void:
	_wheel.rotation.z = _angle
	for i in CABINS:
		var p := _cabin_at(i,_angle)
		var swing := Basis(Vector3.BACK,.05*sin(_clock*1.1+i*1.7))
		_cabins.set_instance_transform(i,Transform3D(swing,p))
		_roofs.set_instance_transform(i,Transform3D(swing,p))
		for k in 4:
			var a := PI/4+k*PI/2
			_posts.set_instance_transform(i*4+k,Transform3D(swing,p+swing*Vector3(cos(a)*.84,-.80,sin(a)*.84)))


func _do_wheel() -> void:
	# The cabin that is lowest when the player steps up is theirs for one round.
	var mine := 0
	for i in CABINS:
		if _cabin_at(i,_angle).y < _cabin_at(mine,_angle).y:
			mine = i
	var seat := func(side: float) -> Transform3D:
		return Transform3D(Basis(Vector3.UP,side*PI/2),_cabin_at(mine,_angle)+Vector3(side*.42,-1.70+.05,0))
	ride("The big wheel",TURN,func(_t: float) -> Transform3D: return seat.call(1.0),func(t: float) -> Array:
		var c := _cabin_at(mine,_angle)+Vector3(0,-.95,0)
		var u := t/TURN
		var way := lerpf(-1.0,1.15,smoothstep(0.0,1.0,u))
		return [c+Vector3(sin(way)*3.7,.55+.5*sin(u*PI),cos(way)*3.7),c+Vector3(0,.12,0)],
		"sit",func(_t: float) -> Transform3D: return seat.call(-1.0))


# ----------------------------------------------------------------------- carousel
func _carousel() -> void:
	_show(_lathe([Vector2(3.55,-.02),Vector2(3.55,.16),Vector2(3.42,.20),Vector2(0,.20)],36,func(s: int, r: int) -> Color: return Color(GOLD) if r == 0 else (Color("c99060") if s%2 else Color("b27a4c"))),RING)
	_pillar(RING,3.75,2.6)
	_round = _moving(RING,func() -> void:
		for i in HORSES:
			var a := TAU*i/HORSES
			_rod(Vector3(sin(a)*2.6,.2,cos(a)*2.6),Vector3(sin(a)*2.6,3.1,cos(a)*2.6),.055,GOLD)
		for i in 12:
			var a := TAU*i/12.0
			_piece("box",Vector3(sin(a)*.80,1.55,cos(a)*.80),Vector3(.30,1.7,.05),"dfeaf0",Basis(Vector3.UP,a)))
	_show(_lathe([Vector2(.95,.2),Vector2(.95,.55),Vector2(.78,.65),Vector2(.78,2.6),Vector2(1.1,3.0)],12,func(s: int, r: int) -> Color: return Color(TEAL) if r == 0 else (Color(CORAL) if s%2 else Color(MILKY))),Vector3.ZERO,_round)
	_show(_lathe([Vector2(3.55,3.02),Vector2(3.72,3.10),Vector2(3.72,3.52),Vector2(3.60,3.58)],36,func(s: int, r: int) -> Color: return Color(TEAL) if r == 1 and s%3 else Color(GOLD)),Vector3.ZERO,_round)
	_show(_lathe([Vector2(3.70,3.56),Vector2(2.5,4.05),Vector2(1.3,4.75),Vector2(.42,5.35),Vector2(.30,5.45)],24,func(s: int, _r: int) -> Color: return Color(CORAL) if s%2 else Color(MILKY)),Vector3.ZERO,_round)
	_show(_lathe([Vector2(.0,5.35),Vector2(.26,5.45),Vector2(.34,5.65),Vector2(.26,5.85),Vector2(.05,5.98),Vector2(.03,6.5),Vector2(0,6.5)],12,func(_s: int, _r: int) -> Color: return Color(GOLD)),Vector3.ZERO,_round)
	var rim := []
	for i in 48:
		var a := TAU*i/48.0
		rim.append(Vector3(sin(a)*3.76,3.10,cos(a)*3.76))
		rim.append(Vector3(sin(a)*3.76,3.52,cos(a)*3.76))
	for i in 12:
		for k in 5:
			var a := TAU*i/12.0
			rim.append(Vector3(sin(a)*(3.3-k*.55),3.72+k*.27,cos(a)*(3.3-k*.55))+Vector3.UP*.06)
	_bulbs(rim,["ffe3b8","ffb48a"],.10,1.8,_round)
	_horses = _herd("carousel_horse",HORSES)
	_turn_ring()
	_lamp(RING+Vector3(0,2.9,0),"ffd2a0",2.0,6.5,.2)
	_lamp(RING+Vector3(0,3.0,4.4),"ffc58a",1.1,5.0,0.0)
	_thing("carousel","Ride the carousel",RING+Vector3(0,0,4.2),3.2)


func _horse_at(i: int) -> Transform3D:
	var a := -_whirl+TAU*i/HORSES
	var hop := .16*sin(_clock*2.1+i*2.2)
	return Transform3D(Basis(Vector3.UP,a-PI/2),RING+Vector3(sin(a)*2.6,.42+hop,cos(a)*2.6))


func _turn_ring() -> void:
	_round.rotation.y = -_whirl
	for i in HORSES:
		_horses.set_instance_transform(i,_horse_at(i))


func _do_carousel() -> void:
	var mine := 0
	var best := INF
	for i in HORSES:
		var gap := _horse_at(i).origin.distance_to(RING+Vector3(0,0,3.6))
		if gap < best:
			best = gap
			mine = i
	var on := func(i: int) -> Transform3D:
		var horse := _horse_at(i)
		# The rider looks the way the horse runs: a model faces +Z, people face -Z.
		return Transform3D(horse.basis*Basis(Vector3.UP,PI),horse.origin+Vector3.UP*.44+horse.basis.z*-.06)
	ride("Carousel",SPIN*2.0,func(_t: float) -> Transform3D: return on.call(mine),func(t: float) -> Array:
		var p := _horse_at(mine).origin
		var out := (p-RING)*Vector3(1,0,1)
		var way := out.normalized().rotated(Vector3.UP,-.35+.25*sin(t*.3))
		return [RING+way*6.4+Vector3.UP*1.9,p+Vector3.UP*.95],"sit",func(_t: float) -> Transform3D: return on.call((mine+1)%HORSES))


# ------------------------------------------------------------------------ catwalk
func _catwalk() -> void:
	var c := Vector3(-13.0,0,7.4)
	# The runway lies level with the pier: glossy boards, a gold edge, bulbs in the edge.
	for i in 19:
		_box(Vector3(-16.4+i*.42,.012,7.4),Vector3(.40,.03,2.3),"fff9eb" if i%2 else "f3e3d0",true)
	for side in [-1,1]:
		_box(Vector3(-12.6,.02,7.4+side*1.22),Vector3(8.2,.05,.10),GOLD)
	var edge := []
	for i in 28:
		for side in [-1,1]:
			edge.append(Vector3(-16.4+i*.295,.07,7.4+side*1.24))
	_bulbs(edge,["ffe3b8"],.085,2.6)
	# A shell of light behind it.
	var back := Vector3(-17.6,0,7.4)
	_box(back+Vector3(-.2,1.9,0),Vector3(.2,3.8,6.4),"30243f")
	_block(back+Vector3(-.2,1.9,0),Vector3(.4,3.8,6.6))
	for k in 4:
		var ring := []
		for i in 25:
			var a := PI*i/24.0
			ring.append(back+Vector3(.02+k*.03,.15+sin(a)*(3.3-k*.62),cos(a)*(3.0-k*.62)))
		for i in 24:
			_rod(ring[i],ring[i+1],.10,[CORAL,GOLD,TEAL,MILKY][k])
		_bulbs(ring.map(func(p: Vector3) -> Vector3: return p+Vector3(.10,0,0)),[["ff9e8a"],["ffd59a"],["8fe0da"],["fff1d6"]][k],.12,2.0)
	for side in [-1,1]:
		_prop("club_speaker",Vector3(-17.0,0,7.4+side*3.6),PI/2-side*.3)
		_block(Vector3(-17.0,.9,7.4+side*3.6),Vector3(.8,1.8,.8))
	for seat: Array in [[Vector3(-14.4,0,4.6),0.0],[Vector3(-11.2,0,4.6),0.0],[Vector3(-14.4,0,10.2),PI],[Vector3(-11.2,0,10.2),PI]]:
		_bench_at(seat[0],seat[1])
	# Two lamps on masts that follow whoever walks.
	for side in [-1,1]:
		var mast := Vector3(-8.0,0,7.4+side*3.6)
		_rod(mast,mast+Vector3.UP*3.8,.10,INK)
		_pillar(mast,.14,3.0)
		var head := Node3D.new()
		head.position = mast+Vector3.UP*3.8
		add_child(head)
		var beam := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = .06
		cone.bottom_radius = .75
		cone.height = 3.1
		cone.radial_segments = 20
		cone.rings = 0
		cone.cap_top = false
		cone.cap_bottom = false
		beam.mesh = cone
		beam.position.z = -1.55
		beam.rotation.x = PI/2
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://world/beam.gdshader")
		mat.set_shader_parameter("tint",Color("ffd7a0" if side < 0 else "ff9fb4"))
		beam.material_override = mat
		head.add_child(beam)
		_beams.append(head)
	_lamp(c+Vector3(-2.4,2.8,0),"ffcfa8",1.8,6.5,.1)
	_lamp(c+Vector3(2.8,2.8,0),"ffb9c4",1.3,5.5,0.0)
	_thing("show","Walk the fashion show",Vector3(-9.2,0,7.4),2.6)


func _do_show() -> void:
	const LONG := 6.6
	const SPEED := 1.28
	var out := LONG/SPEED
	var tip := Vector3(-9.6,.03,7.4)
	var start := tip-Vector3(LONG,0,0)
	_show_left = out*2.0+7.0
	_sound("cheer")
	ride("Fashion show",_show_left,func(t: float) -> Transform3D:
		var yaw := -PI/2
		var at := start
		walking = SPEED
		if t < out:
			at = start+Vector3(t*SPEED,0,0)
			game.action = ""
		elif t < out+6.0:
			at = tip
			walking = 0.0
			game.action = "stance" if t < out+3.0 else "blow_kiss"
			game.wave_time = INF
			yaw = -PI/2+.35*sin((t-out)*1.2)
		else:
			at = tip-Vector3((t-out-6.0)*SPEED*.98,0,0)
			game.action = ""
			yaw = PI/2
		if int(t*2.3) != int((t-.017)*2.3) and _rng.randf() < .45:
			_flash(Vector3(-10+_rng.randf()*2.0,1.5,7.4+(3.0 if _rng.randf() < .5 else -3.0)))
		return Transform3D(Basis(Vector3.UP,yaw),at),
		func(t: float) -> Array:
			if t < out:
				return [Vector3(-5.6,1.25,7.4+1.3*sin(t*.5)),Vector3(start.x+t*SPEED,1.1,7.4)]
			if t < out+6.0:
				var u := (t-out)/6.0
				return [tip+Vector3(2.5-.5*u,1.35,-1.5+3.0*u),tip+Vector3.UP*1.12]
			return [tip+Vector3(3.4,2.3,1.2),tip+Vector3(-(t-out-6.0)*1.1,1.0,0)],
		"",Callable(),func():
			if _trip.is_empty():
				_confetti(tip+Vector3(-.6,.5,0))
				_sound("clap")
				game.play.did("show"),"Leave the stage")


func _flash(p: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = p
	light.omni_range = 6.0
	light.light_energy = 3.0
	add_child(light)
	_later(.09,light.queue_free)
	_sound("camera",p)


# -------------------------------------------------------------------------- stalls
func _stalls() -> void:
	for stall: Array in [["candy_stall",Vector3(17.0,0,-6.0),Vector3(3.3,2.8,1.8)],["prize_stall",Vector3(17.0,0,-.6),Vector3(3.5,2.8,1.8)],["popcorn_cart",Vector3(16.6,0,4.2),Vector3(2.2,2.2,1.2)]]:
		_prop(stall[0],stall[1],-PI/2)
		_turned_block(stall[1]+Vector3.UP*1.3,stall[2],-PI/2)
		_lamp(stall[1]+Vector3(-1.7,2.0,0),"ffc08a",1.25,4.4,.1)
	_prop("plush_bear",Vector3(17.2,0,1.9),-PI/2-.2)
	_pillar(Vector3(17.2,0,1.9),.55,1.4)
	_prop("balloons",Vector3(17.6,0,-3.3),1.2,.9)
	_pillar(Vector3(17.6,0,-3.3),.35,2.0)
	# A lucky wheel with real prizes, one a day.
	var stand := Vector3(14.6,0,1.9)
	for side in [-1,1]:
		_rod(stand+Vector3(0,0,side*.55),stand+Vector3(.25,1.75,0),.10,DARK)
	_pillar(stand,.6,1.8)
	_disc = Node3D.new()
	_disc.position = stand+Vector3(-.02,1.75,0)
	_disc.rotation.y = -PI/2
	add_child(_disc)
	var face := Node3D.new()
	_disc.add_child(face)
	var tints := [CORAL,MILKY,TEAL,GOLD]
	var plate := _show(_lathe([Vector2(0,.0),Vector2(.86,.0),Vector2(.92,.03),Vector2(.92,.08),Vector2(.86,.10),Vector2(0,.10)],32,func(s: int, r: int) -> Color: return Color(GOLD) if r in [1,2,3] else Color(tints[(s/4)%4])),Vector3.ZERO,face)
	plate.rotation = Vector3(PI/2,0,0)
	var pins := []
	for i in 8:
		var a := TAU*(i+.5)/8.0
		var text := _sign(str(LUCK[i]),Vector3(sin(a)*.58,cos(a)*.58,.115),"30243f" if i%4 in [1,3] else "fff9eb",.0034)
		text.rotation.z = -a
		text.reparent(face,false)
		pins.append(Vector3(sin(TAU*i/8.0)*.89,cos(TAU*i/8.0)*.89,.11))
	_bulbs(pins,["ffe3b8"],.07,2.0,face)
	_piece("box",stand+Vector3(-.20,2.72,0),Vector3(.05,.26,.12),"fff9eb",Basis(Vector3.RIGHT,PI/4))
	_thing("luck","Spin the lucky wheel",stand+Vector3(-1.3,0,0),1.9)
	# A place to eat popcorn.
	for p: Vector3 in [Vector3(11.0,0,6.0),Vector3(9.2,0,11.2)]:
		_prop("cafe_table",p,p.x)
		_block(p+Vector3.UP*.42,Vector3(.85,.84,.85))
		_prop("parasol",p,p.z,.92,"ffc9b0")
		for side in [-1,1]:
			_prop("cafe_chair",p+Vector3.RIGHT*side*.80,-side*PI/2)
			_block(p+Vector3(side*.80,.4,0),Vector3(.5,.8,.5))
			_seat(p+Vector3(side*.80,.465,0),side*PI/2,"terrace",p+Vector3(side*.80,0,1.0))


func _do_luck() -> void:
	if _disc_goal > _disc_at+.01:
		return
	var first: bool = game.play.solo() and game.play.progress.today("luck") == 0
	var pick := _rng.randi()%8
	# The pointer is at the top; segment i is centred at (i+.5)/8 of a turn.
	var stop := TAU*(pick+.5)/8.0
	_disc_goal = _disc_at-fposmod(_disc_at,TAU)+TAU*5.0+stop
	_later(3.6,func():
		_sound("win")
		if first:
			game.play.did("luck")
			game.profile.life.reward(LUCK[pick],2)
			game._save()
			game.sheet.flash("You win %d Credits. The next prize waits tomorrow."%LUCK[pick])
		else:
			game.sheet.flash("%d! Just for fun: today's prize is already yours."%LUCK[pick] if game.play.solo() else "%d! Prizes are part of solo play."%LUCK[pick]))
	_sound("tap")


# ----------------------------------------------------------- teacups, hammer and claw
const SAUCER := Vector3(-12.4,0,-2.4)
const CUPS := 5
var _cups: MultiMesh
var _plate: Node3D
var _stir := 0.0

func _teacups() -> void:
	_plate = Node3D.new()
	_plate.position = SAUCER
	add_child(_plate)
	_show(_lathe([Vector2(3.35,-.02),Vector2(3.35,.12),Vector2(3.22,.16),Vector2(0,.16)],40,func(s: int, r: int) -> Color: return Color(GOLD) if r == 0 else Color(MILKY if s/4%2 else "f3b9a8")),Vector3.ZERO,_plate)
	var pot := _lathe([Vector2(.42,.16),Vector2(.62,.42),Vector2(.68,.72),Vector2(.52,1.04),Vector2(.30,1.16),Vector2(.34,1.22),Vector2(.12,1.36),Vector2(.10,1.46),Vector2(0,1.50)],20,func(s: int, r: int) -> Color: return Color(GOLD) if r in [4,7] else (Color(TEAL) if r == 1 and s%2 else Color("fff6e8")),.3)
	_show(pot,Vector3.ZERO,_plate)
	var rim := []
	for i in 30:
		var a := TAU*i/30.0
		rim.append(Vector3(sin(a)*3.36,.10,cos(a)*3.36))
	_bulbs(rim,["ffe3b8","ff9e8a"],.10,2.2,_plate)
	_cups = _herd("teacup",CUPS)
	_pillar(SAUCER,3.45,1.4)
	_stir_cups()
	_lamp(SAUCER+Vector3(0,2.8,0),"ffc9a8",1.6,6.5,.1)
	_thing("teacups","Ride the teacups",SAUCER+Vector3(2.6,0,2.6),2.6)


func _cup_at(i: int) -> Transform3D:
	var a := _stir*.55+TAU*i/CUPS
	return Transform3D(Basis(Vector3.UP,_stir*(1.5+.25*(i%3))+i*1.3),SAUCER+Vector3(sin(a)*2.12,.16,cos(a)*2.12))


func _stir_cups() -> void:
	_plate.rotation.y = _stir*.55
	for i in CUPS:
		_cups.set_instance_transform(i,_cup_at(i))


func _do_teacups() -> void:
	var mine := 0
	for i in CUPS:
		if _cup_at(i).origin.distance_to(game.player.position) < _cup_at(mine).origin.distance_to(game.player.position):
			mine = i
	var seat := func(side: float) -> Transform3D:
		var cup := _cup_at(mine)
		return Transform3D(cup.basis*Basis(Vector3.UP,side*PI/2),cup*Vector3(side*CUP_SEAT.x,CUP_SEAT.y,0))
	ride("Teacups",26.0,func(_t: float) -> Transform3D: return seat.call(1.0),func(t: float) -> Array:
		var c := _cup_at(mine).origin
		var out := ((c-SAUCER)*Vector3(1,0,1)).normalized().rotated(Vector3.UP,.45*sin(t*.4))
		return [SAUCER+out*5.9+Vector3.UP*2.1,c+Vector3.UP*.75],"sit",func(_t: float) -> Transform3D: return seat.call(-1.0))


const CUP_SEAT := Vector2(.42,.065)     # from the middle of a cup, and the height of the clip
const HAMMER := Vector3(10.4,0,-14.8)
var _puck: MeshInstance3D
var _hit := -1.0
var _force := 0.0

func _striker() -> void:
	_prop("high_striker",HAMMER,0.0)
	_block(HAMMER+Vector3.UP*1.7,Vector3(1.1,3.4,.9))
	_puck = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = .07
	disc.bottom_radius = .07
	disc.height = .06
	disc.radial_segments = 14
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("e0483f")
	red.emission_enabled = true
	red.emission = Color("ff6a4a")
	red.emission_energy_multiplier = .8
	disc.material = red
	_puck.mesh = disc
	_puck.rotation.x = PI/2
	add_child(_puck)
	_lift(0.0)
	_lamp(HAMMER+Vector3(0,2.0,1.6),"ffc08a",1.2,4.5,.1)
	_thing("hammer","Swing the hammer",HAMMER+Vector3(0,0,1.5),1.7)
	_prop("claw_machine",Vector3(17.3,0,7.2),-PI/2)
	_block(Vector3(17.3,1,7.2),Vector3(1.0,2,1.1))
	_thing("claw","Try the claw machine",Vector3(16.0,0,7.2),1.5)


func _lift(share: float) -> void:
	_puck.position = HAMMER+Vector3(PUCK.x,lerpf(PUCK.y,PUCK.z,share),PUCK_FRONT)


const PUCK := Vector3(-.15,.62,2.72)       # across, lowest, highest
const PUCK_FRONT := -.50

func _do_hammer() -> void:
	if _hit >= 0.0:
		return
	_force = _rng.randf_range(.35,1.0)
	if _rng.randf() < .30:
		_force = 1.0
	game.player.facing = atan2(-(HAMMER.x-game.player.position.x),-(HAMMER.z-game.player.position.z))
	game.action = "cheer"
	game.wave_time = 2.8
	_later(.55,func():
		_hit = 0.0
		_sound("log",HAMMER))


func _do_claw() -> void:
	_sound("tap")
	game.sheet.flash("The claw goes down...")
	_later(2.2,func():
		if not game:
			return
		if _rng.randf() < .34:
			_sound("win")
			_confetti(Vector3(16.6,1.2,7.2))
			game.play.did("claw")
			game.sheet.flash("Got it! A %s, soft as a cloud."%["whale","bunny","star","bear"][_rng.randi()%4])
		else:
			_sound("cancel")
			game.sheet.flash("It slipped. So close!"))


# --------------------------------------------------------------------- moon, corner
func _moon() -> void:
	var p := Vector3(1.6,0,-16.6)
	_prop("moon_seat",p,0.0)
	_turned_block(p+Vector3.UP*.7,Vector3(3.0,1.4,.9),0.0)
	_lamp(p+Vector3(0,1.6,2.0),"ffe0a8",1.6,4.6,.1)
	_thing("photo","Pose with the paper moon",Vector3(1.6,0,-14.6),1.9)


func _do_photo() -> void:
	pose_for(Vector3(1.55,0,-15.05),0.0+PI,Vector3(1.3,1.35,-11.3),Vector3(1.6,1.22,-15.6),46.0)


func _corner() -> void:
	var p := Vector3(17.2,0,-16.6)
	_prop("fish_gear",p,-PI/2)
	_pillar(p,.75,1.0)
	for q: Vector3 in [Vector3(13.0,0,-17.5),Vector3(18.2,0,-13.6)]:
		_rod(q,q+Vector3.UP*.42,.30,"3b4048")
		_rod(q+Vector3.UP*.42,q+Vector3.UP*.52,.44,"3b4048")
		_pillar(q,.25,.6)
	_prop("lantern",Vector3(15.2,0,-17.8),.3,1.2)
	_lamp(Vector3(15.6,1.4,-16.6),"ffcf94",1.1,5.0,0.0)


func _harbour() -> void:
	# Swan boats at rest, sails further out, a lighthouse, the lit town behind.
	for boat: Array in [["swan_boat",Vector3(4.8,-1.45,-20.6),1.2,1.0],["swan_boat",Vector3(8.6,-1.45,-21.6),.7,1.0],["swan_boat",Vector3(-21.6,-1.45,1.5),.2,1.0],["motor_boat",Vector3(21.6,-1.9,-14.0),.1,1.0],["sail_boat",Vector3(18,-1.7,-48),.7,1.0],["sail_boat",Vector3(-46,-1.7,-34),2.2,1.0]]:
		var node := _one(boat[0],boat[1],boat[2],boat[3])
		_boats.append([node,boat[1].y,boat[1].x])
	_prop("lighthouse",Vector3(34,-2.2,-62),0.0,1.25)
	_prop("beach_rocks",Vector3(34,-2.6,-60),.4,7.0,"8a8690")
	_beacon = _lamp(Vector3(34,12.5,-60),"ffe9b8",0.0,60.0,1.0)
	for i in 44:
		var a := lerpf(PI*.52,PI*1.50,i/43.0)
		var dir := Vector3(sin(a),0,-cos(a))
		var high := _rng.randf_range(8,21)
		var p := dir*_rng.randf_range(40,66)
		p.z = maxf(p.z,24.0)
		_piece("boxfar",p+Vector3.UP*(high*.5-2),Vector3(_rng.randf_range(5,9),high,_rng.randf_range(5,8)),["fff4ea","f3d9c6","e9dfe0","d8d8e2"][i%4])
		if i%4 == 0:
			_piece("boxlit",p+Vector3.UP*(high-1.4),Vector3(.5,.5,.5),"ff8f7c")
	_box(Vector3(0,-.8,36),Vector3(120,1.4,38),"655259")
	for x in [-14.0,-9.4,10.6,15.0]:
		_prop("palm",Vector3(x,-.1,20.4),x,1.0)
	for x in [-16.0,-12.0,12.0,17.6]:
		_prop("grass_planter",Vector3(x,0,16.6),0.0)
		_block(Vector3(x,.5,16.6),Vector3(1.7,1.0,.6))
	_prop("grass_planter",Vector3(18.4,0,10.4),PI/2)
	_block(Vector3(18.4,.5,10.4),Vector3(.62,1.0,1.7))


var _beacon: OmniLight3D

func _process(delta: float) -> void:
	super(delta)
	_angle = fmod(_angle+delta*TAU/TURN,TAU)
	_whirl = fmod(_whirl+delta*TAU/SPIN,TAU)
	_turn_wheel()
	_turn_ring()
	_stir = fmod(_stir+delta*.9,TAU*40.0)
	_stir_cups()
	if _hit >= 0.0:
		_hit += delta
		var up := clampf(_hit/.55,0,1)
		_lift(_force*(1.0-pow(1.0-up,2.0)) if _hit < .75 else _force*(1.0-clampf((_hit-.75)/1.1,0,1)))
		if up >= 1.0 and _force >= 1.0 and _hit-delta < .55:
			_sound("win")
			_confetti(HAMMER+Vector3(0,2.4,.8))
			if game:
				game.play.did("hammer")
				game.sheet.flash("Ding! Right to the top!")
		if _hit > 2.0:
			_hit = -1.0
			if game and _force < 1.0:
				game.sheet.flash("%d out of 100. Once more?"%int(_force*100))
	for item: Array in _boats:
		var node: Node3D = item[0]
		node.position.y = item[1]+.06*sin(_clock*1.0+item[2])
		node.rotation.z = .03*sin(_clock*.8+item[2]*2.0)
	if _disc_goal > _disc_at:
		_disc_at += maxf((_disc_goal-_disc_at)*(1.0-exp(-1.45*delta)),minf(.0015,_disc_goal-_disc_at))
		_disc.get_child(0).rotation.z = _disc_at
	_show_left = maxf(0.0,_show_left-delta)
	for i in _beams.size():
		var to := Vector3(-13.0+3.0*sin(_clock*.7+i*2.0),.2,7.4+1.2*sin(_clock*.9+i))
		if _show_left > 0.0 and game and game.screen == "ride":
			to = game.avatar.global_position+Vector3.UP
		(_beams[i] as Node3D).look_at(to,Vector3.UP)
		(_beams[i] as Node3D).visible = dark_share() > .25
	if _beacon:
		_beacon.light_energy = dark_share()*(2.0+2.0*sin(_clock*1.2))


func hangouts() -> Array:
	return _spots([[-6.6,-8.8,.2,"idle","plaza"],[-9.6,-8.6,-.2,"idle","plaza"],[7.4,-1.6,-.4,"idle","plaza"],[11.6,-1.8,.4,"idle","plaza"],[15.0,-6.2,-PI/2,"idle","terrace"],[13.2,.4,-1.9,"idle","terrace"],[14.4,4.0,-PI/2,"idle","bar"],
		[-7.4,5.4,1.2,"idle","walk"],[-7.6,9.4,1.9,"idle","walk"],[2.2,3.4,.6,"dance","plaza"],[-.6,3.8,-2.4,"dance","plaza"],[4.4,-13.2,.9,"idle","view"],[13.8,-15.8,.2,"idle","pier"],[-16.8,.6,1.2,"idle","view"],[-17.4,-10.4,1.4,"idle","pier"],[-1.6,11.6,2.6,"idle","walk"],[6.4,12.4,.4,"idle","walk"]])+_seat_hangouts()
