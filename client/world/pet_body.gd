extends Node3D
## The body of a pet and all its motions. Nothing is played back: every frame the legs
## are bent so that a paw on the ground stays where it was put down until it is lifted
## again, on any path and at any speed. Poses are blends of a few numbers (POSES).
## The skeletons come from tools/rig_pets.py; no bone is turned at rest.
##
## Move this node (position and rotation.y, front is +Z), then call animate(delta).

const LEGS := ["fl","fr","hl","hr"]
## hips, chest: height as share of standing. fore, hind: paws forward, as share of the leg.
## wide: paws apart. neck, head: up (+) or down in degrees. tail: base up; curl along it.
## bend: spine to one side in degrees; roll: body on its side. tuck: paws held to the body.
const STAND := {"hips":1.0,"chest":1.0,"fore":0.0,"hind":0.0,"wide":1.0,"neck":0.0,"head":0.0,"tail":0.0,"curl":0.0,"wrap":0.0,"bend":0.0,"roll":0.0,"tuck":0.0,"lift":0.0,"eyes":0.0}
const POSES := {
	"cat": {
		"sit": {"hips":.34,"chest":1.02,"hind":.62,"neck":8,"head":-14,"tail":-74,"curl":4,"wrap":30,"wide":.8},
		"lie": {"hips":.36,"chest":.44,"fore":.75,"hind":.45,"neck":16,"head":-6,"tail":-52,"wrap":24,"wide":1.15},
		"sleep": {"hips":.31,"chest":.30,"neck":-26,"head":-20,"tail":-58,"wrap":44,"bend":33,"roll":16,"tuck":1.0,"eyes":1.0},
		"play": {"hips":1.0,"chest":.52,"fore":.62,"neck":26,"head":8,"tail":14,"curl":-8},
		"eat": {"chest":.80,"neck":-52,"head":-16,"tail":-34,"curl":6},
		"happy": {"hips":1.02,"neck":14,"head":12,"tail":12,"curl":-6,"eyes":.72},
		"belly": {"hips":.40,"chest":.40,"roll":150,"tuck":.8,"neck":-6,"tail":-50,"bend":10,"eyes":.4},
		"reach": {"hips":.42,"chest":1.55,"hind":.30,"lift":1.0,"neck":4,"tail":-50,"curl":6}},
	"dog": {
		"sit": {"hips":.36,"chest":.99,"hind":.60,"neck":6,"head":-10,"tail":-46,"curl":6,"wide":1.15},
		"lie": {"hips":.33,"chest":.40,"fore":.72,"hind":.52,"neck":14,"head":-4,"tail":-52,"wide":1.25},
		"sleep": {"hips":.29,"chest":.27,"neck":-30,"head":-12,"tail":-66,"wrap":38,"bend":31,"roll":14,"tuck":1.0,"eyes":1.0},
		"play": {"hips":1.0,"chest":.48,"fore":.66,"neck":28,"head":6,"tail":18},
		"eat": {"chest":.86,"neck":-64,"head":-22,"tail":-10},
		"happy": {"neck":10,"head":10,"tail":16,"eyes":.5},
		"belly": {"hips":.36,"chest":.36,"roll":152,"tuck":.85,"neck":-4,"tail":-40,"bend":8,"eyes":.3},
		"reach": {"hips":.40,"chest":1.02,"hind":.60,"lift":1.0,"neck":10,"head":-6,"tail":-44}},
	"rabbit": {
		"sit": {"hips":.86,"chest":1.0,"neck":4},
		"lie": {"hips":.62,"chest":.62,"fore":.6,"hind":-.5,"wide":1.1,"neck":2},
		"sleep": {"hips":.62,"chest":.56,"neck":-10,"head":-8,"tuck":.55,"eyes":1.0},
		"play": {"hips":1.05,"chest":1.0,"neck":10},
		"eat": {"chest":.80,"neck":-26,"head":-12},
		"happy": {"hips":.70,"chest":.72,"neck":-6,"fore":.4,"eyes":.7},
		"belly": {"hips":.60,"chest":.60,"roll":88,"tuck":.4,"eyes":.6},
		"reach": {"hips":1.02,"chest":2.15,"tuck":.9,"neck":-26,"head":-20}},
	"ferret": {
		"sit": {"hips":.60,"chest":1.15,"hind":.3,"neck":10,"head":-10,"tail":-10},
		"lie": {"hips":.42,"chest":.42,"fore":.6,"hind":-.6,"neck":8,"tail":4,"wide":1.4},
		"sleep": {"hips":.46,"chest":.44,"neck":-14,"head":-10,"wrap":46,"bend":46,"roll":12,"tuck":1.0,"eyes":1.0},
		"play": {"hips":1.25,"chest":.80,"neck":24,"head":6,"tail":24},
		"eat": {"chest":.78,"neck":-20,"head":-16},
		"happy": {"neck":16,"head":8,"tail":14,"eyes":.6},
		"belly": {"hips":.50,"chest":.50,"roll":160,"tuck":.6,"bend":14,"eyes":.3},
		"reach": {"hips":1.05,"chest":3.1,"tuck":.9,"neck":-40,"head":-26,"tail":-14}},
	"tortoise": {
		"sit": {"hips":.62,"chest":.72},
		"lie": {"hips":.52,"chest":.52,"neck":-6},
		"sleep": {"hips":.48,"chest":.48,"neck":-14,"head":-12,"tuck":.45,"eyes":1.0},
		"play": {"hips":1.0,"chest":1.12,"neck":16},
		"eat": {"chest":.9,"neck":-22,"head":-12},
		"happy": {"hips":1.05,"chest":1.12,"neck":20,"head":6},
		"belly": {"hips":.6,"chest":1.0,"neck":22},
		"reach": {"hips":1.0,"chest":1.2,"neck":26}}}
