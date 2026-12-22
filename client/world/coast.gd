extends "res://world/city.gd"
## Coastline: a beach on the same clock as Downtown. Shares its instancing,
## lamps and seats; the sea lies to the north (negative Z).
const WOOD := "a86a46"
const LINEN := "fff7dd"
const REEF := "ef6146"
const AQUA := "0d828b"
const TEAK := "c99060"
const SHORE := -13.0
const PIER := Vector2(1.75,-30.5)
var _floaters: Array = []
var _hills: StandardMaterial3D
var _sway := 0.0


func _ready() -> void:
	_rng.seed = 612
	add_child(_solid)
	_atmosphere()
	bay.shader = preload("res://world/lagoon.gdshader")
	water.position.y = -.27
	(water.mesh as PlaneMesh).size = Vector2(420,420)
	_sand()
	_boardwalk()
	_pier()
	_tide_club()
	_sunbathing()
	_volleyball()
	_surf_corner()
	_seafront()
	_headlands()
	for spot: Array in [[Vector3(-4.3,0,2.6),5.6],[Vector3(4.4,0,.8),5.2],[Vector3(5.0,0,13.2),6.0],[Vector3(-5.6,0,12.6),5.5],[Vector3(-18.4,0,1.5),5.8],[Vector3(18.6,0,2.2),5.4],[Vector3(17.9,0,-10.6),4.8]]:
		_palm(spot[0],spot[1])
		_block(spot[0]+Vector3.UP*1.5,Vector3(.58,3,.48))
	_submit()
	set_hour(hour)


func _process(delta: float) -> void:
	super(delta)
	_sway = fmod(_sway+delta,TAU*20.0)
	for item: Array in _floaters:
		var node: Node3D = item[0]
		node.position.y = item[1]+.05*sin(_sway*1.1+item[2])
		node.rotation.z = .025*sin(_sway*.9+item[2]*2.0)
		node.rotation.x = .018*sin(_sway*.7+item[2])


func set_hour(value: float) -> void:
	super(value)
	if _hills:
		var altitude := cos((hour-12.0)*TAU/24.0)
		var daylight := smoothstep(.16,.62,altitude)
		var night := 1.0-smoothstep(-.32,.08,altitude)
		_hills.albedo_color = Color("c98c84").lerp(Color("ffffff"),daylight).lerp(Color("39436a"),night)


func _sand() -> void:
	_box(Vector3(0,-.55,1),Vector3(64,1.06,28),"dcb98a")
	_block(Vector3(0,-.5,1),Vector3(40,1,28))
	# Wet slope under the water's edge.
	var tilt := Basis(Vector3.RIGHT,-.24)
	_piece("box:sand",Vector3(0,-1.17,SHORE-3.9),Vector3(64,.4,8.2),"c9ae8c",tilt)
	for i in 9:
		_piece("box:sand",Vector3(0,-.030,SHORE+1.45-i*.18),Vector3(64,.03+i*.0008,.18),Color("efe0cc").lerp(Color("c9ae8c"),(i+1)/9.0).to_html(false))
	for side in [-1,1]:
		_block(Vector3(side*19.6,2,1),Vector3(.2,4,28))
		_block(Vector3(side*11.3,2,SHORE-.1),Vector3(17.4,4,.2))
		for i in 5:
			_prop("beach_rocks",Vector3(side*(20.9+(i%2)*.8),-.12,-13.6+i*2.2),i*1.9+side,_rng.randf_range(1.3,2.1),"d9cbbb")
		_prop("beach_rocks",Vector3(side*17.6,-.72,-15.0),side*.9,1.3,"d9cbbb")
	_block(Vector3(0,2,15.1),Vector3(40,4,.2))
	_prop("beach_rocks",Vector3(-8.2,-1.02,-16.4),2.0,1.15,"d9cbbb")
	# Shells and pebbles, gathered in drifts.
	for i in 120:
		var x := _rng.randf_range(-19,19)
		if absf(x)<3.4:
			continue
		_piece("leaf",Vector3(x,-.018,_rng.randf_range(-12.6,-9.5) if i%3 else _rng.randf_range(-9,14)),Vector3(.10,.02,.06)*_rng.randf_range(.5,1.2),["d6ae81","fff7dd","c9927b"][i%3])


