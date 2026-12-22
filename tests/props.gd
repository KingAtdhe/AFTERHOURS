extends SceneTree
## Every wearable must load, fit all four characters and stay inside the phone budget.
const Wearables = preload("res://actor/accessories.gd")
const PROPS := ["cafe_chair","cafe_table","dj_console","mannequin","palm","shrub","sunglasses","cap","headphones","backpack",
	"beanie","bucket_hat","shield_sunglasses","crossbody_bag","round_glasses","watch","necklace",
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
	actor.dress({})
	for model: String in ["female","male","street",""]:
		if not actor.set_model(model):
			return _fail("Could not select "+model)
		for slot: String in Wearables.SLOTS:
			for item: String in Wearables.SLOTS[slot]:
				actor.wear({slot:item})
				var held := actor.find_children("Worn_*","BoneAttachment3D",true,false)
				if held.size() != (0 if item.is_empty() else 1):
					return _fail("%s on %s: %d attached"%[item,model,held.size()])
				if held:
					actor.animate(0,"",.016)
					held[0].get_parent().force_update_all_bone_transforms()
					var y: float = held[0].get_child(0).global_position.y
					if held[0].has_meta("rest"):
						var band := held[0].get_parent().get_node_or_null("Strap") as MeshInstance3D
						if not band or band.mesh.get_faces().size() < 300 or band.mesh.get_aabb().size.length() < .2 or not band.skin:
							return _fail("The strap does not go round "+model)
					if y < (.6 if slot == "wrist" else .8) or y > 1.8:
						return _fail("%s sits at %.2f m on %s"%[item,y,model])
		# Hair under a hat is left out, and comes back when the hat comes off.
		actor.wear({})
		var before := _faces(actor)
		actor.wear({"head":"beanie"})
		var under := _faces(actor)
		if under >= before or under < before*.6:
			return _fail("%s keeps %d of %d triangles under a beanie"%[model,under,before])
		actor.wear({"head":"headphones"})
		if _faces(actor) != before:
			return _fail("The hair did not come back on "+model)
	# A necklace is left off under a closed top and shows with an open one.
	actor.set_model("female")
	actor.wear({"neck":"necklace"})
	for pair in [["turtleneck",0],["blazer",1],["",1]]:
		actor.dress_studio({"top":pair[0]})
		if actor.find_children("Worn_necklace","BoneAttachment3D",true,false).size() != pair[1]:
			return _fail("Necklace is wrong with %s"%[pair[0]])
	actor.dress_studio({})
	# The bodies kept out of sight must not bend the strap of the one in view.
	actor.set_model("")
	actor.wear({"back":"crossbody_bag"})
	if (actor._rig.get_node("Strap") as MeshInstance3D).mesh.get_aabb().size.y < .42:
		return _fail("The strap ends below the shoulder")
	if Wearables.sanitize({"eyes":"cap","head":7,"back":"../x"}) != Wearables.EMPTY:
		return _fail("Invalid wearables were accepted")
	print("Props and wearables passed")
	quit()

func _faces(actor: Node3D) -> int:
	var count := 0
	for item: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
		if item.skin and item.is_visible_in_tree() and not item.has_meta("garment") and not item.has_meta("strap"):
			count += item.mesh.get_faces().size()/3
	return count

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
