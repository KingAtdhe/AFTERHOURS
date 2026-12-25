extends SkeletonModifier3D
## What living people do on top of every clip: breathe, blink, look at somebody, talk,
## nod, laugh. It runs after build.gd, on the finished joints, in any pose, also seated
## or walking. local_avatar.gd passes the wishes on: speak(), listen(), react(),
## look_at_point(), feel(). Faces: whole.gdshader. Nothing happens on people far away.
const REACTIONS := {"nod":1.1, "shake":1.4, "tilt":2.0, "laugh":2.4, "smile":2.6, "surprise":1.6, "shrug":1.5, "think":2.4, "sigh":2.2, "wink":.9, "agree":1.7}
## Metres from the camera: up to here the face moves, and the body.
const FACE_NEAR := 9.0
const BODY_NEAR := 16.0
const HANDS_NEAR := 7.0
const TURN := 1.15   # radians to either side; further than GIVE_UP they do not look
const GIVE_UP := 2.0
## The face that goes with an emote: smile, brows, squint, mouth open, lips narrow.
const FACES := {"wave":[.8,.3,.1,.12,0.0], "clap":[.8,.1,.2,.1,0.0], "laugh":[1.0,.1,.8,.55,0.0], "cheer":[1.0,.5,.2,.6,0.0], "heart_hands":[.8,.2,.2,0.0,0.0],
	"blow_kiss":[.2,.2,.1,0.0,.9], "thumbs_up":[.7,.3,.1,0.0,0.0], "point":[.2,.3,0.0,.1,0.0], "shrug":[0.0,.7,0.0,0.0,.2], "think":[0.0,.2,.3,0.0,.3], "facepalm":[0.0,-.5,1.0,0.0,0.0],
	"bow":[.4,0.0,.5,0.0,0.0], "selfie":[.9,.2,.1,0.0,0.0], "stretch":[0.0,.3,1.0,.5,0.0], "dance":[.6,.1,.1,0.0,0.0], "dance_two_step":[.7,.1,.1,0.0,0.0], "dance_hands_up":[.9,.3,.2,.2,0.0],
	"dance_hiphop":[.5,.1,.1,0.0,0.0], "dance_latin":[.8,.2,.1,.05,0.0], "laugh_hard":[1.0,.2,.9,.7,0.0]}

var driver: Node3D          # imported_model.gd
var target := Vector3.INF   # what they look at, in the world
var mood := 0.0             # -1 low, 1 happy; stays on the face
var amount := 1.0           # 0 switches everything off, for pictures
var open := 0.0             # how far the mouth is open now, and the lids closed
var closed := 0.0
var smile := 0.0

var _item: MeshInstance3D
var _look: ShaderMaterial
var _room: SkeletonModifier3D      # arm_room.gd, the dearest part: only close by, and only
                                   # in poses that bring the hands near the body
var _bones := PackedInt32Array()   # Spine1, Spine2, Neck, Head, both shoulders
var _rest := Basis.IDENTITY
var _across := .085
var _clock := 0.0
var _seed := 0.0
var _pace := 1.0
var _distance := 0.0
var _check := 0.0
var _body := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _watch := 0.0                  # seconds left of looking, below zero for ever
var _free := 1.0
var _talk := 0.0
var _force := 1.0
var _syllable := 0.0
var _long := .15
var _wide := 0.0
var _high := 0.0
var _rest_time := 0.0
var _words := 0
var _listen := 0.0
var _hum := 3.0
var _kind := ""
var _at := 0.0
var _lids := 2.0
var _eyes := Vector2.ZERO
var _eyes_to := Vector2.ZERO
var _glance := 1.0
var _action := ""
var _since := 0.0
var _brow := 0.0
var _squint := 0.0
var _narrow := 0.0
var _wide_lips := 0.0
var _shown := false
var _last_lids := Vector4(9,0,0,0)
var _last_lips := Vector4(9,0,0,0)
var _last_gaze := Vector2(9,0)

