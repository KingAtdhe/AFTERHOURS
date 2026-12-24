extends RefCounted
## Every whole person has joints of their own. This knows where they are, and makes the
## binding that hangs a mesh of those measures on the shared skeleton (build.gd moves the
## skeleton there in every frame).
static var _joints := {}   ## "whole:<name>" -> {bone: place}
static var _skins := {}

static func know(key: String, joints: Dictionary) -> void:
	_joints[key] = joints

static func has_joint(key: String, bone: String) -> bool:
	return _joints[key].has(bone)

## A bone's place in the modelled pose; that of this person once somebody is dressed.
static func rest(rig: Skeleton3D, bone: int) -> Transform3D:
	var place := rig.get_bone_global_rest(bone)
	if rig.has_meta("joints"):
		place.origin = joint(rig,rig.get_meta("joints"),bone)
	return place

static func joint(rig: Skeleton3D, key: String, bone: int) -> Vector3:
	return _joints[key].get(String(rig.get_bone_name(bone)).replace("mixamorig","").trim_prefix(":").trim_prefix("_"),rig.get_bone_global_rest(bone).origin)

## The same binding for the new joints, with the figure worked in.
static func _bound(rig: Skeleton3D, model: String, plain: Skin, shape: String) -> Skin:
	var key := "%d:%s:%s"%[plain.get_instance_id(),model,shape]
	if not _skins.has(key):
		var made := plain.duplicate(true) as Skin
		for i in made.get_bind_count():
			var bone := made.get_bind_bone(i)
			if bone < 0:
				bone = rig.find_bone(made.get_bind_name(i))
			if bone < 0:
				continue
			var shift := Transform3D(Basis.IDENTITY,rig.get_bone_global_rest(bone).origin-joint(rig,model,bone))
			var own: Transform3D = preload("res://actor/person.gd").figure(shape,rig,bone) if shape else Transform3D.IDENTITY
			made.set_bind_pose(i,plain.get_bind_pose(i)*shift*own)
		if _skins.size() > 60:
			_skins.clear()
		_skins[key] = made
		made.set_meta("of",plain)
	return _skins[key]
