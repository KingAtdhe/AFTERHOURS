extends RefCounted
## Whole people: face, hair and clothes in one piece, made from a picture. They are
## chosen like a face (person.gd FACES, key "whole") and stand on the same skeleton and
## clips as everybody. tools/whole_people.py lays the model out, tools/pack_whole.gd
## packs it; build.gd brings the joints to the places of this body.
const Shape := preload("res://actor/shape.gd")

const SKIRTS := ["amara","selene","priya","celeste"]

static func file(id: String) -> String:
	return "res://assets/people/whole/%s.res"%id

static func has(id: String) -> bool:
	return id != "" and ResourceLoader.exists(file(id))

static func wear(root: Node3D, rig: Skeleton3D, body: MeshInstance3D, id: String) -> void:
	var mesh := load(file(id)) as ArrayMesh
	var key := "whole:"+id
	Shape._data[key] = {"head":PackedFloat32Array([1,0,0,0]), "joints":mesh.get_meta("joints"), "raw":{}, "ways":{}}
	var item := _item(root)
	if not item:
		item = MeshInstance3D.new()
		item.name = "Whole"
		item.set_meta("part","whole")
		body.get_parent().add_child(item)
		item.transform = body.transform
		item.skeleton = body.skeleton
	item.mesh = mesh
	item.set_meta("whole",id)
	var look := ShaderMaterial.new()
	look.shader = preload("res://actor/whole.gdshader")
	look.set_shader_parameter("albedo",load("res://assets/people/whole/%s.jpg"%id))
	look.set_shader_parameter("relief",load("res://assets/people/whole/%s_n.jpg"%id))
	if mesh.has_meta("face"):
		look.set_shader_parameter("shape",mesh.get_meta("face").shape)
		if mesh.get_meta("face").mended:
			look.set_shader_parameter("front",front(id))
	item.material_override = look
	preload("res://actor/build.gd").fit(rig,key)
	for build in rig.find_children("Build*","SkeletonModifier3D",false,false):
		build.knees = id in SKIRTS
	rig.set_meta("joints",key)
	item.skin = Shape._bound(rig,key,body.get_meta("plain"),"")
	rig.remove_meta("shape")
	preload("res://actor/arm_room.gd").fit(rig,item,[mesh]) # hands stay outside the coat and the dress
	for room in rig.find_children("ArmRoom*","SkeletonModifier3D",false,false):
		room.thighs = not id in SKIRTS
	for other: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if other != item and other.skin and other.visible:
			other.visible = false
			other.set_meta("under_whole",true)

## The front picture of the face, made when somebody first sees it move.
static var _fronts := {}
static func front(id: String) -> Texture2D:
	if not _fronts.has(id):
		var picture := Image.new()
		picture.load_webp_from_buffer((load(file(id)) as Mesh).get_meta("face").picture)
		picture.generate_mipmaps()
		_fronts[id] = ImageTexture.create_from_image(picture)
	return _fronts[id]

static func take_off(root: Node3D) -> void:
	var item := _item(root)
	if not item:
		return
	item.get_parent().remove_child(item)
	item.free()
	for other: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if other.has_meta("under_whole"):
			other.visible = true
			other.remove_meta("under_whole")

static func _item(root: Node3D) -> MeshInstance3D:
	for item: MeshInstance3D in root.find_children("Whole*","MeshInstance3D",true,false):
		return item
	return null
