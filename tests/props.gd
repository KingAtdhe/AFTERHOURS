extends SceneTree
## Every prop and wearable must load and stay inside the phone budget; wearables sit
## where they belong on every head they are offered for.
const Wearables = preload("res://actor/accessories.gd")
const PROPS := ["cafe_chair","cafe_table","dj_console","mannequin","palm","shrub","sunglasses","cap","backpack",
	"beanie","bucket_hat","round_glasses",
	"coffee_machine","bar_counter","food_cart","scooter","fountain","arcade_machine",
	"bed_platform","armchair","loveseat","bookshelf","record_console","paradise","vanity","dining_chair",
	"sun_lounger","motor_boat","terrace_sofa","back_bar","clothes_rail","parasol","bar_stool","club_speaker","fire_pit","lounge_table","lantern","rattan_lamp",
	"beach_rocks","surfboard","beach_towel","sail_boat","grass_planter","luma_desk","cocktail_bar","beach_bar"]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for id: String in PROPS:
		var scene := (load("res://assets/props/%s.glb"%id) as PackedScene).instantiate()
		var meshes := scene.find_children("*","MeshInstance3D",true,false)
		if meshes.size() != 1 or meshes[0].mesh.get_surface_count() != 1:
			return _fail(id+" must be one mesh with one material")
		var triangles: int = meshes[0].mesh.get_faces().size()/3
		if triangles > 6500:
			return _fail("%s has %d triangles"%[id,triangles])
		var mat := meshes[0].mesh.surface_get_material(0) as StandardMaterial3D
		if not mat or not mat.albedo_texture or not mat.normal_texture:
			return _fail(id+" lost its textures")
		scene.free()
	var actor := preload("res://actor/local_avatar.gd").new()
	root.add_child(actor)
	var Looks := load("res://actor/looks.gd")
	var Wear := load("res://actor/whole_wear.gd")
	var count := 0
	for id: String in Looks.ITEMS:
		actor.person = Looks.person(id)
		for slot: String in Wearables.SLOTS:
			for item: String in Wearables.SLOTS[slot].slice(1):
				actor.worn = {slot:item}
				actor.set_model(Looks.ITEMS[id].model)
				var held := actor.find_children("Worn_*","BoneAttachment3D",true,false)
				if held.size() != (1 if Wear.fits(item,id.substr(2)) else 0):
					return _fail("%s on %s: %d attached"%[item,id,held.size()])
				if held.is_empty():
					continue
				count += 1
				actor.animate(0,"",.016)
				await process_frame
				var box := (held[0].get_child(0) as Node3D).global_transform*_box(held[0].get_child(0))
				var y := box.get_center().y
				var spot: Array = {"eyes":[1.52,1.72],"ears":[1.46,1.68],"head":[1.62,1.86],"back":[1.0,1.4]}[slot]
				if y < spot[0] or y > spot[1] or absf(box.get_center().x-held[0].global_position.x) > .08: # beside the bone it hangs on, the body may lean
					return _fail("%s sits at %s on %s"%[item,box.get_center(),id])
				# The hair is inside the hat.
				if slot == "head":
					var mesh: Mesh = actor.find_children("Whole","MeshInstance3D",true,false)[0].mesh
					if mesh.get_aabb().end.y > load("res://assets/people/whole/%s.res"%id.substr(2)).get_aabb().end.y+.002 or not mesh.has_meta("face"):
						return _fail("%s does not press the hair of %s"%[item,id])
	if count < 100:
		return _fail("Only %d things fit somebody"%count)
	print("%d wearables on %d people"%[count,Looks.ITEMS.size()])
	if Wearables.sanitize({"eyes":"cap","head":7,"back":"../x"}) != Wearables.EMPTY:
		return _fail("Invalid wearables were accepted")
	print("Props and wearables passed")
	quit()

func _box(prop: Node3D) -> AABB:
	var item: MeshInstance3D = prop if prop is MeshInstance3D else prop.find_children("*","MeshInstance3D",true,false)[0]
	return item.get_aabb()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
