extends Node3D
## Atelier 06. All furniture transforms are half-meter cells and quarter turns.
## Keep catalog order stable when extending the persisted layout format.

const TITLES = ["Cloud sofa", "Travertine table", "Platform bed", "Bird of paradise", "Reading lamp", "Record console"]
const FOOTPRINTS = [Vector2(3,1), Vector2(1.6,.9), Vector2(2.1,2.4), Vector2(.76,.76), Vector2(.7,.7), Vector2(2,.6)]
const DEFAULT = [[-2,-5,0],[-2,-1,0],[8,-4,0],[-9,-6,0],[-6,-4,0],[11,5,3]]
const SAFE_AREA = Rect2(-5.9,-4.9,11.8,13.3)
const SPAWN = Rect2(-.8,3.2,1.6,1.6)
const KITCHEN = Rect2(-6,-1.2,1.05,5.4)
const LIME = "d5ff61"
const DARK = "211e2c"
const OAK = "8d503c"
const IVORY = "f9e1c4"
const GOLD = "d9a158"
const RUST = "cb583d"
const SOFA_ASSET = "res://assets/furniture/cloud-sofa-mobile.glb"
const SofaVisual = preload("res://world/sofa_visual.gd")
var _layout: Array = DEFAULT.duplicate(true)
var _pieces: Array[Node3D] = []
var _index := 0
var _camera := Camera3D.new()
var _outline := Node3D.new()
var _ceiling := Node3D.new()
var _batches := {}
var _meshes := {}
var _seat_raise := 0.0

func _ready() -> void:
	_lighting()
	_envelope()
	_skyline()
	_kitchen()
	var shade := _soft_shadow()
	for i in TITLES.size():
		var piece := StaticBody3D.new()
		piece.name = TITLES[i]
		add_child(piece)
		_pieces.append(piece)
		var footprint: Vector2 = FOOTPRINTS[i]
		var contact := MeshInstance3D.new()
		contact.mesh = shade
		contact.scale = Vector3(footprint.x+.6,1,footprint.y+.6)
		contact.position.y = .033
		piece.add_child(contact)
		var height: float = [.81,.43,.65,1.1,1.8,.85][i]
		_collision(piece,Vector3(0,height/2,0),Vector3(footprint.x,height,footprint.y))
		match i:
			0: _sofa(piece)
			1: _coffee(piece)
			2: _bed(piece)
			3: _plant(piece)
			4: _lamp(piece)
			5: _console(piece)
	add_child(_outline)
	for side in [-1,1]:
		_box(_outline,Vector3(0,.045,side*.5),Vector3(1,.035,.04),LIME,true)
		_box(_outline,Vector3(side*.5,.045,0),Vector3(.022,.035,1),LIME,true)
	_outline.hide()
	_flush()
	_sync()
	add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = 16.4
	_camera.environment = get_node("ApartmentEnvironment").environment.duplicate()
	_camera.environment.background_mode = Environment.BG_COLOR
	_camera.environment.background_color = Color("10131d")
	_camera.position = Vector3(0,20,8.35)
	_camera.look_at(Vector3(0,0,2.55))
	_camera.current = false

# The avatar faces -Z. Sofa front is +Z. The center cushion takes one sitter.
func seat_transform() -> Transform3D:
	return _pieces[0].transform * Transform3D(Basis(Vector3.UP,PI),Vector3(0,.026+_seat_raise,.172))

func seat_camera() -> Transform3D:
	var seat := seat_transform()
	var focus := seat.origin + Vector3.UP*.83
	var best := -INF
	var eye := focus
	for i in range(-8,9):
		var direction := (-seat.basis.z).rotated(Vector3.UP,i*.185)
		var reach := 2.6
		while reach > .45:
			var spot := seat.origin + direction*reach
			if SAFE_AREA.has_point(Vector2(spot.x,spot.z)):
				break
			reach -= .1
		var score := reach - absf(i)*.07
		for tall in [3,4]:
			var center := _pieces[tall].position
			var start := Vector3(seat.origin.x,0,seat.origin.z)
			var near := Geometry3D.get_closest_point_to_segment(center,start,start+direction*reach)
			if center.distance_to(near) < .57:
				score -= 3.0
		if score > best:
			best = score
			eye = seat.origin + direction*reach + Vector3.UP*1.41
	return Transform3D(Basis.IDENTITY,eye).looking_at(focus)

func begin_edit() -> void:
	_ceiling.hide()
	_outline.show()
	_camera.make_current()

