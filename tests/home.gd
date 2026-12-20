extends SceneTree
## godot --headless --path client -s ../tests/home.gd
var failed := false

func _initialize() -> void:
	call_deferred("_exercise")

func _check(ok:bool, reason:String) -> void:
	if not ok:
		failed = true
		push_error(reason)

func _exercise() -> void:
	var home = load("res://world/home.gd").new()
	root.add_child(home)
	await process_frame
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
