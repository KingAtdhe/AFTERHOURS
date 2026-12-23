extends Node3D
## The other players in the room: smooth motion from ten updates a second, real
## characters and clothes, name tags and speech bubbles.
##
## Every player has a short buffer of timed samples and is shown DELAY behind the
## server, between two known positions. Steps follow the true speed of that motion.

const Protocol := preload("res://online/protocol.gd")
const Avatar := preload("res://actor/local_avatar.gd")
const DELAY := 220.0          # milliseconds
const HOLD := 260.0           # a longer pause between samples means standing still
const SNAP := 6.0             # metres; further apart is a jump, not a walk
const FULL := 8               # characters animated every frame
const SLOW := 2               # further characters animated SLOW_RATE times a second
const SLOW_RATE := 10.0
const SHADOWS := 4            # the nearest characters that cast one
const SMALL_FULL := 5         # the same in battery mode
const INK := Color("10131d")
const LIME := Color("d5ff61")
const IVORY := Color("fff9eb")

class Person:
	var name := ""
	var look := {}
	var samples: Array = []   # [server ms, position, yaw, action]
	var root := Node3D.new()
	var tag := Label3D.new()
	var ring := MeshInstance3D.new()
	var avatar: Node3D
	var tier := 0             # 0 marker, 1 slow, 2 full
	var speed := 0.0
	var spot := Vector3.ZERO  # where the server's samples put this person now
	var yaw := 0.0
	var action := ""
	var waited := 0.0
	var dressed := false
	var shadow := true
	var wait_files := false
	var held := false         # in an emote for two: game/together.gd moves this person

var people := {}
var small := false
## Bubbles only show while the world is on screen.
var talking := true:
	set(value):
		talking = value
		_overlay.visible = value

var _offset := -INF           # server clock minus local clock, from the quickest message
var _sort_in := 0.0
var _build_in := 0.0
var _files := {}              # path -> Resource kept in memory, or null while loading
var _overlay := CanvasLayer.new()
var _bubbles := {}            # id -> {panel, until}
var _ring := TorusMesh.new()


func _ready() -> void:
	_overlay.layer = 0
	_overlay.set_meta("bleed",true)
	add_child(_overlay)
	_ring.inner_radius = .27
	_ring.outer_radius = .33
	_ring.rings = 24
	_ring.ring_segments = 4
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = LIME
	_ring.material = glow


## Characters every room needs, read in the background as soon as a player joins.
func warm_up() -> void:
	for id: String in ["female", "male"]:
		_request(Protocol.files_of({"model": id, "wear": {"garments": {}, "accessories": {}}}))


func clear() -> void:
	for id: String in people.keys():
		_forget(id)
	for id: String in _bubbles.keys():
		_drop_bubble(id)
	_offset = -INF


func set_people(peers: Dictionary) -> void:
	for id: String in people.keys():
		if not peers.has(id):
			_forget(id)
	for id: String in peers:
		var person: Person = people.get(id)
		if not person:
			person = Person.new()
			people[id] = person
			add_child(person.root)
			person.root.hide()   # until the first position arrives
			person.root.add_child(person.tag)
			person.tag.position.y = 1.98
			person.tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			person.tag.pixel_size = .0042
			person.tag.font_size = 36
			person.tag.outline_size = 12
			person.tag.modulate = IVORY
			person.tag.outline_modulate = INK
			person.ring.mesh = _ring
			person.ring.position.y = .03
			person.root.add_child(person.ring)
			_sort_in = 0.0
		person.name = peers[id].name
		person.tag.text = person.name
		if person.look != peers[id].look:
			person.look = peers[id].look.duplicate(true)
			person.dressed = false
			person.wait_files = true
			_request(Protocol.files_of(person.look))


func _forget(id: String) -> void:
	people[id].root.queue_free()
	people.erase(id)
	_drop_bubble(id)


func take_poses(server_ms: float, list: Dictionary) -> void:
	var measured := server_ms - Time.get_ticks_usec() / 1000.0
	# Follow the quickest message at once, drift slowly when the network got slower.
	_offset = measured if measured > _offset or _offset - measured > 3000.0 else lerpf(_offset, measured, .01)
	for id: String in list:
		var person: Person = people.get(id)
		if not person:
			continue
		var row: Array = list[id]
		var sample := [server_ms - float(row[5]), Vector3(row[0], row[1], row[2]) * .01, float(row[3]) * .01, String(row[4])]
		if person.samples.is_empty():
			person.samples.append(sample)
			person.root.position = sample[1]
			person.root.rotation.y = sample[2]
			person.root.visible = not preload("res://game/stage.gd").blocks(person.root.global_position)
			continue
		var last: Array = person.samples.back()
		if sample[0] <= last[0]:
			sample[0] = last[0] + 1.0
		if sample[0] - last[0] > HOLD:
			# Nothing was sent while this player stood still.
			person.samples.append([sample[0] - 100.0, last[1], last[2], last[3]])
		person.samples.append(sample)
		if person.samples.size() > 40:
			person.samples.pop_front()


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec() / 1000.0 + _offset - DELAY
	for id: String in people:
		var person: Person = people[id]
		if not person.samples.is_empty():
			_move(person, now, delta)
	_sort_in -= delta
	if _sort_in <= 0.0:
		_sort_in = .3
		_choose()
	_build_in -= delta
	if _build_in <= 0.0:
		_build()
	for id: String in people:
		_animate(people[id], delta)
	_place_bubbles()


