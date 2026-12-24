extends Node3D
## A single indexed mesh skinned to a local Skeleton3D.
## Local forward is -Z. The parent owns translation and calls animate each frame.

const SKIN := [Color("c7855f"), Color("f5c5a5"), Color("975538"), Color("61372e")]
const HAIR := [Color("231c32"), Color("873c2a"), Color("e6c690"), Color("623477")]
const TOP := [Color("127a80"), Color("f3e7d0"), Color("a47cd8"), Color("ba374e")]
const BOTTOM := [Color("283551"), Color("211e30"), Color("42344e"), Color("306898")]
const INK := Color("181528")
const GOLD := Color("ffc165")
const PEARL := Color("fff3db")
const TRIM := Color("38405a")

const ImportedModel = preload("res://actor/imported_model.gd")
const MODEL_IDS := ["female", "male"]
static var _imported_availability: Dictionary = {}
var _imported: Node3D
var _imported_id := ""
var _imported_person := false

class Joint:
	var index: int
	var parent_index: int
	var position: Vector3
	var rotation := Vector3.ZERO
	var scale := Vector3.ONE

	func transform() -> Transform3D:
		return Transform3D(Basis.from_euler(rotation).scaled_local(scale),position)

var _rig: Skeleton3D
var _joints: Array[Joint] = []
var _bones := PackedInt32Array()
var _weights := PackedFloat32Array()

var _hips: Joint
var _skirt: Joint
var _chest: Joint
var _head: Joint
var _arms: Array[Joint] = []
var _elbows: Array[Joint] = []
var _legs: Array[Joint] = []
var _knees: Array[Joint] = []
var _clock := 0.0
var _stride := 0.0
var _walk := 0.0
var _run := 0.0
var _gait_speed := 0.0
var _wave := 0.0
var _dance := 0.0
var _sit := 0.0
var _look: Array = []
var _skin: Color
var _hair: Color
var _tee: Color
var _pants: Color
var _cut: int
var _jacket: int
var _fit: int

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uv := PackedVector2Array()
var _indices := PackedInt32Array()
static var _fabric: StandardMaterial3D
## Finished meshes by look: everybody carries this body hidden, it is modelled once.
static var _made := {}

func _ready() -> void:
	if _look.is_empty():
		dress({})

## Local presentation selection is deliberately independent of the seven-key
## wardrobe and multiplayer look schemas. Imported assets have baked outfits.
func imported_model_available(id: String) -> bool:
	if not MODEL_IDS.has(id):
		return false
	if _imported_availability.has(id):
		return _imported_availability[id]
	if not ResourceLoader.exists(ImportedModel.PATHS[id], "PackedScene"):
		return false
	var candidate := ImportedModel.new()
	var available := candidate.prepare(id)
	candidate.free()
	_imported_availability[id] = available
	return available

func get_imported_model() -> String:
	return _imported_id

func imported_action_available(action: String) -> bool:
	return is_instance_valid(_imported) and _imported.has_action(action)

## Empty ID restores the original customizable avatar. Failure leaves the
## current actor valid and unchanged; there are no inert/missing asset modes.
func set_imported_model(id: String, person := false) -> bool:
	if id == _imported_id and person == _imported_person:
		return true
	if id.is_empty():
		if is_instance_valid(_imported):
			_imported.free()
		_imported = null
		_imported_id = ""
		_imported_person = false
		if is_instance_valid(_rig):
			_rig.show()
		return true
	if not MODEL_IDS.has(id):
		return false
	var candidate := ImportedModel.new()
	if not candidate.prepare(id, person):
		candidate.free()
		if not person:
			_imported_availability[id] = false
		return false
	if is_instance_valid(_imported):
		_imported.free()
	candidate.name = "ImportedAvatar"
	add_child(candidate)
	_imported = candidate
	_imported_id = id
	_imported_person = person
	_imported_availability[id] = true
	animate(0.0, "", 0.0)
	return true

