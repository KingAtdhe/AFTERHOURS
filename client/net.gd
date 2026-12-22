extends Node
## The connection to an online server, protocol 3. Local play never starts a socket.
## Everything received is checked here before another script sees it.

signal link_changed
signal notice(message: String)
signal room_changed(info: Dictionary)
signal roster_changed
signal contacts_changed(contacts: Dictionary)
signal poses(server_ms: float, list: Dictionary)
signal chat_line(id: String, speaker: String, message: String)
signal direct_line(id: String, message: String)
signal wallet_changed
signal look_changed
signal home_changed
signal layout_changed(layout: Dictionary)
signal recovery_code(code: String)
signal asked(request: Dictionary)          # id, name, duet, ms
signal answered(id: String, yes: bool)
signal duet_began(info: Dictionary)        # n, duet, a, b, x, z, yaw, t
signal duet_ended(number: int)
signal photo_timer(server_ms: float)
signal seat_refused
signal party_changed
signal gift_arrived(gift: Dictionary)      # n, item, name
signal card_changed
signal copy_ready(text: String)
signal erased

const Protocol := preload("res://online/protocol.gd")
const SETTINGS := "user://online.cfg"
const HISTORY := 40

var connected := false
var id := ""
var nickname := ""
var url := ""
## What the server says. Never written to the solo save.
var room := {}
var home := {}
var peers := {}          # id -> {name, look}
var contacts := {}
var blocked := {}
var balance := 0
var owned := {}
var bonus := 0
var look := {}           # accepted appearance, empty before the first one
var giftable := 0
var card := {"status": "", "badges": [], "asks": "all"}
var gifts: Array = []    # not unwrapped yet
var _giving := {}        # friend and item -> request id, like buying
var buying := {}         # item -> request id, kept until the server answers
var history: Array = []  # [id, name, text]
var threads := {}
var unread := {}
var muted := {}

var _peer: WebSocketPeer
var _token := ""
var _recover := ""
var _place := "downtown"
var _entry := 0
var _sent_login := false
var _attempts := 0
var _retry_at := 0
var _deadline := 0
var _next_pose := 0
var _resend_at := 0
var _previous_pose := []
var _id_pattern := RegEx.create_from_string("^[a-f0-9]{16}$")
var _name_pattern := RegEx.create_from_string("^[a-zA-Z0-9_][a-zA-Z0-9_ ]{0,18}[a-zA-Z0-9_]$")


func _init() -> void:
	var file := ConfigFile.new()
	if file.load(SETTINGS) == OK:
		url = str(file.get_value("server", "url", ""))
		nickname = str(file.get_value("server", "name", ""))
		var ids: Variant = file.get_value("chat", "muted", {})
		if ids is Dictionary:
			muted = ids


func _remember() -> void:
	var file := ConfigFile.new()
	file.set_value("server", "url", url)
	file.set_value("server", "name", nickname)
	file.set_value("chat", "muted", muted)
	file.save(SETTINGS)


## Join as the guest stored on this phone, as a new guest, or with a recovery code.
func join(address: String, player_name: String, of_age: bool, place := "downtown", recover := "") -> bool:
	address = address.strip_edges()
	player_name = player_name.strip_edges()
	url = address
	nickname = player_name
	if not of_age:
		notice.emit("Confirm your age to play online.")
	elif not _name_pattern.search(player_name):
		notice.emit("Use 2 to 20 letters, digits, spaces or underscores.")
	elif not (address.begins_with("wss://") or address.begins_with("ws://")):
		notice.emit("The address must begin with wss:// or ws://")
	else:
		leave()
		_place = place
		_recover = recover.strip_edges()
		_token = FileAccess.get_file_as_string(_path()) if FileAccess.file_exists(_path()) else ""
		_remember()
		_open()
		return pending()
	return false


## A guest key is only ever shown to the server that issued it.
func _path() -> String:
	return "user://guest-" + url.sha256_text() + ".key"


func set_place(place: String) -> void:
	_place = place


func has_guest(address: String) -> bool:
	return FileAccess.file_exists("user://guest-" + address.strip_edges().sha256_text() + ".key")


func _open() -> void:
	_retry_at = 0
	_sent_login = false
	_peer = WebSocketPeer.new()
	_peer.inbound_buffer_size = 262144
	_peer.max_queued_packets = 4096
	_peer.heartbeat_interval = 12.0
	_deadline = Time.get_ticks_msec() + 10000
	if _peer.connect_to_url(url) != OK:
		_peer = null
		notice.emit("Cannot connect to this address.")
	link_changed.emit()


