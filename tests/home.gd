extends SceneTree
## godot --headless --path client -s ../tests/home.gd
var failed := false
const SofaVisual = preload("res://world/sofa_visual.gd")

func _initialize() -> void:
	call_deferred("_exercise")

func _check(ok:bool, reason:String) -> void:
	if not ok:
		failed = true
		push_error(reason)

func _exercise() -> void:
	_check_fitted_asset()
	var home = load("res://world/home.gd").new()
	root.add_child(home)
	await process_frame
	var sofa: Node3D = home.get_node("Cloud sofa")
	if FileAccess.file_exists(home.SOFA_ASSET) or ResourceLoader.exists(home.SOFA_ASSET,"PackedScene"):
		_check(ResourceLoader.exists(home.SOFA_ASSET,"PackedScene"),"Run the Godot editor import for the existing sofa GLB")
		_check(sofa.has_node("ImportedSofa"),"The optimized sofa should load and fit the home")
		if sofa.has_node("ImportedSofa"):
			_check_mobile_material(sofa.get_node("ImportedSofa"))
	else:
		_check(not sofa.has_node("ImportedSofa"),"Use procedural fallback when optimized GLB is missing")
	var collider: CollisionShape3D = sofa.find_children("*","CollisionShape3D",false,false)[0]
	_check((collider.shape as BoxShape3D).size == SofaVisual.FIT_SIZE,"Sofa collider must not change with visual")
	var initial = home.save_layout()
	home.begin_edit()
	_check(home.load_layout(JSON.parse_string(JSON.stringify(initial))), "Layout JSON round trip")
	_check(home.move_item(1,0) and home.rotate_item(), "Move and rotate")
	var working = home.save_layout()
	for i in 4:
		var seat: Transform3D = home.seat_transform()
		var camera: Transform3D = home.seat_camera()
		_check((camera.origin-seat.origin).dot(-seat.basis.z) > 0, "Seat camera must face sitter")
		_check(home.rotate_item(), "Full sofa turn")
	_check(not home.move_item(0,1), "Table collision")
	_check(home.save_layout() == working, "Invalid placement must not mutate layout")
	for bad in [[0,8,2], [-10,2,1], [11,3,0], [1,1,1.25], [0,0,"0"], ["x"], null]:
		var data = initial.duplicate(true)
		data[0] = bad
		_check(not home.load_layout(data), "Unsafe layout accepted " + str(bad))
	_check(home.load_layout(initial), "Restoring initial layout")
	var names := {}
	for i in initial.size():
		names[home.next_item()] = true
	_check(names.size() == initial.size(), "All pieces must be selectable")
	home.end_edit()
	print("Home checks ", "failed" if failed else "passed")
	quit(1 if failed else 0)

func _mesh_fixture(parent:Node3D, size:Vector3, center:Vector3) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.position = center
	parent.add_child(node)
	node.owner = parent

func _check_mobile_material(visual:Node3D) -> void:
	var meshes := visual.find_children("*","MeshInstance3D",true,false)
	_check(not meshes.is_empty(),"Imported sofa must have actual geometry")
	if meshes.is_empty():
		return
	var mat := (meshes[0] as MeshInstance3D).mesh.surface_get_material(0) as StandardMaterial3D
	_check(mat != null,"Imported sofa material must expose its maps")
	if not mat:
		return
	for tex in [mat.albedo_texture,mat.normal_texture,mat.roughness_texture,mat.metallic_texture]:
		_check(tex is CompressedTexture2D,"Sofa map must be an imported texture")
		if not tex is CompressedTexture2D:
			continue
		var config := ConfigFile.new()
		if config.load(tex.resource_path+".import") != OK:
			_check(false,"Missing texture import configuration")
			continue
		var mobile_path: String = config.get_value("remap","path.etc2","")
		_check(config.get_value("params","compress/mode",0) == 2 and FileAccess.file_exists(mobile_path),"Sofa must have an ETC2 mobile import")
		if FileAccess.file_exists(mobile_path):
			var mobile := ResourceLoader.load(mobile_path) as CompressedTexture2D
			_check(mobile != null and mobile.get_width() <= 2048 and mobile.get_height() <= 2048,"Sofa mobile map must load within 2K size budget")

func _check_fitted_asset() -> void:
	# Synthetic test scene, not a distributed game asset. Give it off-origin,
	# wrong yaw and arbitrary units, as an exported GLB might have.
	var source := Node3D.new()
	_mesh_fixture(source,Vector3(3,.44,1),Vector3(0,.22,0))
	_mesh_fixture(source,Vector3(3,.37,.22),Vector3(0,.625,-.39))
	var source_transform := Transform3D(Basis(Vector3.UP,PI/2).scaled_local(Vector3.ONE*.2),Vector3(6,-1.7,-9))
	source.transform = source_transform
	var scene := PackedScene.new()
	_check(scene.pack(source) == OK,"Fixture must pack")
	source.free()
	var fitted := SofaVisual.fit(scene)
	_check(not fitted.is_empty(),"Rotated/off-origin sofa must fit")
	if fitted.is_empty():
		return
	var visual: Node3D = fitted.visual
	var mapping: Transform3D = visual.transform*source_transform
	var back_center := mapping*Vector3(0,.625,-.39)
	var base_center := mapping*Vector3.ZERO
	_check(base_center.length() < .001,"Fitted sofa base must be centered at the origin")
	_check(back_center.z < -.35,"Fitted sofa back must face -Z")
	_check((fitted.size as Vector3).distance_to(SofaVisual.FIT_SIZE) < .001,"Fitted visual respects footprint")
	_check(absf(fitted.seat_height-.44) < .001,"Seat height measured against the actual cushion")
	visual.free()
	var empty := Node3D.new()
	var empty_scene := PackedScene.new()
	empty_scene.pack(empty)
	empty.free()
	_check(SofaVisual.fit(empty_scene).is_empty(),"Invalid empty scene must trigger procedural fallback")