func _joint(parent, label: String, offset: Vector3) -> Joint:
	var part := Joint.new()
	part.index = _rig.add_bone(label)
	part.position = offset
	part.parent_index = parent.index if parent else -1
	if parent:
		_rig.set_bone_parent(part.index,part.parent_index)
	_rig.set_bone_rest(part.index,part.transform())
	_joints.append(part)
	return part

# Author each region in local coordinates and bake it into model-space bind pose.
# Vertices spanning a hinge use the same height-based falloff on both sides.
func _finish(joint: Joint) -> void:
	var bind := _rig.get_bone_global_rest(joint.index)
	var normal_matrix := bind.basis.inverse().transposed()
	var hinge: Joint
	if joint in _arms:
		hinge = _elbows[_arms.find(joint)]
	elif joint in _legs:
		hinge = _knees[_legs.find(joint)]
	var first := _bones.size() >> 2
	_bones.resize(_points.size()*4)
	_weights.resize(_points.size()*4)
	for i in range(first,_points.size()):
		var y := _points[i].y
		var second := maxi(joint.parent_index,0)
		var weight := 0.0
		if hinge and y < -0.18:
			second = hinge.index
			weight = 1.0-smoothstep(-0.085,0.085,y-hinge.position.y)
		elif joint == _chest:
			weight = 1.0-smoothstep(-0.035,0.19,y)
		elif joint in _arms:
			weight = 0.48*smoothstep(-0.065,0.052,y)
		elif joint in _legs:
			weight = 0.73*smoothstep(-0.12,0.047,y)
		elif joint == _skirt:
			weight = smoothstep(-0.13,0.07,y)
		_points[i] = bind*_points[i]
		_normals[i] = (normal_matrix*_normals[i]).normalized()
		_bones[i*4] = joint.index
		_bones[i*4+1] = second
		_weights[i*4] = 1.0-weight
		_weights[i*4+1] = weight

func _bind() -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_BONES] = _bones
	arrays[Mesh.ARRAY_WEIGHTS] = _weights
	arrays[Mesh.ARRAY_VERTEX] = _points
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh: ArrayMesh = _made.get(_look)
	if not mesh:
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_made[_look] = mesh
	var renderer := MeshInstance3D.new()
	renderer.mesh = mesh
	renderer.material_override = _fabric
	renderer.name = "Outfit"
	renderer.skeleton = NodePath("..")
	renderer.skin = _rig.create_skin_from_rest_transforms()
	_rig.add_child(renderer)
	_bones = PackedInt32Array()
	_weights = PackedFloat32Array()
	_points = PackedVector3Array()
	_normals = PackedVector3Array()
	_colors = PackedColorArray()
	_uv = PackedVector2Array()
	_indices = PackedInt32Array()

# Rows are [height, lateral radius, depth radius, optional depth shift, optional lateral shift].
# Blend analytic normals along profile. Duplicate seam vertices for UV continuity.
func _loft(rows: Array, color: Color, sides := 16, pleat := 0.0) -> void:
	if _made.has(_look):
		return
	var first := _points.size()
	for k in rows.size():
		var a: Array = rows[maxi(k-1, 0)]
		var b: Array = rows[mini(k+1, rows.size()-1)]
		var row: Array = rows[k]
		var depth: float = row[3] if row.size() > 3 else 0.0
		var lateral: float = row[4] if row.size() > 4 else 0.0
		for i in sides+1:
			var u := float(i) / sides
			var x := cos(u*TAU)
			var z := sin(u*TAU)
			var ripple := pleat * cos(i * PI)
			_points.append(Vector3(lateral+x*(row[1]+ripple), row[0], depth+z*(row[2]+ripple)))
			var normal := Vector3(x/(row[1]+0.0001), 0, z/(row[2]+0.0001))
			normal.y = -(normal.x*x*(b[1]-a[1])+normal.z*z*(b[2]-a[2])) / maxf(0.00001,b[0]-a[0])
			_normals.append(normal.normalized())
			_colors.append(color)
			_uv.append(Vector2(u, 1.0-float(k)/(rows.size()-1)))
			if k and i:
				var p := first+k*(sides+1)+i
				_indices.append_array(PackedInt32Array([p-sides-2,p-sides-1,p-1,p-1,p-sides-1,p]))

