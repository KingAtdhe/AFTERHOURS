extends SkeletonModifier3D
## The skeleton of a whole person (shape.gd). The clips belong to one shared skeleton
## for women and one for men; after every animation step the joints take the places they
## have in this body, and the hips rise or sink by just as much as keeps the lower foot at
## the height the clip gave it: standing, walking, on a chair or on the floor.
var _moves := []     # [bone, its place under the parent]
var _feet := []
var _hips := -1
var _aside := Vector3.ZERO
## People in a dress sit with their knees together.
var knees := false
## Hands that meet on the clip's body (at the face, at each other, on a knee) meet on
## this one too, although arms, neck and legs have other lengths.
const FACE := {"female":[Vector3(.047,.842,0),Vector3(.047,.861,0),Vector3(.047,.884,0),Vector3(.047,.898,0),Vector3(.047,.922,0)],
	"male":[Vector3(.055,.797,0),Vector3(.055,.820,0),Vector3(.055,.842,0),Vector3(.055,.862,0),Vector3(.055,.886,0)]}
## 1 while two people do something together: their hands meet in the room, not on the body.
var together := 0.0
var room := 0.0
var _driver: Node
var _arms := []                       # per side: arm, forearm, hand, middle knuckle, last joint of the middle finger, shin
var _head := -1
var _face_of := ""
var _marks0 := PackedVector3Array()   # chin to brow under the head joint, of the clip and of this person
var _marks1 := PackedVector3Array()
var _palms := PackedVector3Array([Vector3.ZERO,Vector3.ZERO])
var _place := PackedVector3Array([Vector3.ZERO,Vector3.ZERO]) # the knuckles under the head joint
## How much higher the ankle lies over the sole than in the clips: heels, bare feet.
var sole := 0.0
var _seated := 0.0
## Heel and ball under the ankle, tip of the shoe under the toes: of the clip's body and
## of this one. The lowest of them touches the ground, whatever way the foot is turned.
var _soles0 := []
var _soles1 := []
var _toes := PackedInt32Array()
## Sitting down and getting up the shoes stay where they stand in the room and step over
## one after the other: [seconds from, until] for the left and the right one.
const STEPS := [[.26,.58],[.44,.80]]
var _was_on := ""
var _since := 9.0
var _planted := [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _step_from := [Transform3D.IDENTITY,Transform3D.IDENTITY]
var _legs := []       # per side: thigh, shin, foot
## Length of the legs, 1 is the skeleton of the clips.
var legs := 1.0

## head: whose face it is, when head and clothes are of two people.
static func fit(rig: Skeleton3D, model: String, head := "") -> void:
	for old in rig.find_children("Build*","SkeletonModifier3D",false,false):
		if old.get_meta("model") == model+"|"+head:
			return
		rig.remove_child(old)
		old.free()
	var made: SkeletonModifier3D = load("res://actor/build.gd").new()
	made.name = "Build"
	made.set_meta("model",model+"|"+head)
	made._face_of = head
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
		elif parent >= 0 and shape.has_joint(model,name.replace("mixamorig","").trim_prefix(":").trim_prefix("_")):
			_moves.append([bone,rig.get_bone_global_rest(parent).basis.inverse()*(shape.joint(rig,model,bone)-shape.joint(rig,model,parent))])
		if name.ends_with("Foot"):
			_feet.append(bone)

	_measure_arms(rig,model,shape)
	for side: String in ["Left","Right"]:
		var row := PackedInt32Array([rig.find_bone("mixamorig_"+side+"UpLeg"),rig.find_bone("mixamorig_"+side+"Leg"),rig.find_bone("mixamorig_"+side+"Foot")])
		if not -1 in row:
			_legs.append(row)
	if _legs.size() == 2:
		for row: PackedInt32Array in _legs:
			sole += .5*(shape.joint(rig,model,row[2]).y-rig.get_bone_global_rest(row[2]).origin.y)
	_measure_soles(rig,model,shape)
	_measure_hang(rig,model,shape)
	var own := 0.0
	var usual := 0.0
	for pair: Array in [["LeftUpLeg","LeftLeg"],["LeftLeg","LeftFoot"]]:
		var a := rig.find_bone("mixamorig_"+pair[0])
		var b := rig.find_bone("mixamorig_"+pair[1])
		if a >= 0 and b >= 0:
			own += shape.joint(rig,model,a).distance_to(shape.joint(rig,model,b))
			usual += rig.get_bone_global_rest(a).origin.distance_to(rig.get_bone_global_rest(b).origin)
	if usual > 0.0:
		legs = own/usual

## "whole:lena+noor": the clothes of Lena over the trousers and shoes of Noor.
static func _mesh(model: String, below: bool) -> Mesh:
	var who := model.trim_prefix("whole:").split("+")
	return load("res://assets/people/whole/%s.res"%who[-1 if below else 0]) as Mesh

static func _points(model: String, below: bool) -> PackedVector3Array:
	return _mesh(model,below).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]