func _move(person: Person, now: float, delta: float) -> void:
	var samples := person.samples
	while samples.size() > 1 and samples[1][0] <= now:
		samples.pop_front()
	var from: Array = samples[0]
	var speed := 0.0
	var spot: Vector3 = from[1]
	var yaw: float = from[2]
	person.action = from[3]
	if samples.size() > 1 and now > from[0]:
		var to: Array = samples[1]
		var span: float = to[0] - from[0]
		var part := clampf((now - from[0]) / maxf(span, 1.0), 0.0, 1.0)
		var seated: bool = (from[3] == "sit") != (to[3] == "sit")
		if not seated and spot.distance_to(to[1]) < SNAP:
			var step: Vector3 = to[1] - spot
			speed = Vector2(step.x, step.z).length() / maxf(span, 1.0) * 1000.0
			spot = spot.lerp(to[1], part)
			yaw = lerp_angle(yaw, to[2], part)
	if person.held:
		person.speed = 0.0
	else:
		person.root.position = spot
		person.root.rotation.y = yaw
	person.spot = spot
	person.yaw = yaw
	var camera := get_viewport().get_camera_3d()
	person.tag.visible = camera != null and camera.global_position.distance_to(spot) > 2.3 and camera.global_position.distance_to(spot) < 18.0
	# Rounding to centimetres and uneven frames give small steps in speed.
	person.speed = lerpf(person.speed, speed, 1.0 - exp(-12.0 * delta))
	if speed == 0.0 and person.speed < .2:
		person.speed = 0.0


## Give the nearest players a character and leave a name and a ring for the rest.
func _choose() -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else Vector3.ZERO
	var order := people.keys().filter(func(id: String) -> bool: return not people[id].samples.is_empty())
	var distance := {}
	for id: String in order:
		var person: Person = people[id]
		# Someone already shown keeps the place until another is clearly nearer.
		distance[id] = eye.distance_to(person.root.global_position) - (1.5 if person.tier else 0.0)
		if camera and camera.is_position_behind(person.root.global_position):
			distance[id] += 8.0   # those in view come first
	order.sort_custom(func(a: String, b: String) -> bool: return distance[a] < distance[b])
	var full := SMALL_FULL if small else FULL
	var used := 0
	for id: String in order:
		var person: Person = people[id]
		# Street 01 has more than twice the triangles of the others.
		var cost := 2 if person.look.model == "street" else 1
		var tier := 2 if used + cost <= full else 1 if used + cost <= full + SLOW else 0
		used += cost
		_set_tier(person, tier)
		_cast_shadow(person, used <= SHADOWS)
	for path: String in _files.keys():
		if _files[path] and Time.get_ticks_msec() - int(_files[path][1]) > 60000 and _files.size() > 40:
			_files.erase(path)


func _set_tier(person: Person, tier: int) -> void:
	if tier == person.tier:
		return
	person.tier = tier
	if tier == 0:
		if person.avatar:
			person.avatar.queue_free()
			person.avatar = null
		person.dressed = false
		person.ring.show()
	elif person.avatar:
		_pace(person)


## Load threads fill the resource cache; building then takes a few milliseconds,
## and at most one character is built or changed at a time.
func _build() -> void:
	_collect()
	for tier in [2, 1]:
		for id: String in people:
			var person: Person = people[id]
			if person.tier != tier or person.dressed or not _loaded(person):
				continue
			if not person.avatar:
				person.avatar = Avatar.new()
				if person.look.model in ["female", "male"]:
					# These never show the modular body, so do not build one.
					person.avatar._look = [-1]
					person.avatar._rig = Skeleton3D.new()
					person.avatar.add_child(person.avatar._rig)
				person.root.add_child(person.avatar)
			Protocol.apply_look(person.avatar, person.look, true)
			person.dressed = true
			person.ring.hide()
			_cast_shadow(person, person.shadow, true)
			_pace(person)
			_build_in = .12
			return


