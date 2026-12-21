extends "res://actor/avatar.gd"

var street: Node3D
var skeleton: Skeleton3D
var indices := {}
var frames := {}
const FLIP := Basis(Vector3.UP, PI)

func set_street(enabled: bool) -> void:
	if enabled and not street:
		street = preload("res://actor/street.glb").instantiate()
		add_child(street)
		street.rotation.y = PI
		skeleton = street.find_children("*","Skeleton3D",true,false)[0]
		for i in skeleton.get_bone_count():
			var key := skeleton.get_bone_name(i)
			indices[key] = i
			var parent := skeleton.get_bone_parent(i)
			frames[key] = Basis.IDENTITY if parent < 0 else skeleton.get_bone_global_rest(parent).basis.orthonormalized()
	if street:
		street.visible = enabled
	_rig.visible = not enabled
	animate(0,"",0)

# Express a character-space rotation in each imported bone's parent rest frame.
func _pose(key: String, angles: Vector3) -> void:
	var i: int = indices[key]
	var frame: Basis = frames[key]
	var delta_basis := frame.transposed()*FLIP*Basis.from_euler(angles)*FLIP.transposed()*frame
	skeleton.set_bone_pose_rotation(i,(delta_basis*skeleton.get_bone_rest(i).basis).get_rotation_quaternion())

var phase := 0.0
var breath_time := 0.0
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
	super.animate(speed,action,delta)
	if not street or not street.visible:
		return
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
	var turn := (left.x-right.x)*0.12
	var torso := Vector3(-0.15*jog+0.012*sin(breath_time)-0.06*_sit,turn-0.29*beat,-0.10*beat)
	_pose("Spine",torso*0.45)
	_pose("Chest",torso*0.55)
	_pose("Head",Vector3(0.020*sin(breath_time)+0.10*jog,0.055*sin(_clock*1.1)-turn,0.035*_wave))
	for i in 2:
		var suffix := ".L" if i==0 else ".R"
		var side := float(i*2-1)
		var reach := left.x if i==0 else right.x
		var wave := _wave if i==1 else 0.0
		var arm := -0.10-reach*(1.0+0.32*jog)-0.25*jog+0.65*_sit+0.36*_dance
		var raise := -0.07+0.009*sin(breath_time)+1.12*wave+0.76*_dance+side*beat*0.44
		_pose("UpperArm"+suffix,Vector3(arm,0,side*raise))
		_pose("Forearm"+suffix,Vector3(0.22+0.96*jog+0.53*_sit+0.62*_dance,0,side*(-0.055+wave*(1.56+0.19*sin(_clock*10))+_dance*0.84)))
		_pose("Hand"+suffix,Vector3(0.05*_sit,0,side*wave*0.23*sin(_clock*10-0.5)))