## stride: share of the leg length per second of pace; trot: speed at which the gait changes.
const GAITS := {"cat":{"reach":1.55,"trot":.95,"lift":.20,"sway":4.0},"dog":{"reach":1.5,"trot":1.35,"lift":.18,"sway":3.0},"rabbit":{"hop":true,"reach":3.4,"trot":9.0,"lift":.30,"sway":0.0},
	"ferret":{"reach":2.3,"trot":.7,"lift":.24,"sway":9.0,"arch":16.0},"tortoise":{"reach":1.25,"trot":9.0,"lift":.16,"sway":3.0}}
const WALK := {"hl":0.0,"fl":.25,"hr":.5,"fr":.75}
const TROT := {"hl":0.0,"fr":.04,"hr":.5,"fl":.54}
const HOP := {"hl":0.0,"hr":.03,"fl":.44,"fr":.50}

## How far a paw may pass under the body, in lengths of the leg.
const REACH := .80

signal step(at: Vector3)

var kind := "cat"
var pose := "stand"
var speed := 0.0
## Where the pet looks, in the world, or INF.
var look := Vector3.INF
var wag := 0.0                      ## 0 to 1: how merrily the tail goes
## In the air: the paws are held to the body and land wherever it comes down.
var leap := false
var mouth := 0.0                    ## 0 to 1: chewing or licking, the head nods quickly
var skeleton: Skeleton3D
var mesh: MeshInstance3D
var _now := STAND.duplicate()
var _bones := {}
var _rest := {}
var _parent := {}
var _turn := {}                     ## bone -> Basis in the space of the skeleton
var _at := {}                       ## bone -> where it is
var _leg := {}                      ## leg -> {"down","from","t","time","home"}
var _phase := 0.0
var _time := randf()*20.0
var _gaze := Vector2.ZERO
var _blink := 3.0
var _shut := 0.0
var _was := Transform3D.IDENTITY
var _stand_leg := 1.0
var _stand_hind := 1.0
var _skin: ShaderMaterial
var _sink_fore := 0.0
var _sink_hind := 0.0
var _sunk := 0.0
var _spin := 0.0

