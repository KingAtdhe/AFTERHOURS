extends Node3D
## One resident: a Studio character with their own clothes and colours, who
## walks a given path, stays at a hangout, sits, dances and waves.

const Avatar := preload("res://actor/local_avatar.gd")
const Cast := preload("res://world/resident_cast.gd")
const PACE := 1.12
const Emotes := preload("res://actor/emotes.gd")
const STEPS := ["dance_two_step","dance_hands_up","dance_two_step"]
## Mean brightness of the model's own top, trousers and hair (tools/region_mask.py).
const USUAL := {"female":Vector3(.757,.192,.147), "male":Vector3(.350,.155,.153)}

var person: Dictionary
var avatar := Avatar.new()
var body := StaticBody3D.new()
var path := PackedVector3Array()
var spot := {}
var state := "stay"        # stay, walk, sitting, rising
var action := ""
var speed := 0.0
var facing := 0.0
var left := 3.0            # seconds left at this hangout
var greet := 0.0           # seconds of waving left
var greeted := 0.0         # seconds until the next greeting
var stuck := 0.0
var patience := .7        # seconds of waiting before going around
var tries := 0             # detours since the last real step
var seat := -1            # index of the last seat used
var busy := false          # in conversation
var held := false          # in an emote for two: game/together.gd moves this person
var look_at_player := false
const Stage := preload("res://game/stage.gd")
var shown := true
var every := 1
const Mind := preload("res://world/mind.gd")
var mind := Mind.new()
var pace := PACE           # faster while keeping up with the player
var comes := false         # on the way to the player with something to say
var follows := 0.0         # seconds they still come along with the player
var look_to := Vector3.INF # somebody they are talking to
var words := Label3D.new()
var _speaks := 0.0
var _gesture := ""
var _gesture_left := 0.0
var _slide := 0.0
var _from := Transform3D.IDENTITY
var _seat := Transform3D.IDENTITY
var _tag := Label3D.new()
var _player: AnimationPlayer
var _room: SkeletonModifier3D # keeps the hands outside the clothes
var _owed := 0.0
var _frame := 0


func setup(data: Dictionary) -> void:
	person = data
	name = data.name
	add_child(avatar)
	avatar.person = Cast.PEOPLE.get(data.id,{})
	if preload("res://actor/whole.gd").has(data.id) and Avatar.Person.FACES[data.model].has("r_"+data.id): # made in one piece (actor/whole.gd)
		var tall: int = avatar.person.get("height",0)
		avatar.person = Avatar.Person.DEFAULT[data.model].merged({"face":"r_"+data.id,"height":tall},true)
	avatar.set_model(data.model)
	var habits: Array = Emotes.HABITS.get(data.id,["",""])
	avatar.style("walk",habits[0])
	avatar.style("sit",habits[1])
	_dress()
	_take_player()
	var hull := CapsuleShape3D.new()
	hull.radius = .27
	hull.height = 1.7
	var shape := CollisionShape3D.new()
	shape.shape = hull
	shape.position.y = .85
	body.add_child(shape)
	# Layer 2: the player is stopped, the camera arm and ground checks are not.
	body.collision_layer = 2
	body.collision_mask = 0
	add_child(body)
	_tag.text = "%s\nCity resident"%data.name
	_tag.font_size = 40
	_tag.pixel_size = .0021
	_tag.outline_size = 10
	_tag.outline_modulate = Color("10131dcc")
	_tag.modulate = Color("fff9eb")
	_tag.position.y = 1.95
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.hide()
	add_child(_tag)
	words.font_size = 42
	words.pixel_size = .0021
	words.outline_size = 14
	words.outline_modulate = Color("10131dee")
	words.modulate = Color("d5ff61")
	words.width = 620
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	words.position.y = 2.0
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.hide()
	add_child(words)
	_shadow()
	_player.advance(randf()*3.0)


## The clips run by hand, see animate().
func _take_player() -> void:
	for player: AnimationPlayer in avatar.find_children("*","AnimationPlayer",true,false):
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_player = player


