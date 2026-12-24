extends Node
## Emotes for two while they happen, online and with residents: both walk to their
## places, then one clock drives both. Also the camera, the photo and hand in hand.
##
## A pair is {n, kind, centre: Transform3D, start: ms, people: [2 actors], walk}.
## An actor is {who: "me" | "peer" | "resident", id, node, avatar, model, from}.

const Duets := preload("res://actor/duets.gd")
const Emotes := preload("res://actor/emotes.gd")
const Kit := preload("res://ui/kit.gd")
const Residents := preload("res://world/residents.gd")
const Props := preload("res://play/props.gd")
const STROLL := 1.45          # metres per second hand in hand
const WALK_PACE := 1.18       # of the walk clip, see imported_model.gd

signal began(kind: String, with_whom: String)
signal finished(kind: String, with_whom: String)

var game
var pairs := {}
var mine := {}                # the pair the player is in
var framed := true            # photos get a frame and a date
var _local := 0               # numbers for solo pairs, below zero
var _layer := CanvasLayer.new()
var _bar := HBoxContainer.new()
var _count: Label
var _shutter := 0.0           # moment of the photo on the pair's clock
var _last_ground := Vector3.ZERO


func _ready() -> void:
	process_priority = 2      # after main.gd and the crowd
	_layer.layer = 9
	add_child(_layer)
	_layer.add_child(_bar)
	Kit.place(_bar,Rect2(0,-20,0,0),Vector2(.5,1))
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.add_theme_constant_override("separation",12)
	_count = Kit.text(_layer,"",120,Kit.LIME,true)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.add_theme_constant_override("outline_size",18)
	_count.add_theme_color_override("font_outline_color",Kit.INK)
	Kit.place(_count,Rect2(210,-190,200,150),Vector2(.5,.5))     # beside the two, clear of faces


## True while the player's own character is moved from here.
func holds() -> bool:
	return not mine.is_empty()


func walking() -> bool:
	return holds() and Duets.ITEMS[mine.kind].has("walk")


func _clock(pair: Dictionary) -> float:
	return game.link.crowd.now() if pair.n > 0 else float(Time.get_ticks_msec())


# ------------------------------------------------------------ where to stand

func room_at(at: Vector3, ignore: Array[RID] = []) -> bool:
	var hull := CapsuleShape3D.new()
	hull.radius = .24
	hull.height = 1.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = hull
	query.collision_mask = 1
	query.exclude = ignore+([game.player.get_rid()] as Array[RID])
	query.transform = Transform3D(Basis.IDENTITY,at+Vector3.UP*.95)
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	if not space.intersect_shape(query,1).is_empty():
		return false
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.5,at+Vector3.DOWN*.3,1,query.exclude)
	return not space.intersect_ray(ray).is_empty()


## A clear place for both between two people, or an empty array: [Transform3D].
func find_place(kind: String, me: Vector3, other: Vector3) -> Array:
	var middle := (me+other)*.5
	middle.y = 0
	var line := other-me
	line.y = 0
	var yaw := atan2(-line.x,-line.z) if line.length() > .05 else float(game.player.facing)
	if Duets.ITEMS[kind].way == "side":
		# Both look at the camera for a photo, or where the player was heading.
		var eye: Vector3 = game.player.camera.global_position-middle
		var ahead := atan2(-eye.x,-eye.z) if Duets.ITEMS[kind].has("photo") else float(game.player.facing)
		yaw = ahead
	elif Duets.ITEMS[kind].way == "back":
		yaw += PI
	for reach: float in [0.0,.4,.8,1.2,1.6]:
		for step in (1 if reach == 0.0 else 8):
			var centre := Transform3D(Basis(Vector3.UP,yaw),middle+Vector3(sin(step*PI/4),0,cos(step*PI/4))*reach)
			if room_at((centre*Duets.stand(kind,0)).origin) and room_at((centre*Duets.stand(kind,1)).origin):
				return [centre]
	return []


# ---------------------------------------------------------- beginning, ending