func _measure_soles(rig: Skeleton3D, model: String, shape: Script) -> void:
	var points := _points(model,true)
	for i in _legs.size():
		var foot: int = _legs[i][2]
		var toe := rig.find_bone("mixamorig_"+["LeftToeBase","RightToeBase"][i])
		_toes.append(toe)
		if toe < 0:
			_soles0.clear()
			return
		var at := [rig.get_bone_global_rest(foot),rig.get_bone_global_rest(toe)]
		var joints: Dictionary = _mesh(model,true).get_meta("joints")
		var side_of: String = ["Left","Right"][i]
		var own := [joints[side_of+"Foot"],joints[side_of+"ToeBase"]] # where the shoes were made
		var back: float = own[0].x-.02
		var tip: float = own[1].x+.02
		var side := signf(own[0].z)
		for p in points:
			if p.y < .012 and p.z*side > 0.0:
				back = minf(back,p.x)
				tip = maxf(tip,p.x)
		back = maxf(back,own[0].x-.05)
		tip = minf(tip,own[1].x+.075)
		var turn0: Basis = at[0].basis.orthonormalized().inverse()
		var turn1: Basis = at[1].basis.orthonormalized().inverse()
		_soles0.append([turn0*(Vector3(at[0].origin.x-.035,0,at[0].origin.z)-at[0].origin),turn0*(Vector3(at[1].origin.x,0,at[1].origin.z)-at[0].origin),turn1*(Vector3(at[1].origin.x+.045,0,at[1].origin.z)-at[1].origin)])
		_soles1.append([turn0*(Vector3(back,0,own[0].z)-own[0]),turn0*(Vector3(own[1].x,0,own[1].z)-own[0]),turn1*(Vector3(tip,0,own[1].z)-own[1])])

## Height of the lowest point of one shoe, with the measures of the clip or this person's.
func _lowest(rig: Skeleton3D, i: int, soles: Array) -> float:
	var foot := rig.get_bone_global_pose(_legs[i][2])
	if soles.size() < 2:
		return foot.origin.y
	var toe := rig.get_bone_global_pose(_toes[i])
	return minf(minf((foot*(soles[i][0] as Vector3)).y,(foot*(soles[i][1] as Vector3)).y),(toe*(soles[i][2] as Vector3)).y)

func _measure_arms(rig: Skeleton3D, model: String, shape: Script) -> void:
	_head = rig.find_bone("mixamorig_Head")
	for side: String in ["Left","Right"]:
		var row := PackedInt32Array()
		for part: String in ["Arm","ForeArm","Hand","HandMiddle1","HandMiddle3","Leg"]:
			row.append(rig.find_bone("mixamorig_"+side+part))
		if -1 in row or _head < 0:
			_arms.clear()
			return
		_arms.append(row)
	var mesh := load("res://assets/people/whole/%s.res"%model.trim_prefix("whole:").get_slice("+",0)) as Mesh
	# How much further the chest or the belly reaches than on the clip's body.
	for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(point.z) < .07 and point.y > .56 and point.y < .74:
			room = maxf(room,point.x-.075)
	room = clampf(room,0.0,.05)
	var raised := 0.0
	if _face_of:
		raised = preload("res://actor/whole_mix.gd").lift(load("res://assets/people/whole/%s.res"%_face_of),mesh)
		mesh = load("res://assets/people/whole/%s.res"%_face_of) as Mesh
	if not mesh.has_meta("face"):
		return
	var own: Vector3 = mesh.get_meta("joints").Head
	var who := "female" if rig.get_bone_global_rest(_head).origin.y > .844 else "male"
	var turn := rig.get_bone_global_rest(_head).basis.orthonormalized().inverse()
	for i in 5:
		_marks0.append(turn*((FACE[who][i] as Vector3)-rig.get_bone_global_rest(_head).origin))
		_marks1.append(turn*((mesh.get_meta("face").marks[i] as Vector3)+Vector3(0,raised,0)-own))

