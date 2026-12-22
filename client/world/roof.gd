extends "res://world/city.gd"
## Halcyon Roof: a garden, pool and lounge on top of a tower, on the city clock.
## The deck is at y = 0; the streets lie sixty metres below.
const TEAK := "c99060"
const TILE := "d9cfc4"
const POOL_AREA := Rect2(-5.6,-11.4,11.2,4.9)
const EDGE := Rect2(-14,-12,28,25)
var _pool := ShaderMaterial.new()


func _ready() -> void:
	_rng.seed = 90210
	add_child(_solid)
	_atmosphere()
	water.position.y = -62
	(water.mesh as PlaneMesh).size = Vector2(700,700)
	_deck()
	_view()
	_glass_pool()
	_lift_house()
	_bar()
	_fire_lounge()
	_lantern_garden()
	_lookout()
	_submit()
	set_hour(hour)


func set_hour(value: float) -> void:
	super(value)
	var altitude := cos((hour-12.0)*TAU/24.0)
	_pool.set_shader_parameter("lit",1.0-smoothstep(-.05,.45,altitude))
	_pool.set_shader_parameter("sky",Color("d98c86").lerp(Color("9fcbe6"),smoothstep(.16,.62,altitude)).lerp(Color("1c2140"),1.0-smoothstep(-.32,.08,altitude)))


func _deck() -> void:
	# The deck leaves a hole for the pool.
	var p := POOL_AREA
	var pieces := [Rect2(EDGE.position.x,EDGE.position.y,p.position.x-EDGE.position.x,p.end.y-EDGE.position.y),
		Rect2(p.end.x,EDGE.position.y,EDGE.end.x-p.end.x,p.end.y-EDGE.position.y),
		Rect2(EDGE.position.x,p.end.y,EDGE.size.x,EDGE.end.y-p.end.y)]
	for area: Rect2 in pieces:
		var c := area.get_center()
		_box(Vector3(c.x,-.5,c.y),Vector3(area.size.x,1.0,area.size.y),TILE)
	_block(Vector3(0,-.5,.5),Vector3(EDGE.size.x,1,EDGE.size.y))
	_box(Vector3(0,-3.2,.5),Vector3(27.6,4.4,24.6),"4a4560")
	# Teak walk from the lift to the pool.
	for i in 44:
		_box(Vector3(0,.002,9.9-i*.36),Vector3(3.0,.03,.345),TEAK if i%4 else "d29969")
	for z in [7.9,2.2,-1.9]:
		for side in [-1,1]:
			_prop("lantern",Vector3(side*1.75,0,z),z)
	for side in [-1,1]:
		_prop("grass_planter",Vector3(side*2.6,0,-1.6),0.0)
		_block(Vector3(side*2.6,.5,-1.6),Vector3(1.7,1.0,.6))
		for z in [-1.6,8.6]:
			var post := Vector3(side*3.65,0,z)
			_rod(post,post+Vector3.UP*3.3,.07,INK)
			_block(post+Vector3.UP*1.5,Vector3(.12,3.0,.12))
	_string_lights(Vector3(-3.65,3.25,-1.6),Vector3(3.65,3.25,3.5),.5,18)
	_string_lights(Vector3(3.65,3.25,3.5),Vector3(-3.65,3.25,8.6),.5,18)
	_rod(Vector3(3.65,0,3.5),Vector3(3.65,3.3,3.5),.07,INK)
	_block(Vector3(3.65,1.5,3.5),Vector3(.12,3.0,.12))
	# Glass balustrade: panes, posts and a brass rail.
	var corners := [Vector3(-13.8,0,-11.8),Vector3(13.8,0,-11.8),Vector3(13.8,0,12.8),Vector3(-13.8,0,12.8)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i+1)%4]
		var length := a.distance_to(b)
		var count := roundi(length/1.95)
		var along := (b-a)/length
		_block((a+b)*.5+Vector3.UP*1.1,(b-a).abs()+Vector3(.16,2.2,.16))
		_box((a+b)*.5+Vector3.UP*.06,(b-a).abs()+Vector3(.2,.12,.2),"4a4560")
		_rod(a+Vector3.UP*1.12,b+Vector3.UP*1.12,.06,BRASS)
		for k in count:
			var at := a+along*(k+.5)*length/count
			_piece("clear",at+Vector3.UP*.62,Vector3(length/count-.10,.92,.02) if absf(along.x)>.5 else Vector3(.02,.92,length/count-.10),"ffffff")
			_rod(a+along*k*length/count+Vector3.UP*.1,a+along*k*length/count+Vector3.UP*1.12,.045,INK)


