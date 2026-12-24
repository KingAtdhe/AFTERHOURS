extends "res://actor/avatar.gd"

var street: Node3D
var skeleton: Skeleton3D
var indices := {}
var frames := {}
const FLIP := Basis(Vector3.UP, PI)

## One selection for the local player: "" is the editable avatar, "street" is
## Street 01, "female" and "male" are the Studio characters.
func get_model() -> String:
	return "street" if street and street.visible else get_imported_model()

func model_available(id: String) -> bool:
	return id in ["", "street"] or imported_model_available(id)

func set_model(id: String) -> bool:
	_drapes = []
	_bag = null
	var custom := Person.sanitize(person,id)
	if id != "street" and not set_imported_model(id,not custom.is_empty()) and not set_imported_model(id):
		return false
	if id == "street":
		set_imported_model("")
	set_street(id == "street")
	if _imported: _imported.styles = styles
	_apply_worn()
	return true

## Another way to walk or to sit (names in emotes.gd STYLES), "" for the usual one.
var styles := {}
func style(role: String, id := "") -> void:
	if styles.get(role,"") == id: return
	styles[role] = id
	if _imported:
		_imported.styles = styles
		if _imported._role == role: _imported._role = ""

## [place in the step cycle, moments a shoe lands], empty when standing.
func footfall() -> Array:
	if not get_imported_model().is_empty():
		return _imported.footfall()
	if _walk < 0.3:
		return []
	return [phase, [0.02, 0.52]] if get_model() == "street" else [_stride/TAU, [0.27, 0.77]]

const Accessories = preload("res://actor/accessories.gd")
const Garments = preload("res://actor/garments.gd")
const Person = preload("res://actor/person.gd")
## Face, skin, hair and shape of a person of one's own; {} is the Studio character.
var person := {}
var worn := Accessories.EMPTY.duplicate()
var clothes := Garments.EMPTY.duplicate()

## Colour per garment id, and "hair". Called without dyes the colours stay.
var dyes := {}
## Garments with a seated shape, and how far that shape is blended in.
var _drapes: Array = []
var _lap := 0.0
var _low := 0.0
var _bag: Node3D

## Call before set_model(), or at any time later.
func set_person(value: Variant) -> void:
	var id := get_model()
	person = value.duplicate(true) if value is Dictionary else {}
	if id in ["female","male"]:
		set_model(id)

func dress_studio(items: Dictionary, colors: Variant = null) -> void:
	clothes = Garments.sanitize(items)
	if colors != null:
		dyes = Garments.sanitize_dyes(colors)
	_apply_worn()

## A new look builds a new body, which needs its accessories again.
func dress(look: Dictionary) -> void:
	var before := _rig
	super.dress(look)
	if _rig != before:
		_apply_worn()

func wear(items: Dictionary) -> void:
	worn = Accessories.sanitize(items)
	_apply_worn()

func _apply_worn() -> void:
	if not is_instance_valid(_rig):
		return
	var id := get_model()
	# Hidden characters give their items back before the current one is dressed.
	Accessories.clear(_rig)
	if skeleton:
		Accessories.clear(skeleton)
	var rig: Skeleton3D = _rig
	if id == "street":
		rig = skeleton
	elif not id.is_empty():
		rig = _imported.find_children("*","Skeleton3D",true,false)[0]
	_drapes = []
	life = null
	preload("res://actor/shape.gd").undo(rig)
	# Before dressing: the garments must find the whole body, without strap or hat.
	Accessories.clear(rig)
	if id in ["female","male"]:
		var custom := Person.sanitize(person,id) if _imported_person else {}
		if not custom.is_empty():
			Person.apply(_imported,id,custom,Garments.worn_ids(id,clothes,true))
			if Person.is_whole(custom,id):
				_bag = null
				life = Life.fit(rig,_imported)
				return
		_drapes = Garments.apply(_imported,id,clothes,dyes)
	Accessories.apply(self,rig,id,worn)
	if rig.has_meta("shape"):
		preload("res://actor/shape.gd").finish(rig,id)
		life = Life.fit(rig,_imported)
	_bag = null
	for held in rig.find_children("Worn_*","BoneAttachment3D",false,false):
		if held.has_meta("rest"):
			_bag = held