func _oval(x: float, y: float, z: float, w: float, h: float, d: float, color: Color, sides := 10, tilt := 0.0) -> void:
	var rows := []
	var rings := maxi(6, sides/2)
	for j in rings+1:
		var t := PI*(float(j)/rings-0.5)
		var r := maxf(cos(t), 0.003)
		rows.append([y+h*sin(t),w*r,d*r,z,x+tilt*sin(t)])
	_loft(rows,color,sides)

func dress(look: Dictionary) -> void:
	var values := []
	for key in ["skin","hair","top","bottom","style","eyes","face"]:
		values.append(clampi(int(look.get(key,0)),0,3))
	if _look == values:
		return
	_look = values
	if not _fabric:
		_fabric = StandardMaterial3D.new()
		_fabric.vertex_color_use_as_albedo = true
		_fabric.roughness = 0.71
	if is_instance_valid(_rig):
		_rig.free()
	_rig = Skeleton3D.new()
	_rig.name = "AvatarRig"
	add_child(_rig)
	_joints.clear()
	_arms.clear()
	_elbows.clear()
	_legs.clear()
	_knees.clear()
	_skin = SKIN[values[0]]
	_hair = HAIR[values[1]]
	_jacket = values[2]
	_fit = values[3]
	_cut = values[4]
	_tee = TOP[_jacket]
	_pants = BOTTOM[_fit]
	_hips = _joint(null,"Pelvis",Vector3(0,0.915,0))
	_chest = _joint(_hips,"Spine",Vector3(0,0.085,0))
	_chest.scale.x = 0.94
	_head = _joint(_chest,"Head",Vector3(0,0.5,0))
	_head.scale.x = 1.0/_chest.scale.x
	for joint in _joints:
		_rig.set_bone_rest(joint.index,joint.transform())
	if not _made.has(values): _face()
	_torso()
	for side in [-1,1]:
		_arm(side)
		_leg(side)
	_bind()
	animate(0,"",0)

# Tapered locks use the same vertex buffer and head weights as the face.
# Rows run from tip to root. Correct the loft normals for a moving centre.
func _lock(rows: Array, tint: Color, sides := 12) -> void:
	var start := _points.size()
	_loft(rows,tint,sides)
	for k in rows.size():
		var a: Array = rows[maxi(0,k-1)]
		var b: Array = rows[mini(rows.size()-1,k+1)]
		for j in sides+1:
			var i := start+k*(sides+1)+j
			var n := _normals[i]
			n.y -= (n.x*(b[4]-a[4])+n.z*(b[3]-a[3]))/(b[0]-a[0])
			_normals[i] = n.normalized()
			var ridge := pow(maxf(0.0,cos(TAU*j/sides+1.1)),6.0)
			_colors[i] = tint.darkened(0.16*(1.0-float(k)/rows.size())).lightened(0.055*ridge)