func setup(which: String) -> void:
	kind = which
	var scene := (load("res://assets/pets/%s.glb"%kind) as PackedScene).instantiate()
	add_child(scene)
	skeleton = scene.find_children("*","Skeleton3D",true,false)[0]
	mesh = scene.find_children("*","MeshInstance3D",true,false)[0]
	for i in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(i)
		_bones[name] = i
		_rest[name] = skeleton.get_bone_global_rest(i).origin
		_parent[name] = skeleton.get_bone_name(skeleton.get_bone_parent(i)) if skeleton.get_bone_parent(i) >= 0 else ""
	_stand_leg = _rest.fl_upper.y
	_stand_hind = _rest.hl_upper.y
	# Nobody walks on straight legs: how far the body sinks so that the longest step fits.
	for fore: bool in [true,false]:
		var leg := "fl" if fore else "hl"
		var long: float = (_rest[leg+"_lower"]-_rest[leg+"_upper"]).length()+(_rest[leg+"_foot"]-_rest[leg+"_lower"]).length()
		var toe: Vector3 = _rest[leg+"_toe"]-_rest[leg+"_foot"]
		var tall: float = _rest[leg+"_upper"].y-_rest[leg+"_toe"].y
		var wide: float = _rest[leg+"_upper"].y*(REACH*.5+.12)-long*.20
		var able := long+toe.length()*.72
		var sink: float = tall-sqrt(maxf(able*able-wide*wide,.0001))
		if fore: _sink_fore = clampf(sink,0.0,tall*.24)
		else: _sink_hind = clampf(sink,0.0,tall*.24)
	var source := mesh.mesh.surface_get_material(0) as StandardMaterial3D
	_skin = ShaderMaterial.new()
	_skin.shader = preload("res://world/pet.gdshader")
	_skin.set_shader_parameter("surface",source.albedo_texture)
	_skin.set_shader_parameter("relief",source.normal_texture)
	_skin.set_shader_parameter("mask",load("res://assets/pets/%s_mask.png"%kind))
	mesh.material_override = _skin
	mesh.extra_cull_margin = .4
	plant()

## Coat colour; white, eyes and nose stay. Transparent: as the animal came.
func dye(coat: Color) -> void:
	_skin.set_shader_parameter("coat",coat)

## All paws under the body, without a step. After appearing somewhere else.
func plant() -> void:
	_was = global_transform if is_inside_tree() else transform
	for leg: String in LEGS:
		var home := _home(leg)
		_leg[leg] = {"down":home,"from":home,"t":1.0,"time":.2,"foot":home}

## Where a paw belongs under the body, in the world.
func _home(leg: String) -> Vector3:
	var toe: Vector3 = _rest[leg+"_toe"]
	var fore := leg[0] == "f"
	var long := _stand_leg if fore else _stand_hind
	var ahead: float = (_now.fore if fore else _now.hind)*long
	# Walking, the paws work evenly before and behind the joint they hang from.
	var under: float = lerpf(toe.z,_rest[leg+"_upper"].z+(_rest[leg+"_toe"].z-_rest[leg+"_foot"].z)*.45,_sunk)
	var local := Vector3(toe.x*_now.wide,0,under+ahead)
	return _was*local

func animate(delta: float) -> void:
	delta = minf(delta,.1)
	_time += delta
	var here := global_transform
	_spin = lerpf(_spin,absf(angle_difference(_was.basis.get_euler().y,here.basis.get_euler().y))/maxf(delta,.001),1.0-exp(-12.0*delta))
	var moved := here.origin-_was.origin
	_was = here
	var pace := moved.length()/maxf(delta,.001)
	if pace > 12.0: # carried or set down elsewhere
		plant()
		pace = 0.0
	speed = lerpf(speed,pace,1.0-exp(-10.0*delta))
	_blend(delta)
	if leap:
		plant()
		_now.tuck = lerpf(_now.tuck,.75,1.0-exp(-14.0*delta))
	else:
		_walk(moved/maxf(delta,.001),delta)
	_body(delta)
	_apply()

func _blend(delta: float) -> void:
	var goal: Dictionary = STAND.duplicate()
	if speed < .12:
		goal.merge(POSES[kind].get(pose,{}),true)
	var ease_ := 1.0-exp(-(9.0 if speed > .12 else 4.2)*delta)
	for key: String in goal:
		_now[key] = lerpf(_now[key],goal[key],ease_)

# ---- paws ------------------------------------------------------------------------