## The city from above: roofs at every height, the bay to the north.
func _view() -> void:
	for i in 240:
		var angle := TAU*i/240.0+_rng.randf_range(-.015,.015)
		var dir := Vector3(sin(angle),0,-cos(angle))
		var ring := i%3
		var away: float = [_rng.randf_range(30,42),_rng.randf_range(52,74),_rng.randf_range(88,125)][ring]
		var top: float = [_rng.randf_range(-36,-8),_rng.randf_range(-20,7),_rng.randf_range(-12,22)][ring]
		if absf(dir.x)<.34 and dir.z<0:
			if ring==2:
				continue
			top = minf(top,-26.0)
		var width := _rng.randf_range(7,12) if ring<2 else _rng.randf_range(9,16)
		var pos := dir*away
		var tone: String = ["fff4ea","e9dfe0","f3d9c6","d8d8e2"][i%4]
		_piece("boxfar",Vector3(pos.x,(top-62)*.5,pos.z),Vector3(width,top+62,width),tone)
		_piece("boxfar",Vector3(pos.x,top+1.0,pos.z),Vector3(width*.5,2.4,width*.5),tone)
		if i%5==0:
			_piece("boxfar",Vector3(pos.x,top+4.2,pos.z),Vector3(.2,5,.2),tone)
			_piece("boxlit",Vector3(pos.x,top+6.8,pos.z),Vector3(.4,.4,.4),ROSE)
	# Lit avenues between the blocks.
	for i in 9:
		var x := -80.0+i*20
		_piece("boxlit",Vector3(x,-61.2,40),Vector3(1.0,.1,190),"8a5a3c")
		_piece("boxlit",Vector3(0,-61.2,-20+i*18),Vector3(210,.1,1.0),"8a5a3c")


func _glass_pool() -> void:
	var c := POOL_AREA.get_center()
	var size := POOL_AREA.size
	# Basin
	_box(Vector3(c.x,-1.5,c.y),Vector3(size.x,.1,size.y),"0d5f6e")
	_pool.shader = preload("res://world/pool.gdshader")
	var plane := PlaneMesh.new()
	plane.size = size
	plane.material = _pool
	var surface := MeshInstance3D.new()
	surface.mesh = plane
	surface.position = Vector3(c.x,-.10,c.y)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	# Coping
	for side in [-1,1]:
		_box(Vector3(side*(size.x*.5+.16),.03,c.y),Vector3(.36,.14,size.y+.6),STONE)
		_box(Vector3(c.x,.03,c.y+side*(size.y*.5+.16)),Vector3(size.x+.68,.14,.36),STONE)
		_box(Vector3(side*(size.x*.5-.02),-.6,c.y),Vector3(.04,1.2,size.y),"1f7f86")
	_box(Vector3(c.x,-.6,c.y+size.y*.5-.02),Vector3(size.x,1.2,.04),"1f7f86")
	_block(Vector3(c.x,1,c.y),Vector3(size.x+.7,2,size.y+.7))
	for x in [-1.0,1.0]:
		var rail: Array[Vector3] = [Vector3(4.2+x*.28,-.5,-6.95),Vector3(4.2+x*.28,.75,-6.75),Vector3(4.2+x*.28,.85,-6.45),Vector3(4.2+x*.28,.05,-6.2)]
		for i in 3:
			_rod(rail[i],rail[i+1],.045,"b9bcc4")
	for x in [-4.4,-2.7,2.7,4.4]:
		var bed := Vector3(x,0,-4.55)
		_prop("sun_lounger",bed,PI)
		_block(bed+Vector3.UP*.4,Vector3(.86,.8,2.02))
		var out := signf(x)*(1.0 if absf(x)>3.5 else -1.0)
		_seat(bed+Vector3(out*.17,.455,.30),-out*PI/2,"lounger",bed+Vector3(out*.95,0,.30))
	for side in [-1,1]:
		_prop("parasol",Vector3(side*3.55,0,-4.2),side,.98,"cfd6e6")
		_block(Vector3(side*3.55,1.2,-4.2),Vector3(.5,2.4,.5))
		_prop("lantern",Vector3(side*1.75,0,-5.75),.4)
	_lamp(Vector3(0,.7,c.y),"5fe0ea",1.5,6.5,0.0)


