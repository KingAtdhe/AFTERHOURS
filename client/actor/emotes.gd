extends RefCounted
## Every emote, by the id used in main.command(id) and in the network action.
## The motion lives in assets/avatars/<character>-emotes.res (tools/make_emotes.py,
## and tools/natural_actions.py for those that come from recorded motions).
##   length  seconds of a one-shot, or of one cycle of a loop
##   bpm     a dance written at this tempo; it follows the music that is playing
##   jumps   the shoes leave the ground; all others stay planted unless "steps"
##   sounds  [seconds, name in audio.gd]
##   prop    something held while it plays
const ITEMS := {
	"wave": {"title":"Wave", "loop":false, "length":3.2},
	"clap": {"title":"Clap", "loop":false, "length":3.1, "sounds":[[.52,"clap"],[.88,"clap"],[1.24,"clap"],[1.6,"clap"],[1.96,"clap"],[2.32,"clap"]]},
	"laugh": {"title":"Laugh", "loop":false, "length":5.8, "steps":true},
	"cheer": {"title":"Cheer", "loop":false, "length":2.4, "jumps":true, "sounds":[[.45,"cloth"],[1.25,"step"]]},
	"heart_hands": {"title":"Heart", "loop":false, "length":3.4},
	"blow_kiss": {"title":"Kiss", "loop":false, "length":3.0},
	"thumbs_up": {"title":"Thumbs up", "loop":false, "length":2.4},
	"point": {"title":"Point", "loop":false, "length":2.6},
	"shrug": {"title":"Shrug", "loop":false, "length":2.4},
	"think": {"title":"Think", "loop":false, "length":5.6},
	"facepalm": {"title":"Facepalm", "loop":false, "length":3.4},
	"bow": {"title":"Bow", "loop":false, "length":3.3},
	"selfie": {"title":"Selfie", "loop":false, "length":4.4, "prop":"phone", "sounds":[[2.05,"camera"],[3.1,"camera"]]},
	"stretch": {"title":"Stretch", "loop":false, "length":4.4},
	"stance": {"title":"Pose", "loop":true, "length":8.0, "steps":true},
	"sit_ground": {"title":"Sit down", "loop":true, "length":5.0, "sounds":[[1.2,"cloth"]]},
	"dance": {"title":"Dance", "loop":true, "length":6.07, "steps":true},
	"dance_two_step": {"title":"Two-step", "loop":true, "length":4.0, "bpm":120.0, "steps":true},
	"dance_hands_up": {"title":"Hands up", "loop":true, "length":4.0, "bpm":120.0},
	"celebrate": {"title":"Celebrate", "loop":false, "length":2.9, "sounds":[[.5,"cloth"],[.9,"cloth"]]},
	"arms_crossed": {"title":"Arms crossed", "loop":true, "length":7.0},
	"sulk": {"title":"Sulk", "loop":true, "length":8.0, "steps":true},
	"beckon": {"title":"Come here", "loop":false, "length":2.5},
	"salute": {"title":"Salute", "loop":false, "length":2.3},
	"flex": {"title":"Strong", "loop":false, "length":3.0},
	"finger_wag": {"title":"No, no", "loop":false, "length":2.6},
	"mind_blown": {"title":"Wow", "loop":false, "length":3.0},
	"yawn": {"title":"Yawn", "loop":false, "length":3.8},
	"curtsy": {"title":"Curtsy", "loop":false, "length":2.8, "steps":true},
	"plead": {"title":"Please", "loop":false, "length":3.0},
	"look_out": {"title":"Look out", "loop":false, "length":4.0},
	"shiver": {"title":"Cold", "loop":false, "length":3.4},
	"dance_disco": {"title":"Disco", "loop":true, "length":4.0, "bpm":120.0},
	"dance_robot": {"title":"Robot", "loop":true, "length":4.0, "bpm":120.0},
	"dance_wave": {"title":"Arm wave", "loop":true, "length":4.0, "bpm":120.0},
	"dance_stomp": {"title":"Stomp", "loop":true, "length":4.0, "bpm":120.0, "steps":true, "sounds":[[.5,"clap"],[1.5,"clap"],[2.5,"clap"],[3.5,"clap"]]},
	"dance_hiphop": {"title":"Hip-hop", "loop":true, "length":8.0, "bpm":120.0, "steps":true},
	"dance_latin": {"title":"Latin", "loop":true, "length":8.0, "bpm":120.0, "steps":true},
	"laugh_hard": {"title":"Crack up", "loop":false, "length":5.3, "steps":true},
	"lean_rail": {"title":"Lean on the railing", "loop":true, "length":8.0, "steps":true, "near":"rail"}}
## Emotes that need a thing beside them; the picker leaves them out, client/play/games.gd offers them.
const PLACED := ["lean_rail"]
## Other ways to walk and to sit, on the same feet and the same seat: {clip: [title, what it replaces]}.
const STYLES := {
	"walk_proud": ["Upright", "walk"], "walk_easy": ["Hands in pockets", "walk"], "walk_model": ["Runway", "walk"],
	"walk_bouncy": ["Bouncy", "walk"], "walk_tired": ["Tired", "walk"],
	"sit_back": ["Leaning back", "sit"], "sit_forward": ["Leaning forward", "sit"], "sit_crossed": ["Arms crossed", "sit"]}