func _walk(velocity: Vector3, delta: float) -> void:
	var gait: Dictionary = GAITS[kind]
	var length: float = _stand_hind
	var hop: bool = gait.has("hop")
	var fast := smoothstep(gait.trot*.85,gait.trot*1.25,speed)
	var going := speed > .04
	# A longer step the faster it goes, but always a step that the leg can make.
	var stride: float = length*gait.reach*clampf(.62+.42*speed/maxf(length*4.0,.1),.62,1.9 if not hop else 1.3)
	var cycle := clampf(stride/maxf(speed,.05),.22,1.6)
	var ground := lerpf(.64,.46,fast) if not hop else .40
	if kind == "tortoise":
		ground = .72
	if not hop: # in a walk there is always a paw on the ground: smaller steps instead
		var most: float = minf(length,_stand_leg)*REACH/(maxf(speed,.05)*ground)
		cycle = clampf(minf(cycle,lerpf(most,cycle,fast)),.16,1.6)
	# On the ground only as long as the leg can follow; faster than that, it flies.
	ground = minf(ground,minf(length,_stand_leg)*(REACH if not hop else .62)/maxf(speed*cycle,.001))
	var before := _phase
	if going:
		_phase = fposmod(_phase+delta/cycle,1.0)
	var air := 0
	for leg: String in LEGS:
		air += int(_leg[leg].t < 1.0)
	for leg: String in LEGS:
		var foot: Dictionary = _leg[leg]
		var home := _home(leg)
		if foot.t >= 1.0:
			var off: float = HOP[leg] if hop else lerpf(WALK[leg],TROT[leg],fast)
			var lifts := going and fposmod(before-off,1.0) > .5 and fposmod(_phase-off,1.0) <= .5
			var own := minf(length,_stand_leg if leg[0] == "f" else _stand_hind)
			var strayed: float = Vector2(foot.down.x-home.x,foot.down.z-home.z).length()
			if lifts or (not going and strayed > own*(.10 if _spin < .1 else .05) and air < 2) or strayed > own*(REACH*.5+(.10 if air < 3 or hop else .20)):
				foot.from = foot.down
				foot.t = 0.0
				foot.time = cycle*(1.0-ground) if going else .20 if kind != "tortoise" else .42
				air += 1
		if foot.t < 1.0:
			foot.t = minf(foot.t+delta/foot.time,1.0)
			# Where the body will be when half of the time on the ground is over.
			var ahead: Vector3 = velocity*(foot.time*(1.0-foot.t)+(cycle*ground*.5 if going else 0.0))
			ahead.y = 0
			var goal: Vector3 = home+ahead
			goal.y = global_position.y
			var s: float = foot.t
			var high: float = length*gait.lift*(1.0+.5*fast)*(1.0 if going else .55)
			foot.foot = foot.from.lerp(goal,s*s*(3.0-2.0*s))+Vector3.UP*high*sin(PI*pow(s,.85))
			if foot.t >= 1.0:
				foot.down = goal
				foot.foot = goal
				if going:
					step.emit(goal)
		else:
			foot.foot = foot.down

# ---- body ---------------------------------------------------------------------------

static func _x(degrees: float) -> Basis:
	return Basis(Vector3.RIGHT,deg_to_rad(-degrees))

static func _y(degrees: float) -> Basis:
	return Basis(Vector3.UP,deg_to_rad(degrees))

func _put(bone: String, basis: Basis) -> void:
	_turn[bone] = basis
	var parent: String = _parent[bone]
	_at[bone] = _at[parent]+(_turn[parent] as Basis)*(_rest[bone]-_rest[parent])