static func fit(rig: Skeleton3D, model: Node3D) -> SkeletonModifier3D:
	var made: SkeletonModifier3D
	for old in rig.find_children("Life*","SkeletonModifier3D",false,false):
		made = old
	if not made:
		made = load("res://actor/life.gd").new()
		made.name = "Life"
		made.driver = model
		if not made._measure(rig):
			made.free()
			return null
		rig.add_child(made)
	var at := 0
	for build in rig.find_children("Build*","SkeletonModifier3D",false,false):
		at = build.get_index()+1
	rig.move_child(made,at if made.get_index() > at else at-1 if made.get_index() < at-1 else made.get_index())
	made._find_face(rig)
	return made

func _measure(rig: Skeleton3D) -> bool:
	for part: String in ["Spine1","Spine2","Neck","Head","LeftShoulder","RightShoulder"]:
		var bone := rig.find_bone("mixamorig_"+part)
		if bone < 0:
			return false
		_bones.append(bone)
	_rest = rig.get_bone_global_rest(_bones[3]).basis.orthonormalized().inverse()
	_seed = randf()*100.0
	_clock = randf()*20.0
	_pace = randf_range(.88,1.14)
	_lids = randf_range(.6,4.5)
	return true

func _find_face(rig: Skeleton3D) -> void:
	_item = null
	_look = null
	_shown = false
	_room = null
	for item: MeshInstance3D in rig.get_parent().find_children("Whole*","MeshInstance3D",true,false):
		if item.mesh.has_meta("face"):
			_item = item
			_look = item.material_override
			_across = item.mesh.get_meta("face").across
			for room in rig.find_children("ArmRoom*","SkeletonModifier3D",false,false):
				_room = room
				_room.influence = 0.0
				_room.active = false

# ------------------------------------------------------------------- wishes

func speak(seconds: float, force := 1.0) -> void:
	_talk = maxf(_talk,seconds)
	_force = force
	_listen = 0.0

func hush() -> void:
	_talk = 0.0

func speaking() -> bool:
	return _talk > 0.0

func listen(seconds: float) -> void:
	_listen = seconds
	_talk = 0.0

## Who talks with both hands: when the words are strong, and some people nearly always.
func eager() -> bool:
	return _force > 1.1 or (_force > .7 and fposmod(_seed,1.0) > .62)

func listening() -> bool:
	return _listen > 0.0

func react(kind: String) -> bool:
	if not REACTIONS.has(kind):
		return false
	_kind = kind
	_at = 0.0
	return true

func look_at_point(point: Vector3, seconds := -1.0) -> void:
	target = point
	_watch = seconds

func look_away() -> void:
	target = Vector3.INF

func doing(action: String) -> void:
	if action != _action:
		_action = action
		_since = 0.0

# --------------------------------------------------------------- every frame

func _process_modification_with_delta(delta: float) -> void:
	var rig := get_skeleton()
	if not rig or _bones.is_empty() or amount <= 0.0:
		return
	_clock += delta
	_check -= delta
	if _check <= 0.0:
		_check = .25+fposmod(_seed,.1)
		var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
		_distance = camera.global_position.distance_to(rig.global_position) if camera else 0.0
		if camera and camera.fov < 40.0: # a long lens is as good as being near
			_distance *= camera.fov/60.0
	_talk = maxf(0.0,_talk-delta)
	_listen = maxf(0.0,_listen-delta)
	_since += delta
	if _watch > 0.0:
		_watch -= delta
		if _watch <= 0.0:
			target = Vector3.INF
	if _kind:
		_at += delta
		if _at >= REACTIONS[_kind]:
			_kind = ""
	if _listen > 0.0 and not _kind: # they show that they follow
		_hum -= delta
		if _hum < 0.0:
			_hum = randf_range(2.4,5.5)
			_kind = "nod" if randf() < .6 else ("agree" if randf() < .5 else "tilt")
			_at = 0.0
	if is_instance_valid(_room):
		var wanted: float = 1.0 if _distance < HANDS_NEAR and driver and driver.hands_close() else 0.0
		if _room.influence != wanted:
			_room.influence = move_toward(_room.influence,wanted,delta*4.0)
			_room.active = _room.influence > 0.0
	if _distance > BODY_NEAR:
		if _shown:
			_shown = false
			_look.set_shader_parameter("moves",0.0)
		return
	_free = move_toward(_free,driver.leeway if driver else 1.0,delta*4.0)
	_face(delta)
	_move(rig,delta)
	if _look:
		_draw(rig)