func end_edit() -> void:
	_camera.clear_current()
	_outline.hide()
	_ceiling.show()

func item_name() -> String:
	return TITLES[_index]

func next_item() -> String:
	_index = (_index + 1) % _pieces.size()
	_sync()
	return item_name()

func move_item(dx:int,dz:int) -> bool:
	if abs(dx)+abs(dz) != 1:
		return false
	var proposal := save_layout()
	proposal[_index][0] += dx
	proposal[_index][1] += dz
	return load_layout(proposal)

func rotate_item() -> bool:
	var proposal := save_layout()
	proposal[_index][2] = (proposal[_index][2] + 1) % 4
	return load_layout(proposal)

func save_layout() -> Array:
	return _layout.duplicate(true)

func load_layout(data:Array) -> bool:
	if data.size() != TITLES.size():
		return false
	var taken := [SPAWN,KITCHEN]
	var checked := []
	for i in data.size():
		var row = data[i]
		if not row is Array or row.size() != 3:
			return false
		for number in row:
			if typeof(number) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(number) or abs(number) > 12 or int(number) != number:
				return false
		if row[2] < 0 or row[2] > 3:
			return false
		var size: Vector2 = FOOTPRINTS[i]
		if int(row[2]) % 2:
			size = Vector2(size.y,size.x)
		var rect := Rect2(Vector2(row[0],row[1])*.5-size*.5,size)
		if i == 0:
			# Allow room for the sitter's legs beyond the middle cushion.
			var feet := rect.get_center() + Vector2.DOWN.rotated(-row[2]*PI*.5)*.74
			var clearance := Rect2(feet-Vector2(.23,.23),Vector2(.46,.46))
			if not SAFE_AREA.encloses(clearance) or clearance.intersects(KITCHEN) or clearance.intersects(SPAWN):
				return false
			taken.append(clearance)
		if not SAFE_AREA.encloses(rect):
			return false
		for occupied in taken:
			if rect.intersects(occupied):
				return false
		taken.append(rect)
		checked.append([int(row[0]),int(row[1]),int(row[2])])
	_layout = checked
	_sync()
	return true

func _sync() -> void:
	if _pieces.is_empty():
		return
	for i in _pieces.size():
		var row: Array = _layout[i]
		_pieces[i].position = Vector3(row[0]*.5,0,row[1]*.5)
		_pieces[i].rotation.y = row[2]*PI*.5
	_outline.transform = _pieces[_index].transform
	var size: Vector2 = FOOTPRINTS[_index]
	_outline.scale = Vector3(size.x+.1,1,size.y+.1)

# Batch repeated primitives by parent, geometry and lighting. Color is per instance.
func _add(parent: Node3D, kind:String, at:Vector3, size:Vector3, color:String, lit:bool=false, angles:=Vector3.ZERO) -> void:
	var key := kind + ("*" if lit else "")
	if not _batches.has(parent):
		_batches[parent] = {}
	if not _batches[parent].has(key):
		_batches[parent][key] = []
	_batches[parent][key].append([Transform3D(Basis.from_euler(angles).scaled_local(size),at),Color(color)])

func _box(p:Node3D,at:Vector3,size:Vector3,color:String,lit:=false) -> void:
	_add(p,"box",at,size,color,lit)

func _disc(p:Node3D,at:Vector3,size:Vector3,color:String) -> void:
	_add(p,"disc",at,size,color)

func _mesh(kind:String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var shape: PrimitiveMesh
	if kind.begins_with("disc"):
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 24
		cylinder.height = 1
		shape = cylinder
	elif kind.begins_with("oval"):
		var ball := SphereMesh.new()
		ball.radial_segments = 18
		ball.rings = 10
		shape = ball
	else:
		shape = BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = .77
	if kind.ends_with("*"):
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shape.material = mat
	_meshes[kind] = shape
	return shape

func _flush() -> void:
	for parent in _batches:
		for kind in _batches[parent]:
			var entries:Array = _batches[parent][kind]
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.use_colors = true
			batch.mesh = _mesh(kind)
			batch.instance_count = entries.size()
			for i in entries.size():
				batch.set_instance_transform(i, entries[i][0])
				batch.set_instance_color(i, entries[i][1])
			var draw := MultiMeshInstance3D.new()
			draw.multimesh = batch
			parent.add_child(draw)
	_batches.clear()

func _collision(p:StaticBody3D,at:Vector3,size:Vector3) -> void:
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	node.position = at
	p.add_child(node)

func _lighting() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var gradient := ProceduralSkyMaterial.new()
	gradient.sky_top_color = Color("372c66")
	gradient.sky_horizon_color = Color("ffac8c")
	gradient.sky_curve = .34
	gradient.ground_horizon_color = Color("ffa188")
	gradient.ground_bottom_color = Color("351e41")
	sky.sky_material = gradient
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffebf5")
	env.ambient_light_energy = .59
	var environment := WorldEnvironment.new()
	environment.name = "ApartmentEnvironment"
	environment.environment = env
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-34,-148,0)
	sun.light_color = Color("ffd2ab")
	sun.light_energy = 1.05
	add_child(sun)
	for at in [Vector3(-4,2,2),Vector3(3.2,1.9,-2)]:
		var light := OmniLight3D.new()
		light.omni_range = 5
		light.light_energy = 1.6
		light.light_color = Color("ffb260")
		light.position = at
		add_child(light)