func _body(delta: float) -> void:
	var gait: Dictionary = GAITS[kind]
	var walking := clampf(speed/.35,0.0,1.0)
	var turn := _phase*TAU
	var hop: bool = gait.has("hop")
	var fast := smoothstep(gait.trot*.85,gait.trot*1.25,speed)
	var still := 1.0-walking
	var asleep := smoothstep(.5,1.0,_now.eyes)
	# Breath: slower and deeper asleep.
	var breath := sin(_time*TAU/lerpf(2.6 if kind != "tortoise" else 5.0,4.2,asleep))
	var hips := Vector3(0,_rest.hips.y,_rest.hips.z)
	var chest_rest: Vector3 = _rest.chest-_rest.hips
	var long: float = Vector2(chest_rest.y,chest_rest.z).length()
	var slope := atan2(chest_rest.y,chest_rest.z)
	var low: float = _rest.hips.y*_now.hips
	var high: float = _rest.chest.y*_now.chest
	var bob := 0.0
	var tilt := 0.0
	if hop:
		# Up with the push of the hind legs, down onto the front paws.
		bob = walking*_stand_hind*.30*maxf(cos(turn-.5),-.2)
		tilt = walking*9.0*cos(turn+.5)
	else:
		bob = walking*_stand_hind*lerpf(.018,.045,fast)*cos(turn*2.0+.6)
		tilt = walking*1.2*sin(turn*2.0)
	_sunk = lerpf(_sunk,clampf((speed+_spin*.10)/.25,.35 if _now.hips > .9 else 0.0,1.0),1.0-exp(-14.0*delta))
	low -= _sink_hind*_sunk
	high -= _sink_fore*_sunk
	low += bob+breath*.004*_rest.hips.y*(1.0+1.6*asleep)
	high += bob+breath*.007*_rest.chest.y*(1.0+1.6*asleep)
	var pitch := rad_to_deg(asin(clampf((high-low)/long,-1.0,1.0))-slope)+tilt
	# The chest stays above the front paws while the hips go down.
	var angle := deg_to_rad(pitch)+slope
	hips.y = low
	hips.z = _rest.hips.z if _now.chest > 1.3 else _rest.chest.z-long*cos(angle)*cos(deg_to_rad(_now.bend)*1.2)
	var sway: float = gait.sway*walking*sin(turn)
	var arch: float = gait.get("arch",0.0)*walking*(.5+.5*sin(turn*2.0))*(.4+.6*fast)
	var roll := Basis(Vector3.BACK,deg_to_rad(_now.roll))
	var bend: float = _now.bend
	_at.hips = hips
	if _now.roll > 40.0: # on the back the body lies on the ground, not in it
		_at.hips.y = maxf(hips.y,_rest.hips.y*.34)
	_turn.hips = roll*_y(-sway*.5-bend*.35)*_x(pitch+arch)
	_put("spine",roll*_y(bend*.25)*_x(pitch+arch*.4))
	_put("waist",roll*_y(sway*.4+bend*.95)*_x(pitch-arch*.4))
	_put("chest",roll*_y(sway*.6+bend*1.7)*_x(pitch*.85-arch))
	_look(delta)
	var curious := still*(1.0-asleep)
	var nod := mouth*4.0*sin(_time*11.0)
	var neck := _x(pitch*.30+_now.neck+_gaze.y*.55-tilt*.7+nod*.4+walking*1.5*sin(turn*2.0+1.0))
	_put("neck",roll*_y(bend*2.4+_gaze.x*.5+curious*3.0*sin(_time*.37))*neck)
	_put("head",roll*_y(bend*3.0+_gaze.x+curious*5.0*sin(_time*.37+.5))*Basis(Vector3.BACK,deg_to_rad(curious*3.0*sin(_time*.23)))*_x(pitch*.10+_now.neck*.55+_now.head+_gaze.y+nod+breath*.6))
	_tail(roll,pitch,sway,delta)
	for leg: String in LEGS:
		_bend_leg(leg,roll)
	# Blinking; closed eyes asleep.
	_blink -= delta
	if _blink < 0.0:
		_blink = randf_range(1.8,5.5)
	var lid := maxf(_now.eyes,1.0-absf(_blink-.09)/.09 if _blink < .18 else 0.0)
	_shut = lid
	_skin.set_shader_parameter("lids",clampf(lid,0.0,1.0))

func _look(delta: float) -> void:
	var want := Vector2.ZERO
	if look.is_finite() and _now.eyes < .8 and _now.roll < 40.0:
		var to := global_transform.affine_inverse()*look-Vector3(0,_rest.head.y*_now.chest,_rest.head.z)
		var side := rad_to_deg(atan2(to.x,to.z))
		if absf(side) < 125.0:
			want = Vector2(clampf(side,-62.0,62.0),clampf(rad_to_deg(atan2(to.y,Vector2(to.x,to.z).length())),-38.0,42.0))
	_gaze = _gaze.lerp(want,1.0-exp(-6.0*delta))