## A hump over part of a reaction.
static func _hump(t: float, from: float, up: float, stay: float, down: float) -> float:
	return smoothstep(from,from+up,t)*(1.0-smoothstep(from+up+stay,from+up+stay+down,t))

func _move(rig: Skeleton3D, delta: float) -> void:
	var breath := sin(_clock*1.55*_pace)
	var pitch := .010*sin(_clock*.47*_pace+_seed)+.007*sin(_clock*1.13+_seed*2.0)
	var yaw := .022*sin(_clock*.31*_pace+_seed*3.0)+.010*sin(_clock*.83+_seed)
	var roll := .013*sin(_clock*.39*_pace+_seed*5.0)
	var back := -.010*breath      # the trunk, positive is forward
	var lift := .012*breath
	if _talk > 0.0: # the head marks the words
		pitch += (.035*_high-.02*sin(_clock*1.9+_seed))*_force
		yaw += .045*sin(_clock*1.37+_seed)*_force
		roll += .035*sin(_clock*.93+_seed*2.0)*_force
		back += .012*_high
	elif _listen > 0.0:
		roll += .05*sin(_clock*.5+_seed)
		back += .02
	var t := _at
	match _kind:
		"nod":
			pitch += .19*_hump(t,0.0,.18,.02,.22)+.13*_hump(t,.44,.16,.02,.3)
		"agree":
			pitch += .22*_hump(t,0.0,.5,.25,.7)
		"shake":
			yaw += .24*sin(t*TAU/.62)*_hump(t,0.0,.15,.85,.4)
			pitch += .04*_hump(t,0.0,.2,.8,.4)
		"tilt":
			roll += .17*(1.0 if fposmod(_seed,2.0) < 1.0 else -1.0)*_hump(t,0.0,.4,.9,.7)
			pitch += .05*_hump(t,0.0,.4,.9,.7)
		"laugh":
			var shake := sin(t*TAU*4.6)*_hump(t,.25,.25,.9,.8)
			pitch += -.20*_hump(t,.15,.4,.5,.6)+.13*_hump(t,1.3,.4,.2,.5)+.02*shake
			back += -.05*_hump(t,.15,.4,.5,.6)+.09*_hump(t,1.2,.4,.2,.6)+.012*shake
			lift += .05*_hump(t,.1,.3,1.0,.8)+.035*shake
			roll += .05*_hump(t,.3,.4,.9,.7)
		"smile":
			roll += .06*_hump(t,0.0,.5,1.2,.8)
		"surprise":
			pitch -= .11*_hump(t,0.0,.16,.6,.7)
			back -= .05*_hump(t,0.0,.16,.6,.7)
			lift += .07*_hump(t,0.0,.16,.4,.7)
		"shrug":
			lift += .20*_hump(t,0.0,.24,.4,.5)
			roll += .11*_hump(t,.05,.3,.45,.6)
			pitch -= .04*_hump(t,0.0,.24,.4,.5)
		"think":
			yaw += .20*_hump(t,0.0,.5,1.0,.8)
			pitch -= .13*_hump(t,0.0,.5,1.0,.8)
			roll += .06*_hump(t,0.0,.5,1.0,.8)
		"sigh":
			lift += .07*_hump(t,0.0,.7,.1,.5)-.05*_hump(t,.9,.5,.2,.6)
			back += -.04*_hump(t,0.0,.7,.1,.5)+.05*_hump(t,.9,.5,.2,.6)
			pitch += .10*_hump(t,.9,.5,.2,.6)
		"wink":
			roll += .07*_hump(t,0.0,.25,.2,.4)
	if mood < 0.0:
		pitch -= mood*.06
	# Looking at somebody: the trunk helps a little, the neck and the head do the rest.
	var to_yaw := 0.0
	var to_pitch := 0.0
	var head := rig.get_bone_global_pose(_bones[3])
	if target.is_finite():
		var way := rig.global_transform.affine_inverse()*target-head.origin
		var want := atan2(-way.z,way.x)
		if absf(want) < GIVE_UP:
			# The clip turns the head as well: only what is missing is added.
			var ahead := head.basis.orthonormalized()*_rest*Vector3.RIGHT
			to_yaw = clampf(clampf(want,-TURN,TURN)-clampf(atan2(-ahead.z,ahead.x),-.9,.9),-TURN,TURN)
			to_pitch = clampf(-atan2(way.y,maxf(Vector2(way.x,way.z).length(),.01))+asin(clampf(ahead.y,-.6,.6)),-.6,.6)
	var ease_ := 1.0-exp(-delta*4.6)
	_yaw += (to_yaw-_yaw)*ease_
	_pitch += (to_pitch-_pitch)*ease_
	_eyes_to.x = clampf((to_yaw-_yaw)*1.6,-1.0,1.0) if target.is_finite() else 0.0
	_eyes_to.y = clampf((to_pitch-_pitch)*2.0,-1.0,1.0) if target.is_finite() else 0.0
	var share := amount*_free
	if share < .01:
		return
	_turn(rig,_bones[0],Quaternion(Vector3.UP,_yaw*.07*share)*Quaternion(Vector3.FORWARD,back*share))
	_turn(rig,_bones[1],Quaternion(Vector3.UP,_yaw*.10*share)*Quaternion(Vector3.FORWARD,back*share))
	_turn(rig,_bones[4],Quaternion(Vector3.RIGHT,lift*share))
	_turn(rig,_bones[5],Quaternion(Vector3.RIGHT,-lift*share))
	var neck := Quaternion(Vector3.UP,(_yaw*.33+yaw*.4)*share)*Quaternion(Vector3.FORWARD,(_pitch*.4+pitch*.4)*share)*Quaternion(Vector3.RIGHT,roll*.4*share)
	_turn(rig,_bones[2],neck)
	_turn(rig,_bones[3],Quaternion(Vector3.UP,(_yaw*.50+yaw*.6)*share)*Quaternion(Vector3.FORWARD,(_pitch*.6+pitch*.6)*share)*Quaternion(Vector3.RIGHT,roll*.6*share))

