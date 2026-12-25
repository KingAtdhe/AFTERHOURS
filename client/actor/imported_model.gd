extends Node3D
## Optional high-resolution-derived runtime avatar. Imported clips are in-place;
## locomotion and network position are controlled by the parent, never by clips.

const PATHS := {
	"female": "res://assets/people/female.glb",
	"male": "res://assets/people/male.glb",
}
const Person := preload("res://actor/person.gd")
const REQUIRED := ["idle", "walk", "run"]
const ALIASES := {
	"idle": ["idle", "standing_idle", "stand_idle", "idle_animation"],
	"walk": ["walk", "walking", "walk_forward", "walking_forward"],
	"run": ["run", "running", "run_forward", "running_forward", "jog"],
	"wave": ["wave", "waving", "greet", "greeting", "greet_01", "wave_01", "wave_goodbye", "wave_goodbye_01"],
	"dance": ["dance", "dancing", "dance_01"],
	"sit": ["sit", "sitting", "sit_down", "seated"],
}
const Emotes := preload("res://actor/emotes.gd")
const Duets := preload("res://actor/duets.gd")
const TARGET_HEIGHT := 1.78
const CROSSFADE := 0.22
## Longer where the feet stay or the whole body changes: into a dance, out of a walk.
const SOFT := 0.34
const SEAT_FADE := 0.35
const SIT_DOWN := 0.65 # build.gd bends the body and sets the feet meanwhile
# Measurements from the two actual seated skin poses at gameplay scale. Lower
# the female/male pelvis respectively to approach the apartment cushion while
# preserving clearance at the shoes (build.gd CHAIR lifts the feet of the women again). These are visual, not player translations.
const SEAT_ADJUST := {"female": -0.115, "male": -0.04}
# Ground speed of each clip's planted foot at normal playback (metres per second,
# measured on both characters). Playback follows it, so the feet do not slide.
const WALK_PACE := 1.35
const STYLE_PACE := 1.19 # of the other ways to walk (emotes.gd STYLES)
const SLOW_PACE := {"walk_tired":1.03}
const STEP := {"female":1.0, "male":.968} # his step in the clips, in metres, against hers
const RUN_PACE := 3.72
# Both clips hold two full strides. This is where a run stride lies in a walk stride.
const RUN_PHASE := 0.0
var _model: Node3D
var _player: AnimationPlayer
var _clips: Dictionary = {}
var _role := ""
var _asset_id := ""
var _phone: BoneAttachment3D # only there while it is held
var _factor := 1.0
var _rig: Skeleton3D
var _spread := 1.0 # 0 while two people hold hands: there the clip decides
var _tall := 0.0 # height in model units when it is not measured
## Other ways to stand, to talk and to listen (tools/natural_moves.py, natural_actions.py), all on the same
## planted shoes as the idle. Only for people of one's own.
const MANNERS := "res://assets/avatars/%s-manners.res"
const WAYS := {"":["idle","idle_b","idle_c","idle_d","idle_e","idle_f"], "talk":["talk_a","talk_b"], "excited":["talk_c","talk_d"], "listen":["listen","listen_b"]}
## The same on a chair; "" is the usual seat or the style somebody has.
const SEATS := {"":["sit","sit_back","sit_forward"], "talk":["sit_talk","sit_talk_b"], "excited":["sit_talk_c","sit_talk_b"], "listen":["sit_listen","sit_back"]}
## Emotes that leave the head free to look about; in all others the clip decides.
const FREE := {"idle":1.0, "walk":1.0, "run":.6, "sit":1.0, "wave":.6, "clap":.5, "cheer":.3, "thumbs_up":.5, "stance":.6, "sit_ground":.7, "dance_two_step":.3, "dance_hands_up":.3, "dance":.2}
var styles := {}       # other clips for "walk" and "sit" (emotes.gd STYLES), from local_avatar.gd
var manner := ""       # "", "talk", "excited" or "listen", from local_avatar.gd
var leeway := 1.0        # how much life.gd may add to the clip now
var paired := false     # an emote for two: the hands meet somebody else's
var leaning := 0.0      # in a hug a fuller figure stands back (-1), back to back it stands forward
var embracing := Vector3.ZERO # the hands lie on the other person: the way round these bodies
var _standing := "idle"
var _for := ""         # the manner that _standing belongs to
var _spent := 0.0
var _patience := 6.0
var _seen := 0.0
var _tempo := 1.0      # nobody breathes in step with the neighbour
var _legs := 1.0       # length of the legs, 1 is the Studio character

