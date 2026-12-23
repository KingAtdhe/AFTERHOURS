extends Node
## Small pictures of the real wearables, rendered once and kept. One item is drawn
## at a time in a private world; `ready_for` is sent when its picture is done.
signal ready_for(key: String)

const Garments := preload("res://actor/garments.gd")
const Accessories := preload("res://actor/accessories.gd")
const SIZE := 224
static var _done := {}

var _queue: Array[Dictionary] = []
var _busy := false
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _stand := Node3D.new()
var _suns: Array[DirectionalLight3D] = []

## Where a tattoo is seen from.
const TURNED := {"ink_vines":-1.6,"ink_bands":-1.65,"ink_moons":-1.65,"ink_waves":1.6,"ink_fern":3.75,"ink_sun":1.6}
func _ready() -> void:
	_view.size = Vector2i(SIZE,SIZE)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color(0,0,0,0)
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("e9ecf6")
	air.ambient_light_energy = .85
	world.environment = air
	_view.add_child(world)
	for light in [[Vector3(-38,-32,0),1.05],[Vector3(-12,120,0),.45]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = light[0]
		sun.light_energy = light[1]
		_suns.append(sun)
		_view.add_child(sun)
	_view.add_child(_stand)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)

## The finished picture, or null: then it is on its way.
func picture(key: String, request: Dictionary) -> Texture2D:
	if _done.has(key):
		return _done[key]
	if DisplayServer.get_name() != "headless" and not _queue.any(func(other): return other.key == key):
		request.key = key
		_queue.append(request)
		_work()
	return null

func forget() -> void:
	_queue.clear()

func _work() -> void:
	if _busy:
		return
	_busy = true
	while not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		_show(job)
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		# A dressed character needs a few frames to reach its pose.
		await RenderingServer.frame_post_draw
		if not is_inside_tree():
			return
		var image := _view.get_texture().get_image()
		if image:
			image.generate_mipmaps()
			_done[job.key] = ImageTexture.create_from_image(image)
			ready_for.emit(job.key)
	for old in _stand.get_children():
		old.free()
	_busy = false

func _show(job: Dictionary) -> void:
	for old in _stand.get_children():
		_stand.remove_child(old)
		old.free()
	for i in _suns.size(): # skin needs softer light than cloth
		_suns[i].light_energy = [1.05,.45][i]*(.62 if job.kind == "person" else 1.0)
	match String(job.kind):
		"garment":
			var scene := (load("res://assets/garments/%s_%s.glb"%[job.model,job.id]) as PackedScene).instantiate()
			var source := scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
			_still(source.mesh,Garments.dyed(job.id,source.mesh.surface_get_material(0),job.color))
			scene.free()
			if Garments.ITEMS[job.id].slot == "shoes":
				_stand.rotation = Vector3(.35,-PI/2-.75,0)
			_frame(1.04)
		"prop":
			var prop := (load("res://assets/props/%s.glb"%job.id) as PackedScene).instantiate() as Node3D
			_stand.add_child(prop)
			_stand.rotation = Vector3(.30,-.55,0)
			_frame(1.12)
		"hair","top","bottom","shoes":
			var body := (load("res://assets/avatars/%s-avatar-mobile.glb"%job.model) as PackedScene).instantiate()
			var source := body.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
			var tint: Material = Garments._hair(job.model,source.mesh.surface_get_material(0),job.get("color",""))
			_still(source.mesh,tint)
			body.free()
			var tall := source_height(job.model)
			if job.kind == "hair":
				_stand.rotation.y = -PI/2-.55
				_aim(tall*.905,tall*.27)
			elif job.kind == "shoes":
				_stand.rotation.y = -PI/2-.6
				_aim(tall*.06,tall*.34)
			else:
				_aim(tall*(.70 if job.kind == "top" else .28),tall*(.46 if job.kind == "top" else .62))
		"person":
			# Somebody made in the creator, or the plain body under the clothes.
			var actor: Node3D = load("res://actor/local_avatar.gd").new()
			_stand.add_child(actor)
			_stand.rotation = Vector3(0,PI-(TURNED.get(job.frame,.35 if job.frame in ["face","hair"] else .25)),0)
			actor.person = job.person
			actor.clothes = job.get("clothes",{})
			actor.set_model(job.model)
			for i in 4:
				actor.animate(0,"",.1)
			if actor._imported:
				actor._imported._player.advance(1.0)
			var tall: float = actor._imported.scale.y if actor._imported else 1.0
			if not actor.person.is_empty() and actor.Person.BUILD.has(job.model): # the build is lower, not the head
				tall /= actor.Person.BUILD[job.model].size
			var view: Array = {"face":[1.60,.37],"hair":[1.555,.58],"body":[.92,1.96],"figure":[1.10,1.36],"top":[1.22,.95],"bottom":[.55,1.15],"shoes":[.12,.60],
				"ink_vines":[1.20,.85],"ink_bands":[1.05,.50],"ink_moons":[1.05,.50],"ink_waves":[1.28,.50],"ink_fern":[.36,.62],"ink_sun":[1.05,.50]}[job.frame]
			_aim(view[0]*tall,view[1])
		"look":
			var actor: Node3D = load("res://actor/local_avatar.gd").new()
			_stand.add_child(actor)
			_stand.rotation = Vector3(0,PI-.25,0)
			actor.dress({})
			actor.person = job.get("person",{})
			actor.set_model(job.look.model)
			actor.wear(job.look.worn)
			actor.dress_studio(job.look.clothes,job.look.dyes)
			for i in 12:
				actor.animate(0,"",.1)
			if actor._imported:
				actor._imported._player.advance(1.0)
			_aim(.92,1.96)

static func source_height(model: String) -> float:
	return .979 if model == "female" else .929

## A skinned mesh in its modelled pose, turned to face the camera.
func _still(mesh: Mesh, material: Material) -> void:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	_stand.add_child(item)
	_stand.rotation = Vector3(0,-PI/2,0)

func _frame(room: float) -> void:
	var box := AABB()
	var first := true
	for item: MeshInstance3D in _stand.find_children("*","MeshInstance3D",true,false):
		var part: AABB = _stand.global_transform*(_stand.global_transform.affine_inverse()*item.global_transform)*item.get_aabb()
		box = part if first else box.merge(part)
		first = false
	_camera.size = maxf(box.size.x,box.size.y)*room
	_camera.position = box.get_center()+Vector3(0,0,3)

func _aim(height: float, size: float) -> void:
	_camera.size = size
	_camera.position = Vector3(0,height,3)
