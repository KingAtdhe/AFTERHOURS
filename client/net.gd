extends Node
## Explicit downtown connection. Local play never starts a socket.

signal contacts_changed(contacts: Dictionary)
signal link_changed
signal notice(message: String)
signal snapshot(peers: Dictionary)
signal chat_line(message: String)

signal direct_line(id: String, message: String)
var threads: Dictionary = {}
var unread: Dictionary = {}
var history: Array[String] = []
var contacts: Dictionary = {}
var _id_pattern := RegEx.create_from_string("^[a-f0-9]{16}$")
var _name_pattern := RegEx.create_from_string("^[a-zA-Z0-9_][a-zA-Z0-9_ ]{0,18}[a-zA-Z0-9_]$")
var connected := false
var _peer: WebSocketPeer
var _url := ""
var _nickname := ""
var _sent_login := false
var _retry_at := 0
var _attempts := 0
var _deadline := 0
var _next_pose := 0
var _previous_pose := ""
var _resend_at := 0
var _token := ""


func join(url: String, nickname: String) -> void:
	leave()
	_url = url.strip_edges()
	_nickname = nickname.strip_edges()
	if not _name_pattern.search(_nickname):
		notice.emit("Use 2–20 letters, digits, spaces or underscores.")
		return
	if not (_url.begins_with("wss://") or _url.begins_with("ws://")):
		notice.emit("Use a ws:// or wss:// server address.")
		return
	_token = FileAccess.get_file_as_string(_path()) if FileAccess.file_exists(_path()) else ""
	_connect_room()


func _path() -> String:
	# Do not present one server's guest token to a different endpoint.
	return "user://guest-" + _url.sha256_text() + ".key"


func _connect_room() -> void:
	_retry_at = 0
	_sent_login = false
	_previous_pose = ""
	_next_pose = 0
	_peer = WebSocketPeer.new()
	_peer.inbound_buffer_size = 131072
	_peer.heartbeat_interval = 5.0
	_deadline = Time.get_ticks_msec() + 10000
	if _peer.connect_to_url(_url) != OK:
		_peer = null
		link_changed.emit()
		notice.emit("Cannot connect to this address.")
		return
	link_changed.emit()
	notice.emit("Connecting to Downtown…")


func pending() -> bool:
	return not connected and (_peer != null or _retry_at > 0)


func leave() -> void:
	history.clear()
	threads.clear()
	unread.clear()
	_attempts = 0
	_retry_at = 0
	connected = false
	if _peer:
		_peer.close()
		_peer = null
	snapshot.emit({})
	contacts = {}
	contacts_changed.emit(contacts)
	link_changed.emit()


func _retry() -> void:
	connected = false
	_peer = null
	snapshot.emit({})
	contacts = {}
	contacts_changed.emit(contacts)
	if _attempts >= 5:
		link_changed.emit()
		notice.emit("Disconnected. Rejoin to try again.")
		return
	var delay := 1 << _attempts
	_attempts += 1
	_retry_at = Time.get_ticks_msec() + delay * 1000
	link_changed.emit()
	notice.emit("Connection lost. Retrying in %ds." % delay)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _retry_at and now >= _retry_at:
		_connect_room()
	if not _peer:
		return
	_peer.poll()
	if _peer.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		if _peer.get_close_code() == 1008:
			var reason := _peer.get_close_reason()
			leave()
			notice.emit("Join ended. " + reason)
		else:
			_retry()
		return
	if now > _deadline:
		_peer.close()
		_retry()
		return
	if _peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	if not _sent_login:
		_peer.send_text(JSON.stringify({"type":"join", "version":2, "name":_nickname, "token":_token}))
		_sent_login = true
	while _peer and _peer.get_available_packet_count() > 0:
		var data = JSON.parse_string(_peer.get_packet().get_string_from_utf8())
		if data is Dictionary:
			_deadline = now + 45000
			_receive(data)


