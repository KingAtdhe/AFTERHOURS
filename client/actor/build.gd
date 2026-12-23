extends SkeletonModifier3D
## The skeleton of a person of one's own (shape.gd). The clips belong to the Studio
## skeletons; after every animation step the joints take the places they have in the
## second body, and the hips rise or sink by just as much as keeps the lower foot at
## the height the clip gave it: standing, walking, on a chair or on the floor.
var _moves := []     # [bone, its place under the parent]
var _feet := []
var _hips := -1
var _aside := Vector3.ZERO

static func fit(rig: Skeleton3D, model: String) -> void:
	for old in rig.find_children("Build*","SkeletonModifier3D",false,false):
		if old.get_meta("model") == model:
			return
		rig.remove_child(old)
		old.free()
	var made: SkeletonModifier3D = load("res://actor/build.gd").new()
	made.name = "Build"
	made.set_meta("model",model)
	made._measure(rig,model)
	rig.add_child(made)
	rig.move_child(made,0) # before the arms look for the clothes

func _measure(rig: Skeleton3D, model: String) -> void:
	var shape := preload("res://actor/shape.gd")
	for bone in rig.get_bone_count():
		var parent := rig.get_bone_parent(bone)
		var name := String(rig.get_bone_name(bone))
		if name.ends_with("Hips"):
			_hips = bone
			_aside = shape.joint(rig,model,bone)-rig.get_bone_global_rest(bone).origin
			_aside.y = 0.0
		elif parent >= 0 and shape.data(model).joints.has(name.replace("mixamorig","").trim_prefix(":").trim_prefix("_")):
			_moves.append([bone,rig.get_bone_global_rest(parent).basis.inverse()*(shape.joint(rig,model,bone)-shape.joint(rig,model,parent))])
		if name.ends_with("Foot"):
			_feet.append(bone)

func _process_modification_with_delta(_delta: float) -> void:
	var rig := get_skeleton()
	if not rig or _hips < 0:
		return
	var before := INF
	for foot: int in _feet:
		before = minf(before,rig.get_bone_global_pose(foot).origin.y)
	for move: Array in _moves:
		rig.set_bone_pose_position(move[0],move[1])
	var after := INF
	for foot: int in _feet:
		after = minf(after,rig.get_bone_global_pose(foot).origin.y)
	var above := Transform3D.IDENTITY if rig.get_bone_parent(_hips) < 0 else rig.get_bone_global_pose(rig.get_bone_parent(_hips))
	rig.set_bone_pose_position(_hips,rig.get_bone_pose_position(_hips)+above.basis.inverse()*(Vector3(0,before-after,0)+_aside))
