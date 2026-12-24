extends SceneTree

const Avatar = preload("res://actor/local_avatar.gd")
const Person = preload("res://actor/person.gd")
const Imported = preload("res://actor/imported_model.gd")

func _bone_point(rig: Skeleton3D, label: String) -> Vector3:
	var index := rig.find_bone("mixamorig_" + label)
	assert(index >= 0)
	return rig.global_transform * rig.get_bone_global_pose(index).origin

# Independent CPU skin evaluation of the actual imported mesh. Check contact
# heights at the hip region, where the seated character meets the cushion.
var _pose: Array[Transform3D] = []
func _seated_vertices(imported: Node3D, rig: Skeleton3D) -> Vector2:
	var hip := rig.global_transform * _pose[rig.find_bone("mixamorig_Hips")].origin
	var ground := INF
	var cushion := INF
	for node in imported.find_children("*", "MeshInstance3D", true, false):
		var body := node as MeshInstance3D
		if not body.visible or not body.skin:
			continue
		for surface in body.mesh.get_surface_count():
			var arrays := body.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var stride := bones.size() / verts.size()
			for i in verts.size():
				var vertex := Vector3.ZERO
				for j in stride:
					var k := stride * i + j
					if weights[k] <= 0.00001:
						continue
					var bind := bones[k]
					var index := body.skin.get_bind_bone(bind)
					if index < 0:
						index = rig.find_bone(body.skin.get_bind_name(bind))
					assert(index >= 0)
					vertex += (_pose[index] * body.skin.get_bind_pose(bind) * verts[i]) * weights[k]
				vertex = rig.global_transform * vertex
				ground = minf(ground, vertex.y)
				if absf(vertex.x - hip.x) < 0.22 and vertex.z >= hip.z - 0.06 and vertex.z <= hip.z + 0.19 and absf(vertex.y - hip.y) < 0.3:
					cushion = minf(cushion, vertex.y)
	return Vector2(ground, cushion)

func _initialize() -> void:
	call_deferred("_check")

# Test-only fixture, not a production asset. A deliberately tiny scene exercises
# rig validation, semantic animation resolution, normalization and fallback.
func _fixture(roles: Array) -> PackedScene:
	var scene_root := Node3D.new()
	var rig := Skeleton3D.new()
	rig.name = "Skeleton3D"
	scene_root.add_child(rig)
	rig.owner = scene_root
	for bone in 11:
		rig.add_bone("Joint%d" % bone)
		if bone:
			rig.set_bone_parent(bone, bone - 1)
			rig.set_bone_rest(bone, Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)))
	# A source rig with +X forward (not the conventional +Z) must still face
	# the player's -Z direction after import normalization.
	for side: String in ["Left", "Right"]:
		var foot := rig.add_bone("mixamorig_" + side + "Foot")
		rig.set_bone_parent(foot, 0)
		rig.set_bone_rest(foot, Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0.1 if side == "Left" else -0.1)))
		var toe := rig.add_bone("mixamorig_" + side + "ToeBase")
		rig.set_bone_parent(toe, foot)
		rig.set_bone_rest(toe, Transform3D(Basis.IDENTITY, Vector3(0.15, -0.03, 0)))
	var mesh := MeshInstance3D.new()
	mesh.name = "Body"
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.2, 0.0, 0.0), Vector3(0.2, 0.0, 0.0), Vector3(0, 2.0, 0.1)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1])
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array([0,0,0,0, 0,0,0,0, 0,0,0,0])
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array([1,0,0,0, 1,0,0,0, 1,0,0,0])
	var model := ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.mesh = model
	mesh.skeleton = NodePath("../Skeleton3D")
	mesh.skin = rig.create_skin_from_rest_transforms()
	scene_root.add_child(mesh)
	mesh.owner = scene_root
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	scene_root.add_child(player)
	player.owner = scene_root
	var library := AnimationLibrary.new()
	for role: String in roles:
		var clip := Animation.new()
		clip.length = 1.0
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("Skeleton3D:Joint0"))
		clip.rotation_track_insert_key(track, 0.0, Quaternion.IDENTITY)
		clip.rotation_track_insert_key(track, 0.5, Quaternion(Vector3.RIGHT, 0.3))
		clip.rotation_track_insert_key(track, 1.0, Quaternion.IDENTITY)
		library.add_animation(role, clip)
	player.add_animation_library("motions", library)
	var packed := PackedScene.new()
	packed.pack(scene_root)
	scene_root.free()
	return packed

