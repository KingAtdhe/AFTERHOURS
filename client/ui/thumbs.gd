extends Node
## Small pictures of people and of things they wear, rendered once and kept. One is drawn
## at a time in a private world; `ready_for` is sent when its picture is done.
signal ready_for(key: String)

const Outfits := preload("res://actor/outfits.gd")
const Legs := preload("res://actor/whole_legs.gd")
const Accessories := preload("res://actor/accessories.gd")
const Looks := preload("res://actor/looks.gd")
const SIZE := 224
const KEEP := 220
static var _done := {}
## What the camera sees of a person 1.78 m tall: middle height and visible height.
const FRAMES := {"face":[1.625,.40], "hair":[1.60,.52], "head":[1.64,.56], "people":[1.42,.86], "outfit":[.92,1.90], "body":[.92,1.96], "back":[1.24,1.0]}

var _queue: Array[Dictionary] = []
var _busy := false
var _view := SubViewport.new()
var _camera := Camera3D.new()
var _stand := Node3D.new()
var _suns: Array[DirectionalLight3D] = []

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

## What to ask for to see anything one can buy: an outfit on `person` if it fits them.
static func request_for(id: String, model: String, person: Dictionary) -> Dictionary:
	if Looks.ITEMS.has(id):
		return {"kind":"person","model":Looks.ITEMS[id].model,"person":Looks.person(id),"frame":"people"}
	if Outfits.ITEMS.has(id) and Outfits.ITEMS[id].slot == "legs":
		var sex: String = Outfits.ITEMS[id]["for"][0]
		var over: Dictionary = person.duplicate() if model == sex and not person.is_empty() and Legs.fits(id,person.face,person.outfit) else preload("res://actor/person.gd").DEFAULT[sex].merged({"outfit":Legs.SHOWN[sex]},true)
		return {"kind":"person","model":sex,"person":over.merged({"legs":id,"bottom":"","shoes":""},true),"frame":"outfit"}
	if Outfits.ITEMS.has(id):
		var who: String = Outfits.ITEMS[id]["for"][0]
		var on: Dictionary = person.duplicate() if Outfits.fits(id,model,person.get("face","")) and not person.is_empty() else preload("res://actor/person.gd").DEFAULT[who].duplicate()
		on.legs = ""
		on.outfit = id if id.substr(2) != String(on.face).substr(2) else ""
		for part: String in Looks.CLOTHES: # as it is sold
			on[part] = ""
		return {"kind":"person","model":who,"person":on,"frame":"outfit"}
	return {"kind":"prop","id":id}

static func key_for(request: Dictionary) -> String:
	return "prop:"+request.id if request.kind == "prop" else "%s:%s:%s:%s"%[request.model,request.frame,JSON.stringify(request.person),JSON.stringify(request.get("worn",{}))]

## The finished picture, or null: then it is on its way.
func picture(key: String, request: Dictionary) -> Texture2D:
	if _done.has(key):
		return _done[key]
	if DisplayServer.get_name() != "headless" and request and not _queue.any(func(other): return other.key == key):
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
			if _done.size() > KEEP:
				_done.clear()
			_done[job.key] = ImageTexture.create_from_image(image)
			ready_for.emit(job.key)
	for old in _stand.get_children():
		old.free()
	_busy = false

func _show(job: Dictionary) -> void:
	for old in _stand.get_children():
		_stand.remove_child(old)
		old.free()
	for i in _suns.size(): # skin needs softer light than things
		_suns[i].light_energy = [1.05,.45][i]*(.62 if job.kind == "person" else 1.0)
	if job.kind == "prop":
		_stand.add_child((load("res://assets/props/%s.glb"%job.id) as PackedScene).instantiate())
		_stand.rotation = Vector3(.30,-.55,0)
		_frame(1.12)
		return
	var actor: Node3D = load("res://actor/local_avatar.gd").new()
	_stand.add_child(actor)
	_stand.rotation = Vector3(0,PI-(.35 if job.frame in ["face","hair","head"] else PI+.45 if job.frame == "back" else .22),0)
	actor.person = job.person
	actor.worn = Accessories.sanitize(job.get("worn"))
	actor.set_model(job.model)
	for i in 4:
		actor.animate(0,"",.1)
	actor._imported._player.advance(1.0)
	var tall: float = actor._imported.scale.y
	_camera.size = FRAMES[job.frame][1]
	_camera.position = Vector3(0,FRAMES[job.frame][0]*tall,3)

func _frame(room: float) -> void:
	var box := AABB()
	var first := true
	for item: MeshInstance3D in _stand.find_children("*","MeshInstance3D",true,false):
		var part: AABB = _stand.global_transform*(_stand.global_transform.affine_inverse()*item.global_transform)*item.get_aabb()
		box = part if first else box.merge(part)
		first = false
	_camera.size = maxf(box.size.x,box.size.y)*room
	_camera.position = box.get_center()+Vector3(0,0,3)
