extends "res://world/city.gd"
## What the newer places share, on top of city.gd: one painted ground, mountains and
## hills around it, weather, windows that light up at dusk, and things to do.
##
## Things to do: `_thing(id, title, at, reach)` offers a button to a player who stands
## near, and `_do_<id>()` runs it. main.gd calls enter(self), offers(at) and do(id).
## `ride()` takes the player (and a friend who comes along) for a trip; `pose_for()` is
## a photo spot. Named points for other code are in `const ANCHORS` of every place.

const GLOW := "ffd59a"
const POSES := ["stance","heart_hands","cheer","thumbs_up","blow_kiss"]

var game                      # main.gd while the player is here, null in tests
var stride := 1.0             # share of the walking animation; skates glide
var _things: Array = []
var _trip := {}
var _guest: Node3D            # a resident who comes along on a trip
var _glows: Array[StandardMaterial3D] = []
var _ridges: Array[ShaderMaterial] = []
var _skies: Array[ShaderMaterial] = []   # surfaces that show the sky (ice, ponds)
var _mask := {}
var _drift: Array[Node3D] = []           # weather that stays around the camera
var _pops: Array = []                    # [seconds, callable]
var _clock := 0.0
var beds := {}                  # extra ambience loops of this moment: name -> loudness


func _begin(seed_: int) -> void:
	_rng.seed = seed_
	add_child(_solid)
	_atmosphere()
	_towers = ShaderMaterial.new()   # set_hour() of the city waits for one


func _finish() -> void:
	if _bulb_line:
		_bulbs(_bulb_line,bulb_tints,.095,.6)
	_submit()
	for node: MultiMeshInstance3D in find_children("*","MultiMeshInstance3D",true,false):
		for i in node.multimesh.mesh.get_surface_count():
			var mat := node.multimesh.mesh.surface_get_material(i) as StandardMaterial3D
			if mat and mat.emission_enabled and mat.emission_texture and mat not in _glows:
				_glows.append(mat)
		# What stands out of reach is drawn coarser and throws no shadow on the paths.
		var nearest := INF
		for i in node.multimesh.instance_count:
			var at := node.multimesh.get_instance_transform(i).origin
			nearest = minf(nearest,Vector2(at.x,at.z).length())
		if nearest > 23.0:
			node.lod_bias = .22
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_hour(hour)


func set_hour(value: float) -> void:
	super(value)
	var altitude := cos((hour-12.0)*TAU/24.0)
	var daylight := smoothstep(.16,.62,altitude)
	var night := 1.0-smoothstep(-.32,.08,altitude)
	var angle := (hour-12.0)*TAU/24.0
	var direction := Vector3(-.2*altitude,.98*altitude,-sin(angle)).normalized()
	var light := Color("f0b89c").lerp(Color("ffffff"),daylight).lerp(Color("56669c"),night)
	var haze := Color("d9968a").lerp(Color("c3d8e8"),daylight).lerp(Color("1d2546"),night)
	for ridge in _ridges:
		ridge.set_shader_parameter("light",light)
		ridge.set_shader_parameter("haze",haze)
		ridge.set_shader_parameter("solar",direction if altitude > -.1 else -direction)
	for pane in _skies:
		pane.set_shader_parameter("daylight",daylight)
		pane.set_shader_parameter("night",night)
		pane.set_shader_parameter("solar",direction)
	env.fog_light_color = haze
	var dark := clampf(night+.6*(1.0-daylight)*(1.0-night),0.0,1.0)
	for halo: Array in _halos:
		halo[0].visible = dark > .12
		halo[1].set_shader_parameter("power",smoothstep(.1,.9,dark))
	for mat in _glows:
		mat.emission_energy_multiplier = lerpf(.12,1.5,dark)


func dark_share() -> float:
	var altitude := cos((hour-12.0)*TAU/24.0)
	return 1.0-smoothstep(-.32,.35,altitude)


# ------------------------------------------------------------------- the ground
## Paint on a mask picture: channel 0 path, 1 second surface, 2 tinted base.
func _paper(area: Rect2, size := 256) -> void:
	var marks := PackedByteArray()
	marks.resize(size*size*3)
	_mask = {"area":area, "size":size, "marks":marks}