## The editable avatar and Street 01 are posed in code and know only these.
const BASIC := ["wave", "dance"]
## How some residents walk and sit by themselves; everybody else has the usual way.
const HABITS := {"theo":["walk_easy","sit_back"], "rafael":["walk_easy","sit_forward"], "marcus":["walk_proud","sit_crossed"], "ines":["walk_proud","sit_crossed"], "celeste":["walk_proud",""], "salome":["walk_bouncy","sit_forward"],
	"yuki":["walk_bouncy","sit_back"], "lena":["walk_easy","sit_forward"], "noor":["walk_tired","sit_back"], "dario":["walk_proud","sit_crossed"], "tomas":["walk_easy","sit_back"], "elio":["walk_bouncy",""], "kofi":["walk_bouncy","sit_forward"]}

## What can replace the usual walk or seat: "" first.
static func ways(role: String) -> Array:
	return [""]+STYLES.keys().filter(func(id): return STYLES[id][1] == role)

const LIBRARY := "res://assets/avatars/%s-emotes.res"
## Where the music is, in beats, and its tempo. Written by audio.gd.
static var beat := -1.0
static var tempo := 120.0

static func available(model: String) -> Array:
	return ITEMS.keys().filter(func(id): return id not in PLACED) if model in ["female","male"] else BASIC.duplicate()

## Most recent first, then the rest in catalogue order.
static func ordered(model: String, recent: Array) -> Array:
	var all := available(model)
	var result := recent.filter(func(id): return id in all)
	for id: String in all:
		if id not in result:
			result.append(id)
	return result

static func sanitize(value: Variant) -> Array:
	var result := []
	if value is Array:
		for id: Variant in value:
			if id is String and ITEMS.has(id) and id not in result and result.size() < 6:
				result.append(id)
	return result

## A phone held in the right hand, screen towards the character. `size` is the
## number of metres in one skeleton unit.
static func phone(skeleton: Skeleton3D, size: float) -> BoneAttachment3D:
	var bone := skeleton.find_bone("mixamorig_RightHand")
	var knuckle := skeleton.find_bone("mixamorig_RightHandMiddle1")
	if bone < 0 or knuckle < 0:
		return null
	var hold := BoneAttachment3D.new()
	hold.name = "Phone"
	skeleton.add_child(hold)
	hold.bone_name = "mixamorig_RightHand"
	var body := MeshInstance3D.new()
	body.mesh = _phone_mesh()
	hold.add_child(body)
	# In the bind pose the palm faces down and the fingers point along the arm.
	var rest := skeleton.get_bone_global_rest(bone)
	var along := (skeleton.get_bone_global_rest(knuckle).origin-rest.origin)
	var up := along.normalized()
	var face := (Vector3.DOWN-up*Vector3.DOWN.dot(up)).normalized()
	var basis := Basis(up.cross(face),up,face).scaled(Vector3.ONE/size)
	body.transform = rest.affine_inverse()*Transform3D(basis,rest.origin+along*1.12+face*.026/size)
	return hold

static func _phone_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var half := Vector2(.036,.075)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("10131d")
	glass.emission_enabled = true
	glass.emission = Color("8fa6d8")
	glass.emission_energy_multiplier = .55
	glass.roughness = .15
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color("2b2f45")
	shell.metallic = .55
	shell.roughness = .35
	_slab(mesh,half,.012,.0,.0078,shell)
	_slab(mesh,half-Vector2(.0025,.0025),.010,.0078,.0092,glass)
	for y in [.058,.044]:
		_slab(mesh,Vector2(.006,.006),.0059,-.0016,.0,glass if y < .05 else shell,Vector2(.021,y))
	return mesh

static func _slab(mesh: ArrayMesh, half: Vector2, radius: float, back: float, front: float, material: Material, at := Vector2.ZERO) -> void:
	var rim := PackedVector2Array()
	for corner in 4:
		var centre: Vector2 = Vector2(half.x-radius,half.y-radius)*[Vector2(1,1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1)][corner]
		for k in 5:
			rim.append(at+centre+Vector2.from_angle((corner+k/4.0)*PI/2)*radius)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i+1)%rim.size()]
		var side := Vector3(b.y-a.y,a.x-b.x,0).normalized()
		var points := [[Vector3(at.x,at.y,front),Vector3(b.x,b.y,front),Vector3(a.x,a.y,front),Vector3.BACK],[Vector3(at.x,at.y,back),Vector3(a.x,a.y,back),Vector3(b.x,b.y,back),Vector3.FORWARD],
			[Vector3(a.x,a.y,front),Vector3(b.x,b.y,front),Vector3(b.x,b.y,back),side],[Vector3(a.x,a.y,front),Vector3(b.x,b.y,back),Vector3(a.x,a.y,back),side]]
		for face: Array in points:
			for k in 3:
				tool.set_normal(face[3])
				tool.add_vertex(face[k])
	tool.set_material(material)
	tool.commit(mesh)