func _tail(roll: Basis, pitch: float, sway: float, _delta: float) -> void:
	var swing := wag*24.0*sin(_time*(15.0 if kind == "dog" else 6.0))+(5.0 if kind == "cat" else 2.0)*sin(_time*.9)*(1.0-smoothstep(.5,1.0,_now.eyes))-sway*1.2
	for i in 4:
		var share := (i+1.0)/4.0
		var late := swing*(.45+share*.8)*cos(i*.35)
		if kind == "cat": # the tip has a life of its own
			late += 9.0*share*share*sin(_time*1.7-i*.9)
		# Up is a turn towards the back, since the tail points to -Z.
		var up: float = pitch*.25*(1.0-share)-_now.tail-_now.curl*i
		_put("tail%d"%(i+1),roll*_y(late-_now.bend*.35-_now.wrap*(i+1)*.85)*_x(up))

# ---- legs ------------------------------------------------------------------------------

func _bend_leg(leg: String, roll: Basis) -> void:
	var fore := leg[0] == "f"
	var top := leg+"_upper"
	var mid := leg+"_lower"
	var end := leg+"_foot"
	var toe := leg+"_toe"
	var trunk: Basis = _turn[_parent[top]]
	_at[top] = _at[_parent[top]]+trunk*(_rest[top]-_rest[_parent[top]])
	var foot: Vector3 = _rest[toe]-_rest[end]
	var target: Vector3 = global_transform.affine_inverse()*_leg[leg].foot
	target.y += _rest[toe].y
	var air: float = 1.0-_leg[leg].t if _leg[leg].t < 1.0 else 0.0
	var tip := Basis.IDENTITY
	if air > 0.0: # the paw hangs a little while it is carried
		tip = _x(-34.0*sin(PI*air)*(1.0 if fore else .7))
	var held: float = _now.tuck
	if _now.lift > .01 and leg == "fr":
		held = _now.lift
	if held > .01:
		# Held to the body: folded under the chest, or a paw given to somebody.
		var long: float = (_rest[top]-_rest[end]).length()
		var near: Vector3 = Vector3(0,-long*.42,long*(.30 if fore else .42))
		if _now.lift > .01 and leg == "fr":
			near = Vector3(0,-long*.10,long*.98)
		elif kind in ["rabbit","ferret"] and _now.chest > 1.6 and fore:
			near = Vector3(0,-long*.25,long*.62)
		var folded: Vector3 = _at[top]+trunk*near
		if _now.roll < 40.0:
			folded.y = maxf(folded.y,_rest[toe].y)
		if fore or _now.chest < 1.6: # standing up, the hind feet stay on the ground
			target = target.lerp(folded,held)
			tip = tip.slerp((trunk*_x(-30.0)).orthonormalized(),held)
	var a: float = (_rest[mid]-_rest[top]).length()
	var b: float = (_rest[end]-_rest[mid]).length()
	# Shoulder and hip go along with a long step.
	if held < .5:
		var along: Vector3 = target-_at[top]
		_at[top] += Vector3(0,-(a+b)*.03*clampf(absf(along.z)/(a+b),0,1),clampf(along.z*.30,-(a+b)*.20,(a+b)*.20))
	var from: Vector3 = _at[top]
	# When the leg is too short the heel comes off the ground, or the toes for a paw
	# far ahead, just as much as is needed.
	var ankle := target-tip*foot
	if from.distance_to(ankle) > (a+b)*.985:
		var most := -100.0 if target.z < from.z+foot.z*.6 else 32.0
		var less := 0.0
		var full := 1.0
		for i in 9:
			var half := (less+full)*.5
			if from.distance_to(target-_x(most*half)*tip*foot) > (a+b)*.985: less = half
			else: full = half
		tip = _x(most*full)*tip
		ankle = target-tip*foot
	var way := ankle-from
	var reach := clampf(way.length(),absf(a-b)+.002,(a+b)*.998)
	way = way.normalized()
	ankle = from+way*reach
	# Elbows point back, knees forward.
	var pole: Vector3 = trunk*Vector3(0,0,-1.0 if fore else 1.0)
	pole = (pole-way*pole.dot(way))
	if pole.length() < .02:
		pole = trunk*Vector3.UP
		pole = pole-way*pole.dot(way)
	pole = pole.normalized()
	var cosine := clampf((a*a+reach*reach-b*b)/(2.0*a*reach),-1.0,1.0)
	var knee := from+way*a*cosine+pole*a*sqrt(1.0-cosine*cosine)
	_turn[top] = _aim(_rest[mid]-_rest[top],knee-from,trunk)
	_at[mid] = knee
	_turn[mid] = _aim(_rest[end]-_rest[mid],ankle-knee,trunk)
	_at[end] = ankle
	_turn[end] = tip