## Only fixed, packaged resource IDs are accepted; no path supplied by a profile
## or multiplayer peer is ever loaded. prepare_scene is separate for unit tests.
func prepare(id: String) -> bool:
	if not PATHS.has(id) or not ResourceLoader.exists(PATHS[id], "PackedScene"):
		return false
	var scene := ResourceLoader.load(PATHS[id], "PackedScene", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
	_tall = Person.TALL[id]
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
	if _tall > 0.0:
		box = AABB(Vector3(-.1, 0.0, -.1), Vector3(.2, _tall, .2))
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
	# Resource-scoped animation policy: locomotion, dance and sitting cycle;
	# wave is one-shot and ends in the standing pose.
	for role: String in _clips:
		var clip := _player.get_animation(_clips[role])
		clip.loop_mode = Animation.LOOP_NONE if role == "wave" else Animation.LOOP_LINEAR
	_add_emotes(factor)
	_player.mixer_applied.connect(_hold_arms)
	_player.stop()
	return true

## Hanging arms make room for a wider figure (person.gd). Raised arms, and hands
## that touch the face, stay exactly where the clip puts them.
func _hold_arms() -> void:
	var rig := _player.get_node(_player.root_node).find_children("*","Skeleton3D",true,false)[0] as Skeleton3D if not _rig else _rig
	_rig = rig
	var angle: float = Person.FIGURE.get(rig.get_meta("shape",""),{}).get("arms",0.0)
	if angle == 0.0:
		return
	_spread = move_toward(_spread,0.0 if _player.current_animation.begins_with("duets/") else 1.0,.08)
	if _spread == 0.0:
		return
	for side: String in ["Left","Right"]:
		var arm := rig.find_bone("mixamorig_"+side+"Arm")
		var hand := rig.find_bone("mixamorig_"+side+"Hand")
		if arm < 0 or hand < 0:
			continue
		var way := (rig.get_bone_global_pose(hand).origin-rig.get_bone_global_pose(arm).origin).normalized()
		var hanging := smoothstep(.35,.9,-way.y)
		if hanging <= 0.0:
			continue
		var above := rig.get_bone_global_pose(rig.get_bone_parent(arm)).basis.get_rotation_quaternion()
		var turn := Quaternion(Vector3.RIGHT,deg_to_rad(angle)*_spread*hanging*(1.0 if side == "Left" else -1.0))
		rig.set_bone_pose_rotation(arm,above.inverse()*turn*above*rig.get_bone_pose_rotation(arm))

func _bone_label(path: NodePath) -> String:
	if path.get_subname_count() == 0:
		return ""
	return String(path.get_subname(0)).to_lower().replace("_", "").replace(".", "").replace("-", "").replace(":", "")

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
	if _clips.has("sit"):
		var seated := _fit_seated_clip(factor)
		if seated:
			library.add_animation("sit", seated)
			_clips["sit"] = &"afterhours_runtime/sit"
		else:
			_clips.erase("sit")
	if library.get_animation_list().size() > 0:
		_player.add_animation_library(&"afterhours_runtime", library)

## The emotes and the idle with planted shoes come from their own library.
func _add_emotes(factor: float) -> void:
	var path := Emotes.LIBRARY % _asset_id
	if not PATHS.has(_asset_id) or not ResourceLoader.exists(path):
		return
	var library := load(path) as AnimationLibrary
	_player.add_animation_library(&"emotes", library)
	for id: StringName in library.get_animation_list():
		_clips[String(id)] = StringName("emotes/" + id)
	_factor = factor
	if _tall > 0.0 and ResourceLoader.exists(MANNERS % _asset_id):
		var manners := load(MANNERS % _asset_id) as AnimationLibrary
		_player.add_animation_library(&"manners", manners)
		for id: StringName in manners.get_animation_list():
			_clips[String(id)] = StringName("manners/" + id)
		_tempo = randf_range(.92, 1.08)
		_patience = randf_range(3.0, 9.0)
	if ResourceLoader.exists(Duets.LIBRARY % _asset_id):
		_player.add_animation_library(&"duets", load(Duets.LIBRARY % _asset_id))

## One clip of an emote for two, at a given moment of it: both characters are driven
## by the same clock (see actor/duets.gd). rate is the usual playback speed.
## fade: how long the change from the clip before takes.
func together(id: String, at: float, rate := 1.0, fade := CROSSFADE) -> bool:
	var name := StringName("duets/" + id)
	if not _player or not _player.has_animation(name):
		return false
	show()
	_hold_phone(false)
	leeway = 0.0
	paired = true
	if _role != id:
		embracing = Vector3(.022, 0, 0) if id.begins_with("hug") else Vector3(-.012, -.045, 0) if id.begins_with("dance_slow_b") else Vector3(-.012, -.025, 0) if id.begins_with("pose_friends") else Vector3.ZERO
		leaning = -1.0 if id.begins_with("hug") or id.begins_with("dance_slow") else 1.0 if id.begins_with("pose_back") else 0.0
	var clip := _player.get_animation(name)
	at = fposmod(at, clip.length) if clip.loop_mode == Animation.LOOP_LINEAR else clampf(at, 0.0, clip.length)
	if _role != id or _player.current_animation != name:
		_player.clear_queue()
		_player.play(name, fade if rate > 0.0 else 0.0)
		_player.seek(at, rate == 0.0)
		_role = id
	var late := at - _player.current_animation_position
	if clip.loop_mode == Animation.LOOP_LINEAR:
		late = fposmod(late + clip.length * 0.5, clip.length) - clip.length * 0.5
	if absf(late) > 0.12 or rate == 0.0:
		_player.seek(at, rate == 0.0)
		late = 0.0
	# Small differences are made up by playing slightly faster or slower.
	_player.speed_scale = rate * (1.0 + clampf(late * 4.0, -0.3, 0.3))
	return true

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

## Whether the hands come near the clothes now; hanging arms do not need the check.
func hands_close() -> bool:
	return not (_role in ["walk", "run", ""] or _role == "idle" and _standing in ["idle", "idle_b"])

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
		role = "run" if speed >= (2.5 if _role == "run" else 2.8) else "walk"
	elif action == "sit" or Emotes.ITEMS.has(action):
		role = action
	if not _clips.has(role):
		return false
	show()
	var playback := 1.0
	if role == "walk":
		playback = clampf(speed / ((SLOW_PACE.get(styles.walk, STYLE_PACE) if styles.get("walk", "") else WALK_PACE) * _legs * STEP.get(_asset_id, 1.0)), 0.5, 1.9)
	elif role == "run":
		playback = clampf(speed / (RUN_PACE * _legs * STEP.get(_asset_id, 1.0)), 0.68, 1.4)
	elif role in ["idle", "sit"]:
		playback = _tempo
	# Use an actual AnimationPlayer blend when switching clips; don't restart
	# an ongoing or completed one-shot clip on every process frame.
	if _role != role:
		var stride := -1.0
		if _role in ["walk", "run"] and role in ["walk", "run"]:
			stride = fposmod(_player.current_animation_position / _player.current_animation_length * 2.0 + (RUN_PHASE if role == "run" else -RUN_PHASE), 2.0) / 2.0
		_player.clear_queue()
		if _role == "sit_ground" and role == "idle":
			_player.play(_clips["sit_ground_up"], CROSSFADE)
			_player.queue(_clips["idle"])
		else:
			_player.play(_clips.get(styles.get(role, role), _clips[role]), SIT_DOWN if "sit" in [role, _role] and _tall > 0.0 and not moving else SEAT_FADE if "sit" in [role, _role] or _role == "sit_ground" else SOFT if _role != "" and (_role in ["walk", "run"] and not moving or role.begins_with("dance") or _role.begins_with("dance")) else CROSSFADE)
		if role == "sit_ground":
			_player.queue(_clips["sit_ground_loop"])
		_standing = styles.get(role, role) if styles.get(role, "") and role == "sit" else role
		_for = ""
		_spent = 0.0
		_seen = 0.0
		leeway = FREE.get(role, 0.0)
		paired = false
		_legs = _leg_length()
		_hold_phone(Emotes.ITEMS.get(role, {}).get("prop") == "phone")
		if stride >= 0.0:
			_player.seek(stride * _player.current_animation_length)
		elif role == "walk" and _tall > 0.0 and randf() < .5: # not all with the same foot
			_player.seek(_player.current_animation_length * .25)
		elif role in ["idle", "sit"] and not _role in ["", "sit_ground"] and _clips.has("idle_b"): # nobody in step with the neighbour
			_player.seek(randf() * .6 * _player.current_animation_length)
			_seen = _player.current_animation_position
		_player.advance(0.0)
		_role = role
	elif role in ["idle", "sit"] and _clips.has("idle_b"):
		_change_stance()
	if Emotes.ITEMS.get(role, {}).has("bpm"):
		playback = _follow_music(role)
	_player.speed_scale = playback
	return true

## Standing people shift their weight and find another way to stand after a while;
## who starts to talk or to listen does so at once.
func _change_stance() -> void:
	if _player.current_animation != _clips.get(_standing, _clips[_role]): # still getting up or sitting down
		return
	var at := _player.current_animation_position
	_spent += fposmod(at - _seen, _player.current_animation_length)
	_seen = at
	if _for == manner and _spent < _patience:
		return
	var ways: Array = (SEATS if _role == "sit" else WAYS)[manner]
	if _role == "sit" and manner == "" and styles.get("sit", ""):
		ways = [styles.sit]
	var next: String = ways[randi() % ways.size()]
	if next == _standing:
		next = ways[(ways.find(next) + 1) % ways.size()]
	if next == _standing: # the only way they sit
		_spent = 0.0
		return
	_player.play(_clips[next], .55 if _for != manner else 1.2)
	_player.seek(randf() * .8 * _player.current_animation_length)
	_seen = _player.current_animation_position
	_standing = next
	_for = manner
	_spent = 0.0
	_patience = randf_range(5.0, 9.0) if manner else randf_range(14.0, 32.0) if _role == "sit" else randf_range(9.0, 18.0)

## Own legs against those of the clips, so that a step covers the ground it should.
func _leg_length() -> float:
	if _tall <= 0.0:
		return 1.0
	for build in _model.find_children("Build*", "SkeletonModifier3D", true, false):
		return build.legs * scale.y
	return 1.0

func _hold_phone(wanted: bool) -> void:
	if wanted and not _phone:
		_phone = Emotes.phone(_model.find_children("*", "Skeleton3D", true, false)[0], _factor)
	elif _phone and not wanted:
		_phone.free()
		_phone = null

## Keeps a dance on the beat of the music: the first frame lands on a bar, small
## differences are made up by playing slightly faster or slower.
func _follow_music(role: String) -> float:
	var item: Dictionary = Emotes.ITEMS[role]
	var rate: float = Emotes.tempo / item.bpm
	if Emotes.beat < 0.0:
		return rate
	var beats: float = item.length * item.bpm / 60.0
	var here: float = _player.current_animation_position / item.length * beats
	var error := fposmod(Emotes.beat - here + beats * 0.5, beats) - beats * 0.5
	if absf(error) > 0.6:
		_player.seek(fposmod(Emotes.beat, beats) / beats * item.length)
		return rate
	return rate * (1.0 + clampf(error * 0.8, -0.2, 0.2))

## Where the current step is, 0 to 1 over the clip, and when shoes land in it.
func footfall() -> Array:
	if _role == "walk":
		return [_player.current_animation_position / _player.current_animation_length, [0.11, 0.36, 0.62, 0.86]]
	if _role == "run":
		return [_player.current_animation_position / _player.current_animation_length, [0.16, 0.40, 0.66, 0.89]]
	return []

func suspend() -> void:
	if _player and not _role.is_empty():
		_player.stop(true)
	_role = ""
	_standing = "idle"
	_hold_phone(false)
	hide()
