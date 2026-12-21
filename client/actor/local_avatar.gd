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

func animate(speed: float, action: String, delta: float) -> void:
	super.animate(speed,action,delta)
	if not street or not street.visible:
		return
	var root_index: int = indices["Hips"]
	var offset := _hips.position-Vector3(0,0.915,0)
	offset.y += 0.036*_sit
	skeleton.set_bone_pose_position(root_index,skeleton.get_bone_rest(root_index).origin+FLIP*offset)
	_pose("Hips",_hips.rotation)
	_pose("Spine",_chest.rotation*0.45)
	_pose("Chest",_chest.rotation*0.55)
	_pose("Head",_head.rotation)
	for i in 2:
		var suffix := ".L" if i==0 else ".R"
		var side := float(i*2-1)
		var upper := _arms[i].rotation
		upper.z -= side*0.22
		_pose("UpperArm"+suffix,upper)
		_pose("Forearm"+suffix,_elbows[i].rotation+Vector3(0,0,-side*0.055))
		_pose("Thigh"+suffix,_legs[i].rotation-Vector3(0,0,side*0.022))
		_pose("Shin"+suffix,_knees[i].rotation)
		_pose("Foot"+suffix,Vector3(-0.45*(_legs[i].rotation.x+_knees[i].rotation.x),0,0))