func _face() -> void:
	preload("res://actor/face.gd").build(self,_look[5],_look[6])
	_lock([
		[0.027,0.052,0.032,0.065,0.0],[0.076,0.097,0.071,0.052,0.0],
		[0.143,0.112,0.099,0.038,0.0],[0.178,0.114,0.116,0.022,0.0],
		[0.208,0.112,0.123,0.012,0.0],[0.244,0.101,0.110,0.012,0.002],
		[0.270,0.076,0.084,0.014,0.005],[0.287,0.043,0.049,0.016,0.008],
		[0.293,0.001,0.001,0.017,0.009]
	],_hair,28)
	for s:int in [-1,1]:
		_lock([
			[0.104,0.001,0.002,-0.052,s*0.095],
			[0.149,0.013,0.028,-0.049,s*0.094],
			[0.194,0.022,0.046,-0.046,s*0.088],
			[0.236,0.029,0.049,-0.032,s*0.069],
			[0.267,0.015,0.022,-0.021,s*0.042]
		],_hair)
	# Sweep the fringe across the forehead from an offset part.
	for j in 3:
		var x := 0.029*j
		_lock([
			[0.168+j*0.009,0.001,0.001,-0.079-j*0.014,-0.086+x],
			[0.190+j*0.006,0.026,0.018,-0.089-j*0.011,-0.064+x],
			[0.217,0.041,0.023,-0.093-j*0.005,-0.042+x],
			[0.249,0.042,0.027,-0.075,-0.010+0.65*x],
			[0.274,0.032,0.026,-0.043,0.012+0.42*x],
			[0.289,0.009,0.012,-0.011,0.020+0.3*x]
		],_hair.lightened(0.022*j))
	_lock([
		[0.156,0.001,0.001,-0.065,0.092],[0.193,0.021,0.019,-0.081,0.078],
		[0.224,0.033,0.029,-0.077,0.064],[0.259,0.030,0.027,-0.048,0.051],
		[0.282,0.009,0.010,-0.015,0.039]
	],_hair)
	match _cut:
		0:
			_oval(0,0.275,0.071,0.077,0.035,0.068,GOLD,14)
			_oval(0,0.319,0.081,0.093,0.072,0.089,_hair,20)
		1:
			_oval(0,0.071,0.085,0.131,0.162,0.081,_hair,20)
			for s in [-1,1]:
				_oval(s*0.105,0.065,-0.006,0.029,0.147,0.079,_hair,18,-s*0.018)
			_oval(0,0.197,-0.095,0.093,0.036,0.026,_hair,18)
		2:
			_oval(0,0.212,0.139,0.056,0.057,0.036,GOLD)
			_lock([
				[-0.205,0.001,0.002,0.146,0.060],[-0.154,0.039,0.033,0.176,0.024],
				[-0.070,0.053,0.041,0.190,-0.009],[0.025,0.064,0.046,0.181,-0.017],
				[0.124,0.071,0.056,0.171,0.0],[0.193,0.048,0.040,0.164,0.0],
				[0.216,0.019,0.022,0.145,0.0]
			],_hair,20)
		3:
			for i in 14:
				var t := i*TAU/14
				_oval(cos(t)*0.103,0.185+0.04*sin(3*t)+0.029*cos(4*t),0.065+sin(t)*0.084,0.064,0.086,0.069,_hair.lightened(0.033*(i%3)),12)
	_finish(_head)