## The figure of one of the two; fuller ones stand a little further apart.
func _shape(one: Dictionary) -> String:
	if one.get("avatar") and is_instance_valid(one.avatar):
		var who: Dictionary = one.avatar.person
		var body: String = String(who.get("outfit","")) if who.get("outfit","") else String(who.get("face",""))
		return "plus" if body.substr(2) in ["andre","tane","tomas"] else "curvy" if body.substr(2) in ["bea","juno","carmen","marcus"] or who.get("build","") == "soft" else "athletic"
	return ""

func actor(who: String, id: String, node: Node3D, avatar: Node3D) -> Dictionary:
	return {"who":who,"id":id,"node":node,"avatar":avatar,"model":avatar.get_model(),"from":node.global_transform,"size":1.0}


## From the server: {n, duet, a, b, x, z, yaw, t}.
func begin_online(info: Dictionary) -> void:
	var people := []
	for id: String in [info.a,info.b]:
		if id == game.net.id:
			people.append(actor("me","",game.player,game.avatar))
		else:
			var person = game.link.crowd.people.get(id)
			if person == null:
				return
			people.append({"who":"peer","id":id,"node":person.root,"avatar":null,"model":person.look.model,"from":person.root.global_transform,"size":1.0})
	_begin({"n":int(info.n),"kind":info.duet,"centre":Transform3D(Basis(Vector3.UP,info.yaw),Vector3(info.x,0,info.z)),"start":float(info.t),"people":people})


## With somebody of the solo game. False when there is no room.
func begin_solo(kind: String, resident: Node3D) -> bool:
	var place := find_place(kind,game.player.global_position,resident.global_position)
	if place.is_empty():
		return false
	_local -= 1
	var pair := {"n":_local,"kind":kind,"centre":place[0],"people":[actor("me","",game.player,game.avatar),actor("resident",resident.person.id,resident,resident.avatar)]}
	var way := 0.0
	for role in 2:
		way = maxf(way,(pair.people[role].from.origin-(place[0]*Duets.stand(kind,role)).origin).length())
	pair.start = Time.get_ticks_msec()+400.0+maxf(500.0,way/1.4*1000.0)
	_begin(pair)
	return true


func _begin(pair: Dictionary) -> void:
	end(pair.n)
	pair.merge({"begun":_clock(pair),"phase":0.0,"cue":0,"walk":0.0,"shown":false})
	pairs[pair.n] = pair
	for one: Dictionary in pair.people:
		if one.who == "me":
			mine = pair
	for one: Dictionary in pair.people:
		_hold(one,true)
	if mine != pair:
		return
	if game.screen != "game":
		game._play()
	game.action = ""
	if walking():
		game.player.limit = STROLL
		game.player.turning = 4.5
		game.player.active = pair.people[0].who == "me"
		game.player.camera.make_current()     # also for the one who is led
	else:
		game._pause("together")
		game.player.velocity = Vector3.ZERO
		_aim(pair)
	_buttons()
	began.emit(pair.kind,_partner(pair).id)


func _hold(one: Dictionary, on: bool) -> void:
	match one.who:
		"peer":
			var person = game.link.crowd.people.get(one.id)
			if person:
				person.held = on
		"resident":
			if is_instance_valid(one.node):
				one.node.held = on
				one.node.busy = on
				one.node.left = maxf(one.node.left,6.0)


func _partner(pair: Dictionary) -> Dictionary:
	return pair.people[1] if pair.people[0].who == "me" else pair.people[0]


func end(number: int) -> void:
	if not pairs.has(number):
		return
	var pair: Dictionary = pairs[number]
	pairs.erase(number)
	for one: Dictionary in pair.people:
		_hold(one,false)
		if is_instance_valid(one.avatar): Props.drop(one.avatar)
		if one.avatar and is_instance_valid(one.avatar) and one.avatar._imported:
			one.avatar._imported.scale = Vector3.ONE*own_size(one.avatar)
	if mine != pair:
		return
	mine = {}
	_shutter = 0.0
	_count.text = ""
	_buttons()
	game.player.limit = INF
	game.player.turning = 16.0
	game.player.velocity = Vector3.ZERO
	if game.screen == "together":
		game.screen = "game"
		game._play()
	elif game.screen == "game":
		game.player.active = true
	finished.emit(pair.kind,_partner(pair).id)


