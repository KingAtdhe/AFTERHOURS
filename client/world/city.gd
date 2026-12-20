extends Node3D
## A self-contained, deterministic downtown scene. Instance transforms are
## collected at load time and submitted in a handful of material batches.

const INK := "242239"
const BRASS := "c08158"
const STONE := "e7c4a4"
const PEACH := "ff9e74"
const CREAM := "ffecc6"
const CYAN := "65efef"
const ROSE := "ff648b"

const DAY_SECONDS := 1200.0
var hour := 17.5
var cycling := true
var _tick := 0.0
var _club_phase := 0.0
var _club_lights: Array[OmniLight3D] = []
var gradient := ShaderMaterial.new()
var bay := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var env := Environment.new()
var _windows: StandardMaterial3D
var _towers: StandardMaterial3D
var _batches := {}
var _solid := StaticBody3D.new()
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 42017
	add_child(_solid)
	_atmosphere()
	_promenade()
	_skyline()
	_store(-10, "CAFÉ  SOL", PEACH, true)
	_luma_interior()
	_nightclub()
	_east_wall()
	_terrace()
	_landscape()
	_street_detail()
	_submit()
	set_hour(hour)


func _process(delta: float) -> void:
	_club_phase = fmod(_club_phase+delta,TAU)
	for i in _club_lights.size():
		_club_lights[i].light_energy = .85+.25*sin(_club_phase*2.0+i*PI)
	if not cycling:
		return
	_tick += delta
	if _tick >= 0.1:
		set_hour(hour + _tick * 24.0 / DAY_SECONDS)
		_tick = 0.0


func set_hour(value: float) -> void:
	hour = fposmod(value,24.0)
	if not _windows:
		return
	var angle := (hour - 12.0) * TAU / 24.0
	var altitude := cos(angle)
	var daylight := smoothstep(.16,.62,altitude)
	var night := 1.0 - smoothstep(-.32,.08,altitude)
	var direction := Vector3(-.2*altitude,.98*altitude,-sin(angle)).normalized()
	for shader: ShaderMaterial in [gradient,bay]:
		shader.set_shader_parameter("daylight",daylight)
		shader.set_shader_parameter("night",night)
		shader.set_shader_parameter("solar",direction)
	env.ambient_light_color = Color("c7c7ff").lerp(Color("deedff"),daylight).lerp(Color("889adf"),night)
	env.ambient_light_energy = .66 - .12 * daylight - .16 * night
	sun.light_energy = 1.15 - .61 * night - .56 * daylight
	sun.light_color = Color("ffbd90").lerp(Color("ffefdc"),daylight).lerp(Color("99afff"),night)
	sun.rotation_degrees = Vector3(-28 - 39 * daylight - 18 * night,55 + 90 * sin(angle),0)
	fill.light_color = Color("ffdddf").lerp(Color("d4ebff"),daylight).lerp(Color("ffc4d8"),night)
	fill.light_energy = .45 - .15 * night - .12 * daylight
	_windows.albedo_color = Color.WHITE.lerp(Color("7396b7"),daylight)
	_towers.albedo_color = Color.WHITE.lerp(Color("686197"),night)


func _atmosphere() -> void:
	var sky := Sky.new()
	gradient.shader = preload("res://world/twilight.gdshader")
	sky.sky_material = gradient
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c7c7ff")
	env.ambient_light_energy = .66
	var setting := WorldEnvironment.new()
	setting.environment = env
	add_child(setting)
	sun.rotation_degrees = Vector3(-28, 145, 0)
	sun.light_color = Color("ffbd90")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 36
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	fill.rotation_degrees = Vector3(-35,-35,0)
	fill.light_energy = .45
	fill.light_color = Color("ffdddf")
	add_child(fill)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(280,280)
	water.mesh = plane
	bay.shader = preload("res://world/bay.gdshader")
	water.material_override = bay
	water.position.y = -1.45
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _piece(kind: String, p: Vector3, size: Vector3, tint: String, axes := Basis.IDENTITY) -> void:
	if not _batches.has(kind):
		_batches[kind] = []
	_batches[kind].append([Transform3D(axes * Basis.from_scale(size),p),Color(tint)])