func _boardwalk() -> void:
	for i in 78:
		var z := 14.8-i*.36
		var width := 5.8 if z< -8 else 3.2
		_box(Vector3(0,-.018,z),Vector3(width,.042,.349),TEAK if i%3 else "d29969")
	for side in [-1,1]:
		for z in [-6,-2,3,7,11,14]:
			var p := Vector3(side*1.62,0,z)
			_rod(p,p+Vector3.UP*.62,.16,WOOD)
			_rod(p+Vector3.UP*.62,p+Vector3.UP*.66,.18,LINEN)
			_block(p+Vector3.UP*.31,Vector3(.18,.62,.18))
		# Tall posts carry the string lights.
		for z in [-7.4,-1.0,5.4,11.8]:
			var p := Vector3(side*2.1,0,z)
			_rod(p,p+Vector3.UP*3.3,.10,WOOD)
			_block(p+Vector3.UP*1.6,Vector3(.14,3.2,.14))
	var ends := [-7.4,-1.0,5.4,11.8]
	for i in 3:
		var side := 1 if i%2 else -1
		_string_lights(Vector3(side*2.1,3.25,ends[i]),Vector3(-side*2.1,3.25,ends[i+1]),.45,14)
		_string_lights(Vector3(2.1,3.25,ends[i]),Vector3(2.1,3.25,ends[i+1]),.5,12)
	for z in [-4.0,8.6]:
		_lamp(Vector3(0,2.9,z),"ffcf94",1.5,6.5,0.0)
	for side in [-1,1]:
		var seat := Vector3(side*2.45,0,-9.6)
		_bench(seat,-side*PI/2)


func _bench(p: Vector3, yaw: float) -> void:
	_generated_prop("teak_bench",p,yaw)
	var along := absf(sin(yaw))>.5
	_block(p+Vector3.UP*.45,Vector3(.68,.9,1.86) if along else Vector3(1.86,.9,.68))
	for i in [-1,1]:
		var at := p+Basis(Vector3.UP,yaw)*Vector3(i*.45,.468,.02)
		_seat(at,yaw+PI,"bench")


func _pier() -> void:
	var far := PIER.y
	var length := SHORE-far
	_block(Vector3(0,-.5,(SHORE+far)*.5-.3),Vector3(3.5,1,length+.6))
	_block(Vector3(0,-.5,far-1.6),Vector3(10,1,4.2))
	for i in int(length/.36)+1:
		var z := SHORE-.18-i*.36
		if z>far+.4:
			_box(Vector3(0,-.018,z),Vector3(3.5,.05,.345),TEAK if i%4 else "d29969")
	for i in 12:
		_box(Vector3(0,-.018,far+.33-i*.36),Vector3(10,.05,.345),TEAK if i%4 else "d29969")
	for side in [-1,1]:
		_box(Vector3(side*1.6,-.16,(SHORE+far)*.5),Vector3(.14,.22,length),"854d33")
		var top := Vector3.ZERO
		for i in 7:
			var p := Vector3(side*1.72,0,SHORE-1.0-i*2.75)
			_rod(p-Vector3.UP*2.4,p+Vector3.UP*1.0,.15,WOOD)
			_rod(p+Vector3.UP,p+Vector3.UP*1.05,.17,LINEN)
			if i:
				_rope(top,p+Vector3.UP*.9)
			top = p+Vector3.UP*.9
		_block(Vector3(side*1.78,1,(SHORE+far)*.5-.1),Vector3(.12,2,length+.2))
		for z in [far+.3,far-3.4]:
			var q := Vector3(side*4.85,0,z)
			_rod(q-Vector3.UP*2.4,q+Vector3.UP*1.0,.17,WOOD)
			_rod(q+Vector3.UP,q+Vector3.UP*1.05,.19,LINEN)
		_rope(Vector3(side*4.85,.9,far+.3),Vector3(side*4.85,.9,far-3.4))
		_rope(Vector3(side*4.85,.9,far+.3),Vector3(side*1.72,.9,far+.6))
		_block(Vector3(side*4.95,1,far-1.6),Vector3(.12,2,4.2))
		_block(Vector3(side*3.4,1,far+.55),Vector3(3.2,2,.12))
		_prop("lantern",Vector3(side*1.45,0,SHORE-5.2),.3)
		_prop("lantern",Vector3(side*4.5,0,far-3.1),.2)
	_rope(Vector3(-4.85,.9,far-3.4),Vector3(4.85,.9,far-3.4))
	_block(Vector3(0,1,far-3.65),Vector3(10,2,.12))
	_bench(Vector3(-2.7,0,far-1.3),PI)
	_bench(Vector3(2.7,0,far-1.3),PI)
	_lamp(Vector3(0,2.4,far-1.4),"ffcf94",1.4,6.5,0.0)
	for item: Array in [["motor_boat",Vector3(3.15,-.52,-20.2),.04],["motor_boat",Vector3(-3.2,-.52,-25.4),PI+.05]]:
		_float(item[0],item[1],item[2])
	_rope(Vector3(1.72,.7,-19.5),Vector3(2.6,.25,-18.6))
	_rope(Vector3(-1.72,.7,-25.0),Vector3(-2.6,.25,-26.6))
	_float("sail_boat",Vector3(15,-.3,-38),.5)
	_float("sail_boat",Vector3(-24,-.3,-50),2.5)
	_float("sail_boat",Vector3(36,-.3,-70),-.4)


