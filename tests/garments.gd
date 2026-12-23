extends SceneTree
## Clothes must share the character's skeleton, hide what they cover, come off
## again without a trace, and survive a save.
const Garments = preload("res://actor/garments.gd")
const Profile = preload("res://profile.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var actor := preload("res://actor/local_avatar.gd").new()
	root.add_child(actor)
	actor.dress({})
	for model: String in ["female","male"]:
		if not await _wardrobe(actor,model):
			return
	actor.set_model("female")
	var full: int = _body(actor).get_meta("whole").get_faces().size()/3
	# Changing clothes under a bag and a hat must still find the whole body.
	actor.wear({})
	actor.dress_studio({"top":"blazer","bottom":"cargo_trousers"})
	var plain: int = _body(actor).mesh.get_faces().size()
	actor.dress_studio({"top":"hoodie"})
	actor.wear({"back":"crossbody_bag","head":"beanie"})
	actor.dress_studio({"top":"blazer","bottom":"cargo_trousers"})
	actor.wear({})
	if _body(actor).mesh.get_faces().size() != plain:
		return _fail("Clothes changed under a bag or hat keep the old body")
	actor.dress_studio({"top":"biker_jacket","bottom":"wide_trousers"})
	actor.set_model("male")
	for cloth: MeshInstance3D in _garments(actor):
		if not cloth.mesh.resource_path.contains("male_") and cloth.skeleton != _body(actor).skeleton:
			return _fail("The man was given the woman's clothes")
	if _garments(actor).size() != 2:
		return _fail("The outfit did not follow to the man")
	actor.set_model("female")
	if _garments(actor).size() != 2:
		return _fail("The outfit was lost after switching character")
	actor.dress_studio({})
	if not _garments(actor).is_empty() or _body(actor).mesh.get_faces().size()/3 != full:
		return _fail("The original outfit did not come back")
	if Garments.sanitize({"top":"wide_trousers","bottom":4}) != Garments.EMPTY:
		return _fail("Invalid clothes were accepted")
	if Garments.sanitize_dyes({"hoodie":"Rust","hair":"Copper","cap":"Rust","long_coat":"Rust","blazer":7,3:"Black"}) != {"hoodie":"Rust","hair":"Copper"}:
		return _fail("Invalid colours were accepted")
	var saved := Profile.new()
	saved.clothes.top = "biker_jacket"
	saved.dyes = {"biker_jacket":"Cognac","hair":"Teal"}
	saved.looks = [Profile.clean_look({"model":"male","clothes":{"top":"blazer"},"worn":{"wrist":"watch"},"dyes":{"blazer":"Black"}})]
	if not saved.save():
		return _fail("Could not save")
	var again := Profile.new()
	again.restore()
	for path in [Profile.FILE,Profile.FILE+".old"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if again.dyes != saved.dyes or again.looks != saved.looks:
		return _fail("Colours or outfits were not saved")
	if not Profile.clean_look({"model":"../x"}).is_empty() or not Profile.clean_look("x").is_empty():
		return _fail("An invalid outfit was accepted")
	if again.clothes != saved.clothes:
		return _fail("Clothes were not saved")
	if not _fair_levels() or not await _hands_outside():
		return
	print("Garments passed")
	quit()

## A dearer piece never opens before a cheaper one.
func _fair_levels() -> bool:
	var Balance := preload("res://game/balance.gd")
	var all := []
	for list: Dictionary in [Garments.ITEMS,preload("res://actor/accessories.gd").ITEMS]:
		for id: String in list:
			all.append([int(list[id].price),Balance.lock(list[id]),id])
	all.sort()
	for i in range(1,all.size()):
		if all[i][1] < all[i-1][1] and all[i][0] > all[i-1][0]:
			_fail("%s costs more than %s but opens earlier"%[all[i][2],all[i-1][2]])
			return false
	return true

## A hand beside the hip moves out of the way of a coat, and only then.
func _hands_outside() -> bool:
	var actor := preload("res://actor/local_avatar.gd").new()
	root.add_child(actor)
	actor.set_model("female")
	var far := []
	for top: String in ["","long_coat"]:
		actor.dress_studio({"top":top})
		var rig: Skeleton3D = actor._imported.find_children("*","Skeleton3D",true,false)[0]
		if rig.find_children("ArmRoom*","SkeletonModifier3D",false,false).size() != int(top != ""):
			_fail("The arms do not follow the clothes")
			return false
		actor.animate(0,"laugh",0)
		var player: AnimationPlayer = actor._imported._player
		player.play(actor._imported._clips.laugh,0.0)
		player.seek(1.4,true)
		player.pause()
		var hold := BoneAttachment3D.new()
		rig.add_child(hold)
		hold.bone_name = "mixamorig_RightHandMiddle1"
		for i in 3:
			await process_frame
		far.append(actor.to_local(hold.global_position))
		hold.free()
	if (far[0] as Vector3).distance_to(far[1]) < .02 or (far[0] as Vector3).distance_to(far[1]) > .16:
		_fail("The hand on the belly stays inside the coat: %s"%[far])
		return false
	actor.free()
	return true

## Every garment on one character: right skeleton, sensible cover, bare hands,
## working colours, a seated shape where there should be one, and all pairs.
func _wardrobe(actor: Node3D, model: String) -> bool:
	if not actor.set_model(model):
		_fail("Missing character "+model)
		return false
	actor.dress_studio({},{})
	var body := _body(actor)
	var whole := body.mesh
	var full: int = whole.get_faces().size()/3
	var hands := _arms(whole,.40)
	for id: String in Garments.ITEMS:
		var item: Dictionary = Garments.ITEMS[id]
		if model not in item["for"] or item.has("person"): # those are in tests/person.gd
			continue
		actor.dress_studio({item.slot:id})
		var on: Array = _garments(actor)
		if on.size() != 1 or on[0].skeleton != body.skeleton or on[0].skin.get_bind_count() == 0:
			_fail(id+" is not on the character's skeleton")
			return false
		var hidden: int = full-body.mesh.get_faces().size()/3
		if hidden < (900 if item.slot == "shoes" else 2000) or hidden > full*.85:
			_fail("%s hides %d of %d body triangles on %s"%[id,hidden,full,model])
			return false
		if _arms(body.mesh,.40) != hands:
			_fail(id+" cuts into the hands of "+model)
			return false
		if item.slot == "shoes":
			# Nothing of the modelled-in white trainers may be left in view.
			if _heights(body.mesh).filter(func(y): return y < .03).size() > 2:
				_fail(id+" shows the old shoes of "+model)
				return false
		if item.slot == "bottom" and _arms(body.mesh,.21) != _arms(whole,.21):
			_fail(id+" cuts into the arms of "+model)
			return false
		var cloth: Mesh = on[0].mesh
		var triangles: int = cloth.get_faces().size()/3
		if triangles > 8000 or cloth.get_surface_count() != 1:
			_fail("%s has %d triangles in %d parts"%[id,triangles,cloth.get_surface_count()])
			return false
		# Nothing may stick out like a needle after fitting.
		var box := cloth.get_aabb()
		if box.position.y < -.01 or box.end.y > .90 or absf(box.position.z) > .46 or box.size.x > .30:
			_fail("%s reaches outside %s: %s"%[id,model,box])
			return false
		if item.slot == "bottom" or id in ["long_coat","trench_coat"]:
			if cloth.get_blend_shape_count() != 1:
				_fail(id+" has no seated shape")
				return false
			for i in 40:
				actor.animate(0,"sit",.02)
			if on[0].get_blend_shape_value(0) < .99:
				_fail(id+" does not settle when sitting")
				return false
			for i in 40:
				actor.animate(0,"",.02)
			if on[0].get_blend_shape_value(0) > .01:
				_fail(id+" stays seated")
				return false
		var colors: Dictionary = item.colors
		if colors.size() < 3 or colors.size() > 7 or on[0].material_override != null:
			_fail(id+" needs its original and three to five other colours")
			return false
		for color: String in colors:
			actor.dress_studio({item.slot:id},{id:color})
			var dye := _garments(actor)[0].material_override as ShaderMaterial
			if not dye or dye.get_shader_parameter("albedo") == null or dye.get_shader_parameter("dye") != Garments._rgb(colors[color]):
				_fail("%s in %s has no working colour"%[id,color])
				return false
		actor.dress_studio({item.slot:id},{})
	for top: String in Garments.choices("top",model):
		for bottom: String in Garments.choices("bottom",model):
			actor.dress_studio({"top":top,"bottom":bottom})
			var worn := _garments(actor)
			if worn.size() != int(top != "")+int(bottom != ""):
				_fail("%s with %s is incomplete"%[top,bottom])
				return false
			for cloth: MeshInstance3D in worn:
				if String(cloth.get_meta("garment")) == bottom and cloth.mesh.get_blend_shape_count() != 1:
					_fail(bottom+" lost its seated shape under "+top)
					return false
	for tint: String in Garments.HAIR:
		actor.dress_studio({},{"hair":tint})
		if not body.material_override is ShaderMaterial or body.material_override.get_shader_parameter("region") == null:
			_fail("Hair colour %s does not work on %s"%[tint,model])
			return false
	actor.dress_studio({},{})
	if body.material_override != null or body.mesh != whole:
		_fail("The original look did not come back")
		return false
	return true

func _heights(mesh: Mesh) -> Array:
	var points := mesh.get_faces()
	var result := []
	for i in range(0,points.size(),3):
		result.append((points[i].y+points[i+1].y+points[i+2].y)/3.0)
	return result

func _arms(mesh: Mesh, from := .18) -> int:
	var points := mesh.get_faces()
	var count := 0
	for i in range(0,points.size(),3):
		if absf(((points[i]+points[i+1]+points[i+2])/3.0).z) > from:
			count += 1
	return count

func _body(actor: Node3D) -> MeshInstance3D:
	for item: MeshInstance3D in actor._imported.find_children("*","MeshInstance3D",true,false):
		if item.skin and not item.has_meta("garment") and not item.has_meta("strap"):
			return item
	return null

func _garments(actor: Node3D) -> Array:
	return actor._imported.find_children("*","MeshInstance3D",true,false).filter(func(item): return item.has_meta("garment"))

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