func _process_modification_with_delta(delta: float) -> void:
	var rig := get_skeleton()
	if not rig or _hips < 0:
		return
	var holding := false
	if not _driver:
		_driver = rig
		while _driver and not _driver.has_method("active_role"):
			_driver = _driver.get_parent()
	if not _arms.is_empty():
		holding = _touching(rig,delta)
	var before := INF
	for i in _legs.size():
		_soles[i] = maxf(0.0,_lowest(rig,i,_soles0)) # some steps of the clips go into the ground
		before = minf(before,_soles[i])
	# On a chair or on the ground the hips stay where the clip has them, on the seat,
	# and the feet look for the floor.
	var on: String = _driver.active_role() if _driver else ""
	_seated = move_toward(_seated,1.0 if on == "sit" or on == "sit_ground" else 0.0,delta/(.75 if on == "sit" or _was_on == "sit" else .35))
	for move: Array in _moves:
		rig.set_bone_pose_position(move[0],move[1])
	if knees:
		_close_knees(rig)
	_ease(rig,on,delta)
	var after := INF
	for i in _legs.size():
		after = minf(after,_lowest(rig,i,_soles1))
	var above := Transform3D.IDENTITY if rig.get_bone_parent(_hips) < 0 else rig.get_bone_global_pose(rig.get_bone_parent(_hips))
	var up := lerpf(before-after,0.0,smoothstep(0.0,1.0,_seated)) if before < INF else 0.0
	rig.set_bone_pose_position(_hips,rig.get_bone_pose_position(_hips)+above.basis.inverse()*(Vector3(room*together*(_driver.leaning if _driver else 0.0),up,0)+_aside))
	if _seated > 0.0:
		for i in _legs.size():
			var foot := rig.get_bone_global_pose(_legs[i][2]).origin
			_reach(rig,_legs[i],foot+Vector3.UP*(_soles[i]-_lowest(rig,i,_soles1)))
		# Half way down the legs of some are too short for the hips of the clip.
		var short := INF
		for i in _legs.size():
			short = minf(short,_lowest(rig,i,_soles1)-_soles[i])
		if short > .002 and short < INF and on != "sit":
			rig.set_bone_pose_position(_hips,rig.get_bone_pose_position(_hips)+above.basis.inverse()*Vector3(0,-short,0))
	_step_over(rig,on,delta)
	if holding:
		_hold(rig)

## Between standing and sitting the body slides to its seat; the shoes do not.
func _step_over(rig: Skeleton3D, on: String, delta: float) -> void:
	if on != _was_on:
		_since = 0.0 if (on == "sit" and _was_on in ["idle","walk"]) or (_was_on == "sit" and on == "idle") else 9.0
		_step_from[0] = _planted[0]
		_step_from[1] = _planted[1]
		_was_on = on
	_since += delta
	if _since < 1.0 and _arms.size() == 2: # the weight goes forward over the feet
		var spine := rig.get_bone_parent(rig.get_bone_parent(rig.get_bone_parent(rig.get_bone_parent(_arms[0][0]))))
		if spine > 0:
			var bow := sin(PI*smoothstep(0.0,1.0,_since))
			_turn(rig,spine,Basis(Vector3.FORWARD,.52*bow)*rig.get_bone_global_pose(spine).basis)
			_turn(rig,_head,Basis(Vector3.FORWARD,-.30*bow)*rig.get_bone_global_pose(_head).basis)
			if on != "sit": # the arms hang down while the body leans
				for row: PackedInt32Array in _arms:
					_turn(rig,row[0],Basis(Vector3.FORWARD,-.45*bow)*rig.get_bone_global_pose(row[0]).basis)
	var there := rig.global_transform
	for i in _legs.size():
		var place := rig.get_bone_global_pose(_legs[i][2])
		if _since < STEPS[i][1]:
			var t := clampf((_since-STEPS[i][0])/(STEPS[i][1]-STEPS[i][0]),0.0,1.0)
			var old: Transform3D = there.affine_inverse()*(_step_from[i] as Transform3D)
			if old.origin.distance_to(place.origin) < .6: # not somebody who was moved elsewhere
				t = smoothstep(0.0,1.0,t)
				var goal := old.origin.lerp(place.origin,t)+Vector3.UP*.035*sin(PI*t)
				var turn := old.basis.get_rotation_quaternion().slerp(place.basis.get_rotation_quaternion(),t)
				_reach(rig,_legs[i],goal)
				_turn(rig,_legs[i][2],Basis(turn))
				continue
		_planted[i] = there*place

