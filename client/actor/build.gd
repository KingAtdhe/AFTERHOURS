extends SkeletonModifier3D
## The build of a person of one's own (BUILD in person.gd). The clips belong to a
## stockier skeleton; after every animation step the bones move apart along the legs
## and closer along the spine, the head gets its size, and the hips rise by just as
## much as keeps the lower foot at the height the clip gave it: standing, walking,
## on a chair or on the floor.
var _moves := []     # [bone, its place under the parent]
var _legs := []      # [thigh, knee, ankle]
var _hips := -1
var _sizes := []     # [bone, size]: the head and both hands

static func fit(rig: Skeleton3D, build: Dictionary) -> void:
	for old in rig.find_children("Build*","SkeletonModifier3D",false,false):
		rig.remove_child(old)
		old.free()
	var made: SkeletonModifier3D = load("res://actor/build.gd").new()
	made.name = "Build"
	made._measure(rig,build)
	rig.add_child(made)
	rig.move_child(made,0) # before the arms look for the clothes

func _measure(rig: Skeleton3D, build: Dictionary) -> void:
	var person := preload("res://actor/person.gd")
	var legs := {"Left":{}, "Right":{}}
	for bone in rig.get_bone_count():
		var part: Array = person.part_of(rig,bone)
		if part[0] == "Hips":
			_hips = bone
		elif part[0] in ["Head","Hand"]:
			_sizes.append([bone,Vector3.ONE*float(build[String(part[0]).to_lower()])])
		if part[0] in ["UpLeg","Leg","Foot"] and part[1]:
			legs[part[1]][part[0]] = bone
		var long: float = build.long.get(part[0],1.0)
		if long == 1.0:
			continue
		var place := rig.get_bone_global_rest(bone)
		for child in rig.get_bone_children(bone):
			var way := rig.get_bone_global_rest(child).origin-place.origin
			if part[0] in ["Shoulder","Arm","ForeArm"]: # they lie sideways in the modelled pose
				way.z *= long
				if part[0] == "Shoulder":
					way.y -= build.drop
			else:
				way.y *= long
			_moves.append([child,place.basis.inverse()*way])
	for side: Dictionary in legs.values():
		if side.size() == 3:
			_legs.append([side.UpLeg,side.Leg,side.Foot])

func _process_modification_with_delta(_delta: float) -> void:
	var rig := get_skeleton()
	if not rig or _hips < 0:
		return
	var before := INF
	for leg: Array in _legs:
		before = minf(before,rig.get_bone_global_pose(leg[2]).origin.y)
	for move: Array in _moves:
		rig.set_bone_pose_position(move[0],move[1])
	for size: Array in _sizes:
		rig.set_bone_pose_scale(size[0],size[1])
	var after := INF
	for leg: Array in _legs:
		after = minf(after,rig.get_bone_global_pose(leg[2]).origin.y)
	if before < INF:
		var above := Transform3D.IDENTITY if rig.get_bone_parent(_hips) < 0 else rig.get_bone_global_pose(rig.get_bone_parent(_hips))
		rig.set_bone_pose_position(_hips,rig.get_bone_pose_position(_hips)+above.basis.inverse()*Vector3(0,before-after,0))