func _cast_shadow(person: Person, on: bool, again := false) -> void:
	if (person.shadow == on and not again) or not person.avatar:
		return
	person.shadow = on
	for mesh: MeshInstance3D in person.avatar.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pace(person: Person) -> void:
	person.waited = randf() / SLOW_RATE
	var player := _player(person)
	if player:
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if person.tier == 1 else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE


func _player(person: Person) -> AnimationPlayer:
	return person.avatar._imported._player if person.avatar and is_instance_valid(person.avatar._imported) else null


func _animate(person: Person, delta: float) -> void:
	if not person.avatar or not person.dressed or person.held:
		return
	person.waited += delta
	if person.tier == 1 and person.waited < 1.0 / SLOW_RATE:
		return
	var action := person.action if person.speed < .15 else ""
	person.avatar.animate(person.speed, action, person.waited)
	if person.tier == 1:
		var player := _player(person)
		if player:
			player.advance(person.waited)
	person.waited = 0.0


func _request(paths: PackedStringArray) -> void:
	for path in paths:
		if not _files.has(path) and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
			_files[path] = null


func _collect() -> void:
	for path: String in _files.keys():
		if _files[path] == null:
			match ResourceLoader.load_threaded_get_status(path):
				ResourceLoader.THREAD_LOAD_LOADED:
					_files[path] = [ResourceLoader.load_threaded_get(path), Time.get_ticks_msec()]
				ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
					_files.erase(path)


func _loaded(person: Person) -> bool:
	if person.wait_files:
		var paths := Protocol.files_of(person.look)
		_request(paths)
		for path in paths:
			if _files.has(path):
				if _files[path] == null:
					return false
				_files[path][1] = Time.get_ticks_msec()
	return true


## Milliseconds on the server's clock at which the others are being shown.
func now() -> float:
	return Time.get_ticks_usec() / 1000.0 + _offset - DELAY


## The person under a finger, "" when there is none.
func person_at(screen: Vector2, reach := 9.0) -> String:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return ""
	var from := camera.project_ray_origin(screen)
	var to := from + camera.project_ray_normal(screen) * (reach + 8.0)
	var best := ""
	var least := .42
	for id: String in people:
		var at: Vector3 = people[id].root.global_position
		var points := Geometry3D.get_closest_points_between_segments(from, to, at + Vector3.UP * .2, at + Vector3.UP * 1.7)
		if points[0].distance_to(points[1]) < least and camera.global_position.distance_to(at) < reach + 5.0:
			least = points[0].distance_to(points[1])
			best = id
	return best


func nearest(at: Vector3, reach: float) -> String:
	var best := ""
	for id: String in people:
		var gap: float = people[id].root.global_position.distance_to(at)
		if gap < reach and people[id].root.visible:
			reach = gap
			best = id
	return best


## Speech. "" is the player's own bubble; anchor gives its place each frame.
var own_anchor: Node3D

func speak(id: String, message: String) -> void:
	if id and not people.has(id):
		return
	_drop_bubble(id)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(LIME if id.is_empty() else IVORY, .96)
	style.set_corner_radius_all(16)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 7
	style.content_margin_bottom = 8
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = message
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", INK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var width := label.get_theme_default_font().get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	if width > 300:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 300
	panel.add_child(label)
	panel.hide()
	_overlay.add_child(panel)
	_bubbles[id] = {"panel": panel, "until": Time.get_ticks_msec() + 3500 + mini(message.length() * 60, 6000)}


func _drop_bubble(id: String) -> void:
	if _bubbles.has(id):
		_bubbles[id].panel.queue_free()
		_bubbles.erase(id)


func _place_bubbles() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var screen := get_viewport().get_visible_rect().size
	var shown: Array[Rect2] = []
	var order := _bubbles.keys()
	order.sort()   # "" comes first: the own bubble keeps its place, others move up
	for id: String in order:
		var bubble: Dictionary = _bubbles[id]
		var node: Node3D = own_anchor if id.is_empty() else people[id].root if people.has(id) else null
		if not node or Time.get_ticks_msec() > bubble.until:
			_drop_bubble(id)
			continue
		var panel: PanelContainer = bubble.panel
		var head := node.global_position + Vector3.UP * (1.95 if id.is_empty() else 2.16)
		panel.visible = not camera.is_position_behind(head) and camera.global_position.distance_to(head) < 25.0
		if panel.visible:
			var at := camera.unproject_position(head)
			if at.x < -60 or at.x > screen.x + 60:
				panel.hide()   # the speaker is out of view
				continue
			var box := Rect2(Vector2(clampf(at.x - panel.size.x * .5, 8, screen.x - panel.size.x - 8), clampf(at.y - panel.size.y, 8, screen.y - panel.size.y - 8)), panel.size)
			for other in shown:
				if box.intersects(other):
					box.position.y = other.position.y - box.size.y - 6
			panel.position = box.position
			shown.append(box)