## Fixed architecture only: the texture is projected in world space, so it must
## not be used on furniture that moves.
func _box_surface(kind:String,at:Vector3,size:Vector3,tint:String) -> void:
	var box := BoxMesh.new()
	box.size = size
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/surface.gdshader")
	mat.set_shader_parameter("surface",load("res://assets/surfaces/%s.jpg"%kind))
	mat.set_shader_parameter("relief",load("res://assets/surfaces/%s_n.png"%kind))
	mat.set_shader_parameter("metres",Vector2(1.6,2.4) if kind=="wood" else Vector2(3,3))
	mat.set_shader_parameter("rough",.55 if kind=="wood" else .9)
	mat.set_shader_parameter("paint",Color(tint))
	box.material = mat
	var node := MeshInstance3D.new()
	node.mesh = box
	node.position = at
	add_child(node)

func _envelope() -> void:
	var shell := StaticBody3D.new()
	add_child(shell)
	add_child(_ceiling)
	_box(_ceiling,Vector3(0,4.1,1.75),Vector3(12,.2,13.5),IVORY)
	_box(self,Vector3(0,-.12,1.75),Vector3(12,.21,13.5),OAK)
	_collision(shell,Vector3(0,-.1,1.75),Vector3(12,.2,13.5))
	_box_surface("wood",Vector3(0,-.028,1.75),Vector3(12,.055,13.5),"f2dcc8")
	for side in [-1,1]:
		var at := Vector3(side*6.1,2,1.75)
		_box_surface("plaster",at,Vector3(.2,4,13.5),"ecd2ba" if side < 0 else "8c8794")
		_collision(shell,at,Vector3(.2,4,13.5))
		_box(self,Vector3(side*5.96,.09,1.75),Vector3(.08,.18,13.5),DARK)
		_box(self,Vector3(side*5.94,3.8,1.75),Vector3(.12,.03,13.5),"ffca88",true)
	_collision(shell,Vector3(0,2,8.6),Vector3(12,4,.2))
	_box_surface("plaster",Vector3(0,2,8.6),Vector3(12,4,.2),"dcb8a0")
	_collision(shell,Vector3(0,2,-5.1),Vector3(12,4,.2))
	for i in 9:
		_box(self,Vector3(-6+i*1.5,2,-5),Vector3(.075,4,.12),DARK)
	for y in [.11,3.42,3.92]:
		_box(self,Vector3(0,y,-5),Vector3(12,.12,.14),DARK)
	for i in 26:
		_box(self,Vector3(-5.75+i*.46,2,8.45),Vector3(.06,4,.1),OAK)
	_box(self,Vector3(0,1.29,8.37),Vector3(1.56,2.58,.12),DARK)
	_box(self,Vector3(0,1.26,8.29),Vector3(1.39,2.52,.05),OAK)
	_box(self,Vector3(.52,1.18,8.23),Vector3(.05,.46,.08),GOLD)
	# Loomed geometric rug
	_box(self,Vector3(-1,.008,-1.2),Vector3(4.7,.016,3.8),"893f42")
	for i in 3:
		_box(self,Vector3(-1,.019,-1.2),Vector3(4.54-i*.13,.003+i*.003,3.64-i*.13),[IVORY,RUST,"dfb58c"][i])
	for i in 15:
		_add(self,"box",Vector3(-2.87+i*.265,.027,-1.2),Vector3(.12,.003,.12),OAK,false,Vector3(0,PI/4,0))
	# Abstract triptych
	for i in 3:
		_box(self,Vector3(5.96,2,-3.3+i*1.35),Vector3(.1,1.84,1.18),GOLD)
		_box(self,Vector3(5.89,2,-3.3+i*1.35),Vector3(.045,1.75,1.1),IVORY)
		var art := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(.93,1.57)
		var paint := StandardMaterial3D.new()
		paint.albedo_texture = load("res://assets/surfaces/poster_%s.jpg"%["cafe","luma","club"][i])
		paint.roughness = .6
		quad.material = paint
		art.mesh = quad
		art.position = Vector3(5.86,2,-3.3+i*1.35)
		art.rotation.y = -PI/2
		add_child(art)
	_collision(shell,Vector3(-5.5,.5,1.5),Vector3(1,1,5.4))