func _torso() -> void:
	_loft([[-0.056,0.143,0.098],[0.099,0.117,0.089],[0.202,0.136,0.091],
		[0.414,0.157,0.086],[0.462,0.059,0.062],[0.56,0.048,0.051]],_skin)
	var hem := 0.118 if _jacket == 0 else (0.068 if _jacket == 1 else -0.005)
	var loose := 0.034 if _jacket in [2,3] else 0.0
	_loft([[hem,0.111+loose,0.081+loose],[hem+0.004,0.144+loose,0.106+loose],
		[hem+0.038,0.143+loose,0.103+loose],[0.18,0.142+loose,0.102+loose],
		[0.264,0.168+loose,0.124+loose,-0.014],[0.313,0.18+loose,0.128+loose,-0.017],
		[0.392,0.185+loose,0.103+loose],[0.425,0.164,0.099],[0.454,0.085,0.078],
		[0.4545,0.052,0.049]],_tee,24)
	var edging := PEARL if _jacket == 3 else _tee.darkened(0.23)
	_loft([[hem,0.147+loose,0.11+loose],[hem+0.027,0.147+loose,0.11+loose]],edging,24)
	_loft([[0.441,0.122,0.09],[0.472,0.077,0.073],[0.474,0.048,0.049]],edging)
	if _jacket == 2:
		_oval(0,0.398,0.084,0.194,0.101,0.11,_tee,20)
		for s in [-1,1]:
			_loft([[0.269,0.005,0.005,-0.175,0.047*s],[0.318,0.005,0.005,-0.184,0.045*s],
				[0.392,0.005,0.005,-0.137,0.041*s],[0.44,0.005,0.005,-0.091,0.039*s]],PEARL,8)
	else:
		_oval(0,0.319,-0.151-loose,0.019,0.024,0.006,GOLD)
		for s in [-1,1]:
			_loft([[0.326,0.004,0.004,-0.147-loose,0.0],[0.39,0.004,0.004,-0.105-loose,0.061*s],
				[0.426,0.004,0.004,-0.087,0.084*s],[0.45,0.004,0.004,-0.051,0.092*s]],GOLD,8)
	if _jacket in [0,3]:
		_loft([[hem,0.005,0.005,-0.112-loose],[0.18,0.005,0.005,-0.106-loose],
			[0.264,0.005,0.005,-0.14-loose],[0.313,0.005,0.005,-0.148-loose],
			[0.392,0.005,0.005,-0.105-loose],[0.425,0.005,0.005,-0.101]],GOLD,8)
	if _jacket != 1:
		# High contrast twin chevrons remain legible on a small screen.
		var motif_y := 0.187 if _jacket == 2 else 0.23
		for s in [-1,1]:
			for i in 2:
				var y := motif_y + i*0.049
				var thread := PEARL if i == 1 else INK
				_loft([[y,0.003,0.009,0.111+loose,0],[y+0.02,0.019,0.012,0.11+loose,0.012*s],[y+0.058,0.019,0.012,0.1+loose,0.072*s],
					[y+0.078,0.001,0.009,0.106+loose,0.086*s]],thread,8)
	_finish(_chest)
	_loft([[-0.094,0.045,0.048],[-0.059,0.163,0.109],[0.001,0.185,0.128],
		[0.069,0.159,0.115],[0.125,0.139,0.102],[0.126,0.107,0.078]],_pants,24)
	_loft([[0.08,0.163,0.118],[0.119,0.148,0.11]],INK,24)
	_oval(0,0.099,-0.114,0.035,0.02,0.006,GOLD)
	_finish(_hips)
	_skirt = null
	if _fit == 2:
		_skirt = _joint(_hips,"Skirt",Vector3.ZERO)
		_loft([[-0.236,0.003,0.003],[-0.235,0.257,0.194],[-0.225,0.255,0.192],[0.008,0.207,0.156],[0.081,0.159,0.119]],_pants,48,0.009)
		_loft([[-0.221,0.256,0.196],[-0.211,0.255,0.195]],PEARL,48,0.009)
		_finish(_skirt)

