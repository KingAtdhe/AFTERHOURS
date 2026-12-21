extends Node3D
## Optional high-resolution-derived runtime avatar. Imported clips are in-place;
## locomotion and network position are controlled by the parent, never by clips.

const PATHS := {
	"female": "res://assets/avatars/female-avatar-mobile.glb",
	"male": "res://assets/avatars/male-avatar-mobile.glb",
}
const REQUIRED := ["idle", "walk", "run"]
const ALIASES := {
	"idle": ["idle", "standing_idle", "stand_idle", "idle_animation"],
	"walk": ["walk", "walking", "walk_forward", "walking_forward"],
	"run": ["run", "running", "run_forward", "running_forward", "jog"],
	"wave": ["wave", "waving", "greet", "greeting", "greet_01", "wave_01", "wave_goodbye", "wave_goodbye_01"],
	"dance": ["dance", "dancing", "dance_01"],
	"sit": ["sit", "sitting", "sit_down", "seated"],
}
const TARGET_HEIGHT := 1.78
const CROSSFADE := 0.18
# Measurements from the two actual seated skin poses at gameplay scale. Lower
# the female/male pelvis respectively to approach the apartment cushion while
# preserving clearance at the shoes. These are visual, not player translations.
const SEAT_ADJUST := {"female": -0.07, "male": -0.04}
const WAVE_START := 2.35
const WAVE_LENGTH := 2.30
var _model: Node3D
var _player: AnimationPlayer
var _clips: Dictionary = {}
var _role := ""
var _asset_id := ""

