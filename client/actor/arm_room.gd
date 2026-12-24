extends SkeletonModifier3D
## Keeps the hands outside the clothes. The clips were made for the bare body; a
## coat or a hoodie is wider, so a hand on the belly, behind the back or beside the
## hip would sink into it. After every animation step the arm turns about the
## shoulder just far enough to bring the hand to the surface of the cloth.
const Shape := preload("res://actor/shape.gd")
const BANDS := 24
const SECTORS := 24
const TRUNK := ["Hips","Spine","Spine1","Spine2"]
## Half the thickness of a palm and of a finger, in heights of the character.
const PARTS := ["Hips","Spine","Spine1","Spine2","LeftUpLeg","RightUpLeg"]
const PADS := {"Hand":.015, "HandMiddle1":.012, "HandIndex1":.010, "HandPinky1":.010, "HandMiddle3":.008, "HandIndex3":.008, "HandPinky3":.008, "HandThumb3":.008}
const DEEP := .11 # further inside than this it is not a hand lying on the cloth

static var _profiles := {}
## False for a dress: seated, its cloth lies on the thighs and is no wide ring round them.
var thighs := true
var _shape: Dictionary
var _to_mesh := Transform3D.IDENTITY
var _bones := {}
var _binds := {}

## Called after dressing; `clothes` are the garment meshes worn, in the body's mesh space.
static func fit(rig: Skeleton3D, body: MeshInstance3D, clothes: Array) -> void:
	for old in rig.find_children("ArmRoom*","SkeletonModifier3D",false,false):
		rig.remove_child(old)
		old.free()
	if clothes.is_empty():
		return
	var made: SkeletonModifier3D = load("res://actor/arm_room.gd").new()
	made.name = "ArmRoom"
	if made._measure(rig,body,clothes):
		rig.add_child(made)
	else:
		made.free()

func _measure(rig: Skeleton3D, body: MeshInstance3D, clothes: Array) -> bool:
	for i in body.skin.get_bind_count():
		var bone := body.skin.get_bind_bone(i)
		if bone < 0:
			bone = rig.find_bone(body.skin.get_bind_name(i))
		_bones[_plain(rig.get_bone_name(bone))] = bone
		_binds[bone] = body.skin.get_bind_pose(i)
	for side: String in ["Left","Right"]:
		for part: String in ["Arm","HandMiddle1","UpLeg","Leg"]:
			if not _bones.has(side+part):
				return false
	for part: String in TRUNK:
		if not _bones.has(part):
			return false
	# A figure (person.gd) is worked into the binds; the mesh space itself is the plain one.
	var plain: Skin = body.get_meta("plain_shape",body.get_meta("plain",body.skin))
	var hips: Transform3D = _binds[_bones.Hips]
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_pose(i) == hips:
			hips = plain.get_bind_pose(i)
			break
	_to_mesh = (Shape.rest(rig,_bones.Hips)*hips).affine_inverse()
	var key := ""
	for mesh: Mesh in clothes:
		key += "%d,"%mesh.get_instance_id()
	if not _profiles.has(key):
		# Reloaded clothes have new numbers, so old entries are never asked for again.
		if _profiles.size() > 40:
			_profiles.clear()
		_profiles[key] = _outline(rig,clothes)
	_shape = _profiles[key]
	return true

static func _plain(name: String) -> String:
	return name.replace("mixamorig","").trim_prefix(":").trim_prefix("_")

func _rest(rig: Skeleton3D, part: String) -> Vector3:
	return _to_mesh*Shape.rest(rig,_bones[part]).origin

