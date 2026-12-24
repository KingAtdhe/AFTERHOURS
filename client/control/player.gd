extends CharacterBody3D

## Third-person controller. The parent presents the avatar using facing and velocity.
const WALK := 1.75
const RUN := 4.65
const MIN_BOOM := 1.5
const MAX_BOOM := 7.0
const ACCELERATION := 12.0
const BRAKING := 18.0
const ORBIT_RESPONSE := 20.0

class Stick extends Control:
	const RADIUS := 74.0
	var axis := Vector2.ZERO

	func _draw() -> void:
		var center := size / 2.0
		draw_circle(center, RADIUS, Color(0.04, 0.045, 0.105, 0.36))
		draw_arc(center, RADIUS, 0, TAU, 64, Color(1, 1, 1, 0.4), 2.0, true)
		for i in range(4):
			var direction := Vector2.UP.rotated(i * PI / 2)
			draw_line(center + direction * 55, center + direction * 64, Color(1, 1, 1, 0.6), 3, true)
		var thumb := center + axis * 49
		draw_circle(thumb, 25, Color(1, 0.96, 0.94, 0.82), true, -1, true)
		draw_circle(thumb, 16, Color(1.0, 0.62, 0.55, 0.7), false, 2, true)

	func offset(point: Vector2) -> Vector2:
		return point - global_position - size / 2.0

	func move(point: Vector2) -> void:
		axis = (offset(point) / RADIUS).limit_length()
		queue_redraw()

	func reset() -> void:
		axis = Vector2.ZERO
		queue_redraw()

var camera := Camera3D.new()
var facing := 0.0
var _stick := Stick.new()
var _boom := SpringArm3D.new()
var _finger := -1
var _orbit := {}
var _mouse_drag := false
var _distance := 3.95
var _orbit_yaw := 0.0
var _orbit_pitch := -0.19
## Hand in hand (game/together.gd): slower, with wider turns.
var limit := INF
var turning := 16.0
## Less than 1 on skates: slow to start, slow to stop (world/village.gd).
var grip := 1.0
var active := false:
	set(value):
		active = value
		if is_node_ready():
			_sync_mode()

func _ready() -> void:
	var collider := CollisionShape3D.new()
	var hull := CapsuleShape3D.new()
	hull.radius = 0.32
	hull.height = 1.78
	collider.shape = hull
	collider.position.y = hull.height * 0.5
	add_child(collider)
	floor_snap_length = 0.22

	_boom.position.y = 1.17
	_boom.rotation.x = -0.19
	_boom.spring_length = _distance
	_boom.margin = 0.12
	_boom.add_excluded_object(get_rid())
	add_child(_boom)
	camera.fov = 49
	camera.near = 0.07
	_boom.add_child(camera)

	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_stick)
	_stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_stick.size = Vector2.ONE * Stick.RADIUS * 2
	_stick.offset_left = 54
	_stick.offset_right = 54 + Stick.RADIUS * 2
	_stick.offset_top = -44 - Stick.RADIUS * 2
	_stick.offset_bottom = -44
	_sync_mode()

func _sync_mode() -> void:
	_stick.visible = active
	if active:
		camera.make_current()
	else:
		velocity = Vector3.ZERO
		_release_all()
		if camera.is_current():
			camera.clear_current(false)

func _release_all() -> void:
	_finger = -1
	_orbit.clear()
	_mouse_drag = false
	_stick.reset()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_release_all()

# Start gestures only on free space. Track captured fingers even across HUD controls.
func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch and event.pressed:
		if _finger == -1 and _stick.offset(event.position).length() < Stick.RADIUS * 1.48:
			_finger = event.index
			_stick.move(event.position)
		elif _orbit.size() < 2:
			_orbit[event.index] = event.position
		else:
			return
	elif event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		match event.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				_mouse_drag = true
			MOUSE_BUTTON_WHEEL_UP:
				_zoom(-0.45)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(0.45)
			_:
				return
	else:
		return
	get_viewport().set_input_as_handled()