# What the hands of the clip are near to, noted before the joints move. The strengths come and go with the distance, so nothing jumps.
var _face := PackedVector3Array([Vector3.ZERO,Vector3.ZERO])
var _on_face := PackedFloat32Array([0.0,0.0])
var _on_knee := PackedFloat32Array([0.0,0.0])
var _knee := PackedVector3Array([Vector3.ZERO,Vector3.ZERO])
var _on_hand := 0.0
var _shoulders := PackedFloat32Array([0.0,0.0])
var _soles := PackedFloat32Array([0.0,0.0])
var _between := Vector3.ZERO

func _touching(rig: Skeleton3D, delta: float) -> bool:
	together = move_toward(together,1.0 if _driver and _driver.paired else 0.0,delta*3.5)
	var head := rig.get_bone_global_pose(_head)
	var any := together > 0.0
	for i in 2:
		var row: PackedInt32Array = _arms[i]
		var hand := rig.get_bone_global_pose(row[3]).origin # the knuckles, not the wrist: hands differ in length
		_palms[i] = hand
		_on_face[i] = 0.0
		_shoulders[i] = rig.get_bone_global_pose(row[0]).origin.y
		_place[i] = head.affine_inverse()*hand
		if _marks0.size() == 5:
			var palm := _place[i]
			var tip := head.affine_inverse()*rig.get_bone_global_pose(row[4]).origin
			# Which part of the hand, and which part of the face?
			var best := INF
			for k in 5:
				for spot: Vector3 in [palm,tip]:
					var far := spot.distance_to(_marks0[k])
					if far < best:
						best = far
						_face[i] = _marks1[k]-_marks0[k]
			_on_face[i] = 1.0-smoothstep(.055,.15,best)
			if _on_face[i] > 0.0: # between two marks the way lies between theirs
				var sum := Vector3.ZERO
				var share := 0.0
				for k in 5:
					var near := minf(palm.distance_squared_to(_marks0[k]),tip.distance_squared_to(_marks0[k]))
					var part := 1.0/(near*near+.0000004)
					sum += (_marks1[k]-_marks0[k])*part
					share += part
				_face[i] = sum/share
				any = true
		var shin := rig.get_bone_global_pose(row[5]).origin
		_knee[i] = hand-shin
		_on_knee[i] = 1.0-smoothstep(.10,.18,_knee[i].length())
		any = any or _on_knee[i] > 0.0
	_between = _palms[1]-_palms[0]
	_on_hand = 1.0-smoothstep(.09,.19,_between.length())
	return any or _on_hand > 0.0

func _hold(rig: Skeleton3D) -> void:
	var head := rig.get_bone_global_pose(_head)
	var now0 := rig.get_bone_global_pose(_arms[0][3]).origin
	var now1 := rig.get_bone_global_pose(_arms[1][3]).origin
	var middle := (now0+now1)*.5
	for i in 2:
		var hand := now0 if i == 0 else now1
		var goal := hand
		if _on_hand > 0.0:
			goal = goal.lerp(middle+_between*(-.5 if i == 0 else .5),_on_hand*(1.0-_on_face[i]))
		if _on_knee[i] > 0.0:
			goal = goal.lerp(rig.get_bone_global_pose(_arms[i][5]).origin+_knee[i],_on_knee[i])
		if _on_face[i] > 0.0:
			goal = goal.lerp(head*(_place[i]+_face[i]),_on_face[i])
		if together > 0.0:
			var meet := _palms[i]
			if _driver and _driver.embracing != Vector3.ZERO: # on the other's shoulder or back, which lies as low as one's own
				meet += _driver.embracing+Vector3(0,clampf(rig.get_bone_global_pose(_arms[i][0]).origin.y-_shoulders[i],-.08,0.0),0)
			goal = goal.lerp(meet,together)
		if goal.distance_squared_to(hand) > .000001:
			_reach(rig,_arms[i],rig.get_bone_global_pose(_arms[i][2]).origin+goal-hand)

