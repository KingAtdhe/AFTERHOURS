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

## Which modelled colour is which real material, and the tint it takes.
## Colours that are not listed stay plain (trim, glass, metal, lights).
const SURFACES := {
	"935851": ["brick","ffffff"], "975f56": ["brick","e8d8cc"], "30243f": ["brick","a596b0"],
	"394664": ["plaster","8fa3bd"], "e7c4a4": ["plaster","f3e3d0"], "777486": ["plaster","b9b8c2"],
	"a87859": ["wood","ffffff"], "a86a46": ["wood","f0d2b8"], "854d33": ["wood","c79a78"],
	"c99060": ["wood","fff0e0"], "d29969": ["wood","ffffff"], "e5c290": ["sand","ffffff"],
	"3a2b38": ["wood","6d4c5c"], "b98a66": ["wood","dccfc2"], "a98268": ["wood","cbbdb2"], "9c7a60": ["wood","b8aca4"], "dcb98a": ["sand","efe0cc"], "4a4560": ["plaster","6d667e"], "efe4d6": ["plaster","fbf2e6"], "d9cfc4": ["paving","efe8df"],
	"e8bc83": ["sand","fff4e4"], "654f60": ["facade","ffffff"], "655259": ["plaster","8a8480"]}
const SCALE := {"paving":Vector2(4.8,4.8),"brick":Vector2(1.9,1.0),"plaster":Vector2(3,3),
	"wood":Vector2(1.6,2.4),"sand":Vector2(3.5,3.5),"facade":Vector2(12,12)}
const ROUGH := {"paving":.82,"brick":.92,"plaster":.88,"wood":.6,"sand":.97,"facade":.6}

## Fountain water: radius and height of the basin and the upper bowl.
const COUNTER_TOP := 1.10
const POOL := Vector2(1.33,.25)
const BOWL := Vector2(.60,1.665)

const DAY_SECONDS := 1200.0
## Club lights and floor run at 120 beats a minute, like the dance challenge.
const BEAT := .5
var hour := 17.5
var cycling := true
var _tick := 0.0
var _club_phase := 0.0
## Beats of the club track; counts on by itself while the track is silent.
var club_beat := 0.0
var _panels: Array[ShaderMaterial] = []
var _club_lights: Array[OmniLight3D] = []
var gradient := ShaderMaterial.new()
var bay := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var env := Environment.new()
var _towers: ShaderMaterial
var _batches := {}
var _props := {}
## Interiors are batched apart: a batch takes at most eight lamps, and lamps
## inside only touch their own room and the characters (layer 1).
const ROOMS := ["", "club", "cafe", "luma"]
const LARGE := ["back_bar","cocktail_bar","club_speaker","bar_counter","luma_desk","clothes_rail","arcade_machine"]
var _zone := ""
## Where people can sit: "at" is the middle of the seat, "yaw" the way they face.
var seats: Array[Dictionary] = []
var water := MeshInstance3D.new()
var _lamps: Array = []
var _spinners: Array = []
var _glass: StandardMaterial3D
var _solid := StaticBody3D.new()
var _rng := RandomNumberGenerator.new()


const Season := preload("res://world/season.gd")
var snowy := false            # winter dress, see world/season.gd
var game                      # main.gd while the player is here, null in tests
var _drift: Array[Node3D] = []           # weather that stays around the camera
var _pops: Array = []                    # [seconds, callable]
var _clock := 0.0


## main.gd calls this when the player has arrived.
func enter(session) -> void:
	game = session


func _ready() -> void:
	_rng.seed = 42017
	snowy = Season.winter()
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
	if snowy:
		Season.dress(self)
	_submit()
	set_hour(hour)


func _process(delta: float) -> void:
	_air(delta)
	_club_phase = fmod(_club_phase+delta,64.0*BEAT)
	var heard: float = preload("res://game/audio.gd").club_beat
	club_beat = heard if heard >= 0.0 else fmod(club_beat+delta/BEAT,1024.0)
	for panel in _panels:
		panel.set_shader_parameter("now",club_beat)
	var pulse := exp(-4.0*fposmod(club_beat,1.0))
	for i in _club_lights.size():
		_club_lights[i].light_energy = 1.5+1.1*pulse
		_club_lights[i].light_color = Color.from_hsv(fposmod(_club_phase/(32.0*BEAT)+.33*i,1.0),.72,1.0)
	for part: Array in _spinners:
		(part[0] as Node3D).rotation = part[1]+part[2]*sin(_club_phase*TAU/(part[3]*BEAT)+part[4])
	if not cycling:
		return
	_tick += delta
	if _tick >= 0.1:
		set_hour(hour + _tick * 24.0 / DAY_SECONDS)
		_tick = 0.0


func set_hour(value: float) -> void:
	hour = fposmod(value,24.0)
	if not _towers:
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
	_towers.set_shader_parameter("light",Color("d99a80").lerp(Color("e8ecf0"),daylight).lerp(Color("232a48"),night))
	_towers.set_shader_parameter("haze",Color("d98c86").lerp(Color("b9d2e4"),daylight).lerp(Color("1c2140"),night))
	var dark := clampf(night+.55*(1.0-daylight)*(1.0-night),0.0,1.0)
	for lamp: Array in _lamps:
		lamp[0].light_energy = lamp[1]*lerpf(lamp[2],1.0,dark)
	if _glass:
		_glass.albedo_color = Color("6f8596").lerp(Color("2a3044"),dark)
		_glass.emission_energy_multiplier = dark*.9
	_towers.set_shader_parameter("night",clampf(night+.55*(1.0-daylight)*(1.0-night),0.0,1.0))
	for halo: Array in _halos:
		halo[0].visible = dark > .12
		halo[1].set_shader_parameter("power",smoothstep(.1,.9,dark))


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
	var plane := PlaneMesh.new()
	plane.size = Vector2(280,280)
	water.mesh = plane
	bay.shader = preload("res://world/bay.gdshader")
	water.material_override = bay
	water.position.y = -1.45
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)


