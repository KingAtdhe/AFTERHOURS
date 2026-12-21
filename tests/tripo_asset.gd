extends SceneTree
## Import a decoded GLB through the engine to verify actual Godot compatibility.
## Usage: godot --headless --path client -s ../tests/tripo_asset.gd -- PATH [--rig] [--animation] [--mobile-textures]

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		printerr("TRIPO ASSET FAIL: missing GLB path")
		quit(1)
		return
	var path := args[0]
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		printerr("TRIPO ASSET FAIL: Godot GLTF import rejected the file")
		quit(1)
		return
	var scene := doc.generate_scene(state)
	if scene == null:
		printerr("TRIPO ASSET FAIL: no imported scene")
		quit(1)
		return
	root.add_child(scene)
	var numbers := {"meshes": 0, "triangles": 0, "weighted": 0, "skeletons": 0, "bones": 0, "animations": 0, "textured": 0}
	_walk(scene, numbers)
	var valid: bool = numbers.meshes > 0 and numbers.triangles > 0
	if "--rig" in args:
		valid = valid and numbers.weighted > 0 and numbers.bones > 0
	if "--animation" in args:
		valid = valid and numbers.animations > 0
	if "--mobile-textures" in args:
		valid = valid and _test_mobile_textures(ProjectSettings.localize_path(path))
	print("TRIPO ASSET ", "PASS " if valid else "FAIL ", JSON.stringify(numbers))
	scene.free()
	quit(0 if valid else 1)

func _test_mobile_textures(path: String) -> bool:
	# This checks the imported runtime scene (not the directly decoded GLB),
	# its material bindings, and the same ETC2 caches selected for Android.
	var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
	if not packed:
		return false
	var instance := packed.instantiate()
	root.add_child(instance)
	var valid := true
	var checked := 0
	var bytes := 0
	var seen := {}
	for child in instance.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		for i in mesh.mesh.get_surface_count():
			var material := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if not material:
				valid = false
				continue
			for pair in [[material.albedo_texture, false], [material.normal_texture, true], [material.roughness_texture, false], [material.metallic_texture, false]]:
				var texture := pair[0] as Texture2D
				if not texture:
					valid = false
					continue
				var recipe := ConfigFile.new()
				if recipe.load(texture.resource_path + ".import") != OK:
					valid = false
					continue
				var cache: String = recipe.get_value("remap", "path.etc2", "")
				var etc2 := ResourceLoader.load(cache, "CompressedTexture2D") as CompressedTexture2D if not cache.is_empty() else null
				var ok: bool = recipe.get_value("params", "compress/mode", -1) == 2 and recipe.get_value("params", "compress/normal_map", -1) == (1 if pair[1] else 2) and recipe.get_value("params", "mipmaps/generate", false) and etc2 != null
				if etc2:
					ok = ok and etc2.get_width() == texture.get_width() and etc2.get_height() == texture.get_height() and max(etc2.get_width(), etc2.get_height()) <= 2048
				if ok and not seen.has(cache):
					var data := FileAccess.open(cache, FileAccess.READ)
					if not data:
						valid = false
					else:
						bytes += data.get_length()
						seen[cache] = true
				valid = valid and ok
				checked += 1
	instance.free()
	print("TRIPO MOBILE TEXTURES ", "PASS " if valid and checked > 0 else "FAIL ", "maps=", checked, " unique=", seen.size(), " etc2_bytes=", bytes)
	return valid and checked > 0

func _walk(node: Node, numbers: Dictionary) -> void:
	if node is MeshInstance3D and node.mesh:
		numbers.meshes += 1
		if node.skin != null:
			numbers.weighted += 1
		for i in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(i)
			if arrays[Mesh.ARRAY_VERTEX] != null:
				var indices: Variant = arrays[Mesh.ARRAY_INDEX]
				@warning_ignore("integer_division")
				numbers.triangles += int(indices.size() if indices != null and not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size()) / 3
			var material: Material = node.mesh.surface_get_material(i)
			if material is StandardMaterial3D and material.albedo_texture != null:
				numbers.textured += 1
	if node is Skeleton3D:
		numbers.skeletons += 1
		numbers.bones += node.get_bone_count()
	if node is AnimationPlayer:
		for clip in node.get_animation_list():
			if clip != "RESET" and node.get_animation(clip).length > 0:
				numbers.animations += 1
	for child in node.get_children():
		_walk(child, numbers)