func pending() -> bool:
	return not connected and (_peer != null or _retry_at > 0)


func leave() -> void:
	_attempts = 0
	_retry_at = 0
	_recover = ""
	if _peer:
		_peer.close()
		_peer = null
	history.clear()
	threads.clear()
	unread.clear()
	buying.clear()
	_giving.clear()
	gifts.clear()
	giftable = 0
	room = {}
	home = {}
	look = {}
	owned = {}
	balance = 0
	bonus = 0
	_drop()


## Nothing from the server is true any more; talk and appearance stay for a retry.
func _drop() -> void:
	connected = false
	_previous_pose = []
	peers = {}
	contacts = {}
	blocked = {}
	roster_changed.emit()
	contacts_changed.emit(contacts)
	link_changed.emit()


func _retry() -> void:
	_peer = null
	if _attempts >= 6:
		leave()
		notice.emit("Disconnected. Join again when you have a connection.")
		return
	var delay := mini(1 << _attempts, 15)
	_attempts += 1
	_retry_at = Time.get_ticks_msec() + delay * 1000
	_drop()
	notice.emit("Connection lost. Trying again in %d s." % delay)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _retry_at and now >= _retry_at:
		_open()
	if not _peer:
		return
	_peer.poll()
	var state := _peer.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN and not _sent_login:
		_sent_login = true
		var hello := {"type": "join", "version": Protocol.VERSION, "of_age": true, "name": nickname, "place": _place}
		if _recover:
			hello["recover"] = _recover
		else:
			hello["token"] = _token
		_peer.send_text(JSON.stringify(hello))
	while _peer and _peer.get_available_packet_count() > 0:
		var data: Variant = JSON.parse_string(_peer.get_packet().get_string_from_utf8())
		if data is Dictionary and data.get("type") is String:
			_deadline = now + 15000
			_receive(data)
	if not _peer:
		return
	if state == WebSocketPeer.STATE_CLOSED:
		# 1008: refused for a reason. 4001: the same guest joined elsewhere.
		if _peer.get_close_code() == 4002:
			_forget_guest()
		elif _peer.get_close_code() in [1008, 4001]:
			var reason := _peer.get_close_reason()
			leave()
			notice.emit(reason.left(120))
		else:
			_retry()
	elif now > _deadline:
		_peer.close()
		_retry()