func _piece(kind: String, p: Vector3, size: Vector3, tint: String, axes := Basis.IDENTITY) -> void:
	kind += "#"+_zone
	if not _batches.has(kind):
		_batches[kind] = []
	_batches[kind].append([Transform3D(axes * Basis.from_scale(size),p),Color(tint)])


func _surface(kind: String, inside := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/surface.gdshader")
	mat.set_shader_parameter("surface",load("res://assets/surfaces/%s.jpg"%kind))
	if ResourceLoader.exists("res://assets/surfaces/%s_n.png"%kind):
		mat.set_shader_parameter("relief",load("res://assets/surfaces/%s_n.png"%kind))
	mat.set_shader_parameter("metres",SCALE[kind])
	mat.set_shader_parameter("rough",ROUGH[kind])
	mat.set_shader_parameter("snow",1.0 if snowy and not inside else 0.0)
	return mat


## Modelled props (assets/props). Copies share one mesh and one draw call.
## tint recolours a copy of the material, so give it to few kinds only.
func _prop(asset: String, p: Vector3, yaw := 0.0, size := 1.0, tint := "") -> void:
	asset += "#"+_zone+"#"+tint
	if not _props.has(asset):
		_props[asset] = []
	_props[asset].append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*size),p))


## Real water for the plaza fountain: two pools and a thin falling sheet.
func _fountain(p: Vector3) -> void:
	_prop("fountain",p)
	var shape := CylinderShape3D.new()
	shape.radius = 1.56
	shape.height = 1.6
	var item := CollisionShape3D.new()
	item.shape = shape
	item.position = p+Vector3.UP*.8
	_solid.add_child(item)
	for part: Array in [[POOL.x,POOL.x,.01,POOL.y,0.0],[BOWL.x,BOWL.x,.01,BOWL.y,0.0],[BOWL.x+.09,BOWL.x+.19,BOWL.y-POOL.y,(BOWL.y+POOL.y)*.5,1.0]]:
		var mesh := CylinderMesh.new()
		mesh.top_radius = part[0]
		mesh.bottom_radius = part[1]
		mesh.height = part[2]
		mesh.radial_segments = 40
		mesh.rings = 0
		mesh.cap_bottom = false
		mesh.cap_top = part[4] < .5
		var water := ShaderMaterial.new()
		water.shader = preload("res://world/fountain.gdshader")
		water.set_shader_parameter("falling",part[4])
		mesh.material = water
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = p+Vector3.UP*part[3]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _submit_props() -> void:
	for asset: String in _props:
		var parts := asset.split("#")
		var path := "res://assets/%s.glb"%(parts[0] if "/" in parts[0] else "props/"+parts[0])
		var scene := (load(path) as PackedScene).instantiate() as Node3D
		for source: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
			var within := source.transform
			var up := source.get_parent()
			while up is Node3D:
				within = up.transform*within
				up = up.get_parent()
			for places: Array in _groups(source.mesh,_props[asset],parts[1] != ""):
				var batch := MultiMesh.new()
				batch.transform_format = MultiMesh.TRANSFORM_3D
				batch.mesh = source.mesh
				batch.instance_count = places.size()
				for i in batch.instance_count:
					batch.set_instance_transform(i,places[i]*within)
				var node := MultiMeshInstance3D.new()
				node.multimesh = batch
				node.layers = _layer(parts[1])
				if parts[1]:
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					# Seen from outside, only what fills the doorway matters.
					node.visibility_range_end = 20.0 if parts[0] in LARGE else 13.5
					node.visibility_range_end_margin = .6
				if parts[2]:
					var paint := source.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
					paint.albedo_color = Color(parts[2])
					node.material_override = paint
				add_child(node)
		scene.free()
	_props.clear()


## A batch is drawn whole, in the detail of its nearest copy. Heavy props outside are
## therefore batched by neighbourhood: what is behind the camera is left out, and what is
## far away uses its coarse version. That costs a few draw calls more.
const HEAVY := 12000 # triangles of all copies together
const BLOCK := 12.0  # metres

func _groups(mesh: Mesh, places: Array, inside: bool) -> Array:
	var corners := 0
	for i in mesh.get_surface_count():
		corners += (mesh as ArrayMesh).surface_get_array_index_len(i) if mesh is ArrayMesh else 0
	if inside or corners/3*places.size() < HEAVY:
		return [places]
	var blocks := {}
	for at: Transform3D in places:
		var key := Vector2i((Vector2(at.origin.x,at.origin.z)/BLOCK).floor())
		if not blocks.has(key):
			blocks[key] = []
		blocks[key].append(at)
	return blocks.values()


func _layer(zone: String) -> int:
	return 2 << maxi(ROOMS.find(zone),0)


## An omni light that belongs to the current zone. By day it keeps a share of its strength.
func _lamp(p: Vector3, color: String, energy: float, reach: float, by_day := 1.0) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = p
	light.light_color = Color(color)
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	light.light_cull_mask = 1 | _layer(_zone)
	add_child(light)
	_lamps.append([light,energy,by_day])
	return light


## One place to sit. The avatar's feet land in front of it.
## Chairs at a table are entered from the side: give that point as exit.
func _seat(at: Vector3, yaw: float, title: String, exit := Vector3.INF) -> void:
	if not exit.is_finite():
		exit = at+Basis(Vector3.UP,yaw)*Vector3(0,0,-.82)
	seats.append({"at":at,"yaw":yaw,"title":title,"exit":Vector3(exit.x,0,exit.z)})


## Where to put a seated avatar: the sitting clip rests on a cushion .409 m high.
func seat_pose(index: int) -> Transform3D:
	var seat := seats[index]
	return Transform3D(Basis(Vector3.UP,seat.yaw),seat.at-Vector3.UP*.409)