func _skyline() -> void:
	for row in 2:
		for j in 25:
			var x := (j-12)*4.8 + row*2.35
			var z := -19.0-row*17
			var top := 1.2+sin(j*3.93+row)*3.1+row*4.2
			_box(self,Vector3(x,top-10,z),Vector3(4.3,20,4),["543953","785475"][row],true)
			for k in 13:
				var tint := "ffbf87" if (k*7+j*3)%11 < 3 else "97657e"
				_box(self,Vector3(x,top-k*.95-.6,z+2.01),Vector3(3.65,.18,.04),tint,true)
	_add(self,"oval",Vector3(-4.4,8,-60),Vector3(5,5,5),"ffe2a8",true)

func _kitchen() -> void:
	_box(self,Vector3(-5.53,.48,1.5),Vector3(.91,.93,5.3),DARK)
	_box(self,Vector3(-5.5,.98,1.5),Vector3(1,.085,5.35),IVORY)
	for i in 8:
		var z := -.81+i*.66
		_box(self,Vector3(-5.08,.51,z),Vector3(.08,.82,.648),OAK)
		_box(self,Vector3(-5.01,.8,z),Vector3(.06,.024,.33),GOLD)
		_box(self,Vector3(-5.73,2.4,z),Vector3(.54,.89,.648),"584049")
	_box(self,Vector3(-5.65,1.92,1.5),Vector3(.3,.03,5.2),"ffcb8f",true)
	_box(self,Vector3(-5.47,1.03,1),Vector3(.62,.035,.95),DARK)
	for z in [.8,1.22]:
		_disc(self,Vector3(-5.48,1.06,z),Vector3(.36,.01,.36),"5e5665")
	for i in 4:
		_disc(self,Vector3(-5.69,1.14,2.6+i*.29),Vector3(.2,.25,.2),IVORY)
		_disc(self,Vector3(-5.69,1.28,2.6+i*.29),Vector3(.21,.045,.21),OAK)

func _sofa(p:Node3D) -> void:
	var fitted := SofaVisual.load_visual(SOFA_ASSET)
	if not fitted.is_empty():
		p.add_child(fitted.visual)
		_seat_raise = fitted.seat_height-SofaVisual.ORIGINAL_CUSHION_HEIGHT
		return
	# Preserve the starter layout and interaction when an optimized GLB is absent
	# or cannot be fitted safely. The procedural visual is only a fallback.
	_box(p,Vector3(0,.093,0),Vector3(2.84,.15,.85),OAK)
	_box(p,Vector3(0,.219,0),Vector3(2.97,.16,.95),"c6997e")
	_box(p,Vector3(0,.48,-.39),Vector3(2.97,.66,.2),"deb796")
	for i in 3:
		var x := (i-1)*.84
		_box(p,Vector3(x,.34,.085),Vector3(.833,.19,.81),IVORY)
		_add(p,"box",Vector3(x,.63,-.21),Vector3(.832,.54,.25),"f0cea4",false,Vector3(-.14,0,0))
	for side in [-1,1]:
		_box(p,Vector3(side*1.38,.39,0),Vector3(.23,.44,1),"ebc6a6")
		_add(p,"box",Vector3(side*.99,.65,.13),Vector3(.41,.44,.17),RUST if side == 1 else "256361",false,Vector3(-.19,side*-.3,side*.25))

func _coffee(p:Node3D) -> void:
	for side in [-1,1]:
		_disc(p,Vector3(side*.43,.21,0),Vector3(.35,.38,.35),OAK)
	_disc(p,Vector3(0,.415,0),Vector3(1.6,.083,.9),"e6cca7")
	_box(p,Vector3(-.27,.48,0),Vector3(.32,.046,.37),DARK)
	_add(p,"box",Vector3(-.29,.523,0),Vector3(.31,.041,.36),RUST,false,Vector3(0,.21,0))
	_disc(p,Vector3(.35,.53,0),Vector3(.14,.155,.14),IVORY)
	_disc(p,Vector3(.35,.61,0),Vector3(.113,.003,.113),OAK)

