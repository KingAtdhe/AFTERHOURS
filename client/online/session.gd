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
var _shared := ""            # home last sent, as text
var _away := false           # online or about to be again: residents stay at home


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
	_net.duet_began.connect(func(info: Dictionary) -> void:
		if _net.id in [info.a, info.b]:
			_game.sheet.toast.hide()     # "Waiting for …" has its answer
		_game.together.begin_online(info))
	_net.duet_ended.connect(func(number: int) -> void: _game.together.end(number))
	_net.photo_timer.connect(func(at: float) -> void: _game.together.timer(at))
	_net.seat_refused.connect(func() -> void:
		if _game.screen == "sit":
			_game._play()
			_game.sheet.flash("That seat was just taken"))


## True when the server decides about this trip; it answers with a room.
func travel(destination: String) -> bool:
	if _net.pending():
		_net.set_place(destination)   # where to appear once the link is back
	if _arriving:
		return false
	if not _net.connected:
		visiting = ""
		return false
	_net.enter(destination)
	_game.sheet.flash("Travelling…")
	return true


func _arrive(info: Dictionary) -> void:
	crowd.clear()
	var guest_of: String = info.owner if info.owner != _net.id else ""
	# _game.home is false after moving to the player's other home.
	if _game.district != info.place or visiting != guest_of or _game.home != (info.place == "home"):
		_arriving = true
		visiting = guest_of
		_game._travel(info.place)
		_arriving = false
		# Everybody arrives at the same spot; do not stand inside one another.
		if info.owner != _net.id:
			var side := randf_range(-PI, PI)
			_game.player.position += Vector3(sin(side), 0, cos(side)) * (.7 if guest_of else 1.6)
	if info.place == "home" and not guest_of:
		_game.room.store(_game.profile)
		share_home(true)
	_game.previous_hint = ""


## main.gd calls this instead of reading the player's own save for a visited home.
func furnish(room: Node3D) -> void:
	Protocol.furnish(room, _net.room.get("layout", {}), _game.profile.low)


## Solo progress stands still while online: no pay, purchases or counters, and the
## residents, who live in the solo save, make room for real people.
func _solo_pause() -> void:
	var away: bool = _net.connected or _net.pending()
	if away == _away:
		return
	_away = away
	if away and is_instance_valid(_game.play.delivery):
		_game.play.delivery.end(false)   # parcels already delivered are still paid
	_game.profile.life.paused = away
	if _game.room:
		_game.locals.enter(_game.district, _game.room)


func _link() -> void:
	_solo_pause()
	if not _net.connected:
		_game.together.clear()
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


## The owner's home as visitors see it. Called on arrival, after editing and on opening it.
func share_home(force := false) -> void:
	if not _net.connected:
		return
	var layout := Protocol.home_of(_game.profile)
	var text := JSON.stringify(layout)
	if force or text != _shared:
		_shared = text
		_net.share_layout(layout)


## The owner moved something while this player is there: build the home again and
## stay on the spot.
func _rearrange(layout: Dictionary) -> void:
	if not visiting or not _game.home:
		return
	_net.room.layout = layout
	var spot: Vector3 = _game.player.position
	var facing: float = _game.player.facing
	var same_shell: bool = _game.room.home_id == layout.get("data", {}).get("home")
	_arriving = true
	_game._travel("home")
	_arriving = false
	if same_shell:
		_game.player.position = spot
		_game.player.facing = facing


## Someone else already sits there.
func seat_taken(at: Vector3) -> bool:
	var who := someone_on(at)
	if who:
		_game.sheet.flash(who + " is sitting there")
	return who != ""


## Name of the player on a seat. Neighbours on a sofa are forty centimetres apart.
func someone_on(at: Vector3) -> String:
	for person: Crowd.Person in crowd.people.values():
		if person.action == "sit" and person.root.global_position.distance_to(at) < .3:
			return person.name
	if is_instance_valid(_game.locals.residents):
		for one in _game.locals.residents.people:
			if one.state == "sitting" and one.global_position.distance_to(at) < .3:
				return one.person.name
	return ""


func _spoken(id: String, _speaker: String, message: String) -> void:
	crowd.speak("" if id == _net.id else id, message)


## The party in the home this player is in, or nothing.
func party() -> Dictionary:
	return _net.room.get("party", {}) if _net.connected and _game.home else {}


## Light the room for the party that is on, and put it out afterwards.
func _light() -> void:
	var on := party()
	var lights: Node = _game.room.get_node_or_null("Party") if _game.room else null
	if lights and (on.is_empty() or lights.mood != on.mood):
		lights.name = "Over"
		lights.queue_free()
		_game.room.set_hour(_game.room.hour)
		lights = null
	if not lights and on and on.mood != "day":
		lights = load("res://world/party_lights.gd").new()
		lights.name = "Party"
		lights.mood = on.mood
		_game.room.add_child(lights)


func title() -> String:
	var info: Dictionary = _net.room
	if party() and _game.home:
		return Protocol.PARTY.title[info.party.title] + "   ·   " + ("My home" if not visiting else info.owner_name + "'s home")
	if visiting:
		return info.owner_name + "'s home   ·   Online"
	if info.owner:
		return "My home   ·   " + {"closed": "Online, closed", "friends": "Open to friends", "code": "Open by code", "list": "Guest list"}[_net.home.get("access", "closed")]
	return info.title + ("  %d" % info.copy if info.copy > 1 else "") + "   ·   Online"


func step() -> void:
	_light()
	crowd.small = _game.profile.low
	crowd.own_anchor = _game.avatar
	crowd.talking = _game.screen in ["game", "sit", "together"] and not _game.picker
	if not _net.connected or _net.room.is_empty():
		return
	if _game.screen == "sit":
		var seat: Transform3D = _game.avatar.global_transform
		_net.send_pose(seat.origin, _game.avatar.global_rotation.y, "sit")
	else:
		_net.send_pose(_game.player.position, _game.player.facing, _game.action if Protocol.Emotes.ITEMS.has(_game.action) else "")