## Shoulder and elbow turn so that the wrist comes to goal; the hand keeps its direction.
func _reach(rig: Skeleton3D, row: PackedInt32Array, goal: Vector3) -> void:
	var arm := rig.get_bone_global_pose(row[0])
	var fore := rig.get_bone_global_pose(row[1])
	var hand := rig.get_bone_global_pose(row[2])
	var a := arm.origin.distance_to(fore.origin)
	var b := fore.origin.distance_to(hand.origin)
	var line := goal-arm.origin
	var far := clampf(line.length(),absf(a-b)*1.15,(a+b)*.995)
	line = line.normalized()
	var out := fore.origin-arm.origin # the elbow stays on the side where it is
	out -= line*out.dot(line)
	if out.length_squared() < .0000001 or far < .0001:
		return
	out = out.normalized()
	var along := (a*a+far*far-b*b)/(2.0*far)
	var elbow := arm.origin+line*along+out*sqrt(maxf(a*a-along*along,0.0))
	var wrist := arm.origin+line*far
	_turn(rig,row[0],Basis(Quaternion((fore.origin-arm.origin).normalized(),(elbow-arm.origin).normalized()))*arm.basis.orthonormalized())
	_turn(rig,row[1],Basis(Quaternion((hand.origin-fore.origin).normalized(),(wrist-elbow).normalized()))*fore.basis.orthonormalized())
	_turn(rig,row[2],hand.basis)

# ------------------------------------------------------------------------ posture
## The clips stand with bent knees and hold the arms away from the body, as somebody does
## who is about to lift something. Standing, the knees are nearly straight and the arms
## hang close to the sides; arm_room.gd then moves them out again where a coat or a hip is.
const LEAST := .07            # radians between the upper arm and the vertical, seen from the front
var _hang := PackedVector2Array([Vector2(.12,.03),Vector2(.12,.03)]) # for this body: upper arm, forearm
var _stands := 0.0

## How far out elbow and hand have to hang so that they lie beside the waist and the hip,
## with whatever this person wears. In the modelled pose the arms are stretched out to the
## sides, so everything below them is trunk, coat or leg.
func _measure_hang(rig: Skeleton3D, model: String, shape: Script) -> void:
	var points := _points(model,false)
	for i in _arms.size():
		var from: Vector3 = shape.joint(rig,model,_arms[i][0])
		var upper: float = from.distance_to(shape.joint(rig,model,_arms[i][1]))
		var lower: float = (shape.joint(rig,model,_arms[i][1]) as Vector3).distance_to(shape.joint(rig,model,_arms[i][2]))
		var palm: float = (shape.joint(rig,model,_arms[i][2]) as Vector3).distance_to(shape.joint(rig,model,_arms[i][3]))
		var side := signf(from.z)
		var waist := 0.0
		var hip := 0.0
		for p in points:
			var down := from.y-p.y
			if p.z*side <= 0.0 or absf(p.x-from.x) > .07:
				continue
			if absf(down-upper) < .035:
				waist = maxf(waist,p.z*side)
			if down > upper+lower*.55 and down < upper+lower+palm*1.6:
				hip = maxf(hip,p.z*side)
		if "+" in model: # wide trousers of somebody else
			for p in _points(model,true):
				var down := from.y-p.y
				if p.z*side > 0.0 and absf(p.x-from.x) < .07 and down > upper+lower*.55 and down < upper+lower+palm*1.6:
					hip = maxf(hip,p.z*side)
		var elbow := maxf(waist+.019,absf(from.z)+upper*sin(LEAST))
		var out := clampf(asin(clampf((elbow-absf(from.z))/upper,-1.0,1.0)),LEAST,.34)
		elbow = absf(from.z)+upper*sin(out)
		_hang[i] = Vector2(out,clampf(asin(clampf((hip+.026-elbow)/(lower+palm),-1.0,1.0)),-.12,.27))