func _brush(channel: int, from: Vector2, to: Vector2, value: Callable) -> void:
	var area: Rect2 = _mask.area
	var n: int = _mask.size
	var marks: PackedByteArray = _mask.marks
	var k := n/area.size.x
	var a := ((from-area.position)*k).floor().max(Vector2.ZERO)
	var b := ((to-area.position)*k).ceil().min(Vector2.ONE*(n-1))
	for y in range(int(a.y),int(b.y)+1):
		for x in range(int(a.x),int(b.x)+1):
			var share: float = value.call(area.position+Vector2(x+.5,y+.5)/k)
			if share > 0.0:
				var at := (y*n+x)*3+channel
				marks[at] = maxi(marks[at],int(minf(share,1.0)*255.0))
	_mask.marks = marks


func _trail(channel: int, points: Array, width: float, soft := .7) -> void:
	for i in points.size()-1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i+1]
		var pad := Vector2.ONE*(width*.5+soft)
		_brush(channel,a.min(b)-pad,a.max(b)+pad,func(p: Vector2) -> float:
			return 1.0-smoothstep(width*.5-soft*.5,width*.5+soft,p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))))


func _blot(channel: int, middle: Vector2, radius: Vector2, soft := .8, power := 2.0) -> void:
	_brush(channel,middle-radius-Vector2.ONE*soft,middle+radius+Vector2.ONE*soft,func(p: Vector2) -> float:
		var q := ((p-middle)/radius).abs()
		var r := pow(pow(q.x,power)+pow(q.y,power),1.0/power)
		return 1.0-smoothstep(1.0-soft*.5/radius.x,1.0+soft/radius.x,r))


## One field of heights, cut in tiles so that every tile gets its own lamps and what is
## behind the camera is left out. `height` must be 0 wherever people walk.
func _lay_ground(paint: Dictionary, reach: float, height: Callable, step := 2.0, tile := 16.0) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/terrain.gdshader")
	for part: Array in [["base",paint.base[0]],["first",paint.first[0]],["second",paint.second[0]]]:
		mat.set_shader_parameter(part[0],load("res://assets/surfaces/%s.jpg"%part[1]))
	mat.set_shader_parameter("base_relief",load("res://assets/surfaces/%s_n.png"%paint.base[0]))
	for part: String in ["base","first","second"]:
		mat.set_shader_parameter(part+"_metres",paint[part][1])
		mat.set_shader_parameter(part+"_tint",Color(paint[part][2]))
	mat.set_shader_parameter("third_tint",Color(paint.get("third","b0b0b0")))
	mat.set_shader_parameter("sparkle",paint.get("sparkle",0.0))
	mat.set_shader_parameter("worn",paint.get("worn",0.0))
	var picture := Image.create_from_data(_mask.size,_mask.size,false,Image.FORMAT_RGB8,_mask.marks)
	mat.set_shader_parameter("mask",ImageTexture.create_from_image(picture))
	var area: Rect2 = _mask.area
	mat.set_shader_parameter("area",Vector4(area.position.x,area.position.y,area.size.x,area.size.y))
	var tiles := ceili(reach*2.0/tile)
	var cells := roundi(tile/step)
	for ty in tiles:
		for tx in tiles:
			var corner := Vector2(tx-tiles*.5,ty-tiles*.5)*tile
			var middle := corner+Vector2.ONE*tile*.5
			var coarse := 1 if middle.length() < 34.0 else 2
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			for y in range(0,cells,coarse):
				for x in range(0,cells,coarse):
					var q := []
					for c: Vector2 in [Vector2(x,y),Vector2(x+coarse,y),Vector2(x+coarse,y+coarse),Vector2(x,y+coarse)]:
						var p := corner+c*step
						q.append(Vector3(p.x,height.call(p.x,p.y),p.y))
					for k in [0,1,2,0,2,3]:
						tool.set_normal(_slope(height,q[k].x,q[k].z))
						tool.add_vertex(q[k])
			tool.index()
			var node := MeshInstance3D.new()
			node.mesh = tool.commit()
			node.material_override = mat
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
	_mask = {}


func _slope(height: Callable, x: float, z: float) -> Vector3:
	return Vector3(height.call(x-.5,z)-height.call(x+.5,z),1.0,height.call(x,z-.5)-height.call(x,z+.5)).normalized()