## Blinking, and a smile that comes with what the person is doing.
const SMILES := {"wave":.9, "dance":.7, "dance_two_step":.8, "dance_hands_up":1.0, "laugh":1.0, "cheer":1.0, "heart_hands":.9, "blow_kiss":.5, "thumbs_up":.8, "selfie":1.0, "bow":.4, "clap":.8, "think":0.0, "facepalm":0.0, "shrug":.1}
var _face_mesh: MeshInstance3D
var _smile := .3
var _lids := randf_range(1.0,4.0)

func _live(delta: float, action: String) -> void:
	if not is_instance_valid(_face_mesh):
		_face_mesh = null
		for item: MeshInstance3D in _imported.find_children("Head","MeshInstance3D",true,false):
			_face_mesh = item
	if not _face_mesh or not _face_mesh.visible or not _face_mesh.mesh or _face_mesh.mesh.get_blend_shape_count() < 2:
		return
	_lids -= delta
	var closed := smoothstep(0.0,.07,-_lids)*(1.0-smoothstep(.09,.20,-_lids))
	if _lids < -.2:
		_lids = randf_range(.25,.4) if randf() < .14 else randf_range(2.2,5.2)
	if action == "laugh":
		closed = maxf(closed,.45)
	_smile = move_toward(_smile,maxf(SMILES.get(action,.3),life.smile if is_instance_valid(life) else 0.0),delta*2.5)
	# Unchanged faces cost nothing.
	if absf(_face_mesh.get_blend_shape_value(0)-closed) > .004:
		_face_mesh.set_blend_shape_value(0,closed)
	if absf(_face_mesh.get_blend_shape_value(1)-_smile) > .004:
		_face_mesh.set_blend_shape_value(1,_smile)

# --------------------------------------------- what other parts of the game ask for
# All of it is safe at any time and on any model; where a body or a face cannot do it
# (Street 01, the editable avatar, somebody far away), nothing happens.
const Life = preload("res://actor/life.gd")
var life: SkeletonModifier3D

## They talk: lips, head, brows and, standing, their hands. Again before it ends: longer.
## force .4 is a murmur, 1 ordinary, 1.3 excited.
func speak(seconds: float, force := 1.0) -> void:
	if is_instance_valid(life):
		life.speak(seconds,force)

func hush() -> void:
	if is_instance_valid(life):
		life.hush()

## They listen: weight on one leg, now and then a nod or a tilt of the head.
func listen(seconds: float) -> void:
	if is_instance_valid(life):
		life.listen(seconds)

## A small sign on top of whatever they do, also seated or walking: nod, shake, tilt,
## laugh, smile, surprise, shrug, think, sigh, wink, agree. False if there is none.
func react(kind: String) -> bool:
	return is_instance_valid(life) and life.react(kind)

## Head and eyes follow a point in the world (aim at a face: about 1.6 m up).
func look_at_point(point: Vector3, seconds := -1.0) -> void:
	if is_instance_valid(life):
		life.look_at_point(point,seconds)

func look_away() -> void:
	if is_instance_valid(life):
		life.look_away()

## -1 low, 0 as usual, 1 happy: stays on the face.
func feel(mood: float) -> void:
	if is_instance_valid(life):
		life.mood = clampf(mood,-1.0,1.0)

func speaking() -> bool:
	return is_instance_valid(life) and life.speaking()

func set_street(enabled: bool) -> void:
	if enabled and not street:
		street = preload("res://actor/street.glb").instantiate()
		add_child(street)
		street.rotation.y = PI
		skeleton = street.find_children("*","Skeleton3D",true,false)[0]
		var body: MeshInstance3D = street.find_children("*","MeshInstance3D",true,false)[0]
		var portrait := body.mesh.surface_get_material(1) as StandardMaterial3D
		_expression.shader = preload("res://actor/expression.gdshader")
		_expression.set_shader_parameter("atlas",portrait.albedo_texture)
		body.set_surface_override_material(1,_expression)
		for i in skeleton.get_bone_count():
			var key := skeleton.get_bone_name(i)
			indices[key] = i
			var parent := skeleton.get_bone_parent(i)
			frames[key] = Basis.IDENTITY if parent < 0 else skeleton.get_bone_global_rest(parent).basis.orthonormalized()
	if street:
		street.visible = enabled
	animate(0,"",0)