func _rope(a: Vector3, b: Vector3) -> void:
	var last := a
	for i in range(1,7):
		var u := i/6.0
		var p := a.lerp(b,u)+Vector3.DOWN*.16*sin(u*PI)
		_rod(last,p,.035,"d9c39a")
		last = p


func _float(asset: String, p: Vector3, yaw: float) -> void:
	var boat := (load("res://assets/props/%s.glb"%asset) as PackedScene).instantiate() as Node3D
	boat.position = p
	boat.rotation.y = yaw
	add_child(boat)
	_floaters.append([boat,p.y,p.x])


func _tide_club() -> void:
	_box(Vector3(-11,-.03,-4),Vector3(11,.06,10),TEAK)
	for x in [-16.2,-11,-5.8]:
		_box(Vector3(x,3.5,-4),Vector3(.2,.26,9.7),"854d33")
	for x in [-16.2,-5.8]:
		for z in [-8.5,.5]:
			_box(Vector3(x,1.7,z),Vector3(.26,3.4,.26),WOOD)
			_block(Vector3(x,1.7,z),Vector3(.3,3.4,.3))
	# Slatted roof with a pale canopy on top.
	for i in 27:
		_box(Vector3(-11,3.68,-8.7+i*.36),Vector3(11,.07,.16),"a87859")
	_box(Vector3(-11,3.78,-4),Vector3(11.2,.10,10),"efe4d6")
	for z in [-9.0,1.0]:
		_box(Vector3(-11,3.72,z),Vector3(11.3,.34,.09),WOOD)
	_sign("T I D E   C L U B",Vector3(-11,3.72,1.07),LINEN,.0036)
	_box(Vector3(-11,1.65,-8.5),Vector3(10.2,3.3,.16),"efe4d6")
	_box(Vector3(-11,.55,-8.41),Vector3(10.2,1.1,.05),AQUA)
	for i in 42:
		_box(Vector3(-16.02+i*.245,1.65,-8.61),Vector3(.20,3.3,.05),TEAK if i%5 else "a87859")
	_box(Vector3(-11,2.0,-8.65),Vector3(4.6,.95,.05),AQUA)
	_sign("T I D E   C L U B",Vector3(-11,2.0,-8.69),LINEN,.0058).rotation.y = PI
	_block(Vector3(-11,1.65,-8.5),Vector3(10.2,3.3,.3))
	for x in [-13.3,-8.7]:
		_prop("back_bar",Vector3(x,0,-8.05),0.0,.93)
		_block(Vector3(x,1.2,-8.05),Vector3(2.8,2.4,.55))
	for x in [-12.5,-9.5]:
		_prop("beach_bar",Vector3(x,0,-6.55))
		_block(Vector3(x,.6,-6.55),Vector3(3.05,1.2,.86))
	_box(Vector3(-11,2.3,-8.38),Vector3(1.5,1.0,.06),AQUA)
	_prop("surfboard",Vector3(-11,1.55,-8.28),0.0,.72)
	for i in 6:
		var p := Vector3(-13.5+i,0,-5.72)
		_prop("bar_stool",p,PI+(i%3-1)*.3)
		_block(p+Vector3.UP*.45,Vector3(.42,.9,.42))
	for i in 5:
		_prop("rattan_lamp",Vector3(-14+i*1.5,2.1,-6.1),i*.8,1.3)
	_lamp(Vector3(-11,2.6,-5.4),"ffc88a",1.7,6.5,.2)
	_sofa(Vector3(-15.4,0,-2.2),PI/2)
	_sofa(Vector3(-13.4,0,-.05),PI)
	_table(Vector3(-13.6,0,-2.1))
	for side in [-1,1]:
		_string_lights(Vector3(-11+side*5.2,3.45,.5),Vector3(-11,3.45,.5),.35,12)
	_prop("grass_planter",Vector3(-17.2,0,-6.0),PI/2)
	_block(Vector3(-17.2,.5,-6.0),Vector3(.62,1.0,1.7))