func _receive(data: Dictionary) -> void:
	if data.type == "joined":
		_joined(data)
		return
	if data.type == "notice" and data.get("text") is String:
		notice.emit(data.text.left(140))
		return
	if not connected:
		return
	match data.type:
		"tick":
			_tick(data)
		"room":
			var info := _room(data.get("room"))
			if not info.is_empty() and Protocol.is_whole(data.get("n"), 0, 1_000_000_000):
				room = info
				_entry = int(data.n)
				_previous_pose = []
				# After a lost connection: straight back to the same district or own home.
				_place = "home" if info.owner == id else "downtown" if info.owner else info.place
				peers = {}
				room_changed.emit(room)
				roster_changed.emit()
		"home":
			var info := _room(data.get("room"))
			if not info.is_empty():
				home = info
				home_changed.emit()
		"look":
			var value := Protocol.clean_look(data.get("look"))
			if not value.is_empty() and data.get("id") is String and peers.has(data.id):
				peers[data.id].look = value
				roster_changed.emit()
		"card":
			if data.get("id") is String and peers.has(data.id):
				peers[data.id].card = _card(data.get("card"))
				roster_changed.emit()
		"mycard":
			if data.get("card") is Dictionary and data.card.get("asks") in ["all", "friends", "none"]:
				var mine := _card(data.card)
				card = {"status": mine.status, "badges": mine.badges, "asks": data.card.asks}
				card_changed.emit()
		"asked":
			if _is_id(data.get("id")) and _is_name(data.get("name")) and Protocol.Duets.ITEMS.has(data.get("duet")) and Protocol.is_whole(data.get("ms"), 1000, 60000):
				if muted.has(data.id):
					answer(data.id, false)
				else:
					asked.emit(data)
		"asking":
			if _is_id(data.get("id")):
				notice.emit("Waiting for %s…" % peers.get(data.id, {}).get("name", "an answer"))
		"answered":
			if _is_id(data.get("id")) and data.get("yes") is bool:
				answered.emit(data.id, data.yes)
		"duet":
			var good: bool = Protocol.Duets.ITEMS.has(data.get("duet")) and _is_id(data.get("a")) and _is_id(data.get("b")) and Protocol.is_whole(data.get("n"), 1, 1 << 50)
			if good and _bounded(data.get("x"), 100) and _bounded(data.get("z"), 100) and _bounded(data.get("yaw"), 4) and _bounded(data.get("t"), 1e12):
				duet_began.emit(data)
		"duet_end":
			if Protocol.is_whole(data.get("n"), 1, 1 << 50):
				duet_ended.emit(int(data.n))
		"cheese":
			if _bounded(data.get("t"), 1e12):
				photo_timer.emit(float(data.t))
		"stand":
			seat_refused.emit()
		"party":
			room["party"] = _party(data.get("party"))
			party_changed.emit()
		"gift":
			if Protocol.is_whole(data.get("n"), 1, 1 << 50) and data.get("name") is String and not Protocol.Life.item(str(data.get("item"))).is_empty():
				var gift := {"n": int(data.n), "item": data.item, "name": data.name.left(20)}
				if not gifts.any(func(one: Dictionary) -> bool: return one.n == gift.n):
					gifts.append(gift)
					gift_arrived.emit(gift)
		"gifted":
			if data.get("problem") is String:
				_giving.clear()
				notice.emit(data.problem.left(140) if data.problem else "Your gift is on its way.")
				wallet_changed.emit()
		"export":
			if data.get("data") is String:
				copy_ready.emit(data.data)
		"erased":
			erased.emit()
		"layout":
			if data.get("layout") is Dictionary:
				layout_changed.emit(data.layout)
		"layout_saved":
			var left_out := _strings(data.get("denied"))
			if not left_out.is_empty():
				notice.emit("This server does not know %d of your pieces." % left_out.size())
		"contacts":
			_contacts(data)
		"wallet":
			if Protocol.is_whole(data.get("balance"), 0, 1_000_000_000) and Protocol.is_whole(data.get("bonus"), 0, 100000):
				balance = int(data.balance)
				bonus = int(data.bonus)
				giftable = int(data.giftable) if Protocol.is_whole(data.get("giftable"), 0, 1_000_000_000) else 0
				owned = {}
				for item in _strings(data.get("owned")):
					owned[item] = true
				wallet_changed.emit()
		"bought":
			if data.get("item") is String and data.get("problem") is String:
				buying.erase(data.item)
				if data.problem:
					notice.emit(data.problem.left(120))
				wallet_changed.emit()
		"wearing":
			look = Protocol.clean_look(data.get("look"))
			var refused := _strings(data.get("denied"))
			if not refused.is_empty():
				notice.emit("%d of these items are not in your online wardrobe." % refused.size())
			look_changed.emit()
		"recovery":
			if data.get("code") is String:
				recovery_code.emit(data.code.left(40))
		"chat":
			if _is_id(data.get("id")) and _is_name(data.get("name")) and data.get("text") is String and not muted.has(data.id):
				history.append([data.id, data.name, data.text.left(160)])
				if history.size() > HISTORY:
					history.pop_front()
				chat_line.emit(data.id, data.name, data.text.left(160))
		"dm":
			_direct(data)


func _joined(data: Dictionary) -> void:
	if connected or not data.get("token") is String or data.token.length() > 128 or not _is_id(data.get("id")):
		return
	if not Protocol.is_whole(data.get("version"), Protocol.VERSION, Protocol.VERSION):
		leave()
		notice.emit("This server runs an older version than your app.")
		return
	_token = data.token
	id = data.id
	_recover = ""
	connected = true
	_attempts = 0
	var file := FileAccess.open(_path(), FileAccess.WRITE)
	if file:
		file.store_string(_token)
		file.close()
	else:
		notice.emit("Online, but this guest could not be saved on the phone.")
	link_changed.emit()