# Express a character-space rotation in each imported bone's parent rest frame.
func _pose(key: String, angles: Vector3) -> void:
	var i: int = indices[key]
	var frame: Basis = frames[key]
	var delta_basis := frame.transposed()*FLIP*Basis.from_euler(angles)*FLIP.transposed()*frame
	skeleton.set_bone_pose_rotation(i,(delta_basis*skeleton.get_bone_rest(i).basis).get_rotation_quaternion())

var phase := 0.0
var breath_time := 0.0
var gesture_time := 0.0
var gesture_active := false
const FEMUR := 0.37485
const CALF := 0.36975
const ANKLE := 0.13515
const HIP := 0.87975

# The planted foot travels backwards at player speed. Match that velocity
# at both ends of the swing so there is no kick at touchdown.
func _target(t: float, length: float, run_mix: float) -> Vector2:
	var contact := lerpf(0.51,0.29,run_mix)
	if t <= contact:
		return Vector2((contact*0.5-t)*length,0)
	var u := (t-contact)/(1.0-contact)
	var arc := sin(PI*u)
	var reach := (smoothstep(0,1,u)-u*(1.0-contact)-0.5*contact)*length
	reach += 0.038*length*sin(TAU*u)*sin(TAU*u)*cos(PI*u)
	var lift := arc*arc*lerpf(0.13,0.25,run_mix)*(1.3-0.6*u)+0.05*sin(TAU*u)**2
	return Vector2(reach,lift*smoothstep(0.0,1.10,length))

func _axis_pose(key: String, rot: Basis) -> void:
	var i: int = indices[key]
	var frame: Basis = frames[key]
	var local := frame.transposed()*rot*frame
	skeleton.set_bone_pose_rotation(i,(local*skeleton.get_bone_rest(i).basis).get_rotation_quaternion())

func _leg_pose(suffix: String, side: float, hip_y: float, shift: float, target: Vector2) -> void:
	var down := hip_y-ANKLE-target.y
	var lateral := side*0.0204-shift
	var projected := sqrt(maxf(0.0,down*down+lateral*lateral-0.0204*0.0204))
	var roll := atan2(lateral,down)-atan2(side*0.0204,projected)
	var bend := acos(clampf((projected*projected+target.x*target.x-FEMUR*FEMUR-CALF*CALF)/(2*FEMUR*CALF),-1,1))
	var swing := atan2(target.x,projected)+atan2(CALF*sin(bend),FEMUR+CALF*cos(bend))
	var thigh := Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,-swing)
	var shin := Basis(Vector3.RIGHT,bend)
	_axis_pose("Thigh"+suffix,thigh)
	_axis_pose("Shin"+suffix,shin)
	var pitch := maxf(target.y,0.0)*clampf(0.6-3.1*target.x,0.0,2.6)
	_axis_pose("Foot"+suffix,(thigh*shin).transposed()*Basis(Vector3.RIGHT,pitch))