## Where someone stands before sitting down and after getting up.
func seat_exit(index: int) -> Vector3:
	return seats[index].exit


## Points where residents like to spend time; "sit" uses a seat index.
func hangouts() -> Array:
	var side := func(x: float, z: float, yaw: float, act: String, tag: String) -> Dictionary:
		return {"at":Vector3(x,0,z),"yaw":yaw,"act":act,"tag":tag}
	var result := [
		side.call(-2.6,-.6,-1.2,"idle","plaza"),side.call(2.5,-3.7,.9,"idle","plaza"),side.call(-11.6,8.2,PI*.8,"idle","pier"),
		side.call(-12.4,3.6,1.57,"idle","pier"),side.call(7.7,5.6,-1.2,"idle","plaza"),side.call(3.0,9.2,.4,"idle","plaza"),
		side.call(-10.6,-14.1,.1,"idle","cafe"),side.call(-8.7,-14.1,0.0,"idle","cafe"),
		side.call(8.2,-14.4,0.0,"idle","luma"),side.call(10.4,-12.9,-1.57,"idle","luma"),
		side.call(-.5,-16.7,PI,"dance","club"),side.call(1.3,-17.3,2.6,"dance","club"),side.call(.3,-18.5,-2.8,"dance","club"),side.call(1.7,-19.0,2.2,"dance","club")]
	return result+_seat_hangouts()


func _seat_hangouts() -> Array:
	var result := []
	for i in seats.size():
		result.append({"at":seat_exit(i),"yaw":seats[i].yaw,"act":"sit","tag":seats[i].title,"seat":i})
	return result