## Only fixed, packaged resource IDs are accepted; no path supplied by a profile
## or multiplayer peer is ever loaded. prepare_scene is separate for unit tests.
func prepare(id: String) -> bool:
	if not PATHS.has(id) or not ResourceLoader.exists(PATHS[id], "PackedScene"):
		return false
	var scene := ResourceLoader.load(PATHS[id], "PackedScene", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
	_asset_id = id
	return prepare_scene(scene)

func prepare_scene(scene: PackedScene) -> bool:
	if not scene or is_instance_valid(_model):
		return false
	var instance := scene.instantiate()
	if not instance is Node3D:
		instance.free()
		return false
	_model = instance
	if not _has_skinned_mesh(_model):
		_discard()
		return false
	# Require authored skeleton animation for basic locomotion. A static A/T pose
	# isn't an acceptable substitution for a playable actor.
	for candidate in _model.find_children("*", "AnimationPlayer", true, false):
		var player := candidate as AnimationPlayer
		var clips := _resolve_clips(player)
		if clips.has_all(REQUIRED):
			_player = player
			_clips = clips
			break
	if not _player:
		_discard()
		return false
	var boxes: Array[AABB] = []
	_collect_bounds(_model, Transform3D.IDENTITY, boxes)
	if boxes.is_empty():
		_discard()
		return false
	var box := boxes[0]
	for i in range(1, boxes.size()):
		box = box.merge(boxes[i])
	if not box.position.is_finite() or not box.size.is_finite() or box.size.y <= 0.001:
		_discard()
		return false
	# Derive facing from the rig's toe direction rather than assuming that a
	# provider exports +Z forward. Preserve skin transforms and align the feet
	# to the actor floor and the existing controller/camera height.
	var factor := TARGET_HEIGHT / box.size.y
	var floor_center := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var basis := Basis(Vector3.UP, _facing_yaw()).scaled(Vector3.ONE * factor)
	var normalized := Node3D.new()
	normalized.name = "NormalizedModel"
	normalized.transform = Transform3D(basis, -(basis * floor_center))
	add_child(normalized)
	normalized.add_child(_model)
	if SEAT_ADJUST.has(_asset_id):
		_prepare_runtime_clips(factor)
	# Resource-scoped animation policy: essential locomotion/dance cycle, wave
	# and sit are one-shot and retain their final pose until the action changes.
	for role: String in _clips:
		var clip := _player.get_animation(_clips[role])
		clip.loop_mode = Animation.LOOP_NONE if role in ["wave", "sit"] else Animation.LOOP_LINEAR
	_player.stop()
	return true

func _bone_label(path: NodePath) -> String:
	if path.get_subname_count() == 0:
		return ""
	return String(path.get_subname(0)).to_lower().replace("_", "").replace(".", "").replace("-", "").replace(":", "")

func _lower_body(path: NodePath) -> bool:
	var bone := _bone_label(path)
	if bone.ends_with("hips") or bone.ends_with("pelvis"):
		return true
	for side: String in ["left", "right"]:
		for joint: String in ["upleg", "leg", "foot", "toebase", "toeend", "toebaseend"]:
			if bone.ends_with(side + joint):
				return true
	return false

func _sample(clip: Animation, track: int, elapsed: float) -> Variant:
	match clip.track_get_type(track):
		Animation.TYPE_POSITION_3D:
			return clip.position_track_interpolate(track, elapsed)
		Animation.TYPE_ROTATION_3D:
			return clip.rotation_track_interpolate(track, elapsed)
		Animation.TYPE_SCALE_3D:
			return clip.scale_track_interpolate(track, elapsed)
	return null

func _clear_keys(clip: Animation, track: int) -> void:
	for key in range(clip.track_get_key_count(track) - 1, -1, -1):
		clip.track_remove_key(track, key)

## The selected provider wave is a 6.64s seated gesture. Its useful hand
## movement is at 2.35–4.65s, while the actual game wave lasts 2.3s. Compose
## that authored upper-body excerpt against the idle standing legs and hips,
## rather than incorrectly sitting down or hiding the new avatar when waving.
## All changes live in instance-local duplicate animations, not the source GLB.
func _standing_wave() -> Animation:
	var source := _player.get_animation(_clips["wave"])
	var idle := _player.get_animation(_clips["idle"])
	var end := WAVE_START + WAVE_LENGTH
	if source.length < end:
		return null
	var result := source.duplicate(true) as Animation
	var locked_hips := false
	for track in result.get_track_count():
		var path := source.track_get_path(track)
		var type := source.track_get_type(track)
		var baseline: Variant = _sample(source, track, WAVE_START)
		if baseline == null:
			return null
		var times: Array[float] = [0.0]
		var values: Array = []
		if _lower_body(path):
			var other := idle.find_track(path, type)
			if other < 0 or idle.track_get_key_count(other) == 0:
				return null
			var planted: Variant = _sample(idle, other, 0.0)
			values.append(planted)
			times.append(WAVE_LENGTH)
			values.append(planted)
			if _bone_label(path).ends_with("hips") and type == Animation.TYPE_POSITION_3D:
				locked_hips = true
		else:
			values.append(baseline)
			for key in source.track_get_key_count(track):
				var time := source.track_get_key_time(track, key)
				if time > WAVE_START and time < end:
					times.append(time - WAVE_START)
					values.append(source.track_get_key_value(track, key))
			times.append(WAVE_LENGTH)
			values.append(_sample(source, track, end))
		_clear_keys(result, track)
		for key in times.size():
			result.track_insert_key(track, times[key], values[key])
	result.length = WAVE_LENGTH
	return result if locked_hips else null

func _fit_seated_clip(factor: float) -> Animation:
	var result := _player.get_animation(_clips["sit"]).duplicate(true) as Animation
	for track in result.get_track_count():
		if result.track_get_type(track) != Animation.TYPE_POSITION_3D or not _bone_label(result.track_get_path(track)).ends_with("hips"):
			continue
		for key in result.track_get_key_count(track):
			var position: Vector3 = result.track_get_key_value(track, key)
			position.y += float(SEAT_ADJUST[_asset_id]) / factor
			result.track_set_key_value(track, key, position)
		return result
	return null

func _prepare_runtime_clips(factor: float) -> void:
	var library := AnimationLibrary.new()
	if _clips.has("wave"):
		var standing := _standing_wave()
		if standing:
			library.add_animation("wave", standing)
			_clips["wave"] = &"afterhours_runtime/wave"
		else:
			_clips.erase("wave")
	if _clips.has("sit"):
		var seated := _fit_seated_clip(factor)
		if seated:
			library.add_animation("sit", seated)
			_clips["sit"] = &"afterhours_runtime/sit"
		else:
			_clips.erase("sit")
	if library.get_animation_list().size() > 0:
		_player.add_animation_library(&"afterhours_runtime", library)

func _discard() -> void:
	_model.free()
	_model = null
	_player = null
	_clips.clear()

func _has_skinned_mesh(root: Node3D) -> bool:
	for item in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := item as MeshInstance3D
		if not mesh.mesh or not mesh.skin or mesh.skin.get_bind_count() < 1:
			continue
		var skeleton := mesh.get_node_or_null(mesh.skeleton) as Skeleton3D
		if skeleton and skeleton.get_bone_count() >= 10:
			return true
	return false

func _resolve_clips(player: AnimationPlayer) -> Dictionary:
	var resolved := {}
	for name: StringName in player.get_animation_list():
		var label := String(name).get_slice("/", String(name).get_slice_count("/") - 1).to_lower().replace("-", "_").replace(" ", "_")
		# Tripo/Blender exports can suffix duplicate resource names with .001
		# (Godot may use _001). Preserve semantic suffixes like dance_01.
		for separator: String in [".", "_"]:
			var end := label.rfind(separator)
			if end >= 0:
				var suffix := label.substr(end + 1)
				if suffix.length() == 3 and suffix.is_valid_int():
					label = label.substr(0, end)
		var animation := player.get_animation(name)
		if not animation or animation.length <= 0.0:
			continue
		for role: String in ALIASES:
			if label == role or (not resolved.has(role) and label in ALIASES[role]):
				if _has_bone_tracks(player, animation, role in ["walk", "run"]):
					resolved[role] = name
	return resolved

func _has_bone_tracks(player: AnimationPlayer, animation: Animation, require_motion: bool) -> bool:
	var root := player.get_node_or_null(player.root_node)
	if not root:
		return false
	# Imported glTF bone tracks use path "Skeleton3D:BoneName".
	for track in animation.get_track_count():
		if animation.track_get_key_count(track) == 0:
			continue
		var path := animation.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var names := String(path.get_concatenated_names())
		var target := root if names.is_empty() else root.get_node_or_null(NodePath(names))
		if not target is Skeleton3D or target.find_bone(path.get_subname(0)) < 0:
			continue
		if not require_motion:
			return true
		# Walk/run must move a bone, not just carry a static bind pose. Check
		# intermediate keys too because valid looping clips end at their start.
		var first: Variant = animation.track_get_key_value(track, 0)
		for key in range(1, animation.track_get_key_count(track)):
			if animation.track_get_key_value(track, key) != first:
				return true
	return false

func _relative_to_model(node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current:
		if current is Node3D:
			result = current.transform * result
		if current == _model:
			break
		current = current.get_parent()
	return result

func _bone_with_suffix(rig: Skeleton3D, suffixes: Array) -> int:
	for bone in rig.get_bone_count():
		var label := rig.get_bone_name(bone).to_lower().replace("_", "").replace(".", "").replace("-", "").replace(":", "")
		for suffix: String in suffixes:
			if label.ends_with(suffix):
				return bone
	return -1

func _facing_yaw() -> float:
	for child in _model.find_children("*", "Skeleton3D", true, false):
		var rig := child as Skeleton3D
		var skeleton_to_model := _relative_to_model(rig)
		var forward := Vector3.ZERO
		for side: String in ["left", "right"]:
			var short := side.left(1)
			var foot := _bone_with_suffix(rig, [side + "foot", "foot" + short])
			var toe := _bone_with_suffix(rig, [side + "toebase", side + "toe", "toebase" + short, "toe" + short])
			if foot < 0 or toe < 0:
				continue
			var offset := rig.get_bone_global_rest(toe).origin - rig.get_bone_global_rest(foot).origin
			var direction := skeleton_to_model.basis * offset
			direction.y = 0.0
			if direction.length_squared() > 0.0000001:
				forward += direction.normalized()
		if forward.length_squared() > 0.15:
			return atan2(forward.x, -forward.z)
	# Conventional glTF +Z facing when no standard foot/toe names exist.
	return PI

func _collect_bounds(node: Node, parent_transform: Transform3D, boxes: Array[AABB]) -> void:
	var local := parent_transform
	if node is Node3D:
		local *= node.transform
	if node is MeshInstance3D and node.mesh:
		boxes.append(local * node.get_aabb())
	for child in node.get_children():
		_collect_bounds(child, local, boxes)

func has_action(action: String) -> bool:
	return _clips.has(action)

func active_role() -> String:
	return _role

## Returns false for an unsupported emote (the caller may display the existing
## procedural actor instead, preserving the functioning action).
func drive(speed: float, action: String) -> bool:
	if not _player:
		return false
	var moving := speed > 0.15 # Same threshold that ends an emote in main.gd.
	var role := "idle"
	if moving:
		# No upper-body overlay is authored yet. Don't slide a stationary wave
		# through the world; the procedural rig supports a moving wave.
		if action == "wave":
			return false
		role = "run" if speed >= 3.3 else "walk"
	elif action in ["wave", "dance", "sit"]:
		role = action
	if not _clips.has(role):
		return false
	show()
	var playback := 1.0
	if role == "walk":
		playback = clampf(speed / 2.15, 0.5, 1.5)
	elif role == "run":
		playback = clampf(speed / 4.65, 0.65, 1.4)
	# Use an actual AnimationPlayer blend when switching clips; don't restart
	# an ongoing or completed one-shot clip on every process frame.
	if _role != role:
		_player.play(_clips[role], CROSSFADE)
		_player.advance(0.0)
		_role = role
	_player.speed_scale = playback
	return true

func suspend() -> void:
	if _player and not _role.is_empty():
		_player.stop(true)
	_role = ""
	hide()