func _lift_house() -> void:
	var c := Vector3(0,0,11.5)
	_box(c+Vector3(0,1.55,.1),Vector3(5.4,3.1,2.4),"efe4d6")
	_block(c+Vector3(0,1.55,.1),Vector3(5.4,3.1,2.4))
	_box(c+Vector3(0,3.16,-.1),Vector3(6.2,.14,3.2),"4a4560")
	for i in 9:
		for side in [-1,1]:
			_box(c+Vector3(side*(1.25+i*.17),1.55,-1.13),Vector3(.11,3.1,.06),TEAK)
	# Lift doors
	_box(c+Vector3(0,1.2,-1.12),Vector3(1.8,2.4,.08),INK)
	for side in [-1,1]:
		_box(c+Vector3(side*.41,1.15,-1.17),Vector3(.79,2.28,.04),"8d8a96")
		_box(c+Vector3(side*.06,1.15,-1.195),Vector3(.02,2.2,.02),INK)
		_prop("grass_planter",Vector3(side*3.9,0,11.3),0.0)
		_block(Vector3(side*3.9,.5,11.3),Vector3(1.7,1.0,.6))
	_box(c+Vector3(1.08,1.25,-1.17),Vector3(.09,.2,.03),"d5ff61",true)
	_box(c+Vector3(0,2.72,-1.14),Vector3(2.6,.46,.06),INK)
	var title := _sign("H A L C Y O N",c+Vector3(0,2.72,-1.19),CREAM,.0036)
	title.rotation.y = PI
	_lamp(c+Vector3(0,2.7,-2.4),"ffd8a4",1.2,5.0,.1)


func _bar() -> void:
	# Pergola with a bar under it, in the north-west corner.
	var c := Vector3(-10.1,0,-8.6)
	for x in [-3.3,3.3]:
		for z in [-2.6,2.6]:
			_box(c+Vector3(x,1.5,z),Vector3(.16,3.0,.16),"4a4560")
			_block(c+Vector3(x,1.5,z),Vector3(.2,3.0,.2))
	for z in [-2.6,2.6]:
		_box(c+Vector3(0,3.05,z),Vector3(7.0,.18,.14),"4a4560")
	for i in 20:
		_box(c+Vector3(-3.35+i*.353,3.18,0),Vector3(.07,.12,5.7),TEAK)
	_box(c+Vector3(0,1.3,-2.66),Vector3(6.5,2.6,.08),"a87859")
	_block(c+Vector3(0,1.3,-2.66),Vector3(6.5,2.6,.2))
	_prop("back_bar",c+Vector3(0,0,-2.3),0.0,.88)
	_block(c+Vector3(0,1.2,-2.3),Vector3(2.7,2.4,.5))
	_prop("cocktail_bar",c+Vector3(0,0,-.75))
	_block(c+Vector3(0,.6,-.75),Vector3(3.05,1.2,.86))
	for i in 4:
		var stool := c+Vector3(-1.2+i*.8,0,.12)
		_prop("bar_stool",stool,PI+(i%3-1)*.35)
		_block(stool+Vector3.UP*.45,Vector3(.42,.9,.42))
	for i in 3:
		_prop("rattan_lamp",c+Vector3(-1.2+i*1.2,1.95,-.6),i,1.1)
	_lamp(c+Vector3(0,2.3,-.2),"ffb87a",1.7,5.0,.1)