## A flat shape in one of the surfaces of city.gd (paving, wood, sand ...), or in a material.
func _patch(outline: PackedVector2Array, y: float, look: Variant, tint := "ffffff") -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var turns := Geometry2D.triangulate_polygon(outline)
	for i in range(0,turns.size(),3):
		var tri := [outline[turns[i]],outline[turns[i+1]],outline[turns[i+2]]]
		if (tri[1]-tri[0]).cross(tri[2]-tri[0]) < 0.0:
			tri.reverse()
		for p: Vector2 in tri:
			tool.set_color(Color(tint))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(p.x,y,p.y))
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = _surface(look) if look is String else look
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


static func oval(middle: Vector2, radius: Vector2, wobble := 0.0, count := 48) -> PackedVector2Array:
	var line := PackedVector2Array()
	for i in count:
		var a := TAU*i/count
		var k := 1.0+wobble*(sin(a*3.0+1.0)*.5+sin(a*5.0+middle.x)*.3+sin(a*2.0+middle.y)*.4)
		line.append(middle+Vector2(cos(a)*radius.x,sin(a)*radius.y)*k)
	return line


## An invisible wall along a line, or all the way round.
func _bound(points: Array, closed := false, high := 3.0, thick := .3) -> void:
	for i in points.size()-(0 if closed else 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i+1)%points.size()]
		var shape := BoxShape3D.new()
		shape.size = Vector3(thick,high,a.distance_to(b)+thick)
		var item := CollisionShape3D.new()
		item.shape = shape
		var middle := (a+b)*.5
		item.position = Vector3(middle.x,high*.5,middle.y)
		item.rotation.y = atan2(b.x-a.x,b.y-a.y)
		_solid.add_child(item)