func _receive(data: Dictionary) -> void:
	match data.get("type"):
		"joined":
			if connected or not data.get("token") is String or data.token.length() > 128:
				return
			_token = data.token
			connected = true
			link_changed.emit()
			_attempts = 0
			var file := FileAccess.open(_path(), FileAccess.WRITE)
			if file:
				file.store_string(_token)
				file.close()
				notice.emit("Online in Downtown.")
			else:
				notice.emit("Online. Guest could not be saved.")
		"snapshot":
			if connected and _valid_list(data.get("peers"), true):
				snapshot.emit(data.peers)
		"contacts":
			if connected and _valid_list(data.get("contacts"), false):
				contacts = data.contacts
				for key in threads.keys():
					if contacts.get(key, {}).get("status") != "friend":
						threads.erase(key)
						unread.erase(key)
				contacts_changed.emit(contacts)
		"dm":
			var id = data.get("id")
			if not connected or not id is String or contacts.get(id, {}).get("status") != "friend":
				return
			if not data.get("outgoing") is bool or not data.get("text") is String or data.text.length() > 160:
				return
			var sender: String = "You" if data.outgoing else contacts[id].name
			var line: String = sender + "   " + data.text
			if not threads.has(id):
				threads[id] = []
			threads[id].append(line)
			if threads[id].size() > 40:
				threads[id].pop_front()
			if not data.outgoing:
				unread[id] = true
			direct_line.emit(id, line)
			if not data.outgoing and unread.has(id):
				notice.emit("Private message from " + sender + "   /   Friends")
		"chat":
			if connected and data.get("text") is String:
				history.append(data.text.left(210))
				if history.size() > 40:
					history.pop_front()
				chat_line.emit(history.back())
		"notice":
			if data.get("text") is String:
				notice.emit(data.text)


func send_pose(pos: Vector3, yaw: float, look: Dictionary, action: String) -> void:
	var now := Time.get_ticks_msec()
	if not connected or now < _next_pose:
		return
	_next_pose = now + 100
	var pose := JSON.stringify({
		"type":"pose", "x":snappedf(pos.x, .001), "z":snappedf(pos.z, .001),
		"yaw":snappedf(yaw, .001), "look":look, "action":action
	})
	if (pose != _previous_pose or now >= _resend_at) and _peer.send_text(pose) == OK:
		_previous_pose = pose
		_resend_at = now + 300


func _send(data: Dictionary) -> void:
	if not connected or _peer.send_text(JSON.stringify(data)) != OK:
		notice.emit("Offline. Join Downtown first.")


func say(message: String) -> void:
	_send({"type":"say", "text":message.strip_edges()})


func block(id: String) -> void:
	_send({"type":"block", "id":id})


func report(id: String) -> void:
	_send({"type":"report", "id":id})


func _valid_list(entries: Variant, poses: bool) -> bool:
	if not entries is Dictionary or entries.size() > (31 if poses else 64):
		return false
	for id in entries:
		if not id is String or id.length() != 16 or not _id_pattern.search(id):
			return false
		var item = entries[id]
		if not item is Dictionary or not item.get("name") is String:
			return false
		if not _name_pattern.search(item.name) or item.name.contains("\n"):
			return false
		if poses:
			if item.size() != 6 or item.get("action") not in ["", "wave", "dance"]:
				return false
			if not _bounded(item.get("x"), 14) or not _bounded(item.get("z"), 12):
				return false
			if not _bounded(item.get("yaw"), 3.142):
				return false
			if not item.get("look") is Dictionary or item.look.size() not in [5, 7]:
				return false
			if item.look.size() == 5:
				item.look.merge({"eyes":0, "face":0})
			for key in ["skin", "hair", "top", "bottom", "style", "eyes", "face"]:
				var v = item.look.get(key)
				if not _bounded(v, 3) or v < 0 or int(v) != v:
					return false
				item.look[key] = int(v)
		else:
			if item.size() != 3 or not item.get("online") is bool:
				return false
			if item.get("status") not in ["friend", "incoming", "outgoing"]:
				return false
	return true


func _bounded(v: Variant, limit: float) -> bool:
	return typeof(v) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(v)) and absf(float(v)) <= limit


func befriend(id: String) -> void:
	_send({"type":"befriend", "id":id})


func unfriend(id: String) -> void:
	_send({"type":"unfriend", "id":id})


func whisper(id: String, text: String) -> void:
	_send({"type":"dm", "id":id, "text":text.strip_edges()})