func _sofa(p: Vector3, yaw: float) -> void:
	_prop("terrace_sofa",p,yaw)
	var along := absf(sin(yaw))>.5
	_block(p+Vector3.UP*.45,Vector3(.95,.9,1.92) if along else Vector3(1.92,.9,.95))
	for i in [-1,1]:
		_seat(p+Basis(Vector3.UP,yaw)*Vector3(i*.40,.50,.10),yaw+PI,"sofa")


func _table(p: Vector3) -> void:
	_prop("lounge_table",p,p.x)
	_block(p+Vector3.UP*.25,Vector3(.84,.5,.84))


func _fire_lounge() -> void:
	var c := Vector3(-9.2,0,2.0)
	# Low timber platform look: a rug of deck boards.
	for i in 15:
		_box(c+Vector3(0,.004,-2.7+i*.385),Vector3(5.6,.03,.37),"a87859" if i%4 else "854d33")
	_fire(c)
	_sofa(c+Vector3(0,0,-2.25),0.0)
	_sofa(c+Vector3(0,0,2.25),PI)
	_sofa(c+Vector3(-2.3,0,0),PI/2)
	_table(c+Vector3(-2.05,0,-2.1))
	for z in [-3.6,3.6]:
		_prop("grass_planter",c+Vector3(-3.6,0,z),PI/2)
		_block(c+Vector3(-3.6,.5,z),Vector3(.62,1.0,1.7))
	_prop("lantern",c+Vector3(-2.1,0,2.0),.5)
	var posts := [c+Vector3(-3.9,0,-1.9),c+Vector3(3.4,0,-3.0),c+Vector3(3.4,0,3.0),c+Vector3(-3.9,0,1.9)]
	for p: Vector3 in posts:
		_rod(p,p+Vector3.UP*3.1,.07,INK)
		_block(p+Vector3.UP*1.5,Vector3(.12,3.0,.12))
	_string_lights(posts[0]+Vector3.UP*3.05,posts[2]+Vector3.UP*3.05,.5,16)
	_string_lights(posts[1]+Vector3.UP*3.05,posts[3]+Vector3.UP*3.05,.5,16)


func _bed(p: Vector3, size: Vector3) -> void:
	_box(p+Vector3.UP*size.y*.5,size,"4a4560")
	_box(p+Vector3.UP*size.y,Vector3(size.x+.06,.05,size.z+.06),TEAK)
	_box(p+Vector3.UP*(size.y+.01),Vector3(size.x-.14,.05,size.z-.14),"392d39")
	_block(p+Vector3.UP*(size.y*.5+.35),Vector3(size.x+.04,size.y+.7,size.z+.04))