func _arm(s: int) -> void:
	var arm := _joint(_chest,"Shoulder%d"%s,Vector3(0.179*s,0.383,0))
	var elbow := _joint(arm,"Elbow%d"%s,Vector3(0,-0.291,0))
	_arms.append(arm)
	_elbows.append(elbow)
	var sleeve := _tee
	if _jacket == 3:
		sleeve = PEARL
	elif _jacket == 1:
		sleeve = _skin
	var puff := 0.023 if _jacket != 1 else 0.0
	# A continuous sleeve from wrist to shoulder avoids seams in flexion.
	_loft([[-0.542,0.029,0.031],[-0.512,0.032+puff,0.034+puff],[-0.419,0.04+puff,0.044+puff],
		[-0.358,0.048+puff,0.051+puff],[-0.32,0.044+puff,0.046+puff],[-0.291,0.042+puff,0.045+puff],
		[-0.264,0.044+puff,0.046+puff],[-0.23,0.045+puff,0.047+puff],
		[-0.113,0.052+puff,0.057+puff],[-0.028,0.063+puff,0.067+puff],
		[0.011,0.056+puff,0.06+puff],[0.036,0.042+puff*0.68,0.046+puff*0.68],[0.049,0.028+puff*0.25,0.031+puff*0.25],[0.054,0.001,0.001]],sleeve)
	if _jacket in [0,3]:
		_loft([[-0.149,0.078,0.082],[-0.111,0.079,0.084]],PEARL if _jacket == 0 else _tee)
		_loft([[-0.173,0.076,0.08],[-0.161,0.077,0.08]],GOLD)
	_finish(arm)
	if _jacket != 1:
		_loft([[-0.254,0.042,0.044],[-0.245,0.051,0.053],[-0.206,0.061,0.064]],_tee.darkened(0.25))
	elif s == -1:
		_loft([[-0.241,0.036,0.038],[-0.213,0.037,0.039]],GOLD)
		_oval(-0.035,-0.228,0,0.009,0.022,0.023,INK)
	_oval(0,-0.284,0,0.025,0.061,0.039,_skin,14)
	_oval(-0.012*s,-0.285,-0.039,0.013,0.036,0.016,_skin,10,0.007*s)
	for f in 4:
		_oval(0,-0.339+absf(f-1.0)*0.004,(f-1.5)*0.018,0.012,0.044-absf(f-1.0)*0.005,0.01,_skin,8,0.008*s)
	_finish(elbow)

func _leg(s: int) -> void:
	var thigh := _joint(_hips,"Hip%d"%s,Vector3(0.094*s,0,0))
	var knee := _joint(thigh,"Knee%d"%s,Vector3(0,-0.428,0))
	_legs.append(thigh)
	_knees.append(knee)
	var fabric := _skin if _fit == 2 else _pants
	var extra := 0.02 if _fit == 0 else 0.0
	var cuff := [0.061,0.038,0.037,0.098][_fit] as float
	_loft([[-0.845,cuff,cuff],[-0.814,cuff,cuff],[-0.754,cuff+0.001,cuff],
		[-0.587,0.059+extra,0.065+extra,0.015],[-0.517,0.062+extra,0.068+extra,0.012],
		[-0.46,0.059+extra,0.062+extra],[-0.428,0.058+extra,0.061+extra],[-0.401,0.059+extra,0.062+extra],
		[-0.373,0.062+extra,0.068+extra],
		[-0.229,0.078+extra*0.4,0.088+extra],[-0.107,0.091,0.109+extra*0.7],
		[-0.033,0.094,0.118],[0.027,0.083,0.099],[0.059,0.033,0.056]],fabric)
	if _fit == 0:
		_oval(s*0.078,-0.26,0,0.027,0.084,0.084,TRIM,12)
		_oval(s*0.086,-0.215,0,0.022,0.033,0.083,INK,12)
		_oval(s*0.109,-0.227,0,0.005,0.008,0.009,GOLD,8)
	if _fit == 2:
		_loft([[-0.177,0.091,0.112],[-0.071,0.099,0.121],[0.001,0.095,0.123]],_pants)
	_finish(thigh)
	if _fit == 2:
		_loft([[-0.395,0.042,0.042],[-0.292,0.051,0.055,0.006],[-0.203,0.062,0.068,0.013]],INK)
		_loft([[-0.228,0.064,0.07,0.012],[-0.218,0.065,0.071,0.012]],PEARL)
	# Platform trainers with contrast heel tabs and laces.
	_loft([[-0.487,0.001,0.001,-0.054],[-0.486,0.064,0.144,-0.054],
		[-0.478,0.069,0.147,-0.054],[-0.448,0.069,0.145,-0.054],
		[-0.445,0.061,0.137,-0.054]],PEARL,20)
	_loft([[-0.448,0.067,0.142,-0.054],[-0.426,0.065,0.139,-0.054],
		[-0.408,0.064,0.126,-0.045],[-0.381,0.058,0.088,-0.015],
		[-0.344,0.057,0.064],[ -0.342,0.031,0.032]],INK,20)
	_oval(0,-0.391,0.074,0.028,0.049,0.014,_tee,10)
	_oval(s*0.058,-0.414,-0.033,0.009,0.016,0.067,_tee,12)
	for i in 3:
		_oval(0,-0.395+i*0.009,-0.125+i*0.016,0.043,0.006,0.008,PEARL)
	_finish(knee)