func _submit() -> void:
	_submit_props()
	for entry: String in _batches:
		var key := entry.get_slice("#",0)
		var mesh: PrimitiveMesh
		if key == "leaf":
			mesh = SphereMesh.new()
			mesh.radial_segments = 8
			mesh.rings = 4
		elif key == "cone" or key.begins_with("round"):
			mesh = CylinderMesh.new()
			mesh.height = 1.
			mesh.radial_segments = 12
			mesh.rings = 0
		else:
			mesh = BoxMesh.new()
		var kind := key.trim_prefix("box:").trim_prefix("round:")
		var distant := key.ends_with("far") or key.ends_with("lit")
		if key == "boxfar":
			_towers = ShaderMaterial.new()
			_towers.shader = preload("res://world/facade.gdshader")
			_towers.set_shader_parameter("surface",load("res://assets/surfaces/facade.jpg"))
			_towers.set_shader_parameter("snow",1.0 if snowy else 0.0)
			mesh.material = _towers
		elif key == "glass":
			if not _glass:
				_glass = StandardMaterial3D.new()
				_glass.roughness = .12
				_glass.metallic = .35
				_glass.emission_enabled = true
				_glass.emission = Color("ffc27a")
			mesh.material = _glass
		elif key == "clear":
			var pane := StandardMaterial3D.new()
			pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pane.albedo_color = Color(.70,.86,.92,.16)
			pane.roughness = .08
			mesh.material = pane
			distant = true
		elif kind in SCALE:
			mesh.material = _surface(kind,entry.get_slice("#",1) != "")
		if not mesh.material:
			var mat := StandardMaterial3D.new()
			mat.vertex_color_use_as_albedo = true
			mat.vertex_color_is_srgb = true
			mat.roughness = .7
			if distant:
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mesh.material = mat
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = mesh
		batch.instance_count = _batches[entry].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i, _batches[entry][i][0])
			batch.set_instance_color(i, _batches[entry][i][1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.layers = _layer(entry.get_slice("#",1))
		if distant or (node.layers > 2 and key in ["round","leaf","box:wood"]):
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


func _pillar(p: Vector3, radius: float, high: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = high
	var item := CollisionShape3D.new()
	item.shape = shape
	item.position = p+Vector3.UP*high*.5
	_solid.add_child(item)


func _box(p: Vector3, s: Vector3, color: String, lit := false) -> void:
	if not lit and SURFACES.has(color):
		_piece("box:"+SURFACES[color][0],p,s,SURFACES[color][1])
		return
	_piece("boxlit" if lit else "box", p,s,color)


func _rod(a: Vector3, b: Vector3, diameter: float, color: String, lit := false) -> void:
	var axis := b-a
	var rot := Basis(Quaternion(Vector3.UP,axis.normalized()))
	var kind := "roundlit" if lit else "round"
	if not lit and SURFACES.has(color):
		kind = "round:"+SURFACES[color][0]
		color = SURFACES[color][1]
	_piece(kind, (a+b)*.5,Vector3(diameter,axis.length(),diameter),color,rot)


func _promenade() -> void:
	var base := Vector3(0,-.8,0)
	var extent := Vector3(28,1.6,24)
	_box(base-Vector3.UP*.026,extent,"655259")
	_block(base,extent)
	for x in range(-7,7):
		for z in range(-6,6):
			var color: String = ["ddd3c8","dfd8cf","dccfc3","d5ccc3"][_rng.randi_range(0,3)]
			if abs(x+.5)<1:
				color = "a89e9a"
			_piece("paving",Vector3(2*x+1,-.052,2*z+1),Vector3(2,.1,2),color)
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
		var tone: String = ["fff4ea","e9dfe0","f3d9c6","d8d8e2"][i%4]
		_piece("boxfar",pos+Vector3.UP*(high*.5-2),Vector3(width,high,width),tone)
		if high > 9:
			_piece("boxfar",pos+Vector3.UP*(high-1),Vector3(width*.54,2.1,width*.54),tone)
			if i%2==0:
				_piece("boxfar",pos+Vector3.UP*(high+1),Vector3(.13,4,.13),tone)
				_piece("boxfar",pos+Vector3.UP*(high+3),Vector3(.23,.23,.23),ROSE)
		if i%3==0:
			_piece("boxfar",pos+Vector3.UP*(high-2),Vector3(width+.1,.15,width+.1),ROSE)


func _sign(title: String,p: Vector3,color: String,scale_ := .008) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.position = p
	label.font_size = 100
	label.pixel_size = scale_
	label.outline_size = 0
	label.modulate = Color(color)
	label.no_depth_test = false
	label.double_sided = false
	add_child(label)
	return label


## Framed artwork; the image fills an upright 0.6 aspect panel facing +Z.
func _poster(asset: String, p: Vector3, height: float, glow := 0.0) -> void:
	var size := Vector2(height*.593,height)
	_box(p-Vector3(0,0,.03),Vector3(size.x+.12,size.y+.12,.05),INK)
	var quad := QuadMesh.new()
	quad.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/surfaces/poster_%s.jpg"%asset)
	mat.roughness = .45
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission_texture = mat.albedo_texture
		mat.emission_energy_multiplier = glow
	quad.material = mat
	var panel := MeshInstance3D.new()
	panel.mesh = quad
	panel.position = p
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(panel)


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
		_prop("cafe_table",center)
		_rod(center+Vector3.UP*.75,center+Vector3.UP*.80,.07,"ffd59a",true)
		for side in [-1,1]:
			_prop("cafe_chair",center+Vector3.RIGHT*side*.78,-side*PI/2)
			_seat(center+Vector3(side*.78,.465,0),side*PI/2,"terrace",center+Vector3(side*.78,0,1.0))
	_string_lights(Vector3(-4.1,3.3,-5),Vector3(4.1,3.3,-5),.46,16)


## A cable that hangs between two points, with a warm bulb at each step.
func _string_lights(a: Vector3, b: Vector3, sag: float, count: int) -> void:
	var last := a
	for i in range(1,count+1):
		var u := float(i)/count
		var point := a.lerp(b,u)+Vector3.DOWN*sag*sin(u*PI)
		_rod(last,point,.022,INK)
		if i<count:
			_rod(point,point-Vector3.UP*.13,.09,"ffd59a",true)
		last = point


## Moving flames over a fire bowl (assets/props/fire_pit.glb) and their light.
func _fire(p: Vector3) -> void:
	_prop("fire_pit",p)
	var hull := CollisionShape3D.new()
	var ring := CylinderShape3D.new()
	ring.radius = .68
	ring.height = 1.0
	hull.shape = ring
	hull.position = p+Vector3.UP*.5
	_solid.add_child(hull)
	var quad := QuadMesh.new()
	quad.size = Vector2(.95,1.05)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/flame.gdshader")
	quad.material = mat
	for i in 3:
		var flame := MeshInstance3D.new()
		flame.mesh = quad
		flame.position = p+Vector3.UP*.82
		flame.rotation.y = i*PI/3
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flame)
	_lamp(p+Vector3.UP*1.1,"ff9a4d",2.1,6.0,.12)


func _east_wall() -> void:
	_block(Vector3(16,6,0),Vector3(5,12,24))
	_box(Vector3(16,6,0),Vector3(5,12,24),"654f60")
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
			for i in [-1,1]:
				_prop("shrub",p+Vector3(i*.92,.6,0),_rng.randf_range(-.5,.5)+(PI if i>0 else 0.0),_rng.randf_range(.72,.8),"c9d8ec" if snowy else "")
			_palm(p,_rng.randf_range(4.9,6.1))
			for i in [-1,1]:
				_seat(p+Vector3(i*.62,.468,1.10),PI,"bench")
			var seat := p+Vector3(0,0,1.1)
			_block(seat+Vector3.UP*.24,Vector3(2.9,.48,.7))
			_prop("generated/teak_bench",seat)
			_props["generated/teak_bench#%s#"%_zone][-1] = Transform3D(Basis.from_scale(Vector3(1.35,1,1)),seat)
			var lamp := p+Vector3(-side*1.6,0,0)
			_rod(lamp,lamp+Vector3.UP*2.7,.085,INK)
			_rod(lamp+Vector3.UP*2.7,lamp+Vector3.UP*3.35,.17,CREAM,true)
			_rod(lamp+Vector3.UP*3.35,lamp+Vector3.UP*3.4,.23,INK)
			_block(lamp+Vector3.UP*1.8,Vector3(.18,3.2,.18))
			_block(p+Vector3.UP*2.9,Vector3(.55,4.4,.55))


func _palm(p: Vector3, height: float) -> void:
	if snowy:
		_prop("snow_fir",p+Vector3.UP*.5,_rng.randf()*TAU,height/9.4)
		return
	_prop("palm",p,_rng.randf()*TAU,height/5.6)


func _street_detail() -> void:
	_fountain(Vector3(0,0,-2))
	var cart := Vector3(10.6,0,3)
	_prop("food_cart",cart,-PI/2)
	_block(cart+Vector3.UP*1.1,Vector3(1.25,2.2,1.95))
	for i in 2:
		var scooter := Vector3(-10.7,0,1.2+i*1.15)
		_prop("scooter",scooter,PI/2+.16)
		_block(scooter+Vector3.UP*.6,Vector3(1.85,1.2,.7))
	# Keep new details outside the main travel corridor and discovery stops.
	for side in [-1,1]:
		for z in [-2.0,8.0]:
			var p := Vector3(side*9.5,0,z)
			_prop("grass_planter",p,PI*.5)
			_block(p+Vector3.UP*.5,Vector3(.62,1.0,1.7))
		for z in [-1.0,6.0]:
			var p := Vector3(side*3.4,0,z)
			if not _generated_prop("modern_streetlamp",p,side*PI/2):
				_rod(p,p+Vector3.UP*2.65,.095,"333b43")
				_rod(p+Vector3.UP*2.65,p+Vector3.UP*2.77,.32,CREAM,true)
			_block(p+Vector3.UP*1.3,Vector3(.15,2.6,.15))
			_lamp(p+Vector3.UP*2.55,"ffd8a4",.95,5.2,.3)

## Framed upper windows for a shop front; the glass lights up in the evening.
func _upper_windows(p: Vector3, count: int, gap: float, trim: String) -> void:
	for i in count:
		var at := p+Vector3((i-(count-1)*.5)*gap,0,0)
		_piece("glass",at,Vector3(1.06,1.66,.05),"ffffff")
		for side in [-1,1]:
			_box(at+Vector3(side*.57,0,.03),Vector3(.1,1.86,.12),trim)
			_box(at+Vector3(0,side*.88,.04),Vector3(1.24,.1,.16),trim)
		_box(at+Vector3(0,0,.04),Vector3(.045,1.7,.05),trim)
		_box(at+Vector3(0,.25,.04),Vector3(1.06,.045,.05),trim)
	_box(p+Vector3(0,1.72,.06),Vector3(count*gap+.7,.24,.34),trim)


# Open-front café, with a continuous floor beyond the promenade.
func _cafe_interior(x: float) -> void:
	_zone = ""
	_upper_windows(Vector3(x,5.9,-10.96),5,1.85,STONE)
	_zone = "cafe"
	var origin := Vector3(x,0,-11)
	_box(origin+Vector3(0,3.55,-3),Vector3(9.4,.06,5.7),"efe4d6")
	for i in 7:
		_box(origin+Vector3((i-3)*1.35,3.44,-3),Vector3(.12,.2,5.6),"854d33")
	for i in 3:
		_prop("rattan_lamp",origin+Vector3((i-1)*1.35,2.12,-3.95),i*.7,1.25)
	_box(origin+Vector3(0,-.12,-3),Vector3(10,.24,6),"a87859")
	_block(origin+Vector3(0,-.12,-3),Vector3(10,.24,6))
	for side in [-1,1]:
		var wall := origin+Vector3(side*4.85,1.8,-3)
		_box(wall,Vector3(.3,3.6,6),"935851")
		_block(wall,Vector3(.3,3.6,6))
		var front := origin+Vector3(side*3.1,1.8,0)
		_box(front,Vector3(3.8,3.6,.25),"935851")
		_block(front,Vector3(3.8,3.6,.25))
		_poster("cafe",front+Vector3(0,.1,.2),2.3,.15)
	var back := origin+Vector3(0,1.8,-5.85)
	_box(back,Vector3(10,3.6,.3),"935851")
	_block(back,Vector3(10,3.6,.3))
	_box(origin+Vector3(0,5.8,-3),Vector3(10,4.4,6),"935851")
	_block(origin+Vector3(0,5.8,-3),Vector3(10,4.4,6))
	_sign("CAFÉ  SOL",origin+Vector3(0,4,.3),PEACH)
	for i in 18:
		_box(origin+Vector3((i-8.5)*.51,3.15,.8),Vector3(.51,.12,1.6),"e76d50" if i%2==0 else CREAM)
	var counter := origin+Vector3(0,0,-4.4)
	_prop("bar_counter",counter)
	_prop("coffee_machine",counter+Vector3(1.15,COUNTER_TOP,-.05),0.0)
	_block(counter+Vector3(1.15,1.45,-.05),Vector3(.7,.7,.75))
	_box(counter+Vector3(0,1.07,-.24),Vector3(4.0,.055,.62),"a87859")
	_block(counter+Vector3.UP*.6,Vector3(4.1,1.2,1.0))
	for side in [-1,1]:
		var table := origin+Vector3(side*3.1,0,-2.4)
		_prop("cafe_table",table)
		_block(table+Vector3.UP*.42,Vector3(.85,.84,.85))
		for z in [-.8,.8]:
			var chair := table+Vector3(0,0,z)
			_prop("cafe_chair",chair,PI if z>0 else 0.0)
			_seat(chair+Vector3.UP*.465,0.0 if z>0 else PI,"cafe",chair-Vector3(side*.85,0,0))
			_block(chair+Vector3.UP*.4,Vector3(.5,.8,.5))
	_lamp(origin+Vector3(0,2.35,-3),"ffd8a4",1.4,7)
	_zone = ""

# Accessible fashion showroom with a central circulation aisle.
func _luma_interior() -> void:
	_upper_windows(Vector3(9,5.9,-10.96),4,1.85,"b9b8c8")
	_zone = "luma"
	var o := Vector3(9,0,-11)
	_box(o+Vector3(0,-.12,-3),Vector3(8,.24,6),"d9cfc4")
	_box(o+Vector3(0,3.55,-3),Vector3(7.4,.06,5.7),"efe4d6")
	_block(o+Vector3(0,-.12,-3),Vector3(8,.24,6))
	for side in [-1,1]:
		var wall := o+Vector3(side*3.85,1.8,-3)
		_box(wall,Vector3(.3,3.6,6),"394664")
		_block(wall,Vector3(.3,3.6,6))
		var front := o+Vector3(side*2.65,1.8,0)
		_box(front,Vector3(2.7,3.6,.25),"394664")
		_block(front,Vector3(2.7,3.6,.25))
		_poster("luma",front+Vector3(0,.15,.2),2.4,.2)
		var rack := o+Vector3(side*2.75,0,-2.5)
		for z in [-.75,.75]:
			_box(rack+Vector3(0,.04,z),Vector3(.8,.08,.8),STONE)
			_prop("mannequin",rack+Vector3(0,.08,z),-side*PI/2)
		_block(rack+Vector3.UP*.8,Vector3(.8,1.6,2.4))
	var back := o+Vector3(0,1.8,-5.85)
	_box(back,Vector3(8,3.6,.3),"394664")
	_block(back,Vector3(8,3.6,.3))
	_box(o+Vector3(0,5.8,-3),Vector3(8,4.4,6),"394664")
	_block(o+Vector3(0,5.8,-3),Vector3(8,4.4,6))
	_sign("L U M A",o+Vector3(0,4,.3),CYAN)
	_box(o+Vector3(0,3.4,.2),Vector3(8,.08,.08),CYAN,true)
	_prop("luma_desk",o+Vector3(0,0,-4.75))
	_block(o+Vector3(0,.55,-4.75),Vector3(2.8,1.2,.9))
	# Timber feature wall with a halo, two full rails and a mirror.
	for i in 15:
		_box(o+Vector3((i-7)*.24,1.75,-5.64),Vector3(.15,3.5,.08),"c99060")
	_box(o+Vector3(0,2.42,-5.62),Vector3(2.75,.84,.12),INK)
	_box(o+Vector3(0,2.42,-5.63),Vector3(2.87,.96,.06),CYAN,true)
	_sign("L U M A",o+Vector3(0,2.42,-5.54),CREAM,.0058)
	for side in [-1,1]:
		var rail := o+Vector3(side*3.22,0,-4.55)
		_prop("clothes_rail",rail,-side*PI/2,.92)
		_block(rail+Vector3.UP*.95,Vector3(.8,1.9,1.5))
		for z in [-1.0,-2.5,-4.0]:
			_box(o+Vector3(side*2.4,3.5,z),Vector3(.34,.05,.9),"fff6e4",true)
	_lamp(o+Vector3(0,2.9,-2.6),"fff0dc",1.5,7)
	_zone = ""

# Central venue fits between the existing storefronts.
func _nightclub() -> void:
	_zone = "club"
	var o := Vector3(0,0,-12)
	var deep := 9.8
	var middle := -deep*.5
	_box(o+Vector3(0,-.12,middle),Vector3(8.8,.24,deep),"3a2b38")
	_block(o+Vector3(0,-.12,middle),Vector3(8.8,.24,deep))
	for side in [-1,1]:
		var wall := o+Vector3(side*4.25,1.8,middle)
		_box(wall,Vector3(.3,3.6,deep),"30243f")
		_block(wall,Vector3(.3,3.6,deep))
		var front := o+Vector3(side*3.35,1.8,0)
		_box(front,Vector3(2.1,3.6,.25),"30243f")
		_block(front,Vector3(2.1,3.6,.25))
		_box(front+Vector3(-side*.96,0,.16),Vector3(.08,3.2,.08),ROSE,true)
		_poster("club",front+Vector3(side*.1,-.05,.2),2.3,.6)
		var arcade := o+Vector3(side*3.72,0,-.95)
		_prop("arcade_machine",arcade,-side*PI/2)
		_block(arcade+Vector3.UP*.9,Vector3(.72,1.8,.76))
		var speaker := o+Vector3(side*2.55,0,-deep+.62)
		_prop("club_speaker",speaker,-side*.32)
		_block(speaker+Vector3.UP*.95,Vector3(.74,1.9,.7))
		_club_lights.append(_lamp(o+Vector3(side*1.9,3.0,-6.0),ROSE,1.9,5.5))
	var back := o+Vector3(0,1.8,-deep+.15)
	_box(back,Vector3(8.8,3.6,.3),"30243f")
	_block(back,Vector3(8.8,3.6,.3))
	_box(o+Vector3(0,3.7,middle),Vector3(8.8,.2,deep),INK)
	_sign("AFTER DARK",o+Vector3(0,3.35,.2),ROSE)
	# Bar on the left: shelves against the wall, counter, stools.
	_prop("back_bar",o+Vector3(-3.8,0,-4.3),PI/2,.98)
	_block(o+Vector3(-3.8,1.2,-4.3),Vector3(.6,2.4,3.0))
	_prop("cocktail_bar",o+Vector3(-2.5,0,-4.3),PI/2)
	_block(o+Vector3(-2.5,.6,-4.3),Vector3(.86,1.2,3.06))
	for i in 4:
		var stool := o+Vector3(-1.68,0,-3.1-i*.8)
		_prop("bar_stool",stool,-PI/2+(i%3-1)*.35)
		_block(stool+Vector3.UP*.45,Vector3(.4,.9,.4))
	_lamp(o+Vector3(-2.9,2.6,-4.3),"ffb27a",1.1,3.4)
	# Lounge on the right: velvet sofas and lit tables.
	for z in [-3.3,-6.38]:
		_club_sofa(o+Vector3(3.55,0,z),-PI/2)
		var table := o+Vector3(2.32,0,z)
		_prop("lounge_table",table,z)
		_block(table+Vector3.UP*.25,Vector3(.8,.5,.8))
	# Dance floor, DJ booth and the screen behind it.
	_club_panel(Vector2(3.3,3.4),o+Vector3(.3,.016,-6.2),Vector3(-PI/2,0,0),"floor",Vector2(6,6))
	for edge: Array in [[Vector3(.3,.02,-4.46),Vector3(3.42,.03,.06)],[Vector3(.3,.02,-7.94),Vector3(3.42,.03,.06)],[Vector3(-1.38,.02,-6.2),Vector3(.06,.03,3.5)],[Vector3(1.98,.02,-6.2),Vector3(.06,.03,3.5)]]:
		_box(o+edge[0],edge[1],BRASS)
	var booth := o+Vector3(0,0,-deep+1.35)
	_box(booth+Vector3.UP*.5,Vector3(2.7,1.0,.72),INK)
	_box(booth+Vector3.UP*1.06,Vector3(2.84,.07,.84),"3a2b38")
	_block(booth+Vector3.UP*.6,Vector3(2.8,1.2,.85))
	_club_panel(Vector2(2.6,.82),booth+Vector3(0,.52,.37),Vector3.ZERO,"wave",Vector2(40,12))
	_prop("dj_console",booth+Vector3(0,1.1,0),PI)
	_club_panel(Vector2(4.0,1.75),o+Vector3(0,2.35,-deep+.34),Vector3.ZERO,"wave",Vector2(48,21))
	# Truss with moving heads and a mirror ball.
	for z in [-5.0,-7.6]:
		for y in [3.28,3.46]:
			_rod(o+Vector3(-3.9,y,z),o+Vector3(3.9,y,z),.045,"8a8794")
		for i in 14:
			_rod(o+Vector3(-3.9+i*.6,3.28,z),o+Vector3(-3.6+i*.6,3.46,z),.02,"8a8794")
			_rod(o+Vector3(-3.6+i*.6,3.46,z),o+Vector3(-3.3+i*.6 if i<13 else 3.9,3.28,z),.02,"8a8794")
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = .05
	beam_mesh.bottom_radius = .52
	beam_mesh.height = 3.1
	beam_mesh.radial_segments = 20
	beam_mesh.rings = 0
	beam_mesh.cap_top = false
	beam_mesh.cap_bottom = false
	var i := 0
	for z in [-5.0,-7.6]:
		for x in [-2.4,.3,3.0]:
			var head := Node3D.new()
			head.position = o+Vector3(x,3.2,z)
			add_child(head)
			_spinners.append([head,Vector3(.15,0,-.12*signf(x-.3)),Vector3(.42,0,.38),16.0,i*1.3])
			var beam := MeshInstance3D.new()
			beam.mesh = beam_mesh
			beam.position.y = -1.6
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://world/beam.gdshader")
			mat.set_shader_parameter("tint",Color([ROSE,CYAN,"ffb35c"][i%3]))
			beam.material_override = mat
			head.add_child(beam)
			_rod(o+Vector3(x,3.12,z),o+Vector3(x,3.3,z),.17,"17151c")
			i += 1
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = .3
	sphere.height = .6
	sphere.radial_segments = 28
	sphere.rings = 14
	ball.mesh = sphere
	ball.position = o+Vector3(.3,2.92,-6.2)
	var shine := ShaderMaterial.new()
	shine.shader = preload("res://world/mirror_ball.gdshader")
	ball.material_override = shine
	ball.layers = _layer(_zone)
	add_child(ball)
	_rod(o+Vector3(.3,3.2,-6.2),o+Vector3(.3,3.62,-6.2),.02,INK)
	_zone = ""


func _club_panel(size: Vector2, p: Vector3, angles: Vector3, pattern: String, cells: Vector2) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/club_panel.gdshader")
	mat.set_shader_parameter("cells",cells)
	mat.set_shader_parameter("bars",1.0 if pattern == "wave" else 0.0)
	_panels.append(mat)
	quad.material = mat
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.position = p
	node.rotation = angles
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


static var _velvet: StandardMaterial3D
## The apartment's cloud sofa in plum velvet, for the lounge.
func _club_sofa(p: Vector3, yaw: float) -> void:
	var fitted: Dictionary = preload("res://world/sofa_visual.gd").load_visual("res://assets/furniture/cloud-sofa-mobile.glb")
	if fitted.is_empty():
		return
	var sofa := Node3D.new()
	sofa.position = p
	sofa.rotation.y = yaw
	add_child(sofa)
	sofa.add_child(fitted.visual)
	for mesh: MeshInstance3D in sofa.find_children("*","MeshInstance3D",true,false):
		if not _velvet:
			_velvet = mesh.mesh.surface_get_material(0).duplicate()
			_velvet.albedo_color = Color("a8507f")
		mesh.material_override = _velvet
		mesh.layers = _layer(_zone)
	_block(p+Vector3.UP*.4,Vector3(1.0,.8,3.0) if absf(sin(yaw))>.5 else Vector3(3.0,.8,1.0))
	for i in [-1,1]:
		var at := p+Basis(Vector3.UP,yaw)*Vector3(i*.72,0,.172)
		_seat(Vector3(at.x,fitted.seat_height,at.z),yaw+PI,"club")


func _generated_prop(asset: String, p: Vector3, yaw: float) -> bool:
	_prop("generated/"+asset,p,yaw)
	return true


## Things that happen after a while, and weather that follows the eye.
func _air(delta: float) -> void:
	_clock += delta
	for i in range(_pops.size()-1,-1,-1):
		if _pops[i][0] <= _clock:
			var what: Callable = _pops[i][1]
			_pops.remove_at(i)
			if what.is_valid():
				what.call()
	var camera := get_viewport().get_camera_3d()
	if camera:
		for node in _drift:
			node.position = Vector3(camera.global_position.x,camera.global_position.y+5.5,camera.global_position.z)-camera.global_basis.z*Vector3(1,0,1)*6.0


# --------------------------------------------------------------- air and weather
func _speck(size: float, color: Color, picture := "", add := false) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.disable_fog = add
	if add:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _soft_dot() if picture == "" else null
	quad.material = mat
	return quad


static var _dot: GradientTexture2D
static func _soft_dot() -> GradientTexture2D:
	if not _dot:
		_dot = GradientTexture2D.new()
		_dot.width = 32
		_dot.height = 32
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(.5,.5)
		_dot.fill_to = Vector2(1,.5)
		_dot.gradient = Gradient.new()
		_dot.gradient.offsets = [0.0,.35,1.0]
		_dot.gradient.colors = [Color.WHITE,Color(1,1,1,.7),Color(1,1,1,0)]
	return _dot


func _snowfall(amount := 220) -> void:
	var snow := CPUParticles3D.new()
	snow.name = "Snowfall"
	snow.amount = amount
	snow.lifetime = 7.0
	snow.preprocess = 7.0
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(11,.5,11)
	snow.direction = Vector3(.25,-1,.1)
	snow.spread = 12
	snow.gravity = Vector3.ZERO
	snow.initial_velocity_min = .7
	snow.initial_velocity_max = 1.3
	snow.scale_amount_min = .5
	snow.scale_amount_max = 1.3
	snow.mesh = _speck(.055,Color("f2f6ff"))
	snow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(snow)
	_drift.append(snow)


## Steam, smoke or mist that rises from a place.
func _vapour(p: Vector3, spread: Vector3, size: float, amount: int, color: Color, rise := .35, life := 5.0) -> CPUParticles3D:
	var mist := CPUParticles3D.new()
	mist.amount = amount
	mist.lifetime = life
	mist.preprocess = life
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = spread
	mist.direction = Vector3(.2,1,0)
	mist.spread = 16
	mist.gravity = Vector3(.05,0,0)
	mist.initial_velocity_min = rise*.6
	mist.initial_velocity_max = rise*1.4
	mist.scale_amount_min = .7
	mist.scale_amount_max = 1.5
	var fade := Gradient.new()
	fade.offsets = [0.0,.25,1.0]
	fade.colors = [Color(1,1,1,0),Color(1,1,1,1),Color(1,1,1,0)]
	mist.color_ramp = fade
	mist.mesh = _speck(size,color)
	mist.position = p
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.visibility_range_end = 45.0
	add_child(mist)
	return mist


## One firework: a round burst of falling sparks and a flash on the ground.
func _burst(p: Vector3, tint: Color) -> void:
	var sparks := CPUParticles3D.new()
	sparks.amount = 110
	sparks.lifetime = 1.9
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.direction = Vector3.UP
	sparks.spread = 180
	sparks.initial_velocity_min = 5.0
	sparks.initial_velocity_max = 7.5
	sparks.damping_min = 2.4
	sparks.damping_max = 3.4
	sparks.gravity = Vector3(0,-2.2,0)
	var fade := Gradient.new()
	fade.offsets = [0.0,.12,.6,1.0]
	fade.colors = [Color.WHITE,tint,tint,Color(tint,0.0)]
	sparks.color_ramp = fade
	sparks.scale_amount_min = .6
	sparks.scale_amount_max = 1.3
	sparks.mesh = _speck(.34,Color.WHITE,"",true)
	sparks.position = p
	add_child(sparks)
	sparks.emitting = true
	var flash := OmniLight3D.new()
	flash.position = Vector3(p.x*.5,6.0,p.z*.5)
	flash.light_color = tint
	flash.omni_range = 26.0
	flash.light_energy = 1.6
	add_child(flash)
	var tween := create_tween()
	tween.tween_property(flash,"light_energy",0.0,1.1)
	tween.tween_callback(flash.queue_free)
	tween.tween_interval(1.5)
	tween.tween_callback(sparks.queue_free)
	_sound("firework")


## A show of several seconds above a point.
func fireworks(over: Vector3, count := 14, seconds := 9.0) -> void:
	var tints := ["ffcf66","ff648b","65efef","d5ff61","c9a4ff","fff9eb","ff9e74"]
	for i in count:
		_later(seconds*i/count+_rng.randf()*.3,func(): _burst(over+Vector3(_rng.randf_range(-9,9),_rng.randf_range(-2.5,4),_rng.randf_range(-4,3)),Color(tints[_rng.randi()%tints.size()])))


func _confetti(p: Vector3) -> void:
	for tint: String in ["d5ff61","ff648b","65efef","ffcf66"]:
		var bits := CPUParticles3D.new()
		bits.amount = 34
		bits.lifetime = 3.2
		bits.one_shot = true
		bits.explosiveness = .85
		bits.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		bits.emission_box_extents = Vector3(2.4,.1,.6)
		bits.direction = Vector3(0,1,.3)
		bits.spread = 38
		bits.initial_velocity_min = 3.0
		bits.initial_velocity_max = 6.0
		bits.damping_min = 1.0
		bits.damping_max = 2.0
		bits.gravity = Vector3(0,-2.6,0)
		bits.angular_velocity_min = -300
		bits.angular_velocity_max = 300
		var quad := QuadMesh.new()
		quad.size = Vector2(.07,.10)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(tint)
		quad.material = mat
		bits.mesh = quad
		bits.position = p
		add_child(bits)
		bits.emitting = true
		_later(3.6,bits.queue_free)


func _later(seconds: float, what: Callable) -> void:
	_pops.append([_clock+seconds,what])


func _sound(id: String, at: Variant = null) -> void:
	if game:
		game.audio.play(id,at)


# ------------------------------------------------------------------------ lights
## Round bulbs that glow and twinkle by themselves: one draw call for all of them.
## speed 0 burns steadily; higher values run along the line.
func _bulbs(points: Array, tints: Array, size := .085, speed := 1.0, into: Node3D = self) -> void:
	var ball := SphereMesh.new()
	ball.radius = .5
	ball.height = 1.0
	ball.radial_segments = 6 if size < .14 else 10
	ball.rings = 2 if size < .14 else 5
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/bulbs.gdshader")
	mat.set_shader_parameter("speed",speed)
	ball.material = mat
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = ball
	batch.instance_count = points.size()
	for i in points.size():
		batch.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*size),points[i]))
		batch.set_instance_color(i,Color(tints[i%tints.size()]))
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(node)
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE*6.5
	var shine := ShaderMaterial.new()
	shine.shader = preload("res://world/halo.gdshader")
	shine.set_shader_parameter("speed",speed)
	disc.material = shine
	var glow := MultiMesh.new()
	glow.transform_format = MultiMesh.TRANSFORM_3D
	glow.use_colors = true
	glow.mesh = disc
	glow.instance_count = points.size()
	for i in points.size():
		glow.set_instance_transform(i,batch.get_instance_transform(i))
		glow.set_instance_color(i,batch.get_instance_color(i))
	var veil := MultiMeshInstance3D.new()
	veil.multimesh = glow
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(veil)
	_halos.append([veil,shine])


var _halos: Array = []


## Only the glow, for things that shine by themselves: soft discs at these points.
func _aura(points: Array, tints: Array, size: float) -> void:
	var before := get_child_count()
	_bulbs(points,tints,size/6.5,.5)
	get_child(before).free()