func _dress() -> void:
	if avatar.Person.is_whole(avatar.person,person.model):
		return
	var items := {}
	var own: bool = not avatar.person.is_empty()
	var wears: Dictionary = avatar.person.get("wears",{})
	for slot: String in ["top","bottom"]:
		var wanted: String = wears.get(slot,person[slot])
		items[slot] = wanted if wanted in Avatar.Garments.choices(slot,person.model,own) else ""
	if own:
		var first: Dictionary = {"female":{"top":"white_tee","bottom":"black_jeans"},"male":{"top":"teal_tee","bottom":"indigo_jeans"}}[person.model]
		if items.top == "":
			items.top = first.top
		if items.bottom == "" and not Avatar.Garments.ITEMS[items.top].has("whole"):
			items.bottom = first.bottom
		var shoes: Array = Avatar.Garments.choices("shoes",person.model,true).slice(1)
		items.shoes = wears.shoes if wears.get("shoes","-") in shoes+[""] else shoes[posmod(hash(person.id+"shoes"),shoes.size())]
	# Colourways, once garments offer them; the same person always picks the same.
	var dyes := {}
	for id: String in items.values():
		var colors: Dictionary = Avatar.Garments.ITEMS.get(id,{}).get("colors",{})
		if colors:
			dyes[id] = person.get("dye","") if person.get("dye","") in colors else colors.keys()[posmod(hash(person.id+id),colors.size())]
	if dyes:
		avatar.callv("dress_studio",[items,dyes])
	else:
		avatar.dress_studio(items)
	avatar.wear(avatar.person.get("worn",person.worn))
	var rooms := avatar.find_children("ArmRoom","SkeletonModifier3D",true,false)
	_room = rooms[0] if rooms else null
	if own:
		return # no repainting: they have their own skin, hair and clothes
	for mesh: MeshInstance3D in avatar.get_node("ImportedAvatar").find_children("*","MeshInstance3D",true,false):
		if mesh.skin and not mesh.has_meta("garment") and not mesh.has_meta("strap"):
			var original := mesh.mesh.surface_get_material(0) as BaseMaterial3D
			var tint := ShaderMaterial.new()
			tint.shader = preload("res://actor/region_tint.gdshader")
			tint.set_shader_parameter("albedo",original.albedo_texture)
			tint.set_shader_parameter("surface",original.roughness_texture)
			tint.set_shader_parameter("relief",original.normal_texture)
			tint.set_shader_parameter("regions",load("res://assets/avatars/%s_regions.png"%person.model))
			tint.set_shader_parameter("usual",USUAL[person.model])
			tint.set_shader_parameter("skin",person.skin)
			for part: String in person.paint:
				tint.set_shader_parameter(part,Color(person.paint[part]))
			mesh.material_override = tint


func _shadow() -> void:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0,0,0,.42),Color(0,0,0,0)])
	var image := GradientTexture2D.new()
	image.gradient = fade
	image.fill = GradientTexture2D.FILL_RADIAL
	image.fill_from = Vector2(.5,.5)
	image.fill_to = Vector2(1,.5)
	image.width = 48
	image.height = 48
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = image
	var plane := PlaneMesh.new()
	plane.size = Vector2(.95,.95)
	plane.material = mat
	var node := MeshInstance3D.new()
	node.mesh = plane
	node.position.y = .022
	node.name = "Contact"
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


func grounded() -> bool:
	return state in ["stay","walk"]


## Where this person needs room to stand: while getting up, the place in front of
## the seat. Infinite while sitting, when nobody can be in the way.
func footing() -> Vector3:
	if state == "sitting":
		return Vector3.INF
	return standing_place() if state == "rising" else global_position


## The ground in front of the seat in use.
func standing_place() -> Vector3:
	return Vector3(_from.origin.x,0,_from.origin.z)


func walk(points: PackedVector3Array, where: Dictionary) -> void:
	path = points
	spot = where
	state = "walk"
	action = ""
	stuck = 0.0


func sit(pose: Transform3D) -> void:
	_from = global_transform
	_seat = pose
	_slide = 0.0
	state = "sitting"
	action = "sit"
	speed = 0.0
	body.process_mode = Node.PROCESS_MODE_DISABLED


func rise() -> void:
	state = "rising"
	action = ""
	_slide = 0.0


func settle_back() -> void:
	state = "sitting"
	action = "sit"
	_slide = 1.0-_slide