func _input(event: InputEvent) -> void:
	if not active:
		return
	# A finger that lands cannot still be holding something. Android may report two
	# landings in a row; the leftover would swallow the next lift, and with it the first
	# button pressed after walking.
	if event is InputEventScreenTouch and event.pressed:
		if _finger == event.index:
			_finger = -1
			_stick.reset()
		_orbit.erase(event.index)
		return
	if event is InputEventScreenTouch and not event.pressed:
		if _finger == event.index:
			_finger = -1
			_stick.reset()
		elif _orbit.has(event.index):
			_orbit.erase(event.index)
		else:
			return
	elif event is InputEventScreenDrag:
		if _finger == event.index:
			_stick.move(event.position)
		elif _orbit.has(event.index):
			var last: Vector2 = _orbit[event.index]
			if _orbit.size() == 1:
				_turn(event.position - last)
			else:
				var keys := _orbit.keys()
				var other: Vector2 = _orbit[keys[1] if keys[0] == event.index else keys[0]]
				_zoom((last.distance_to(other) - event.position.distance_to(other)) * 0.012)
			_orbit[event.index] = event.position
		else:
			return
	elif event is InputEventMouseButton and not event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and event.device != InputEvent.DEVICE_ID_EMULATION:
		_mouse_drag = false
		return
	elif event is InputEventMouseMotion and _mouse_drag and event.device != InputEvent.DEVICE_ID_EMULATION:
		_turn(event.relative)
	else:
		return
	get_viewport().set_input_as_handled()

func _turn(offset: Vector2) -> void:
	_orbit_yaw = wrapf(_orbit_yaw - offset.x * 0.005, -PI, PI)
	_orbit_pitch = clampf(_orbit_pitch - offset.y * 0.004, -1.05, 0.21)

func _zoom(change: float) -> void:
	_distance = clampf(_distance + change, MIN_BOOM, MAX_BOOM)

func _physics_process(delta: float) -> void:
	if not active:
		return
	var orbit_weight := 1.0 - exp(-ORBIT_RESPONSE * delta)
	_boom.rotation.y = lerp_angle(_boom.rotation.y, _orbit_yaw, orbit_weight)
	_boom.rotation.x = lerpf(_boom.rotation.x, _orbit_pitch, orbit_weight)
	_boom.spring_length = lerpf(_boom.spring_length, _distance, 1 - exp(-15 * delta))
	# Lift the focus toward the upper chest during a close orbit.
	var close := 1.0 - smoothstep(MIN_BOOM, 2.85, _boom.spring_length)
	_boom.position.y = lerpf(1.17, 1.44, close)
	var motion := _stick.axis
	var speed := lerpf(WALK, RUN, smoothstep(0.73, 1.0, motion.length()))
	if motion.length() < 0.12:
		motion = Vector2.ZERO
	else:
		motion = motion.normalized() * minf(1, (motion.length() - 0.12) / 0.54)
	var focus := get_viewport().gui_get_focus_owner()
	if not (focus is LineEdit or focus is TextEdit):
		var keys := Vector2(
			int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
		)
		if keys != Vector2.ZERO:
			motion = keys.normalized()
			speed = RUN if Input.is_key_pressed(KEY_SHIFT) else WALK
	var target := Vector3(motion.x, 0, motion.y).rotated(Vector3.UP, _boom.rotation.y) * minf(speed, limit)
	if motion != Vector2.ZERO:
		facing = lerp_angle(facing, atan2(-target.x, -target.z), 1 - exp(-turning * delta))
	var rate := (BRAKING if motion == Vector2.ZERO else ACCELERATION)*grip
	var planar := Vector3(velocity.x, 0, velocity.z).move_toward(target, rate * delta)
	velocity = Vector3(planar.x, 0 if is_on_floor() else maxf(-30, velocity.y - 16 * delta), planar.z)
	move_and_slide()