func _check() -> void:
	var invalid := Imported.new()
	if invalid.prepare_scene(_fixture(["idle", "walk"])):
		invalid.free()
		return _fail("A model without a run clip was accepted.")
	invalid.free()
	var driver := Imported.new()
	if not driver.prepare_scene(_fixture(["idle", "walking", "run", "wave"])):
		driver.free()
		return _fail("Rigged fixture or animation aliases were rejected.")
	root.add_child(driver)
	var normalized := driver.get_node("NormalizedModel") as Node3D
	if not is_equal_approx(normalized.scale.y, 1.78 / 2.0):
		return _fail("Fixture height normalization failed.")
	if not (normalized.basis * Vector3.RIGHT).normalized().is_equal_approx(Vector3.FORWARD):
		return _fail("Rig toe-facing normalization failed.")
	for pair in [[0.0, "idle"], [2.15, "walk"], [4.65, "run"]]:
		if not driver.drive(pair[0], "") or driver.active_role() != pair[1]:
			return _fail("Invalid imported locomotion state.")
	if not driver.drive(0.0, "wave") or driver.active_role() != "wave":
		return _fail("Wave clip didn't activate.")
	if driver.drive(0.0, "dance") or driver.drive(2.15, "wave"):
		return _fail("Unsupported or moving emote didn't request explicit fallback.")
	driver.suspend()
	if driver.visible or not driver.active_role().is_empty():
		return _fail("Suspended model remained active.")
	driver.free()

	var actor := Avatar.new()
	root.add_child(actor)
	if actor.set_model("../../arbitrary") or actor.set_model("street") or actor.get_model() != "":
		return _fail("Unknown model was accepted.")
	var count := 0
	for id: String in Avatar.MODELS:
		actor.person = Person.DEFAULT[id]
		if not actor.set_model(id) or actor.get_model() != id:
			return _fail("Installed asset failed rig/animation validation: " + id)
		count += 1
		var imported := actor.get_node("ImportedAvatar")
		var normalized_actual := imported.get_node("NormalizedModel") as Node3D
		var expected_transform := normalized_actual.transform
		var players := imported.find_children("*", "AnimationPlayer", true, false)
		var rigs := imported.find_children("*", "Skeleton3D", true, false)
		if players.is_empty() or rigs.is_empty():
			return _fail("Imported rig or player missing: " + id)
		var imported_player := players[0] as AnimationPlayer
		var imported_rig := rigs[0] as Skeleton3D
		var idle_hip := 0.0
		for values in [[0.0, "", "idle"], [1.75, "", "walk"], [4.65, "", "run"], [0.0, "wave", "wave"], [0.0, "dance", "dance"], [0.0, "sit", "sit"]]:
			if not String(values[1]).is_empty() and not actor._imported.has_action(values[1]):
				return _fail("Current authored asset requires the six production clips; missing " + values[2] + " in " + id)
			actor.animate(values[0], values[1], 1.0 / 60)
			if not imported.visible or imported.active_role() != values[2]:
				return _fail("Wrong model selected for " + values[2] + " in " + id)
			var wave_min := INF
			var wave_max := -INF
			for frame in (138 if values[2] == "wave" else 120 if values[2] == "sit" else 30):
				imported_player.advance(1.0 / 60)
				imported_rig.force_update_all_bone_transforms()
				for bone in imported_rig.get_bone_count():
					if not imported_rig.get_bone_global_pose(bone).is_finite():
						return _fail("Non-finite imported bone transform in " + values[2] + " for " + id)
				if not normalized_actual.transform.is_equal_approx(expected_transform):
					return _fail("Animation moved the normalization wrapper.")
				if values[2] in ["walk", "run", "wave", "sit"]:
					# Measured from hip to neck: nobody may fold over again.
					var trunk := _bone_point(imported_rig, "Neck")-_bone_point(imported_rig, "Hips")
					if frame >= 15 and rad_to_deg(Vector2(trunk.x,trunk.z).length()/trunk.y) > 32.0:
						return _fail("Body folds forward in " + values[2] + " for " + id)
				if values[2] == "wave" and frame >= 15:
					if absf(_bone_point(imported_rig, "Hips").y - idle_hip) > 0.075:
						return _fail("Wave incorrectly changed to a seated pose.")
					var hand := _bone_point(imported_rig, "RightHand").y-_bone_point(imported_rig, "RightArm").y
					wave_min = minf(wave_min, hand)
					wave_max = maxf(wave_max, hand)
			if values[2] == "idle":
				idle_hip = _bone_point(imported_rig, "Hips").y
			if values[2] == "wave" and (wave_max < 0.12 or wave_max - wave_min < 0.2):
				return _fail("Authored hand wave not visible inside gameplay duration.")
			if values[2] == "sit":
				# The current Cloud sofa uses 0.469m central cushion contact,
				# 0.060m gameplay seat origin. Bounds accommodate slight soft
				# furnishing overlap and shoe-floor clearance, not floating.
				for outfit: String in ["","o_nadia" if id == "female" else "o_kai","o_celeste" if id == "female" else "o_marcus"]:
					actor.set_person(Person.DEFAULT[id].merged({"outfit":outfit},true))
					var body_rig: Skeleton3D = actor.skeleton()
					for frame in 30:
						actor.animate(0.0, "sit", 1.0/30)
						actor._imported._player.advance(1.0/30)
						await process_frame
					# After the build has moved the joints to those of this person.
					body_rig.skeleton_updated.connect(func():
						_pose.clear()
						for bone in body_rig.get_bone_count():
							_pose.append(body_rig.get_bone_global_pose(bone)), CONNECT_ONE_SHOT)
					actor.animate(0.0, "sit", 1.0/30)
					await process_frame
					var contact := _seated_vertices(imported, body_rig) + Vector2.ONE * 0.060
					print(id, outfit, " seated ground/cushion height: ", contact)
					if contact.x < -0.045 or contact.x > 0.08 or not is_finite(contact.y) or absf(contact.y - 0.469) > 0.065:
						return _fail("Sofa contact height/foot clearance out of bounds: %s %s %s" % [id, outfit, contact])
	actor.free()
	if OS.get_environment("AFTERHOURS_REQUIRE_STUDIO") == "1" and count != Avatar.MODELS.size():
		return _fail("Release requires both bodies.")
	print("Imported avatar validation passed; real installed assets tested: ", count)
	quit()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