func _pillar(p: Vector3, radius: float, high: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = high
	var item := CollisionShape3D.new()
	item.shape = shape
	item.position = p+Vector3.UP*high*.5
	_solid.add_child(item)


func _turned_block(p: Vector3, size: Vector3, yaw: float) -> void:
	_block(p,size)
	(_solid.get_child(-1) as Node3D).rotation.y = yaw


# ----------------------------------------------------------------- the distance
## One range of hills or mountains all around. open: [direction, width] stays low.
func _range(radius: float, tall: float, seed_: int, look: Dictionary, open := [], craggy := .9) -> void:
	var ridge := FastNoiseLite.new()
	ridge.seed = seed_
	ridge.frequency = craggy
	ridge.fractal_octaves = 4
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/ridge.gdshader")
	for key: String in ["low","high","rock"]:
		if look.has(key):
			mat.set_shader_parameter(key,Color(look[key]))
	mat.set_shader_parameter("line",look.get("line",.5))
	mat.set_shader_parameter("cragged",look.get("cragged",1.0))
	_ridges.append(mat)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 144
	var rows := 6
	var grid := []
	for i in count:
		var a := TAU*i/count
		var out := Vector3(sin(a),0,-cos(a))
		var gate := 1.0
		if open:
			gate = smoothstep(open[1]*.5,open[1]*.5+.5,absf(angle_difference(a,open[0])))
		var peak := maxf(.12,.62+.75*ridge.get_noise_2d(out.x*2.4,out.z*2.4))*tall*lerpf(.10,1.0,gate)
		var column := []
		for r in rows:
			var u := float(r)/(rows-1)
			var bulge := ridge.get_noise_3d(out.x*5.0,u*3.0,out.z*5.0)*tall*.22*u*(1.0-u)*3.0
			column.append([out*(radius+u*tall*.75-bulge)+Vector3.UP*(peak*pow(u,1.15)-3.0),u*peak/tall])
		grid.append(column)
	for i in count:
		for r in rows-1:
			var quad := [grid[i][r],grid[(i+1)%count][r],grid[(i+1)%count][r+1],grid[i][r+1]]
			for k in [0,1,2,0,2,3]:
				tool.set_color(Color(quad[k][1],look.get("haze",.3),0))
				tool.add_vertex(quad[k][0])
	tool.index()
	tool.generate_normals()
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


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
	ball.radial_segments = 8
	ball.rings = 4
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
var _bulb_line: Array = []
var bulb_tints := ["ffd59a","ffe3b8"]
func _string_lights(a: Vector3, b: Vector3, sag: float, count: int) -> void:
	var last := a
	for i in range(1,count+1):
		var u := float(i)/count
		var point := a.lerp(b,u)+Vector3.DOWN*sag*sin(u*PI)
		_rod(last,point,.018,INK)
		if i < count:
			_bulb_line.append(point-Vector3.UP*.06)
		last = point


# ------------------------------------------------------------------ things to do
## main.gd calls this when the player has arrived.
func enter(session) -> void:
	game = session


func _thing(id: String, title: String, at: Vector3, reach := 2.4) -> void:
	_things.append({"id":id,"title":title,"at":at,"reach":reach})


## Buttons for a player at this point: [["do:<id>", title], ...], the nearest first.
func offers(at: Vector3) -> Array:
	var near := []
	for one: Dictionary in _things:
		var gap := Vector2(one.at.x-at.x,one.at.z-at.z).length()
		if gap < one.reach and _open(one.id):
			near.append([gap/one.reach,one])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return near.slice(0,2).map(func(entry: Array) -> Array: return ["do:"+entry[1].id,_title(entry[1])])


## Walking speed that the player's animation should show.
var walking := 0.0
func pace(speed: float) -> float:
	return walking if game and game.screen == "ride" else speed*stride


func _open(_id: String) -> bool:
	return true


func _title(one: Dictionary) -> String:
	return one.title


func do(id: String) -> void:
	if game and has_method("_do_"+id):
		call("_do_"+id)


## A trip: `pose` and `eye` give the seat and the camera at a moment (0 to length).
## A resident who is following the player comes along when there is a second `mate` seat.
func ride(title: String, length: float, pose: Callable, eye: Callable, action := "sit", mate := Callable(), over := Callable()) -> void:
	game._pause("ride")
	game.action = action
	game.avatar.position = Vector3.ZERO
	game.stage.fov = 52
	_trip = {"title":title,"time":0.0,"length":length,"pose":pose,"eye":eye,"mate":mate,"over":over,"action":action,"back":game.player.position}
	_guest = null
	if mate.is_valid() and is_instance_valid(game.locals.residents):
		for one in game.locals.residents.people:
			if one.follows > 0.0 and not one.held and one.grounded() and one.global_position.distance_to(game.player.position) < 6.0:
				_guest = one
				one.held = true
				one.path = PackedVector3Array()
				one.state = "stay"
				break
	if mate.is_valid():
		game.play.did("trips")
	game.sheet.open("",true)
	var row = game.sheet.row()
	var name_of := Label.new()
	name_of.text = title+(" with "+_guest.person.name if _guest else "")
	name_of.add_theme_font_size_override("font_size",20)
	name_of.add_theme_color_override("font_color",Color("d5ff61"))
	name_of.custom_minimum_size.x = 260
	row.add_child(name_of)
	game.sheet.button(row,"Get off",game._play,true)
	_ride_step(0.0)
	game.stage.make_current()


func _ride_step(delta: float) -> void:
	_trip.time += delta
	var t: float = minf(_trip.time,_trip.length)
	game.avatar.global_transform = _trip.pose.call(t)
	if is_instance_valid(_guest):
		_guest.global_transform = _trip.mate.call(t)
		_guest.left = 8.0
		_guest.avatar.animate(0.0,_trip.action,delta)
		if _guest._player:
			_guest._player.advance(delta)
	var eye: Array = _trip.eye.call(t)
	game.stage.look_at_from_position(eye[0],eye[1])
	if _trip.time >= _trip.length:
		game._play()


func _ride_over() -> void:
	if is_instance_valid(_guest):
		_guest.held = false
		_guest.rotation = Vector3(0,_guest.rotation.y,0)
		_guest.facing = _guest.rotation.y
		var beside: Vector3 = _trip.back+Vector3(.9,0,0)
		for way: Vector3 in [Vector3(.9,0,0),Vector3(-.9,0,0),Vector3(0,0,.9),Vector3(0,0,-.9)]:
			if game.locals.residents.walkable(_trip.back+way):
				beside = _trip.back+way
				break
		_guest.global_position = Vector3(beside.x,0,beside.z)
	_guest = null
	var over: Callable = _trip.over
	walking = 0.0
	_trip = {}
	if game.screen == "game":
		game.action = ""
	if over.is_valid():
		over.call()


## A place made for pictures: the player takes the stage, picks a pose and presses.
func pose_for(at: Vector3, yaw: float, eye: Vector3, look: Vector3, fov := 40.0, first := "stance") -> void:
	game._pause("ride")
	_trip = {}
	game.avatar.global_transform = Transform3D(Basis(Vector3.UP,yaw),at)
	game.stage.fov = fov
	game.stage.look_at_from_position(eye,look)
	game.stage.make_current()
	game.action = first
	_pose_bar()


func _pose_bar() -> void:
	game.sheet.open("",true)
	var row = game.sheet.row()
	game.sheet.button(row,"Next pose",func():
		game.action = POSES[(POSES.find(game.action)+1)%POSES.size()]
		game.wave_time = INF)
	game.sheet.button(row,"Take the photo",_shoot,true)
	game.sheet.button(row,"Leave",game._play)


func _shoot() -> void:
	game.sheet.clear()
	game.sheet.toast.hide()
	_sound("camera")
	await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	var saved := picture != null and picture.save_png("user://Afterhours-%d.png"%int(Time.get_unix_time_from_system()*1000)) == OK
	if saved:
		game.play.did("photo")
	game.sheet.flash("Photo saved in your album" if saved else "Photo could not be saved")
	if game.screen == "ride":
		_pose_bar()


func _process(delta: float) -> void:
	super(delta)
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
	if _trip and game:
		if game.screen == "ride":
			_ride_step(delta)
		else:
			_ride_over()


## Leaving in the middle of something puts everything back.
func _exit_tree() -> void:
	if game and is_instance_valid(game) and is_instance_valid(game.player):
		game.player.grip = 1.0


func _spots(list: Array) -> Array:
	return list.map(func(item: Array) -> Dictionary: return {"at":Vector3(item[0],0,item[1]),"yaw":item[2],"act":item[3],"tag":item[4]})


# ------------------------------------------------------------- turned and moving parts
## A round shape turned on a lathe: profile points are (radius, height) from bottom to
## top, `tint` gives the colour of a segment and row. Seen from both sides.
func _lathe(profile: Array, segments: int, tint: Callable, rough := .55) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in profile.size()-1:
		var a: Vector2 = profile[r]
		var b: Vector2 = profile[r+1]
		var slope := Vector2(b.y-a.y,a.x-b.x).normalized()
		for s in segments:
			var color: Color = tint.call(s,r)
			var quad := []
			for c: Array in [[a,s],[a,s+1],[b,s+1],[b,s]]:
				var turn := TAU*float(c[1])/segments
				var out := Vector3(sin(turn),0,cos(turn))
				quad.append([out*c[0].x+Vector3.UP*c[0].y,out*slope.x+Vector3.UP*slope.y])
			for k in [0,2,1,0,3,2]:
				tool.set_color(color)
				tool.set_normal(quad[k][1])
				tool.add_vertex(quad[k][0])
	tool.index()
	var mesh := tool.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = rough
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,mat)
	return mesh