func _lantern_garden() -> void:
	# Raised beds make a small path that turns twice, with a bench in each bay.
	_bed(Vector3(12.6,0,3.4),Vector3(1.6,.5,10.6))
	_bed(Vector3(6.6,0,5.6),Vector3(1.3,.5,3.8))
	_bed(Vector3(9.6,0,-1.7),Vector3(3.6,.5,1.2))
	for item: Array in [[Vector3(12.5,.5,-.6),.72],[Vector3(12.6,.5,1.2),.9],[Vector3(12.5,.5,5.4),.85],[Vector3(12.6,.5,7.6),.75],[Vector3(6.6,.5,4.6),.62],[Vector3(6.6,.5,6.6),.7],[Vector3(8.6,.5,-1.7),.6],[Vector3(10.4,.5,-1.7),.66]]:
		_prop("shrub",item[0],_rng.randf()*TAU,item[1])
	_prop("palm",Vector3(12.6,.3,3.3),1.0,.92)
	_prop("palm",Vector3(6.6,.3,5.6),2.4,.78)
	for z in [0.4,8.6]:
		_prop("grass_planter",Vector3(9.4 if z>1 else 6.6,0,z+(.6 if z>1 else .2)),0.0 if z>1 else PI/2)
		_block(Vector3(9.4 if z>1 else 6.6,.5,z+(.6 if z>1 else .2)),Vector3(1.7,1.0,.6) if z>1 else Vector3(.62,1.0,1.7))
	_bench(Vector3(11.3,0,1.6),-PI/2)
	_bench(Vector3(11.3,0,5.6),-PI/2)
	for item: Vector3 in [Vector3(11.4,0,3.6),Vector3(7.6,0,2.6),Vector3(7.7,0,7.9),Vector3(11.4,0,7.6),Vector3(8.0,0,-.7),Vector3(11.3,0,-.6)]:
		_prop("lantern",item,item.x,1.0 if item.x>8 else 1.35)
	var posts := [Vector3(7.5,0,-.4),Vector3(11.6,0,-.2),Vector3(7.5,0,8.9),Vector3(11.7,0,8.7)]
	for p: Vector3 in posts:
		_rod(p,p+Vector3.UP*3.2,.07,INK)
		_block(p+Vector3.UP*1.5,Vector3(.12,3.0,.12))
	_string_lights(posts[0]+Vector3.UP*3.15,posts[3]+Vector3.UP*3.15,.6,20)
	_string_lights(posts[1]+Vector3.UP*3.15,posts[2]+Vector3.UP*3.15,.6,20)
	_lamp(Vector3(9.6,2.5,2.2),"ffc07a",1.5,5.2,0.0)
	_lamp(Vector3(9.4,2.5,6.8),"ffc07a",1.3,4.8,0.0)


func _bench(p: Vector3, yaw: float) -> void:
	_generated_prop("teak_bench",p,yaw)
	var along := absf(sin(yaw))>.5
	_block(p+Vector3.UP*.45,Vector3(.68,.9,1.86) if along else Vector3(1.86,.9,.68))
	for i in [-1,1]:
		_seat(p+Basis(Vector3.UP,yaw)*Vector3(i*.45,.468,.02),yaw+PI,"bench")


## A quiet corner that looks out over the bay.
func _lookout() -> void:
	_sofa(Vector3(10.0,0,-6.9),PI)
	_table(Vector3(10.0,0,-8.5))
	for x in [7.6,12.7]:
		_prop("grass_planter",Vector3(x,0,-10.9),0.0)
		_block(Vector3(x,.5,-10.9),Vector3(1.7,1.0,.6))
	_prop("lantern",Vector3(11.4,0,-7.0),.2)


func hangouts() -> Array:
	var result := []
	for item: Array in [[-1.0,-5.7,.2,"idle","pool"],[1.0,-5.6,-.3,"idle","pool"],[-6.2,2.6,1.4,"idle","fire"],[-6.3,-.2,1.9,"idle","fire"],[-10.9,-7.4,0.0,"idle","bar"],[-7.6,-7.6,1.0,"dance","bar"],
			[9.3,2.9,-1.5,"idle","garden"],[9.3,6.4,2.6,"idle","garden"],[9.4,-10.6,.2,"idle","view"],[2.3,5.4,.8,"idle","walk"],[-2.6,7.4,-.6,"idle","walk"],[-12.9,-3.0,1.57,"idle","view"]]:
		result.append({"at":Vector3(item[0],0,item[1]),"yaw":item[2],"act":item[3],"tag":item[4]})
	return result+_seat_hangouts()