## How far the cloth reaches from the middle of the trunk and of each thigh, by
## height and direction, in the modelled pose.
func _outline(rig: Skeleton3D, clothes: Array) -> Dictionary:
	var hips := _rest(rig,"Hips")
	var chest := _rest(rig,"LeftArm")
	var knee := _rest(rig,"LeftLeg")
	var thigh := _rest(rig,"LeftUpLeg")
	var wide := absf(chest.z)+.01
	var shape := {"low":knee.y, "high":chest.y, "hip":thigh.y, "middle":Vector3(hips.x,0,0), "trunk":PackedFloat32Array(), "Left":PackedFloat32Array(), "Right":PackedFloat32Array(), "axis":{}, "levels":{}}
	for part: String in TRUNK:
		shape.levels[part] = _rest(rig,part).y
	for side: String in ["Left","Right"]:
		shape.axis[side] = [_rest(rig,side+"UpLeg"),_rest(rig,side+"Leg")]
	for table: String in ["trunk","Left","Right"]:
		shape[table].resize(BANDS*SECTORS)
	for mesh: Mesh in clothes:
		for p: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if p.y < shape.low or p.y > shape.high or (absf(p.z) > wide and p.y > shape.high-.13): # the sleeves
				continue
			_note(shape.trunk,shape,p,p-shape.middle)
			if p.y < shape.hip:
				var side := "Left" if signf(p.z) == signf(shape.axis.Left[0].z) else "Right"
				_note(shape[side],shape,p,p-_on_axis(shape.axis[side],p.y))
	for table: String in ["trunk","Left","Right"]:
		shape[table] = _filled(shape[table])
	return shape

static func _on_axis(axis: Array, y: float) -> Vector3:
	return (axis[1] as Vector3).lerp(axis[0],(y-axis[1].y)/(axis[0].y-axis[1].y))

static func _note(table: PackedFloat32Array, shape: Dictionary, p: Vector3, off: Vector3) -> void:
	var band := clampi(int((p.y-shape.low)/(shape.high-shape.low)*BANDS),0,BANDS-1)
	var sector := int(fposmod(atan2(off.z,off.x)/TAU,1.0)*SECTORS)%SECTORS
	table[band*SECTORS+sector] = maxf(table[band*SECTORS+sector],Vector2(off.x,off.z).length())

## Coarse cloth leaves cells without a point: they take the mean of their neighbours.
static func _filled(table: PackedFloat32Array) -> PackedFloat32Array:
	for turn in 3:
		var next := table.duplicate()
		for band in BANDS:
			for sector in SECTORS:
				if table[band*SECTORS+sector] > 0.0:
					continue
				var sum := 0.0
				var count := 0
				for step: Array in [[0,1],[0,-1],[1,0],[-1,0]]:
					var b: int = band+step[0]
					if b >= 0 and b < BANDS and table[b*SECTORS+posmod(sector+step[1],SECTORS)] > 0.0:
						sum += table[b*SECTORS+posmod(sector+step[1],SECTORS)]
						count += 1
				if count > 1:
					next[band*SECTORS+sector] = sum/count
		table = next
	return table

func _reach(table: PackedFloat32Array, y: float, off: Vector3) -> float:
	var band := clampf((y-_shape.low)/(_shape.high-_shape.low)*BANDS-.5,0,BANDS-1.001)
	var turn := fposmod(atan2(off.z,off.x)/TAU,1.0)*SECTORS-.5
	var b := int(band)
	var s := floori(turn)
	var sum := 0.0
	var share := 0.0
	for i in 2:
		for k in 2:
			var part := absf(1.0-i-(band-b))*absf(1.0-k-(turn-s))
			var value := table[(b+i)*SECTORS+posmod(s+k,SECTORS)]
			if value > 0.0:
				sum += value*part
				share += part
	return sum/share if share > .2 else 0.0