func _show(mesh: Mesh, p: Vector3, into: Node3D = self) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = p
	into.add_child(node)
	return node


## Everything that `build` lays down (_box, _rod, _prop ...) around the origin becomes one
## node at `p` that can turn or travel.
func _moving(p: Vector3, build: Callable) -> Node3D:
	var kept := [_batches,_props]
	_batches = {}
	_props = {}
	build.call()
	var before := get_child_count()
	_submit()
	var node := Node3D.new()
	for part in get_children().slice(before):
		remove_child(part)
		node.add_child(part)
	node.position = p
	add_child(node)
	_batches = kept[0]
	_props = kept[1]
	return node


## Copies of a model that are moved every frame.
func _herd(asset: String, count: int) -> MultiMesh:
	var scene := (load("res://assets/props/%s.glb"%asset) as PackedScene).instantiate()
	var source := scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = source.mesh
	batch.instance_count = count
	scene.free()
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	add_child(node)
	return batch


# --------------------------------------------------------------- shared furniture
## A model of its own, for things that move.
func _one(asset: String, p: Vector3, yaw := 0.0, size := 1.0) -> Node3D:
	var node := (load("res://assets/props/%s.glb"%asset) as PackedScene).instantiate() as Node3D
	node.position = p
	node.rotation.y = yaw
	node.scale = Vector3.ONE*size
	add_child(node)
	return node


func _bench_seats(p: Vector3, yaw: float, size: Vector2, high: float, count := 2, title := "bench") -> void:
	_turned_block(p+Vector3.UP*.45,Vector3(size.x,.9,size.y),yaw)
	for i in count:
		var x := (i-(count-1)*.5)*size.x*.5
		_seat(p+Basis(Vector3.UP,yaw)*Vector3(x,high,.02),yaw+PI,title)