## The player has had enough. Online the server tells both.
func stop() -> void:
	if not holds():
		return
	if mine.n > 0 and game.net.connected:
		game.net.stop_duet()
	var number: int = mine.n
	if number < 0 or not game.net.connected:
		end(number)


## main._play() closes whatever is open; an emote for two is one of those things.
func leave_screen() -> void:
	if game.screen == "together" and holds():
		stop()
		if holds():
			end(mine.n)


func clear() -> void:
	for number: int in pairs.keys():
		if mine and mine.n == number:
			game.screen = "game" if game.screen == "together" else game.screen
			mine = {}
			game.player.limit = INF
			game.player.turning = 16.0
			_shutter = 0.0
			_count.text = ""
			_buttons()
		for one: Dictionary in pairs[number].people:
			_hold(one,false)
			if is_instance_valid(one.avatar): Props.drop(one.avatar)
		pairs.erase(number)


# ------------------------------------------------------------------- the view

func _aim(pair: Dictionary) -> void:
	var item: Dictionary = Duets.ITEMS[pair.kind]
	var centre: Transform3D = pair.centre
	var ahead: Vector3 = -centre.basis.z if item.way == "side" else centre.basis.x
	var angles := [0.0,.4,-.4,.8,-.8] if item.has("photo") else [.35,-.35,PI+.35,PI-.35,.8,-.8]
	game.locals._frame(centre.origin+Vector3.UP*(1.12 if item.has("photo") else 1.02),ahead,angles,2.75 if item.has("photo") else 3.1,.22)


func _buttons() -> void:
	for old in _bar.get_children():
		_bar.remove_child(old)
		old.queue_free()
	if not holds():
		return
	var item: Dictionary = Duets.ITEMS[mine.kind]
	if item.has("photo"):
		Kit.button(_bar,"Photo with timer",func() -> void:
			if mine.n > 0: game.net.say_cheese()
			else: _shutter = _clock(mine)+3500.0,true)
		Kit.button(_bar,"Frame   ·   "+("On" if framed else "Off"),func() -> void:
			framed = not framed
			_buttons())
	if item.loop:
		Kit.button(_bar,"Let go" if item.has("walk") else "Stop",stop)


func timer(server_ms: float) -> void:
	if holds():
		_shutter = server_ms


func _process(delta: float) -> void:
	_bar.visible = holds() and game.screen in ["together","game"] and _shutter == 0.0
	for number: int in pairs.keys():
		if pairs.has(number):
			_step(pairs[number],delta)
	if holds() and _shutter > 0.0:
		var left := (_shutter-_clock(mine))/1000.0
		_count.text = str(ceili(left)) if left > 0.0 and left <= 3.0 else ""
		if left <= 0.0:
			_shutter = 0.0
			_count.text = ""
			_capture()


func _step(pair: Dictionary, delta: float) -> void:
	var item: Dictionary = Duets.ITEMS[pair.kind]
	var now := _clock(pair)
	var at: float = (now-pair.start)/1000.0
	for one: Dictionary in pair.people:
		if one.who == "peer":
			var person = game.link.crowd.people.get(one.id)
			if person == null:
				return   # out of sight; the server sends the end
			person.held = true
			if one.avatar != person.avatar and person.dressed:
				one.avatar = person.avatar
				one.model = person.look.model
		if not is_instance_valid(one.node):
			end(pair.n)
			return
	if at >= 0.0 and item.has("walk"):
		_stroll(pair,delta)
	_same_height(pair,at)
	for role in 2:
		var one: Dictionary = pair.people[role]
		var goal: Transform3D = pair.centre*Duets.stand(pair.kind,role,_shape(one))
		if at < 0.0:
			_approach(pair,one,goal,now,delta)
			continue
		_put(one,goal.origin,goal.basis.get_euler().y)
		if one.avatar and is_instance_valid(one.avatar):
			_play_clip(pair,role,at,delta)
	if at >= 0.0:
		var cues: Array = item.touch
		while pair.cue < cues.size() and at >= float(cues[pair.cue][0]):
			if at < float(cues[pair.cue][0])+.3:
				game.audio.play(cues[pair.cue][1],pair.centre.origin+Vector3.UP*1.2)
			pair.cue += 1
		if not item.loop and at >= item.length and pair.n < 0:
			end(pair.n)