## The shortest turn from one direction to another, starting from the turn of the trunk so
## that the skin does not twist.
static func _aim(rest: Vector3, now: Vector3, trunk: Basis) -> Basis:
	var from := (trunk*rest).normalized()
	var to := now.normalized()
	var axis := from.cross(to)
	if axis.length() < .0001:
		return trunk
	return Basis(axis.normalized(),from.angle_to(to))*trunk

func _apply() -> void:
	for bone: String in _turn:
		var i: int = _bones[bone]
		var parent: String = _parent[bone]
		if parent == "":
			skeleton.set_bone_pose_position(i,_at[bone])
			skeleton.set_bone_pose_rotation(i,(_turn[bone] as Basis).get_rotation_quaternion())
		else:
			var up: Basis = _turn[parent]
			skeleton.set_bone_pose_position(i,up.inverse()*(_at[bone]-_at[parent]))
			skeleton.set_bone_pose_rotation(i,(up.inverse()*(_turn[bone] as Basis)).get_rotation_quaternion())

## The place of a paw on the ground or in the air, for tests.
func paw(leg: String) -> Vector3:
	return global_transform*(_at[leg+"_foot"]+(_turn[leg+"_foot"] as Basis)*(_rest[leg+"_toe"]-_rest[leg+"_foot"]))

func grounded(leg: String) -> bool:
	return _leg[leg].t >= 1.0

func nose_place() -> Vector3:
	return global_transform*(_at.head+(_turn.head as Basis)*(_rest.nose-_rest.head)) if _at.has("head") else global_position

## A band around the neck with a small tag; Color.TRANSPARENT takes it off.
const COLLARS := {"cat":[.5,-.033,.060,.067,.013],"dog":[.35,-.012,.079,.082,.022],"rabbit":[.25,-.010,.064,.079,.012],"ferret":[.5,-.008,.046,.046,.010]}
var _collar: BoneAttachment3D
func collar(color: Color) -> void:
	if _collar:
		_collar.free()
		_collar = null
	if color.a < .5 or not COLLARS.has(kind):
		return
	var fit: Array = COLLARS[kind]
	_collar = BoneAttachment3D.new()
	skeleton.add_child(_collar)
	_collar.bone_name = "neck"
	var along: Vector3 = _rest.head-_rest.neck
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 22
	var wide: float = fit[4]
	var thick: float = wide*.22
	var profile := [Vector2(-.5,0),Vector2(-.4,1),Vector2(.4,1),Vector2(.5,0)]
	for i in sides:
		for k in 3:
			var q := []
			for c: Array in [[i,k],[i+1,k],[i+1,k+1],[i,k+1]]:
				var a: float = TAU*c[0]/sides
				var edge: Vector2 = profile[c[1]]
				q.append(Vector3(cos(a)*(fit[2]+edge.y*thick),sin(a)*(fit[3]+edge.y*thick),edge.x*wide))
			for n in [0,2,1,0,3,2]:
				tool.add_vertex(q[n])
	tool.index()
	tool.generate_normals()
	var band := MeshInstance3D.new()
	band.mesh = tool.commit()
	var leather := StandardMaterial3D.new()
	leather.albedo_color = color
	leather.roughness = .55
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	band.material_override = leather
	var place := Transform3D(Basis.looking_at(-along.normalized(),Vector3.UP),along*float(fit[0]))
	place.origin += place.basis.y*float(fit[1])
	band.transform = place
	_collar.add_child(band)
	var tag := MeshInstance3D.new()
	var disc := SphereMesh.new()
	disc.radius = wide*.42
	disc.height = wide*.84
	disc.radial_segments = 12
	disc.rings = 6
	tag.mesh = disc
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("d9b25f")
	metal.metallic = .6
	metal.roughness = .3
	tag.material_override = metal
	tag.position = place*Vector3(0,-fit[3]-wide*.45,0)
	_collar.add_child(tag)

func head_place() -> Vector3:
	return global_transform*(_at.head as Vector3) if _at.has("head") else global_position+Vector3.UP*.3