func _tick(data: Dictionary) -> void:
	var stamp: Variant = data.get("t")
	if not _bounded(stamp, 1e12):
		return
	var changed := false
	for gone in _strings(data.get("gone")):
		changed = peers.erase(gone) or changed
	var seen: Variant = data.get("seen")
	if seen is Dictionary:
		for key: Variant in seen:
			var entry: Variant = seen[key]
			if peers.size() >= 64 or not _is_id(key) or not entry is Dictionary or not _is_name(entry.get("name")):
				continue
			var value := Protocol.clean_look(entry.get("look"))
			if not value.is_empty():
				peers[key] = {"name": entry.name, "look": value, "card": _card(entry.get("card"))}
				changed = true
	if changed:
		roster_changed.emit()
	var list := {}
	var moved: Variant = data.get("p")
	if moved is Dictionary:
		for key: Variant in moved:
			var row: Variant = moved[key]
			if not peers.has(key) or not row is Array or row.size() != 6 or not row[4] is String:
				continue
			if row[4] and row[4] != "sit" and not Protocol.Emotes.ITEMS.has(row[4]):
				row[4] = ""
			if _bounded(row[0], 10000) and _bounded(row[1], 1000) and _bounded(row[2], 10000) and _bounded(row[3], 315) and _bounded(row[5], 1000):
				list[key] = row
	poses.emit(float(stamp), list)


func _room(value: Variant) -> Dictionary:
	if not value is Dictionary or not value.get("place") is String or not value.get("title") is String:
		return {}
	var result := {"place": value.place, "title": value.title.left(40), "copy": 1, "owner": "", "owner_name": "",
		"access": "closed", "code": "", "layout": {}, "party": _party(value.get("party")), "guests": _strings(value.get("guests"))}
	if Protocol.is_whole(value.get("copy"), 1, 10000):
		result.copy = int(value.copy)
	if _is_id(value.get("owner")):
		result.owner = value.owner
		if _is_name(value.get("owner_name")):
			result.owner_name = value.owner_name
		if value.get("access") in ["closed", "friends", "code", "list"]:
			result.access = value.access
		if value.get("code") is String:
			result.code = value.code.left(12)
		if value.get("layout") is Dictionary:
			result.layout = value.layout
	if result.place != "home" and not Protocol.places().has(result.place):
		return {}
	return result


func _contacts(data: Dictionary) -> void:
	var list: Variant = data.get("contacts")
	var others: Variant = data.get("blocked")
	if not list is Dictionary or not others is Dictionary or list.size() > 64 or others.size() > 200:
		return
	var result := {}
	for key: Variant in list:
		var entry: Variant = list[key]
		if not _is_id(key) or not entry is Dictionary or not _is_name(entry.get("name")):
			continue
		if entry.get("status") not in ["friend", "incoming", "outgoing"]:
			continue
		result[key] = {"name": entry.name, "status": entry.status, "online": entry.get("online") == true,
			"place": str(entry.get("place")).left(40), "join": entry.get("join") == true, "home": entry.get("home") == true,
			"party": entry.party if Protocol.PARTY.title.has(entry.get("party")) else ""}
	contacts = result
	blocked = {}
	for key: Variant in others:
		if _is_id(key) and _is_name(others[key]):
			blocked[key] = others[key]
	for key: String in threads.keys():
		if contacts.get(key, {}).get("status") != "friend":
			threads.erase(key)
			unread.erase(key)
	contacts_changed.emit(contacts)


func _direct(data: Dictionary) -> void:
	var from: Variant = data.get("id")
	if not _is_id(from) or contacts.get(from, {}).get("status") != "friend" or not data.get("text") is String or not data.get("outgoing") is bool:
		return
	if muted.has(from) and not data.outgoing:
		return
	var line: String = ("You" if data.outgoing else contacts[from].name) + ":  " + data.text.left(160)
	if not threads.has(from):
		threads[from] = []
	threads[from].append(line)
	if threads[from].size() > HISTORY:
		threads[from].pop_front()
	if not data.outgoing:
		unread[from] = true
	direct_line.emit(from, line)
	if not data.outgoing and unread.has(from):
		notice.emit("Message from " + contacts[from].name)


func send_pose(pos: Vector3, yaw: float, action: String) -> void:
	var now := Time.get_ticks_msec()
	if not connected or room.is_empty() or now < _next_pose:
		return
	var pose := [snappedf(pos.x, .01), snappedf(pos.y, .01), snappedf(pos.z, .01), snappedf(wrapf(yaw, -PI, PI), .01), action]
	if pose == _previous_pose and now < _resend_at:
		return
	# Keep the ten per second rhythm when a frame is a little late.
	_next_pose = maxi(_next_pose + 100, now + 50)
	_previous_pose = pose
	_resend_at = now + 1000
	_send({"type": "pose", "n": _entry, "t": now, "x": pose[0], "y": pose[1], "z": pose[2], "yaw": pose[3], "action": action})


func _send(data: Dictionary) -> void:
	if not connected or _peer.send_text(JSON.stringify(data)) != OK:
		notice.emit("You are offline.")


func say(message: String) -> void:
	_send({"type": "say", "text": message})