func _put(one: Dictionary, at: Vector3, yaw: float) -> void:
	at.y = one.node.global_position.y
	one.node.global_position = at
	if one.who == "me":
		game.player.facing = yaw
		if game.screen in ["together","game"]:
			game.avatar.position = Vector3.ZERO
			game.avatar.rotation.y = yaw
	else:
		one.node.rotation.y = yaw


## The last steps: walk there, then turn to the other.
func _approach(pair: Dictionary, one: Dictionary, goal: Transform3D, now: float, delta: float) -> void:
	var share := clampf((now-pair.begun)/maxf(pair.start-pair.begun-250.0,1.0),0,1)
	var way: Vector3 = goal.origin-one.from.origin
	way.y = 0
	var done := smoothstep(0.0,1.0,share)
	var before: Vector3 = one.node.global_position
	var at: Vector3 = one.from.origin+way*done
	var yaw: float = goal.basis.get_euler().y
	var from_yaw: float = one.from.basis.get_euler().y if one.who != "me" else one.get("yaw",game.player.facing)
	one["yaw"] = from_yaw
	var heading := atan2(-way.x,-way.z)
	if way.length() > .35:
		yaw = lerp_angle(lerp_angle(from_yaw,heading,smoothstep(0.0,.25,share)),yaw,smoothstep(.7,1.0,share))
	else:
		yaw = lerp_angle(from_yaw,yaw,done)
	_put(one,at,yaw)
	if one.avatar and is_instance_valid(one.avatar):
		var speed := Vector2(at.x-before.x,at.z-before.z).length()/maxf(delta,.001)
		one["speed"] = lerpf(one.get("speed",0.0),speed,1.0-exp(-14.0*delta))
		one.avatar.animate(one.speed if one.speed > .16 else 0.0,"",delta)
		_advance(one,delta)


func _play_clip(pair: Dictionary, role: int, at: float, delta: float) -> void:
	var one: Dictionary = pair.people[role]
	var item: Dictionary = Duets.ITEMS[pair.kind]
	var body = one.avatar._imported
	if not body or pair.people[1-role].model not in Duets.MODELS:
		one.avatar.animate(0.0,"",delta)
		return
	var stroll: bool = pair.walk > .12
	var rate := 1.0
	if item.has("bpm"):
		rate = Emotes.tempo/item.bpm
		at = Emotes.beat*60.0/item.bpm if Emotes.beat >= 0.0 else at*rate
	elif stroll:
		at = pair.phase
		rate = pair.walk/WALK_PACE
	Props.duet(one.avatar,item,role,at)
	body.together(Duets.clip(pair.kind,role,pair.people[1-role].model,stroll),at,rate)
	_advance(one,delta)


## Residents and far players are animated by hand.
func _advance(one: Dictionary, delta: float) -> void:
	var player: AnimationPlayer = one.avatar._imported._player if one.avatar._imported else null
	if player and player.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		player.advance(delta)


## The size a person of one's own has from the character creator (actor/person.gd).
static func own_size(avatar: Node3D) -> float:
	if not "person" in avatar or not avatar.person is Dictionary or avatar.person.is_empty():
		return 1.0
	var person: Dictionary = avatar.Person.sanitize(avatar.person,avatar.get_model())
	return (1.0+person.get("height",0)*avatar.Person.STEP)


