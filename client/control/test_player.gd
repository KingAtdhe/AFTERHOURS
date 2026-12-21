## Run with godot --headless --path client --fixed-fps 60 --script control/test_player.gd
extends SceneTree

var player := preload("player.gd").new()

func _initialize() -> void:
	call_deferred("_exercise")

func _touch(index: int, point: Vector2, down := true) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	root.push_input(event, true)

func _drag(index: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	root.push_input(event, true)

func _exercise() -> void:
	root.size = Vector2i(1280, 720)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	shape.position.y = -0.5
	ground.add_child(shape)
	root.add_child(ground)
	root.add_child(player)
	player.active = true
	await physics_frame
	var center := player._stick.global_position + player._stick.size / 2
	if not player.camera.current or not player._stick.visible:
		return _fail("Activation failed")
	_touch(0, center)
	_drag(0, center + Vector2.UP * 74)
	for frame in 30:
		await physics_frame
	if player.position.z >= -1.2 or not player.is_on_floor():
		return _fail("Expected forward travel on floor")
	_touch(1, Vector2(500, 200))
	_drag(1, Vector2(550, 250))
	for frame in 20: # The orbit eases toward the finger.
		await physics_frame
	if player._boom.rotation.y >= -0.2:
		return _fail("Simultaneous orbit failed")
	_touch(2, Vector2(700, 200))
	_drag(2, Vector2(800, 200))
	if player._distance >= 3:
		return _fail("Pinch did not shorten boom")
	_touch(0, center, false)
	if player._stick.axis != Vector2.ZERO:
		return _fail("Stick did not release")
	player.active = false
	if player.camera.current or player._stick.visible or player.velocity != Vector3.ZERO:
		return _fail("Deactivation failed")
	print("PASS controller")
	quit()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