## Turns one joint in the space of the skeleton; what hangs on it goes along.
func _turn(rig: Skeleton3D, bone: int, turn: Quaternion) -> void:
	var above := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.get_rotation_quaternion()
	rig.set_bone_pose_rotation(bone,above.inverse()*turn*above*rig.get_bone_pose_rotation(bone))

func _face(delta: float) -> void:
	# The mouth: syllables, with a breath after a few of them.
	var want := 0.0
	var narrow := 0.0
	_high = move_toward(_high,0.0,delta*3.0)
	if _talk > 0.0:
		_rest_time -= delta
		if _rest_time <= 0.0:
			_syllable += delta
			if _syllable >= _long:
				_syllable = 0.0
				_long = randf_range(.11,.21)
				_wide = randf_range(.16,.62)*_force
				_narrow = randf() if randf() < .35 else 0.0
				_words -= 1
				if randf() < .22:
					_high = 1.0 # a stressed word
					_wide = minf(.8,_wide+.2)
				if _words <= 0:
					_words = randi_range(6,15)
					_rest_time = randf_range(.18,.55)
			want = _wide*sin(PI*_syllable/_long)*(.75+.25*sin(PI*_syllable/_long))
			narrow = _narrow*.7
	var smile_to := clampf(mood,0.0,1.0)*.55
	var brow_to := minf(mood,0.0)*.5
	var squint_to := clampf(mood,0.0,1.0)*.2
	if _talk > 0.0:
		brow_to += .35*_high
	if FACES.has(_action):
		var given: Array = FACES[_action]
		var late := _hump(_since,.25,.35,99.0,1.0)
		smile_to = maxf(smile_to,given[0]*late)
		brow_to += given[1]*late
		squint_to = maxf(squint_to,given[2]*late)
		var loud: float = given[3]*late
		if _action == "laugh":
			loud *= (.7+.3*sin(_since*27.0))*(1.0-smoothstep(2.7,3.3,_since))
		elif _action == "stretch":
			loud *= 1.0-smoothstep(2.4,3.2,_since)
		want = maxf(want,loud)
		narrow = maxf(narrow,given[4]*(late if _action != "blow_kiss" else _hump(_since,.4,.3,.7,.4)))
	var t := _at
	match _kind:
		"laugh":
			var on := _hump(t,.05,.25,1.3,.7)
			want = maxf(want,(.42+.16*sin(t*TAU*4.6))*on)
			smile_to = maxf(smile_to,on)
			squint_to = maxf(squint_to,.8*on)
		"smile", "wink":
			smile_to = maxf(smile_to,_hump(t,0.0,.3,REACTIONS[_kind]-.8,.5))
			squint_to = maxf(squint_to,.35)
		"nod", "agree":
			smile_to = maxf(smile_to,.3)
		"surprise":
			var on := _hump(t,0.0,.12,.7,.6)
			brow_to = on
			want = maxf(want,.38*on)
			narrow = maxf(narrow,.3*on)
		"shrug":
			brow_to = .7*_hump(t,0.0,.2,.5,.5)
			smile_to *= .3
		"think":
			narrow = maxf(narrow,.45*_hump(t,0.0,.4,1.2,.6))
			squint_to = maxf(squint_to,.3)
		"sigh":
			brow_to = -.35
			want = maxf(want,.22*_hump(t,.8,.2,.5,.4))
	open = lerpf(open,want,1.0-exp(-delta*30.0))
	smile = move_toward(smile,smile_to*(1.0-.5*narrow),delta*3.2)
	_wide_lips = lerpf(_wide_lips,narrow,1.0-exp(-delta*16.0))
	_brow = move_toward(_brow,clampf(brow_to,-1.0,1.0),delta*4.5)
	_squint = move_toward(_squint,squint_to,delta*3.0)
	# Lids: quick down, slower up, now and then twice.
	_lids -= delta
	closed = smoothstep(0.0,.075,-_lids)*(1.0-smoothstep(.10,.23,-_lids))
	if _lids < -.23:
		_lids = randf_range(.18,.35) if randf() < .13 else randf_range(1.9,5.4)*(.7 if _talk > 0.0 else 1.0)
	if _action == "facepalm" and _since > .6 and _since < 2.6 or _action == "stretch" and _since > 1.1 and _since < 2.9:
		closed = 1.0
	# The eyes jump, they do not glide.
	_glance -= delta
	if _glance < 0.0:
		_glance = randf_range(.5,2.6)
		var far := .35 if target.is_finite() else .75
		_eyes = Vector2(randf_range(-far,far),randf_range(-far,far)*.4)
		if _kind == "think":
			_eyes = Vector2(-.8,-.8)