func _process_modification_with_delta(_delta: float) -> void:
	var rig := get_skeleton()
	if not rig or _shape.is_empty():
		return
	var trunk := {}
	for part: String in PARTS:
		trunk[part] = _to_mesh*rig.get_bone_global_pose(_bones[part])*_binds[_bones[part]]
	var upright := {}
	for side: String in ["Left","Right"]:
		var move: Basis = (trunk.Hips as Transform3D).basis.inverse()*(trunk[side+"UpLeg"] as Transform3D).basis
		upright[side] = smoothstep(.70,.90,(move*Vector3.UP).normalized().y)
	for side: String in ["Left","Right"]:
		# Most of the time the whole hand is well clear of everything.
		var palm := (_to_mesh*rig.get_bone_global_pose(_bones[side+"HandMiddle1"])).origin
		if _out(palm,.065,trunk,upright) == Vector3.ZERO:
			continue
		var shoulder := (_to_mesh*rig.get_bone_global_pose(_bones[side+"Arm"])).origin
		for turn in 4:
			var push := Vector3.ZERO
			var at := Vector3.ZERO
			for part: String in PADS:
				if not _bones.has(side+part):
					continue
				var p := (_to_mesh*rig.get_bone_global_pose(_bones[side+part])).origin
				var out := _out(p,PADS[part],trunk,upright)
				if out.length_squared() > push.length_squared():
					push = out
					at = p
			if push.length() < .001:
				break
			_turn(rig,_bones[side+"Arm"],shoulder,at,at+push)

## The way out of the cloth for one point, zero when it is outside.
func _out(p: Vector3, pad: float, trunk: Dictionary, upright: Dictionary) -> Vector3:
	var sum := Vector3.ZERO
	var share := 0.0
	for i in TRUNK.size():
		var move: Transform3D = trunk[TRUNK[i]]
		var q := move.affine_inverse()*p
		var from: float = _shape.levels[TRUNK[i]] if i > 0 else -INF
		var to: float = _shape.levels[TRUNK[i+1]] if i+1 < TRUNK.size() else INF
		var beside := maxf(maxf(from-q.y,q.y-to),0.0)
		var weight := maxf(0.0,1.0-beside/.03)
		if weight <= 0.0:
			continue
		share += weight
		if q.y < _shape.low or q.y > _shape.high:
			continue
		if q.y < _shape.hip: # a skirt is only here while the legs hang down
			weight *= upright.Left if signf(q.z) == signf(_shape.axis.Left[0].z) else upright.Right
		sum += weight*(move.basis*_beyond(_shape.trunk,q,q-_shape.middle,pad))
	var best := sum/share if share > 0.0 else Vector3.ZERO
	for side: String in ["Left","Right"]:
		if not thighs or upright[side] > .99:
			continue
		var move: Transform3D = trunk[side+"UpLeg"]
		var q := move.affine_inverse()*p
		if q.y > _shape.low and q.y < _shape.hip:
			var ends := smoothstep(0.0,.03,minf(q.y-_shape.low,_shape.hip-q.y))
			var out: Vector3 = move.basis*_beyond(_shape[side],q,q-_on_axis(_shape.axis[side],q.y),pad)*ends*(1.0-upright[side])
			if out.length_squared() > best.length_squared():
				best = out
	return best

func _beyond(table: PackedFloat32Array, q: Vector3, off: Vector3, pad: float) -> Vector3:
	off.y = 0.0
	var far := off.length()
	var room := _reach(table,q.y,off)
	if room <= 0.0 or far < .001:
		return Vector3.ZERO
	var need := room+pad-far
	if need <= 0.0:
		return Vector3.ZERO
	return off/far*need*(1.0-smoothstep(DEEP,DEEP+.03,need))

func _turn(rig: Skeleton3D, bone: int, centre: Vector3, from: Vector3, to: Vector3) -> void:
	var a := (from-centre).normalized()
	var b := (to-centre).normalized()
	if a.cross(b).length_squared() < 1e-10:
		return
	var space := _to_mesh.basis.orthonormalized().inverse()
	var turn := Basis(Quaternion((space*a).normalized(),(space*b).normalized()))
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.orthonormalized()
	rig.set_bone_pose_rotation(bone,(parent.inverse()*turn*rig.get_bone_global_pose(bone).basis.orthonormalized()).get_rotation_quaternion())