## Moves and turns. Returns true when a walk has just ended.
func step(delta: float, blocked: bool, player: Vector3) -> bool:
	greet = maxf(0.0,greet-delta)
	_speaks = maxf(0.0,_speaks-delta)
	_gesture_left = maxf(0.0,_gesture_left-delta)
	greeted = maxf(0.0,greeted-delta)
	if held:
		facing = rotation.y
		return false
	var arrived := false
	match state:
		"sitting":
			_slide = minf(1.0,_slide+delta/.7)
			global_transform = _from.interpolate_with(_seat,smoothstep(0.0,1.0,_slide))
			facing = rotation.y
		"rising":
			_slide = minf(1.0,_slide+delta/.7)
			global_transform = _seat.interpolate_with(_from,smoothstep(0.0,1.0,_slide))
			if _slide >= 1.0:
				state = "stay"
				global_position.y = 0.0
				facing = rotation.y
				body.process_mode = Node.PROCESS_MODE_INHERIT
		_:
			var want := facing
			var goal := 0.0
			if busy or greet > 0.0 or look_at_player:
				var to := player-global_position
				if Vector2(to.x,to.z).length() > .1:
					want = atan2(-to.x,-to.z)
			elif state == "walk" and not path.is_empty():
				var to := path[0]-global_position
				to.y = 0.0
				var gap := to.length()
				if gap < .06:
					path.remove_at(0)
				if path.is_empty():
					arrived = true
				else:
					want = atan2(-to.x,-to.z) if gap > .02 else facing
					var off := absf(angle_difference(facing,want))
					if not blocked and off < 1.0:
						goal = pace*(1.0-.6*off)
						if path.size() == 1:
							goal = minf(goal,.35+gap*1.6)
			elif state == "stay" and look_to.is_finite():
				var to := look_to-global_position
				want = atan2(-to.x,-to.z)
			elif state == "stay" and spot.has("yaw"):
				want = spot.yaw
			facing = lerp_angle(facing,want,1.0-exp(-6.0*delta))
			rotation.y = facing
			speed = move_toward(speed,goal,3.2*delta)
			if state == "walk" and not path.is_empty() and speed > 0.0 and not busy:
				# Follow the checked line exactly; only the body turns smoothly.
				var to := path[0]-global_position
				to.y = 0.0
				global_position += to.limit_length(speed*delta)
			global_position.y = 0.0
	return arrived


## Runs the animation; far residents get fewer, longer steps.
func animate(delta: float) -> void:
	if held:
		visible = not Stage.blocks(global_position)
		return
	visible = shown and not Stage.blocks(global_position)
	words.visible = _speaks > 0.0 and not busy
	if is_instance_valid(_room): # nobody sees from afar whether a hand touches a coat
		_room.active = shown and every < 4
	if not shown:
		return
	_owed += delta
	_frame += 1
	if _frame%every:
		return
	var doing := action
	if busy and state != "sitting":
		doing = _gesture if _gesture_left > 0.0 else ""
	elif greet > 0.0 and state != "sitting" and action != "dance":
		doing = "wave"
	var tune := [Emotes.beat,Emotes.tempo]
	if doing == "dance":
		doing = STEPS[posmod(hash(person.id),STEPS.size())]
		if spot.get("tag") == "club":
			# Inside After Dark it is always the club track, also for someone
			# who listens from the plaza.
			Emotes.beat = get_parent().room.club_beat
			Emotes.tempo = 120.0
	if not is_instance_valid(_player): # another body, for example from set_person()
		_take_player()
	avatar.animate(speed if speed > .16 else 0.0,"" if speed > .16 else doing,_owed)
	_player.advance(_owed)
	Emotes.beat = tune[0]
	Emotes.tempo = tune[1]
	_owed = 0.0


func set_near(near: bool) -> void:
	_tag.visible = near and not busy and _speaks <= 0.0
	if near:
		_tag.text = "%s · City resident"%person.name+("\n( %s )"%mind.thought if mind.thought else "")

## Words over their head, for somebody nearby to read.
func say(line: String) -> void:
	words.text = line
	_speaks = 2.2+line.length()*.055
	_tag.hide()
	voice(line)

## The mouth, the hands and the mood of what is said.
func voice(line: String) -> void:
	avatar.feel(mind.mood)
	avatar.speak(minf(1.0+line.length()*.05,14.0))

## One gesture while they talk.
func gesture(id: String) -> void:
	_gesture = id
	_gesture_left = Emotes.ITEMS.get(id,{}).get("length",0.0)

func hush() -> void:
	_speaks = 0.0
	words.hide()
	avatar.hush()

func speaking() -> bool:
	return _speaks > 0.0


func set_shadow(real: bool) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if real else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mesh: GeometryInstance3D in avatar.find_children("*","GeometryInstance3D",true,false):
		mesh.cast_shadow = mode