func animate(speed: float, action: String, delta: float) -> void:
	if is_instance_valid(life):
		life.doing(action if speed <= .15 else "")
		if is_instance_valid(_imported):
			_imported.manner = "talk" if life.speaking() else "listen" if life.listening() else ""
	super.animate(speed,action,delta)
	if _bag or not _drapes.is_empty():
		_lap = move_toward(_lap,float(action == "sit" and speed <= 0.15),delta/0.35)
		_low = move_toward(_low,float(action == "sit_ground" and speed <= 0.15),delta/1.1)
		for cloth: MeshInstance3D in _drapes:
			cloth.set_blend_shape_value(0,smoothstep(0.0,1.0,_lap))
			if cloth.mesh.get_blend_shape_count() > 1: # skirts lie differently on the ground
				cloth.set_blend_shape_value(1,smoothstep(0.0,1.0,_low))
		if _bag:
			Accessories.lift_bag(_bag,smoothstep(0.0,1.0,_lap))
	if _imported_person:
		_live(delta,action if speed <= 0.15 else "")
	if not street or not street.visible:
		return
	_rig.hide()
	breath_time = fposmod(breath_time+2.15*delta,TAU)
	var jog := smoothstep(2.15,4.65,_gait_speed)
	var length := lerpf(1.24,2.0,jog)*minf(_gait_speed/1.48,1.0)
	var cadence := _gait_speed/maxf(length,0.01)
	phase = fposmod(phase+cadence*delta,1.0)
	var left := _target(phase,length,jog)
	var right := _target(fposmod(phase+0.5,1.0),length,jog)
	var chair := Vector2(0.385,-0.026)
	left = left.lerp(chair,_sit)
	right = right.lerp(chair,_sit)
	var beat := sin(_clock*6.0)*_dance
	_details(delta,jog,beat)
	var shift := 0.048*beat+0.016*_walk*sin(TAU*phase)
	var bob := 0.5+0.5*cos(2.0*TAU*(phase-0.005+0.10*jog))
	var hip_y := HIP-0.005-0.0015*sin(breath_time)-(_walk*(0.031+0.053*bob))-0.033*_dance-0.042*beat*beat
	hip_y = lerpf(hip_y,0.508,_sit)
	for target: Vector2 in [left,right]:
		var limit := sqrt(maxf(0.0,pow(FEMUR+CALF-0.004,2)-target.x*target.x-shift*shift-0.0408*absf(shift)))
		var max_height := ANKLE+target.y+limit
		var overlap := maxf(0.0,0.018-absf(hip_y-max_height))
		hip_y = minf(hip_y,max_height)-overlap*overlap/0.072
	var root_index: int = indices["Hips"]
	skeleton.set_bone_pose_position(root_index,skeleton.get_bone_rest(root_index).origin+Vector3(shift,hip_y-HIP,0))
	_pose("Hips",Vector3.ZERO)
	_leg_pose(".L",1,hip_y,shift,left)
	_leg_pose(".R",-1,hip_y,shift,right)
	if _wave > 0.01:
		if not gesture_active:
			gesture_time = 0.0
		gesture_active = true
		gesture_time += delta
	else:
		gesture_active = false
	var turn := (left.x-right.x)*lerpf(0.12,0.22,jog)
	var torso := Vector3(-0.20*jog+0.022*sin(breath_time)+0.035*jog*sin(2.0*TAU*phase)-0.06*_sit,turn-0.29*beat,-0.10*beat+0.045*jog*sin(TAU*phase))
	_pose("Spine",torso*0.45)
	_pose("Chest",torso*0.55)
	_pose("Head",Vector3(0.020*sin(breath_time)+0.10*jog,0.055*sin(_clock*1.1)-turn,0.035*_wave))
	for i in 2:
		var suffix := ".L" if i==0 else ".R"
		var side := float(i*2-1)
		# Oppose the leg at mid-stance without copying the foot contact curve.
		var reach := side*sin(TAU*(lerpf(0.255,0.145,jog)+0.025-phase))*_walk
		var wave := _wave if i==1 else 0.0
		_arm_pose(suffix,-side,reach,jog,wave,beat)

