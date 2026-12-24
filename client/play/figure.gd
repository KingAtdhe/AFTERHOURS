extends RefCounted
## One person in a game: the player or a resident. Plays the clips of tools/play_moves.py
## on a clock of its own (with a pause when something lands), emotes and walking, and
## holds things. The game says where they stand; nobody else moves them meanwhile.
const Emotes := preload("res://actor/emotes.gd")
const Duets := preload("res://actor/duets.gd")
const Props := preload("res://play/props.gd")

var game
var node: Node3D
var avatar: Node3D
var me := false
var clip := ""
var at := 0.0
var rate := 1.0
var ended := false
var frozen := 0.0          # seconds of the pause when something lands
var action := ""           # an emote, when no clip is on
var speed := 0.0           # walking, when no clip is on
var place := Vector3.ZERO
var yaw := 0.0
var _fade := .16
var _length := 1.0
var _loop := false
var _was := Transform3D.IDENTITY
var _facing := 0.0
var _busy := false
var _things: Array[Node] = []
var _sized := false


func setup(session, who: Node3D, mine: bool) -> void:
	game = session
	node = who
	me = mine
	avatar = game.avatar if me else who.avatar
	_was = node.global_transform
	_facing = game.player.facing if me else who.facing
	place = node.global_position
	yaw = _facing
	if me:
		game.action = ""
	else:
		_busy = who.busy
		who.held = true
		who.busy = true
		who.hush()
		who._tag.hide()
		who.look_to = Vector3.INF


## Whether this body knows the clips (the editable avatar and Street 01 do not).
func able() -> bool:
	return avatar.get_model() in Duets.MODELS and avatar._imported != null


func alive() -> bool:
	return is_instance_valid(node) and is_instance_valid(avatar)


func play(id: String, pace := 1.0, fade := .16) -> void:
	action = ""
	speed = 0.0
	if id == clip and not ended and _loop:
		rate = pace
		return
	clip = id
	at = 0.0
	rate = pace
	ended = false
	_fade = fade
	_length = 1.0
	if able():
		var player: AnimationPlayer = avatar._imported._player
		var name := StringName("duets/"+id)
		if player.has_animation(name):
			_length = player.get_animation(name).length
			_loop = player.get_animation(name).loop_mode == Animation.LOOP_LINEAR
		avatar._imported._role = ""   # the same clip may start again


## An emote, or "" to stand.
func act(id := "") -> void:
	clip = ""
	speed = 0.0
	action = id


func walk(pace: float) -> void:
	clip = ""
	action = ""
	speed = pace


func freeze(seconds: float) -> void:
	frozen = maxf(frozen,seconds)


func stand(where: Vector3, heading: float) -> void:
	place = where
	yaw = heading


func forward() -> Vector3:
	return Vector3(-sin(yaw),0,-cos(yaw))


func head() -> Vector3:
	return node.global_position+Vector3.UP*1.62


func step(delta: float) -> void:
	if not alive():
		return
	var now := delta
	if frozen > 0.0:
		frozen -= delta
		now = 0.0
	if me:
		node.global_position = Vector3(place.x,node.global_position.y if game.screen == "game" else place.y,place.z)
		game.player.velocity = Vector3.ZERO
		game.player.facing = yaw
		avatar.position = Vector3.ZERO
		avatar.rotation.y = yaw
	else:
		node.held = true
		node.busy = true
		node.left = maxf(node.left,4.0)
		node.global_position = place
		node.rotation.y = yaw
		node.facing = yaw
		node.visible = true
	if clip and able():
		at += now*rate
		if not _loop and at >= _length-.034:
			at = _length-.034
			ended = true
		var moving := rate if now > 0.0 and not ended else .001
		avatar._imported.together(clip,at,moving,_fade)
		if avatar._rig:
			avatar._rig.hide()
	else:
		if clip:
			at += now*rate
			ended = at >= 1.0
		avatar.animate(speed,action if speed == 0.0 else "",now)
	# Residents and their clips are advanced by hand.
	var player: AnimationPlayer = avatar._imported._player if able() else null
	if player and player.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		player.advance(now)


## Something in the hand ("Right" or "Left") until let_go(); see props.gd.
func hold(thing: Node3D, side := "Right", along := .85, out := .03) -> Node3D:
	var hand: Node3D = Props.hand(avatar,side,thing,along,out)
	if hand:
		_things.append(hand)
	return hand


## The cup, held out on both palms for everybody to see.
func show_cup() -> void:
	let_go()
	var cup: Node3D = Props.model("trophy")
	if cup:
		cup.transform = Transform3D(Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT).scaled(Vector3.ONE*.72),Vector3(0,.02,.0))
		hold(cup,"Right",.9,.012)
	play("fish_show",1.0,.25)


func let_go() -> void:
	for thing in _things:
		if is_instance_valid(thing):
			thing.get_parent().remove_child(thing)
			thing.queue_free()
	_things.clear()


## Back to everyday life. `home`: to the place they were taken from.
func release(back := true) -> void:
	if not alive():
		return
	let_go()
	clip = ""
	if back:
		node.global_transform = _was
	if me:
		game.player.facing = _facing if back else yaw
		game.player.velocity = Vector3.ZERO
		game.avatar.position = Vector3.ZERO
		game.action = ""
	else:
		node.held = false
		node.busy = false
		node.facing = _facing if back else yaw
		node.rotation.y = node.facing
		node.left = maxf(node.left,5.0)
		node.greeted = maxf(node.greeted,30.0)
		avatar.look_away()
	if _sized and able():
		avatar._imported.scale = Vector3.ONE*game.together.own_size(avatar)
	_sized = false


## Two people of one size for as long as their hands touch.
func size(value: float) -> void:
	if able():
		avatar._imported.scale = Vector3.ONE*value
		_sized = true