func whisper(target: String, message: String) -> void:
	_send({"type": "dm", "id": target, "text": message})


## befriend, unfriend, block, unblock, remove
func about(kind: String, target: String) -> void:
	_send({"type": kind, "id": target})


func report(target: String, reason: String) -> void:
	_send({"type": "report", "id": target, "reason": reason})


func enter(place: String) -> void:
	_send({"type": "enter", "place": place})


func visit(target: String, their_home := false) -> void:
	_send({"type": "visit", "id": target, "home": their_home})


func use_code(code: String) -> void:
	_send({"type": "code", "code": code.left(32)})


func open_home(access: String) -> void:
	_send({"type": "home", "access": access})


func share_layout(layout: Dictionary) -> void:
	_send({"type": "home", "layout": layout})


func wear(value: Dictionary) -> void:
	var wanted := value.duplicate(true)
	for kind: String in wanted.wear:
		wanted.wear[kind] = Protocol.filled(wanted.wear[kind])
	_send({"type": "wear", "look": wanted})


## One request id per intended purchase: pressing twice, or again after a lost
## connection, can never pay twice.
func buy(item: String, price: int) -> void:
	if not buying.has(item):
		buying[item] = Crypto.new().generate_random_bytes(16).hex_encode()
	_send({"type": "buy", "item": item, "price": price, "request": buying[item]})


func claim_bonus() -> void:
	_send({"type": "bonus"})


func new_recovery_code() -> void:
	_send({"type": "recovery"})


func ask(target: String, duet: String, at: Vector3, yaw: float) -> void:
	_send({"type": "ask", "id": target, "duet": duet, "x": snappedf(at.x, .01), "z": snappedf(at.z, .01), "yaw": snappedf(wrapf(yaw, -PI, PI), .001)})


func answer(target: String, yes: bool) -> void:
	_send({"type": "answer", "id": target, "yes": yes})


func stop_duet() -> void:
	_send({"type": "stop"})


func say_cheese() -> void:
	_send({"type": "cheese"})


## An empty party ends it.
func throw_party(party: Dictionary) -> void:
	_send({"type": "party", "party": party if party else null})


func invite(ids: Array) -> void:
	_send({"type": "guests", "ids": ids})


## Like buy(): pressing twice, or again after a lost connection, gives once.
func give(target: String, item: String, price: int) -> void:
	var key := target + item
	if not _giving.has(key):
		_giving[key] = Crypto.new().generate_random_bytes(16).hex_encode()
	_send({"type": "gift", "id": target, "item": item, "price": price, "request": _giving[key]})


func unwrap(number: int) -> void:
	gifts = gifts.filter(func(one: Dictionary) -> bool: return one.n != number)
	_send({"type": "unwrap", "n": number})


func set_card(value: Dictionary) -> void:
	_send({"type": "card", "card": value})


func request_copy() -> void:
	_send({"type": "export"})


func erase_account() -> void:
	_send({"type": "erase", "name": nickname})


## The account is gone; its key on this phone would only be refused.
func _forget_guest() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_path()))
	_token = ""
	leave()
	notice.emit("Your online account and its data were deleted.")


func _card(value: Variant) -> Dictionary:
	var result := {"status": "", "badges": [], "asks": true}
	if value is Dictionary:
		if Protocol.STATUSES.has(value.get("status")):
			result.status = value.status
		result.badges = _strings(value.get("badges")).filter(func(one: String) -> bool: return one in Protocol.BADGES)
		result.asks = value.get("asks") is bool and value.asks
	return result


func _party(value: Variant) -> Dictionary:
	if value is Dictionary:
		for key: String in Protocol.PARTY:
			if not Protocol.PARTY[key].has(value.get(key)):
				return {}
		return {"title": value.title, "music": value.music, "mood": value.mood}
	return {}


## Muting is a private choice on this phone; the other player is not told.
func mute(target: String, on: bool) -> void:
	if on:
		muted[target] = true
	else:
		muted.erase(target)
	_remember()


func _is_id(value: Variant) -> bool:
	return value is String and _id_pattern.search(value) != null


func _is_name(value: Variant) -> bool:
	return value is String and value.length() <= 20 and not value.contains("\n") and _name_pattern.search(value) != null


func _strings(value: Variant) -> Array:
	return value.filter(func(item: Variant) -> bool: return item is String and item.length() <= 40).slice(0, 1000) if value is Array else []


func _bounded(value: Variant, limit: float) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)) and absf(float(value)) <= limit