func _submit() -> void:
	for key: String in _batches:
		var mesh: PrimitiveMesh
		if key == "leaf":
			mesh = SphereMesh.new()
			mesh.radial_segments = 8
			mesh.rings = 4
		elif key.begins_with("round"):
			mesh = CylinderMesh.new()
			mesh.height = 1.
			mesh.radial_segments = 12
			mesh.rings = 0
		else:
			mesh = BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .78
		if key == "paving":
			mat.albedo_texture = _paving_texture()
			mat.roughness = .92
		var distant := key.ends_with("far") or key.ends_with("lit")
		if distant:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if key=="windowsfar":
			_windows=mat
		elif key=="boxfar":
			_towers=mat
		mesh.material = mat
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = mesh
		batch.instance_count = _batches[key].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, _batches[key][i][0])
			batch.set_instance_color(i, _batches[key][i][1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		if distant:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_batches.clear()


func _block(p: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var item := CollisionShape3D.new()
	item.shape = shape
	item.position = p
	_solid.add_child(item)


func _box(p: Vector3, s: Vector3, color: String, lit := false) -> void:
	_piece("boxlit" if lit else "box", p,s,color)


func _rod(a: Vector3, b: Vector3, diameter: float, color: String, lit := false) -> void:
	var axis := b-a
	var rot := Basis(Quaternion(Vector3.UP,axis.normalized()))
	_piece("roundlit" if lit else "round", (a+b)*.5,Vector3(diameter,axis.length(),diameter),color,rot)


func _promenade() -> void:
	var base := Vector3(0,-.8,0)
	var extent := Vector3(28,1.6,24)
	_box(base-Vector3.UP*.026,extent,"655259")
	_block(base,extent)
	for x in range(-7,7):
		for z in range(-6,6):
			var color: String = ["ad9993","b29d95","bfa69b","b59e95"][_rng.randi_range(0,3)]
			if abs(x+.5)<1:
				color = "776975"
			_piece("paving",Vector3(2*x+1,-.052,2*z+1),Vector3(1.982,.1,1.982),color)
	for side in [-1,1]:
		_box(Vector3(2*side,.001,0),Vector3(.06,.008,24),BRASS)
		for z in range(-11,12,2):
			_box(Vector3(2*side,.008,z),Vector3(.085,.012,.82),CREAM,true)
	_rail(Vector3(-13.7,0,-11.7),Vector3(-13.7,0,11.7),12)
	_rail(Vector3(-13.7,0,11.7),Vector3(13.7,0,11.7),14)
	_rail(Vector3(-4.8,0,-11.7),Vector3(-2.3,0,-11.7),2)
	_rail(Vector3(2.3,0,-11.7),Vector3(4.8,0,-11.7),2)


func _rail(a: Vector3, b: Vector3, count: int) -> void:
	_block((a+b)*.5+Vector3.UP*.9,(a-b).abs()+Vector3(.16,1.8,.16))
	for i in count+1:
		var p := a.lerp(b,float(i)/count)
		_rod(p,p+Vector3.UP*1.04,.086,INK)
	for h in [.25,.5,.75,1.]:
		_rod(a+Vector3.UP*h,b+Vector3.UP*h,.075 if h==1 else .018,BRASS if h==1 else INK)


func _skyline() -> void:
	for i in 56:
		var angle := TAU*i/56.
		var dir := Vector3(sin(angle),0,-cos(angle))
		var pos := dir*_rng.randf_range(45,76)
		var high := _rng.randf_range(8,24)
		if abs(dir.x)<.17 and dir.z<0:
			continue
		var width := _rng.randf_range(4,8)
		var tone: String = ["483653","36304b","6a4260","583858"][i%4]
		_piece("boxfar",pos+Vector3.UP*(high*.5-2),Vector3(width,high,width),tone)
		if high > 9:
			_piece("boxfar",pos+Vector3.UP*(high-1),Vector3(width*.54,2.1,width*.54),tone)
			if i%2==0:
				_piece("boxfar",pos+Vector3.UP*(high+1),Vector3(.13,4,.13),tone)
				_piece("boxfar",pos+Vector3.UP*(high+3),Vector3(.23,.23,.23),ROSE)
		if i%3==0:
			_piece("boxfar",pos+Vector3.UP*(high-2),Vector3(width+.1,.15,width+.1),ROSE)
		for floor_index in int(high/1.6):
			for j in 3:
				if _rng.randf()<.58:
					continue
				var offset := dir.rotated(Vector3.UP,PI*.5)*(j-1)*width*.28
				var face := Vector3(signf(dir.x),0,0) if abs(dir.x)>abs(dir.z) else Vector3(0,0,signf(dir.z))
				offset -= face*offset.dot(face)
				var win := pos-face*(width*.5+.03)+offset+Vector3.UP*(1.6*floor_index-1)
				_piece("windowsfar",win,Vector3(1.1,.55,1.1)-face.abs()*1.04,["edac82","92617b","809dc2"][j])


func _sign(title: String,p: Vector3,color: String) -> void:
	var label := Label3D.new()
	label.text = title
	label.position = p
	label.font_size = 100
	label.pixel_size = .008
	label.outline_size = 0
	label.modulate = Color(color)
	label.no_depth_test = false
	add_child(label)


func _store(x: float, title: String, accent: String, cafe: bool) -> void:
	if cafe:
		_cafe_interior(x)
		return
	var facade := "935851" if cafe else "394664"
	var base := Vector3(x,0,-11)
	_box(base+Vector3(0,4,-3),Vector3(10,8,6),facade)
	_block(base+Vector3(0,4,-3),Vector3(10,8,6))
	_box(base+Vector3(0,2,.02),Vector3(9.4,4,.06),"563643" if cafe else "192c44")
	for i in range(-4,5):
		var origin := base+Vector3(i,0,.1)
		_box(origin+Vector3(0,1.65,0),Vector3(.056,3.3,.09),BRASS)
		if i<4:
			_box(origin+Vector3(.5,2.1,-.027),Vector3(.94,2.5,.04),"704052" if cafe else "33516b")
			_piece("box",origin+Vector3(.5,1.78,.008),Vector3(.84,.066,.028), "d9a389" if cafe else "6796aa",Basis(Vector3.BACK,.36))
			_box(origin+Vector3(.5,2.85,.008),Vector3(.9,.03,.03),accent,true)
		_box(origin+Vector3(.5,6.1,-.04),Vector3(.86,2.4,.1),"302b46" if i%4 else "f5ae78",i%4==0)
		if i%2==0:
			_rod(origin+Vector3(0,2.6,.2),origin+Vector3(0,3.36,.2),.026,INK)
			_rod(origin+Vector3(0,2.44,.2),origin+Vector3(0,2.62,.2),.3,CREAM,true)
	_box(base+Vector3(0,.39,.2),Vector3(9.8,.78,.42),INK)
	for h in [3.4,4.6,7.8]:
		_box(base+Vector3(0,h,.28),Vector3(10.2,.22,.76),STONE)
		_box(base+Vector3(0,h-.1,.68),Vector3(10.18,.038,.03),accent,true)
	_sign(title,base+Vector3(-.72 if cafe else 0.,4,.52),accent)
	for side in [-1,1]:
		_box(base+Vector3(4.78*side,2.2,.12),Vector3(.44,4.4,.32),STONE)
		_box(base+Vector3(4.78*side,1.7,.3),Vector3(.048,3.4,.032),accent,true)
	if cafe:
		for i in 18:
			var awning := base+Vector3((i-8.5)*.51,3.09,1.)
			var hue := "e76d50" if i%2==0 else "fff0cf"
			_piece("box",awning,Vector3(.51,.07,1.98),hue,Basis(Vector3.RIGHT,.29))
			_box(awning+Vector3(0,-.39,.94),Vector3(.51,.22,.055),hue)
	else:
		for i in [-3,-2,2,3]:
			var display := base+Vector3(i,0,.5)
			_box(display+Vector3(0,.54,0),Vector3(.88,1.08,.72),STONE)
			_box(display+Vector3(0,1.08,0),Vector3(.9,.04,.74),accent,true)
			_box(display+Vector3(0,1.31,0),Vector3(.58,.42,.3),ROSE if i%2 else BRASS)
			_rod(display+Vector3(0,1.5,0),display+Vector3(0,1.66,0),.17,INK)
		_block(base+Vector3(0,.55,.44),Vector3(9,1.1,.92))


func _terrace() -> void:
	for center in [Vector3(-11.8,0,-8.6),Vector3(-6.5,0,-8.6)]:
		_block(center+Vector3.UP*.43,Vector3(2.42,.86,1.05))
		_rod(center,center+Vector3.UP*.08,.5,INK)
		_rod(center,center+Vector3.UP*.76,.095,BRASS)
		_rod(center+Vector3.UP*.76,center+Vector3.UP*.84,1.02,STONE)
		_rod(center+Vector3.UP*.84,center+Vector3.UP*1.04,.135,CREAM,true)
		for side in [-1,1]:
			var chair: Vector3 = center+Vector3.RIGHT*side*.88
			for i in [-1,1]:
				for j in [-1,1]:
					var leg := chair + Vector3(.16*i,0,.16*j)
					_rod(leg,leg+Vector3.UP*.48,.046,INK)
			_rod(chair+Vector3.UP*.44,chair+Vector3.UP*.53,.55,"d46b53")
			_box(chair+Vector3(.22*side,.71,0),Vector3(.08,.47,.45),"d46b53")
	# Low catenary between the two seafront light posts.
	var last := Vector3(-4.1,3.3,-5)
	for i in range(1,17):
		var u := i/16.
		var point := Vector3(-4.1+8.2*u,3.3-.46*sin(u*PI),-5)
		_rod(last,point,.022,INK)
		if i<16:
			_rod(point,point-Vector3.UP*.13,.09,CREAM,true)
		last = point


func _east_wall() -> void:
	_block(Vector3(16,6,0),Vector3(5,12,24))
	_box(Vector3(16,6,0),Vector3(5,12,24),"654f60")
	for i in range(-5,6):
		for j in 4:
			_box(Vector3(13.45,1.55+j*3,i*2),Vector3(.12,2.6,1.83),"272943" if (j+i)%5 else "f7af81")
		_box(Vector3(13.22,5.9,i*2+1),Vector3(.6,11.8,.12),BRASS)
	for h in [3,6,9,12]:
		_box(Vector3(13.2,h,0),Vector3(1,.27,24),INK)
		_box(Vector3(12.68,h,0),Vector3(.04,.04,24),ROSE,true)


func _landscape() -> void:
	for side in [-1,1]:
		for z in [-5.,4.]:
			var p := Vector3(side*5.7,0,z)
			_box(p+Vector3.UP*.29,Vector3(3.6,.58,1.4),"975f56")
			_block(p+Vector3.UP*.6,Vector3(3.7,1.2,1.62))
			_box(p+Vector3.UP*.56,Vector3(3.7,.1,1.5),STONE)
			_box(p+Vector3.UP*.62,Vector3(3.44,.04,1.22),"392d39")
			for i in 24:
				var pos := p+Vector3(_rng.randf_range(-1.48,1.48),.82,_rng.randf_range(-.42,.42))
				_piece("leaf",pos,Vector3(.61,_rng.randf_range(.42,.95),.63),["235153","356750","739361"][i%3],Basis(Vector3.RIGHT,_rng.randf_range(-.56,.56)))
			for i in 12:
				var pos := p+Vector3(_rng.randf_range(-1.5,1.5),1.,_rng.randf_range(-.48,.48))
				_piece("leaf",pos,Vector3(.15,.55,.13),["ffa687","f37984","743663"][i%3],Basis(Vector3.RIGHT,_rng.randf_range(-.8,.8)))
			_palm(p,_rng.randf_range(4.9,6.1))
			var seat := p+Vector3(0,0,1.1)
			_block(seat+Vector3.UP*.24,Vector3(2.9,.48,.7))
			var asset_path := "res://assets/generated/teak_bench.glb"
			if not ResourceLoader.exists(asset_path):
				asset_path = "res://assets/authored/walnut_bench.glb"
			if ResourceLoader.exists(asset_path):
				var packed := load(asset_path) as PackedScene
				if packed:
					var bench := packed.instantiate() as Node3D
					bench.position = seat
					bench.scale.x = 1.35
					add_child(bench)
			else:
				for j in 5:
					_box(seat+Vector3(0,.46,(j-2)*.14),Vector3(2.9,.085,.126),"c4875f")
				for j in [-1,1]:
					_box(seat+Vector3(j,.22,0),Vector3(.14,.44,.63),INK)
			var lamp := p+Vector3(-side*1.6,0,0)
			_rod(lamp,lamp+Vector3.UP*2.7,.085,INK)
			_rod(lamp+Vector3.UP*2.7,lamp+Vector3.UP*3.35,.17,CREAM,true)
			_rod(lamp+Vector3.UP*3.35,lamp+Vector3.UP*3.4,.23,INK)
			_block(lamp+Vector3.UP*1.8,Vector3(.18,3.2,.18))
			_block(p+Vector3.UP*2.9,Vector3(.55,4.4,.55))


func _palm(p: Vector3, height: float) -> void:
	var top := p+Vector3.UP*height+Vector3(signf(p.x)*.5,0,0)
	_rod(p,top,.29,"71443c")
	for i in 12:
		var angle := i*2.4
		var axis := Vector3(cos(angle),0,sin(angle))
		var rise := 2.45 if i%2 else .7
		var prev := top
		for j in 5:
			var u := (j+1)*.2
			var point := top + axis*(u*2.35)+Vector3.UP*(rise*u-1.6*u*u)
			var slope := point-prev
			var normal := slope.normalized()
			var across := normal.cross(Vector3.UP).normalized()
			var rot := Basis(across, normal.cross(across), normal)
			var hue: String = ["306751","19545a","49835e"][i%3]
			_piece("leaf",(prev+point)*.5,Vector3(.86*(1.-u*.83),.105,slope.length()+.21),hue,rot)
			prev = point

# Small deterministic material texture, shared by every paving instance.
func _paving_texture() -> ImageTexture:
	var image := Image.create(128,128,false,Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = 42018
	noise.frequency = .18
	for y in 128:
		for x in 128:
			var grain := noise.get_noise_2d(x,y)*.12
			var edge := mini(mini(x,127-x),mini(y,127-y))
			var value := clampf(.91+grain-(.13 if edge<2 else 0.0),0.0,1.0)
			image.set_pixel(x,y,Color(value,value,value))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _street_detail() -> void:
	# Keep new details outside the main travel corridor and discovery stops.
	for side in [-1,1]:
		for z in [-2.0,8.0]:
			var p := Vector3(side*9.5,0,z)
			if _generated_prop("urban_planter",p,0.0):
				_block(p+Vector3.UP*.42,Vector3(1.05,.84,1.05))
				continue
			_box(p+Vector3.UP*.055,Vector3(1.25,.11,.7),"726c70")
			_box(p+Vector3.UP*.42,Vector3(1.15,.62,.56),"333b43")
			_box(p+Vector3.UP*.77,Vector3(1.24,.12,.65),"b18b67")
			_block(p+Vector3.UP*.42,Vector3(1.25,.84,.7))
			for j in 7:
				var stem := p+Vector3((j-3)*.14,.83,0)
				_rod(stem,stem+Vector3.UP*.24,.025,"547453")
				_piece("leaf",stem+Vector3.UP*.25,Vector3(.22,.22,.26),["66845a","8caa71","d6b1a1"][j%3])
		for z in [-1.0,6.0]:
			var p := Vector3(side*3.4,0,z)
			if not _generated_prop("modern_streetlamp",p,side*PI/2):
				_rod(p,p+Vector3.UP*2.65,.095,"333b43")
				_rod(p+Vector3.UP*2.65,p+Vector3.UP*2.77,.32,CREAM,true)
			_block(p+Vector3.UP*1.3,Vector3(.15,2.6,.15))
			var light := OmniLight3D.new()
			light.position = p+Vector3.UP*2.55
			light.light_color = Color("ffd8a4")
			light.light_energy = .65
			light.omni_range = 4.5
			light.shadow_enabled = false
			add_child(light)

# Open-front café, with a continuous floor beyond the promenade.
func _cafe_interior(x: float) -> void:
	var origin := Vector3(x,0,-11)
	_box(origin+Vector3(0,-.12,-3),Vector3(10,.24,6),"a87859")
	_block(origin+Vector3(0,-.12,-3),Vector3(10,.24,6))
	for side in [-1,1]:
		var wall := origin+Vector3(side*4.85,1.8,-3)
		_box(wall,Vector3(.3,3.6,6),"935851")
		_block(wall,Vector3(.3,3.6,6))
		var front := origin+Vector3(side*3.1,1.8,0)
		_box(front,Vector3(3.8,3.6,.25),"935851")
		_block(front,Vector3(3.8,3.6,.25))
		_box(front+Vector3(0,.1,.15),Vector3(3.1,2.4,.05),"704052")
	var back := origin+Vector3(0,1.8,-5.85)
	_box(back,Vector3(10,3.6,.3),"935851")
	_block(back,Vector3(10,3.6,.3))
	_box(origin+Vector3(0,5.8,-3),Vector3(10,4.4,6),"935851")
	_block(origin+Vector3(0,5.8,-3),Vector3(10,4.4,6))
	_sign("CAFÉ  SOL",origin+Vector3(0,4,.3),PEACH)
	for i in 18:
		_box(origin+Vector3((i-8.5)*.51,3.15,.8),Vector3(.51,.12,1.6),"e76d50" if i%2==0 else CREAM)
	var counter := origin+Vector3(0,.55,-4.65)
	_box(counter,Vector3(5,1.1,.85),"563643")
	_box(counter+Vector3.UP*.57,Vector3(5.15,.12,1),STONE)
	_block(counter,Vector3(5,1.2,.9))
	for side in [-1,1]:
		var table := origin+Vector3(side*3.1,0,-2.4)
		_rod(table,table+Vector3.UP*.76,.12,BRASS)
		_rod(table+Vector3.UP*.76,table+Vector3.UP*.84,1.05,STONE)
		_block(table+Vector3.UP*.42,Vector3(1.05,.84,1.05))
		for z in [-.85,.85]:
			var chair := table+Vector3(0,0,z)
			_box(chair+Vector3.UP*.46,Vector3(.48,.12,.48),PEACH)
			_box(chair+Vector3(0,.72,signf(z)*.22),Vector3(.48,.48,.08),PEACH)
			_block(chair+Vector3.UP*.4,Vector3(.48,.8,.48))
			for a in [-1,1]:
				for b in [-1,1]:
					_rod(chair+Vector3(a*.18,0,b*.18),chair+Vector3(a*.18,.42,b*.18),.045,INK)
	var light := OmniLight3D.new()
	light.position = origin+Vector3(0,3,-3)
	light.light_color = Color("ffd8a4")
	light.light_energy = 1.4
	light.omni_range = 7
	add_child(light)

# Accessible fashion showroom with a central circulation aisle.
func _luma_interior() -> void:
	var o := Vector3(9,0,-11)
	_box(o+Vector3(0,-.12,-3),Vector3(8,.24,6),"777486")
	_block(o+Vector3(0,-.12,-3),Vector3(8,.24,6))
	for side in [-1,1]:
		var wall := o+Vector3(side*3.85,1.8,-3)
		_box(wall,Vector3(.3,3.6,6),"394664")
		_block(wall,Vector3(.3,3.6,6))
		var front := o+Vector3(side*2.65,1.8,0)
		_box(front,Vector3(2.7,3.6,.25),"394664")
		_block(front,Vector3(2.7,3.6,.25))
		_box(front+Vector3(0,.15,.15),Vector3(2.2,2.4,.05),"33516b")
		var rack := o+Vector3(side*2.75,0,-2.5)
		for z in [-1.1,1.1]:
			_rod(rack+Vector3(0,0,z),rack+Vector3(0,1.65,z),.075,BRASS)
		_rod(rack+Vector3(0,1.65,-1.1),rack+Vector3(0,1.65,1.1),.065,BRASS)
		for i in 6:
			var p := rack+Vector3(0,1.22,(i-2.5)*.34)
			var hue: String = [ROSE,CYAN,CREAM,"a47cd8","ba374e","127a80"][i]
			_box(p,Vector3(.43,.58,.13),hue)
			_box(p+Vector3(0,.19,0),Vector3(.65,.2,.13),hue)
		_block(rack+Vector3.UP*.8,Vector3(.8,1.6,2.4))
	var back := o+Vector3(0,1.8,-5.85)
	_box(back,Vector3(8,3.6,.3),"394664")
	_block(back,Vector3(8,3.6,.3))
	_box(o+Vector3(0,5.8,-3),Vector3(8,4.4,6),"394664")
	_block(o+Vector3(0,5.8,-3),Vector3(8,4.4,6))
	_sign("L U M A",o+Vector3(0,4,.3),CYAN)
	_box(o+Vector3(0,3.4,.2),Vector3(8,.08,.08),CYAN,true)
	var desk := o+Vector3(0,.55,-4.8)
	_box(desk,Vector3(2.8,1.1,.8),INK)
	_box(desk+Vector3.UP*.57,Vector3(2.9,.12,.9),STONE)
	_block(desk,Vector3(2.9,1.2,.9))
	var light := OmniLight3D.new()
	light.position = o+Vector3(0,3,-3)
	light.light_color = Color("c9e8ff")
	light.light_energy = 1.3
	light.omni_range = 7
	add_child(light)

# Central venue fits between the existing storefronts.
func _nightclub() -> void:
	var o := Vector3(0,0,-12)
	_box(o+Vector3(0,-.12,-3),Vector3(8.8,.24,6),INK)
	_block(o+Vector3(0,-.12,-3),Vector3(8.8,.24,6))
	for side in [-1,1]:
		var wall := o+Vector3(side*4.25,1.8,-3)
		_box(wall,Vector3(.3,3.6,6),"30243f")
		_block(wall,Vector3(.3,3.6,6))
		var front := o+Vector3(side*3.35,1.8,0)
		_box(front,Vector3(2.1,3.6,.25),"30243f")
		_block(front,Vector3(2.1,3.6,.25))
		_box(front+Vector3(0,0,.16),Vector3(.08,3.2,.08),ROSE,true)
		var sofa := o+Vector3(side*3.35,0,-2.8)
		_box(sofa+Vector3.UP*.25,Vector3(.95,.5,2.4),"653951")
		_box(sofa+Vector3(side*.4,.65,0),Vector3(.18,.65,2.4),"82476a")
		_block(sofa+Vector3.UP*.4,Vector3(.95,.8,2.4))
		var light := OmniLight3D.new()
		light.position = o+Vector3(side*2.4,2.8,-3)
		light.light_color = Color(ROSE if side<0 else CYAN)
		light.omni_range = 5
		light.shadow_enabled = false
		add_child(light)
		_club_lights.append(light)
	var back := o+Vector3(0,1.8,-5.85)
	_box(back,Vector3(8.8,3.6,.3),"30243f")
	_block(back,Vector3(8.8,3.6,.3))
	_box(o+Vector3(0,3.7,-3),Vector3(8.8,.2,6),INK)
	_sign("AFTER DARK",o+Vector3(0,3.35,.2),ROSE)
	for x in range(-2,3):
		for z in range(4):
			_box(o+Vector3(x*.85,.012,-.85-z*.85),Vector3(.81,.024,.81),"51395e" if (x+z)%2==0 else "32475e")
	var booth := o+Vector3(0,.55,-4.95)
	_box(booth,Vector3(3.2,1.1,.85),INK)
	_box(booth+Vector3.UP*.56,Vector3(3.3,.12,.95),"72627c")
	_box(booth+Vector3(0,.15,.44),Vector3(2.9,.08,.04),CYAN,true)
	_block(booth,Vector3(3.2,1.2,.9))
	for side in [-1,1]:
		_rod(booth+Vector3(side*.8,.62,0),booth+Vector3(side*.8,.66,0),.48,INK)
		_box(o+Vector3(side*2.2,1.1,-5.45),Vector3(.55,1.6,.5),INK)
		_block(o+Vector3(side*2.2,1.1,-5.45),Vector3(.55,1.6,.5))


func _generated_prop(asset: String, p: Vector3, yaw: float) -> bool:
	var path := "res://assets/generated/" + asset + ".glb"
	if not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if not packed:
		return false
	var prop := packed.instantiate() as Node3D
	if not prop:
		return false
	prop.position = p
	prop.rotation.y = yaw
	add_child(prop)
	return true