func _sofa(p: Vector3, yaw: float) -> void:
	_prop("terrace_sofa",p,yaw)
	var along := absf(sin(yaw))>.5
	_block(p+Vector3.UP*.45,Vector3(.95,.9,1.92) if along else Vector3(1.92,.9,.95))
	for i in [-1,1]:
		_seat(p+Basis(Vector3.UP,yaw)*Vector3(i*.40,.50,.10),yaw+PI,"sofa")


func _table(p: Vector3) -> void:
	_prop("lounge_table",p,p.x)
	_block(p+Vector3.UP*.25,Vector3(.84,.5,.84))


func _sunbathing() -> void:
	for spot: Array in [[Vector3(6.6,0,-9.6),""],[Vector3(11.2,0,-9.9),"7fd0cf"],[Vector3(15.6,0,-9.4),""],[Vector3(7.4,0,-1.4),"7fd0cf"],[Vector3(14.6,0,-1.8),""]]:
		_parasol(spot[0],spot[1])
	for spot: Array in [[Vector3(4.6,0,-6.2),.5,""],[Vector3(16.6,0,-5.6),-.35,"b8e4df"],[Vector3(-6.6,0,-11.0),.2,"b8e4df"],[Vector3(-12.8,0,-11.3),-.5,""],[Vector3(12.0,0,1.9),1.2,"ffd9b0"]]:
		_prop("beach_towel",spot[0],spot[1],1.0,spot[2])


func _parasol(p: Vector3, tint: String) -> void:
	_prop("parasol",p,p.x,1.0,tint)
	_block(p+Vector3.UP*1.2,Vector3(.5,2.4,.5))
	for side in [-1,1]:
		var bed := p+Vector3(side*.98,0,-.15)
		_prop("sun_lounger",bed,PI)
		_block(bed+Vector3.UP*.4,Vector3(.86,.8,2.02))
		_seat(bed+Vector3(side*.17,.455,.30),-side*PI/2,"lounger",bed+Vector3(side*.95,0,.30))


func _volleyball() -> void:
	var c := Vector3(12.2,0,7.6)
	for side in [-1,1]:
		var post := c+Vector3(0,0,side*2.9)
		_rod(post,post+Vector3.UP*2.45,.11,WOOD)
		_rod(post+Vector3.UP*2.45,post+Vector3.UP*2.5,.13,REEF)
		_block(post+Vector3.UP*1.2,Vector3(.24,2.4,.24))
		_rod(post+Vector3.UP*2.3,post+Vector3(0,0,side*1.1),.018,LINEN)
		_box(c+Vector3(0,.004,side*2.75),Vector3(10.4,.012,.06),AQUA)
		_box(c+Vector3(side*5.2,.004,0),Vector3(.06,.012,5.5),AQUA)
	for y in [1.5,2.38]:
		_box(c+Vector3.UP*y,Vector3(.03,.055,5.7),LINEN)
	_block(c+Vector3.UP*1.2,Vector3(.10,2.4,5.8))
	var quad := QuadMesh.new()
	quad.size = Vector2(5.7,.86)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _net_texture()
	mat.uv1_scale = Vector3(57,8.6,1)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = .4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad.material = mat
	var net := MeshInstance3D.new()
	net.mesh = quad
	net.position = c+Vector3.UP*1.94
	net.rotation.y = PI/2
	add_child(net)
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = .11
	sphere.height = .22
	sphere.radial_segments = 20
	sphere.rings = 10
	ball.mesh = sphere
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://world/volleyball.gdshader")
	ball.material_override = skin
	ball.position = c+Vector3(-1.7,.10,1.4)
	add_child(ball)


func _net_texture() -> ImageTexture:
	var image := Image.create(32,32,true,Image.FORMAT_RGBA8)
	image.fill(Color(1,1,1,0))
	for i in 32:
		for j in 4:
			image.set_pixel(i,j,Color("efe6d0"))
			image.set_pixel(j,i,Color("efe6d0"))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _surf_corner() -> void:
	# Board rack, and a fire bowl with benches for the evening.
	var rack := Vector3(-7.6,0,6.4)
	for x in [-1.5,1.5]:
		_rod(rack+Vector3(x,0,0),rack+Vector3(x,1.25,0),.09,WOOD)
	for y in [.35,1.2]:
		_rod(rack+Vector3(-1.7,y,.06),rack+Vector3(1.7,y,.06),.07,WOOD)
	var tints := ["","ffd98f","a8e0dc",""]
	for i in 4:
		_board(rack+Vector3(-1.05+i*.7,0,-.10),tints[i])
	_block(rack+Vector3.UP*1.0,Vector3(3.5,2.0,.6))
	_sign("S U R F",rack+Vector3(0,.78,.14),LINEN,.003)
	_box(rack+Vector3(0,.78,.10),Vector3(1.2,.34,.05),AQUA)
	var fire := Vector3(-12.6,0,8.2)
	_fire(fire)
	_bench(fire+Vector3(0,0,-2.2),0.0)
	_bench(fire+Vector3(-2.3,0,.1),PI/2)
	_bench(fire+Vector3(.1,0,2.3),PI)