# Rotate the full arm into the gesture plane before bending the elbow.
# The arm and forearm rest angles differ in the imported A-pose.
func _arm_pose(suffix: String, side: float, reach: float, jog: float, wave: float, beat: float) -> void:
	var shoulder_rest := atan2(0.08415,0.2397)
	var elbow_rest := atan2(0.05865,0.2295)
	var breath := sin(breath_time)
	var swing := reach
	var pitch := -0.10+0.27*swing+jog*(-0.24+0.08*swing)+0.014*breath
	var spread := 0.19+0.025*breath+0.018*side*sin(_clock*0.83)+0.045*_walk+0.035*jog+0.38*_sit*(1.0-_sit)
	var twist := -0.075-0.06*jog
	var bend := 0.29+0.035*sin(breath_time+side)+_walk*(0.14+0.12*swing)+jog*(0.88+0.06*swing+0.075*side*cos(TAU*(phase-0.17)))
	var wrist := 0.045*sin(TAU*phase)*side*_walk+0.07*jog
	var roll := 0.0
	pitch = lerpf(pitch,0.46,_sit)
	bend = lerpf(bend,0.86,_sit)
	twist = lerpf(twist,-0.38,_sit)
	roll -= 0.85*_sit
	var rhythm := cos(_clock*6.0)
	pitch += 0.22*_dance+side*0.16*beat
	spread += 0.64*_dance-side*0.32*beat
	twist += (0.90+side*0.25*rhythm)*_dance
	bend += (0.71+side*0.30*rhythm)*_dance
	wrist += side*0.14*beat
	var greeting := sin(gesture_time*7.0+0.55*sin(gesture_time*2.1))*(0.78+0.22*cos(gesture_time*2.8))
	pitch = lerpf(pitch,0.13,wave)
	spread = lerpf(spread,1.26+0.042*greeting,wave)
	twist = lerpf(twist,1.36,wave)
	bend = lerpf(bend,1.40+0.16*greeting,wave)
	wrist += wave*0.29*sin(gesture_time*7.0-0.55+0.55*sin(gesture_time*2.1))
	var upper := Basis(Vector3.BACK,side*spread)*Basis(Vector3.RIGHT,-pitch)*Basis(Vector3.UP,side*twist)
	var lower := Basis(Vector3.RIGHT,-bend)*Basis(Vector3.UP,side*roll)
	_axis_pose("UpperArm"+suffix,upper*Basis(Vector3.BACK,-side*shoulder_rest))
	_axis_pose("Forearm"+suffix,Basis(Vector3.BACK,side*shoulder_rest)*lower*Basis(Vector3.BACK,-side*elbow_rest))
	_axis_pose("Hand"+suffix,Basis(Vector3.BACK,side*elbow_rest)*Basis(Vector3.RIGHT,-wrist)*Basis(Vector3.BACK,-side*0.12))

var _expression := ShaderMaterial.new()
var _blink_time := 2.4
var _blink_index := 0
var _sway := Vector2.ZERO
var _sway_velocity := Vector2.ZERO
var _last_heading := 0.0
const DIGITS := ["Index","Middle","Ring","Little","Thumb"]

func _details(delta: float, jog: float, beat: float) -> void:
	_blink_time -= delta
	if _blink_time < -0.19:
		_blink_index = (_blink_index+1)%5
		_blink_time = [3.8,2.7,4.2,0.22,3.3][_blink_index]
	var blink := smoothstep(0.0,0.073,-_blink_time)*(1.0-smoothstep(0.082,0.19,-_blink_time))
	_expression.set_shader_parameter("blink",blink)
	_expression.set_shader_parameter("smile",clampf(0.17+0.12*sin(breath_time)+0.72*_wave+0.58*_dance,0,1))
	# Short substeps keep the damped hair response stable on a stalled frame.
	var turn_rate := clampf(angle_difference(_last_heading,rotation.y)/maxf(delta,0.001),-5,5)
	_last_heading = rotation.y
	var target := Vector2(0.095*_walk*sin(TAU*phase)+0.14*beat-0.032*turn_rate+0.018*sin(breath_time),
		0.16*jog+0.065*_walk*sin(2.0*TAU*phase)+0.012*cos(breath_time))
	var remaining := minf(delta,0.1)
	while remaining>0.0:
		var dt := minf(remaining,1.0/120.0)
		_sway_velocity += ((target-_sway)*265.0-_sway_velocity*17.0)*dt
		_sway += _sway_velocity*dt
		remaining -= dt
	_axis_pose("Cascade",Basis.from_euler(Vector3(_sway.y,0,_sway.x)))
	for side in [-1,1]:
		var suffix := ".L" if side==1 else ".R"
		_axis_pose("Lock"+suffix,Basis.from_euler(Vector3(-0.28*_sway.y,0,0.53*_sway.x+side*0.16*_sway.y)))
		var open := _wave if side<0 else 0.0
		for i in 5:
			var curl := (0.054+0.026*i+0.06*_walk+0.27*jog+0.045*_dance+0.022*sin(breath_time+0.4*i))*(1.0-open)
			var spread := open*(1.5-i)*0.062
			if i==4:
				curl *= 0.48
				spread = 0.12*open-0.09*jog
			_axis_pose(DIGITS[i]+suffix,Basis.from_euler(Vector3(-spread,0,-side*curl)))
			_axis_pose(DIGITS[i]+"Tip"+suffix,Basis(Vector3.BACK,-side*curl*0.86))