## People differ by a few centimetres. Both ease to the size in between, so that
## hands meet; nobody notices, and a missed high five everybody would.
func _same_height(pair: Dictionary, at: float) -> void:
	var sizes := []
	for one: Dictionary in pair.people:
		if not one.avatar or not is_instance_valid(one.avatar) or not one.avatar._imported:
			return
		sizes.append(own_size(one.avatar))
	if sizes == [1.0,1.0]:
		return
	var weight := smoothstep(-.8,0.0,at)
	var item: Dictionary = Duets.ITEMS[pair.kind]
	if not item.loop:
		weight *= 1.0-smoothstep(item.length-.5,item.length,at)
	for role in 2:
		pair.people[role].avatar._imported.scale = Vector3.ONE*lerpf(sizes[role],(sizes[0]+sizes[1])*.5,weight)


# -------------------------------------------------------------- hand in hand

func _stroll(pair: Dictionary, delta: float) -> void:
	var lead: Dictionary = pair.people[0]
	var at: Vector3
	var yaw: float
	if lead.who == "me":
		at = game.player.global_position
		yaw = game.player.facing
	else:
		var person = game.link.crowd.people.get(lead.id) if lead.who == "peer" else null
		if person == null:
			return
		at = person.spot
		yaw = person.yaw
	var turn := Basis(Vector3.UP,yaw)
	var gap: float = Duets.ITEMS[pair.kind].gap
	if lead.who == "me":
		# There must be room for the other one too.
		if pair.shown and not room_at(at+turn*Vector3(gap,0,0)) and room_at(_last_ground+turn*Vector3(gap,0,0)):
			game.player.global_position = Vector3(_last_ground.x,at.y,_last_ground.z)
			game.player.velocity = Vector3.ZERO
			at = game.player.global_position
		_last_ground = at
	var before: Vector3 = pair.centre.origin
	pair.centre = Transform3D(turn,Vector3(at.x,0,at.z)+turn*Vector3(gap*.5,0,0))
	var speed := Vector2(pair.centre.origin.x-before.x,pair.centre.origin.z-before.z).length()/maxf(delta,.001) if pair.shown else 0.0
	pair.walk = lerpf(pair.walk,minf(speed,2.4),1.0-exp(-10.0*delta))
	pair.phase += delta*pair.walk/WALK_PACE
	pair.shown = true
	if mine == pair and lead.who != "me":
		# Led by the other: the camera walks along behind.
		game.player._orbit_yaw = lerp_angle(game.player._orbit_yaw,yaw,1.0-exp(-2.0*delta))
		game.player._boom.rotation.y = game.player._orbit_yaw


# -------------------------------------------------------------------- photos

func _capture() -> void:
	game.audio.play("camera")
	var hidden := [_layer,game.hud,game.sheet]
	for layer: CanvasLayer in hidden:
		layer.hide()
	var talking: bool = game.link.crowd.talking
	game.link.crowd.talking = false
	var picture: Image
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		picture = game.get_viewport().get_texture().get_image()
	for layer: CanvasLayer in hidden:
		layer.show()
	game.link.crowd.talking = talking
	if picture and framed:
		picture = frame(picture)
	var path := "user://Afterhours-%d.png"%int(Time.get_unix_time_from_system()*1000)
	var ok := picture != null and picture.save_png(path) == OK
	if ok:
		game.play.did("photo")
	game.sheet.flash("Saved in your photo album" if ok else "Photo could not be saved")


## An ivory card around the picture with a lime corner mark, like a printed photo.
static func frame(picture: Image) -> Image:
	var size := picture.get_size()
	var edge := maxi(8,size.y/28)
	var foot := edge*3
	picture.convert(Image.FORMAT_RGB8)
	var card := Image.create(size.x+edge*2,size.y+edge+foot,false,Image.FORMAT_RGB8)
	card.fill(Color("fff9eb"))
	card.blit_rect(picture,Rect2i(Vector2i.ZERO,size),Vector2i(edge,edge))
	card.fill_rect(Rect2i(edge,size.y+edge+foot/2-edge/6,size.x/7,maxi(2,edge/3)),Color("a8cc3a"))
	card.fill_rect(Rect2i(edge+size.x/7+edge/2,size.y+edge+foot/2-edge/6,edge,maxi(2,edge/3)),Color("10131d"))
	return card