func _board(p: Vector3, tint: String) -> void:
	_prop("surfboard",p,.06*sin(p.x*9.0),.98,tint)


## What lies behind the beach: a stone wall, planting and the seafront hotels.
func _seafront() -> void:
	_box(Vector3(0,.30,15.35),Vector3(64,1.3,.5),"975f56")
	_box(Vector3(0,.98,15.35),Vector3(64,.10,.62),STONE)
	_box(Vector3(0,.35,20),Vector3(64,1.1,9),"d9cfc4")
	for x in [-16.5,-10.5,10.5,16.5]:
		_prop("shrub",Vector3(x,.85,16.4),x,.85)
	for x in [-14.0,-7.5,7.5,14.0]:
		_prop("palm",Vector3(x,.8,18.2),x,.95)
	for item: Array in [[-24,13,12],[-9.5,16,15],[8.5,15,11],[24,14,17]]:
		_piece("boxfar",Vector3(item[0],item[2]*.5,29),Vector3(item[1],item[2],8),"fff4ea")
		_piece("boxfar",Vector3(item[0],item[2]+.15,29),Vector3(item[1]+.6,.4,8.6),"e7c4a4")
	for side in [-1,1]:
		_rod(Vector3(side*2.1,.9,15.35),Vector3(side*2.1,3.4,15.35),.10,WOOD)
	_string_lights(Vector3(-2.1,3.35,15.35),Vector3(2.1,3.35,15.35),.3,8)


## Two rings of hills on the far shore, drawn as one mesh.
func _headlands() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ridge := FastNoiseLite.new()
	ridge.seed = 5
	ridge.frequency = .9
	for layer in 2:
		var radius := 118.0-layer*24.0
		var foot := Color("7fb0b4") if layer==0 else Color("5f9a94")
		var crest := Color("a3c4cc") if layer==0 else Color("7fae9d")
		var points := 160
		for i in points:
			var quad := []
			for k in [i,i+1]:
				var a: float = TAU*k/points
				var open := smoothstep(.22,.55,absf(wrapf(a-PI,-PI,PI)))
				var tall: float = maxf(0.0,(9.0+15.0*ridge.get_noise_2d(cos(a)*3.0+layer*7.0,sin(a)*3.0)+3.5*ridge.get_noise_2d(cos(a)*13.0,sin(a)*13.0+layer))*(1.25-layer*.35))*open-1.0
				quad.append([Vector3(sin(a)*radius,-1.2,cos(a)*radius),Vector3(sin(a)*(radius+4),maxf(tall,-1.2),cos(a)*(radius+4))])
			for corner: Array in [[0,0],[0,1],[1,1],[0,0],[1,1],[1,0]]:
				tool.set_color(crest if corner[1] else foot)
				tool.add_vertex(quad[corner[0]][corner[1]])
	_hills = StandardMaterial3D.new()
	_hills.vertex_color_use_as_albedo = true
	_hills.vertex_color_is_srgb = true
	_hills.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hills.cull_mode = BaseMaterial3D.CULL_DISABLED
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = _hills
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func hangouts() -> Array:
	var result := []
	for item: Array in [[-2.9,-4.6,1.2,"idle","walk"],[2.9,3.6,-1.9,"idle","walk"],[-1.0,-11.4,0.0,"idle","pier"],[4.0,-33.3,.4,"idle","pier"],[-4.0,-33.3,-.4,"idle","pier"],
			[9.2,6.6,-1.57,"idle","net"],[14.9,8.4,1.57,"idle","net"],[-7.4,-3.2,.3,"idle","bar"],[-9.0,-2.4,1.9,"dance","bar"],[-7.6,8.0,0.0,"idle","surf"],[-10.9,6.6,.8,"idle","fire"],
			[8.9,-6.4,0.0,"idle","sand"],[13.4,-6.6,0.0,"idle","sand"]]:
		result.append({"at":Vector3(item[0],0,item[1]),"yaw":item[2],"act":item[3],"tag":item[4]})
	return result+_seat_hangouts()
