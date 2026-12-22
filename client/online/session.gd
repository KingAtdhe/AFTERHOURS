extends Node
## Joins the game (main.gd) and the connection (net.gd): travelling between shared
## places, the online appearance, other players and an open home.

const Protocol := preload("res://online/protocol.gd")
const Crowd := preload("res://online/crowd.gd")

var crowd := Crowd.new()
## Id of the player whose home this is, empty in one's own places.
var visiting := ""
var _game
var _net
var _arriving := false
var _met := false            # joined this session, so losing the link needs a clean-up
var _shared := ""            # layout last sent, as text


func setup(game) -> void:
	_game = game
	_net = game.net
	add_child(crowd)
	_net.room_changed.connect(_arrive)
	_net.roster_changed.connect(func() -> void: crowd.set_people(_net.peers))
	_net.poses.connect(crowd.take_poses)
	_net.link_changed.connect(_link)
	_net.look_changed.connect(_dress)
	_net.layout_changed.connect(_rearrange)
	_net.chat_line.connect(_spoken)


## True when the server decides about this trip; it answers with a room.
func travel(destination: String) -> bool:
	if _net.pending():
		_net.set_place(destination)   # where to appear once the link is back
	if _arriving or not _net.connected:
		return false
	_net.enter(destination)
	_game.sheet.flash("Travelling…")
	return true


func _arrive(info: Dictionary) -> void:
	crowd.clear()
	var guest_of: String = info.owner if info.owner != _net.id else ""
	if _game.district != info.place or visiting != guest_of:
		_arriving = true
		visiting = guest_of
		_game._travel(info.place)
		_arriving = false
		# Everybody arrives at the same spot; do not stand inside one another.
		if info.owner != _net.id:
			var side := randf_range(-PI, PI)
			_game.player.position += Vector3(sin(side), 0, cos(side)) * (.7 if guest_of else 1.6)
		if guest_of:
			# Never saved: see main.gd _save().
			_game.room.set_meta("visited", true)
			if not _load_layout(info.layout):
				_game.room.load_layout(_game.Home.DEFAULT)
	if info.place == "home" and not guest_of:
		share_home(true)
	_game.previous_hint = ""


func _link() -> void:
	if _net.connected:
		if not _met:
			crowd.warm_up()
		_met = true
	else:
		crowd.clear()
		_shared = ""
		if _met and not _net.pending():
			_met = false
			_dress()
			if visiting:
				visiting = ""
				_game._travel("downtown")
	_game.previous_hint = ""


## Online everyone sees the appearance the server accepted, so show the same one here.
func _dress() -> void:
	var avatar = _game.avatar
	if _net.connected:
		if _net.look.is_empty():
			# First time on this server: start from the solo character.
			_net.wear(Protocol.look_of(_game.profile))
		else:
			Protocol.apply_look(avatar, _net.look)
	else:
		Protocol.apply_look(avatar, Protocol.look_of_dressed(_game.profile))


func _layout_now() -> Dictionary:
	var version: Variant = _game.Home.get("LAYOUT_VERSION")
	return {"v": version if version is int else 1, "data": _game.room.save_layout()}


## The owner's furniture as visitors see it. Called on arrival and after editing.
func share_home(force := false) -> void:
	if not _net.connected or not _game.home or visiting:
		return
	var layout := _layout_now()
	var text := JSON.stringify(layout)
	if force or text != _shared:
		_shared = text
		_net.share_layout(layout)


func _load_layout(layout: Dictionary) -> bool:
	var data: Variant = layout.get("data")
	# load_layout() is typed; another version may use another container.
	return typeof(data) == typeof(_game.room.save_layout()) and _game.room.load_layout(data)


func _rearrange(layout: Dictionary) -> void:
	if visiting and _game.home:
		if _game.screen == "sit":
			_game._play()
		_load_layout(layout)


func _spoken(id: String, _speaker: String, message: String) -> void:
	crowd.speak("" if id == _net.id else id, message)


func title() -> String:
	var info: Dictionary = _net.room
	if visiting:
		return info.owner_name + "'s home   ·   Online"
	if info.owner:
		return "My home   ·   " + {"closed": "Online, closed", "friends": "Open to friends", "code": "Open by code"}[_net.home.get("access", "closed")]
	return info.title + ("  %d" % info.copy if info.copy > 1 else "") + "   ·   Online"


func step() -> void:
	crowd.small = _game.profile.low
	crowd.own_anchor = _game.avatar
	crowd.talking = _game.screen in ["game", "sit"]
	if not _net.connected or _net.room.is_empty():
		return
	if _game.screen == "sit":
		var seat: Transform3D = _game.avatar.global_transform
		_net.send_pose(seat.origin, _game.avatar.global_rotation.y, "sit")
	else:
		_net.send_pose(_game.player.position, _game.player.facing, _game.action if _game.action in Protocol.ACTIONS else "")