func animate(speed: float, action: String, delta: float) -> void:
	if is_instance_valid(_imported):
		if _imported.drive(speed, action):
			if is_instance_valid(_rig):
				_rig.hide()
			return
		_imported.suspend()
	if not is_instance_valid(_rig):
		return
	_rig.show()
	_clock = fmod(_clock+delta,TAU*20)
	var blend := 1.0-exp(-12.0*delta)
	var moving := speed > 0.1
	_gait_speed = lerpf(_gait_speed,maxf(speed,0.0),blend)
	_walk = lerpf(_walk,clampf(_gait_speed/1.6,0,1),blend)
	_run = lerpf(_run,smoothstep(2.15,4.65,_gait_speed),blend)
	var running := _run * _walk
	_wave = lerpf(_wave,float(action == "wave"),blend)
	_dance = lerpf(_dance,float(action == "dance" and not moving),blend)
	_sit = lerpf(_sit,float(action == "sit" and not moving),blend)
	var cycle_length := lerpf(1.38,2.25,running)
	_stride = fmod(_stride + delta*TAU*_gait_speed/cycle_length,TAU)
	var step := sin(_stride)*_walk
	var sway := cos(_stride)*_walk
	var beat := sin(_clock*6.0)*_dance
	var breath := sin(_clock*2.15)
	_hips.position = Vector3(beat*0.07+sway*0.018,0.915+step*step*lerpf(0.018,0.036,running)-0.412*_sit-absf(beat)*0.05,0)
	_hips.rotation = Vector3(0,-0.115*step+0.24*beat,0.086*beat+0.035*sway)
	_chest.rotation = Vector3(0.011*breath-0.17*running+_sit*0.035,0.19*step-0.53*beat,-0.18*beat-0.028*sway)
	_head.rotation = Vector3(0.025*breath+0.119*running+beat*0.15,0.07*sin(_clock*1.1)-0.125*step,0.05*_wave)
	if _skirt:
		_skirt.rotation.x = _sit*1.51+absf(beat)*0.25
		_skirt.scale.z = 1.0+absf(step)*(0.58+0.68*running)-0.11*_sit
		_skirt.scale.x = 1.0+0.13*_dance
	for i in 2:
		var s := float(i*2-1)
		var lift := pow(maxf(0.0,s*cos(_stride)),1.35)*_walk
		_legs[i].rotation = Vector3(s*step*(0.39+0.37*running)+lift*0.32+_sit*1.51+absf(beat)*0.3,0,s*(0.026+_dance*0.11)-beat*0.16)
		_knees[i].rotation.x = -lift*(0.59+0.74*running)-_sit*1.51-absf(beat)*0.6
		var raise_hand := _wave if i == 1 else 0.0
		_arms[i].rotation = Vector3(-s*step*(0.36+0.35*running)-0.09+0.27*_sit+0.44*_dance,0,s*(0.149+0.014*breath+raise_hand*1.22+_dance*1.04+beat*s*0.58))
		_elbows[i].rotation = Vector3(0.21+running*0.70+0.10*maxf(0.0,-s*step)+0.68*_sit+_dance*0.76,0,s*(raise_hand*(1.71+0.32*sin(_clock*10.0))+_dance*1.08))
	for joint in _joints:
		_rig.set_bone_pose(joint.index,joint.transform())