func _draw(rig: Skeleton3D) -> void:
	var near := _distance < FACE_NEAR
	if near != _shown:
		_shown = near
		_look.set_shader_parameter("moves",1.0 if near else 0.0)
	if not near:
		return
	var wink := _hump(_at,.12,.10,.16,.16) if _kind == "wink" else 0.0
	var lids := Vector4(maxf(closed,wink),closed,_squint,_brow)*amount
	if not lids.is_equal_approx(_last_lids):
		_last_lids = lids
		_look.set_shader_parameter("lids",lids)
	var lips := Vector4(open,smile+minf(mood,0.0)*.5,_wide_lips,0.0)*amount
	if not lips.is_equal_approx(_last_lips):
		_last_lips = lips
		_look.set_shader_parameter("lips",lips)
		var way := rig.get_bone_global_pose(_bones[3]).basis.orthonormalized()*_rest
		_look.set_shader_parameter("jaw",way*Vector3(-.018,-.060,0.0)*open*_across)
	# In the picture right is their left; their yaw to the left is positive.
	var gaze := Vector2(clampf(_eyes_to.x+_eyes.x,-1.0,1.0),clampf(_eyes_to.y+_eyes.y,-1.0,1.0))*amount
	if not gaze.is_equal_approx(_last_gaze):
		_last_gaze = gaze
		_look.set_shader_parameter("gaze",gaze)