func _ease(rig: Skeleton3D, on: String, delta: float) -> void:
	var paired: bool = _driver and _driver.paired
	_stands = move_toward(_stands,0.0 if on in ["walk","run","sit","sit_ground"] or paired else 1.0,delta*4.0)
	if _stands > 0.0 and _legs.size() == 2:
		_straighten(rig)
	if paired or _arms.size() != 2 or on in ["sit","sit_ground"] or _seated > 0.0:
		return
	for i in 2:
		var row: PackedInt32Array = _arms[i]
		var arm := rig.get_bone_global_pose(row[0])
		var way := (rig.get_bone_global_pose(row[2]).origin-arm.origin).normalized()
		# Only arms that hang; whatever is lifted, stretched or on the hip is meant so.
		var hanging := smoothstep(.70,.88,-way.y)*(1.0-_on_face[i])*(1.0-_on_knee[i])*(1.0-_on_hand)
		if hanging <= 0.0:
			continue
		var side := -1.0 if i == 0 else 1.0       # z is to the side, x ahead
		for part: Array in [[row[0],row[1],_hang[i].x],[row[1],row[2],_hang[i].y]]:
			var from := rig.get_bone_global_pose(part[0])
			var line := (rig.get_bone_global_pose(part[1]).origin-from.origin).normalized()
			var out := atan2(line.z*side,-line.y)
			var turn := maxf(0.0,out-float(part[2]))*hanging
			_turn(rig,part[0],Basis(Vector3.RIGHT,turn*side)*from.basis)

## Longer legs under the same feet: the hips rise until the knees are almost straight.
func _straighten(rig: Skeleton3D) -> void:
	var rise := INF
	var feet: Array[Vector3] = []
	for row: PackedInt32Array in _legs:
		var hip := rig.get_bone_global_pose(row[0]).origin
		var knee := rig.get_bone_global_pose(row[1]).origin
		var foot := rig.get_bone_global_pose(row[2]).origin
		var a := hip.distance_to(knee)
		var b := knee.distance_to(foot)
		var bent := (knee-hip).angle_to(foot-knee)
		feet.append(foot)
		# A real crouch, a bow or a lifted leg stays as it is.
		var want := lerpf(minf(bent,.10),bent,smoothstep(.42,.75,bent))
		var far := sqrt(a*a+b*b+2.0*a*b*cos(want))
		var flat := Vector2(hip.x-foot.x,hip.z-foot.z).length()
		rise = minf(rise,sqrt(maxf(far*far-flat*flat,0.0))-(hip.y-foot.y))
	if rise <= 0.0 or absf(feet[0].y-feet[1].y) > .05:
		return
	rise *= _stands
	var above := Transform3D.IDENTITY if rig.get_bone_parent(_hips) < 0 else rig.get_bone_global_pose(rig.get_bone_parent(_hips))
	rig.set_bone_pose_position(_hips,rig.get_bone_pose_position(_hips)+above.basis.inverse()*Vector3(0,rise,0))
	for i in 2:
		_reach(rig,_legs[i],feet[i])

func _close_knees(rig: Skeleton3D) -> void:
	for side: String in ["Left","Right"]:
		var thigh := rig.find_bone("mixamorig_"+side+"UpLeg")
		var shin := rig.find_bone("mixamorig_"+side+"Leg")
		var foot := rig.find_bone("mixamorig_"+side+"Foot")
		if thigh < 0 or shin < 0 or foot < 0:
			return
		var hip := rig.get_bone_global_pose(thigh)
		var way := rig.get_bone_global_pose(shin).origin-hip.origin
		var flat := Vector2(way.x,way.z)
		var seated := smoothstep(.45,.85,flat.length()/maxf(way.length(),.001))*float(way.x > 0.0) # +x is ahead
		if seated <= 0.0:
			continue
		var want := atan2(-hip.origin.z*.72,flat.length()) # the knee comes to the middle
		var turn := Basis(Vector3.UP,-angle_difference(atan2(way.z,way.x),want)*seated)
		var lower := rig.get_bone_global_pose(shin)
		var sole := rig.get_bone_global_pose(foot).basis
		_turn(rig,thigh,turn*hip.basis)
		# The lower leg hangs as before, straight down from the new knee.
		_turn(rig,shin,turn.slerp(Basis.IDENTITY,.35)*lower.basis)
		_turn(rig,foot,sole)

func _turn(rig: Skeleton3D, bone: int, wanted: Basis) -> void:
	var above := rig.get_bone_global_pose(rig.get_bone_parent(bone)).basis.orthonormalized()
	rig.set_bone_pose_rotation(bone,(above.inverse()*wanted.orthonormalized()).get_rotation_quaternion())