func _bed(p:Node3D) -> void:
	_box(p,Vector3(0,.14,0),Vector3(1.82,.24,2.1),DARK)
	_box(p,Vector3(0,.28,0),Vector3(2.1,.19,2.39),OAK)
	_box(p,Vector3(0,.46,.04),Vector3(1.94,.26,2.15),IVORY)
	_box(p,Vector3(0,.63,.39),Vector3(1.97,.13,1.48),"b9644b")
	_box(p,Vector3(0,.71,-.25),Vector3(1.98,.065,.25),"d69271")
	for i in 7:
		_box(p,Vector3((i-3)*.295,.75,-1.11),Vector3(.29,.92,.16),"30615c")
	for side in [-1,1]:
		_add(p,"box",Vector3(side*.46,.74,-.7),Vector3(.84,.24,.5),IVORY,false,Vector3(.25,0,0))
	_box(p,Vector3(0,.72,.81),Vector3(2,.065,.41),"305652")
	for side in [-1,1]:
		_box(p,Vector3(side,.51,.81),Vector3(.05,.46,.41),"305652")

func _plant(p:Node3D) -> void:
	_disc(p,Vector3(0,.26,0),Vector3(.51,.52,.51),"bb6043")
	_disc(p,Vector3(0,.5,0),Vector3(.57,.08,.57),RUST)
	_disc(p,Vector3(0,.54,0),Vector3(.48,.02,.48),DARK)
	for i in 11:
		var a := i*2.4
		var h := .43+i*.082
		var d := Vector3(sin(a),0,cos(a))
		_add(p,"disc",Vector3.UP*(.52+h*.5)+d*.091,Vector3(.02,h+.037,.02),"315045",false,Vector3(.18/h,a,0))
		_add(p,"oval",Vector3.UP*(h+.69)+d*.31,Vector3(.22,.62,.06),["36745b","6d995a","225f4c"][i%3],false,Vector3(.85,a,0))

func _lamp(p:Node3D) -> void:
	_disc(p,Vector3(0,.055,0),Vector3(.57,.11,.57),DARK)
	_disc(p,Vector3(0,.86,0),Vector3(.044,1.65,.044),GOLD)
	_add(p,"disc",Vector3(0,1.69,0),Vector3(.62,.44,.62),"ffda98",true)
	for y in [1.47,1.91]:
		_disc(p,Vector3(0,y,0),Vector3(.63,.024,.63),GOLD)
	var bulb := OmniLight3D.new()
	bulb.position.y = 1.65
	bulb.omni_range = 3.4
	bulb.light_color = Color("ffac60")
	p.add_child(bulb)

func _console(p:Node3D) -> void:
	for side in [-1,1]:
		_box(p,Vector3(side*.76,.16,0),Vector3(.12,.32,.5),DARK)
	_box(p,Vector3(0,.52,0),Vector3(2,.58,.58),OAK)
	_box(p,Vector3(0,.53,.29),Vector3(1.91,.47,.02),DARK)
	for i in 22:
		_box(p,Vector3(-.88+.043*i,.51,.31),Vector3(.039,.39,.042),[RUST,IVORY,GOLD,"76668c"][i%4])
	for i in 14:
		_box(p,Vector3(.116+i*.061,.53,.32),Vector3(.038,.47,.045),"c09063")
	_box(p,Vector3(0,.85,0),Vector3(.65,.09,.49),"be9069")
	_disc(p,Vector3(0,.91,0),Vector3(.43,.025,.43),DARK)
	_disc(p,Vector3(0,.93,0),Vector3(.13,.01,.13),RUST)
	for side in [-1,1]:
		_box(p,Vector3(side*.73,1.03,0),Vector3(.29,.44,.28),DARK)
		_add(p,"disc",Vector3(side*.73,1.02,.15),Vector3(.21,.02,.21),GOLD,false,Vector3(PI/2,0,0))

func _soft_shadow() -> PlaneMesh:
	# Baked radial opacity avoids per-object shadow maps on low-end devices.
	var opacity := Gradient.new()
	opacity.offsets = PackedFloat32Array([0,.52,1])
	opacity.colors = PackedColorArray([Color(0,0,0,.54), Color(0,0,0,.29),Color(0,0,0,0)])
	var texture := GradientTexture2D.new()
	texture.gradient = opacity
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(1,.5)
	texture.width = 64
	texture.height = 64
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = texture
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = mat
	return plane
