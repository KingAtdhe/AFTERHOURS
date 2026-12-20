extends RefCounted

var _ui
var _net
var _near := {}
var _exit: Callable
var _spawn: Callable
var _tab := "Chat"
var _target := ""
var _name := ""
var _server := "ws://127.0.0.1:8765"
var _log: RichTextLabel
var _message: LineEdit


func open(sheet, net, peers: Dictionary, exit: Callable, spawn: Callable) -> void:
	close()
	_ui = sheet
	_net = net
	_near = peers.duplicate()
	_exit = exit
	_spawn = spawn
	net.link_changed.connect(_draw)
	net.contacts_changed.connect(_contacts)
	net.snapshot.connect(_snapshot)
	net.chat_line.connect(_chat)
	net.direct_line.connect(_direct)
	_draw()


func close() -> void:
	if is_instance_valid(_net):
		_net.link_changed.disconnect(_draw)
		_net.contacts_changed.disconnect(_contacts)
		_net.snapshot.disconnect(_snapshot)
		_net.chat_line.disconnect(_chat)
		_net.direct_line.disconnect(_direct)
	_net = null
	_ui = null
	_near = {}
	_exit = Callable()
	_spawn = Callable()


func _contacts(_roster: Dictionary) -> void:
	if _tab == "Private" and _roster.get(_target, {}).get("online", false):
		return
	if _tab != "Chat" and _net.connected:
		_draw()


func _snapshot(peers: Dictionary) -> void:
	var changed := _near.size() != peers.size() or not peers.has_all(_near.keys())
	_near = peers
	if changed and _net.connected and _tab == "Nearby":
		_draw()


func _chat(message: String) -> void:
	if _tab == "Chat" and is_instance_valid(_log):
		_log.add_text(message + "\n")


func _open_thread(id: String) -> void:
	_target = id
	_switch("Private")


func _direct(id: String, message: String) -> void:
	if _tab == "Private" and _target == id and is_instance_valid(_log):
		_net.unread.erase(id)
		_log.add_text(message + "\n")
	elif _tab == "Friends":
		_draw()


func _switch(tab: String) -> void:
	_tab = tab
	_draw()


func _join(address: LineEdit, nickname: LineEdit) -> void:
	_server = address.text.strip_edges()
	_name = nickname.text.strip_edges()
	_net.join(_server, _name)
	if _net.pending():
		_spawn.call()


func _send(_text := "") -> void:
	var body := _message.text.strip_edges()
	if not body.is_empty():
		if _tab == "Private":
			_net.whisper(_target, body)
		else:
			_net.say(body)
		_message.clear()


func _draw() -> void:
	_ui.open("Downtown   /   Social")
	if _net.pending():
		_ui.label("Connecting to the room…")
		_ui.button(_ui.row(), "Cancel connection", _net.leave)
	elif not _net.connected:
		_ui.label("Private playtest   ·   use a trusted server")
		var address = _ui.field(_ui.row(), _server, "Server URL", 180)
		var nickname = _ui.field(_ui.row(), _name, "Guest name", 20)
		_ui.label("Use a nickname. Keep personal details private.", 16)
		_ui.button(_ui.row(), "Join Downtown", _join.bind(address, nickname), true)
	else:
		if _tab == "Private" and not _net.contacts.get(_target, {}).get("online", false):
			_tab = "Friends"
		var tabs = _ui.row()
		for title in ["Chat", "Nearby", "Friends"]:
			_ui.button(tabs, title, _switch.bind(title), _tab == title)
		if _tab in ["Chat", "Private"]:
			var lines = _net.history
			if _tab == "Private":
				_net.unread.erase(_target)
				lines = _net.threads.get(_target, [])
				_ui.label("Private   /   " + _net.contacts[_target].name + " · " + _target.left(4), 16)
			else:
				_ui.label("Public within 25 m   ·   keep details private", 16)
			_log = RichTextLabel.new()
			_log.custom_minimum_size = Vector2(394, 220)
			_log.scroll_following = true
			_log.add_theme_font_size_override("normal_font_size", 18)
			_ui.column.add_child(_log)
			for message in lines:
				_log.add_text(message + "\n")
			var row = _ui.row()
			_message = _ui.field(row, "", "Say something", 160)
			_message.size_flags_stretch_ratio = 3
			_message.text_submitted.connect(_send)
			_ui.button(row, "Send", _send, true)
		else:
			_roster()
	var footer = _ui.row()
	if _net.connected:
		_ui.button(footer, "Disconnect", _net.leave)
	_ui.button(footer, "Back to city", _exit)


func _roster() -> void:
	var entries: Dictionary = _near if _tab == "Nearby" else _net.contacts
	if entries.is_empty():
		_ui.label("Nobody nearby." if _tab == "Nearby" else "No friends or invitations yet.")
		return
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(410, 298)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var original = _ui.column
	original.add_child(scroll)
	_ui.column = VBoxContainer.new()
	_ui.column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_ui.column)
	for id in entries:
		var contact: Dictionary = _net.contacts.get(id, {})
		var status: String = contact.get("status", "")
		var detail := status
		if status == "friend":
			detail = "online" if contact.online else "offline"
		_ui.label("%s · %s  %s" % [entries[id].name, id.left(4), detail], 16)
		var line = _ui.row()
		if status in ["incoming", ""]:
			_ui.button(line, "Accept" if status else "Add", _net.befriend.bind(id), true)
		elif status == "outgoing":
			_ui.button(line, "Cancel", _net.unfriend.bind(id))
		else:
			if contact.online:
				var title := "New DM" if _net.unread.has(id) else "DM"
				_ui.button(line, title, _open_thread.bind(id), true)
			_ui.button(line, "Remove", _net.unfriend.bind(id))
		if status == "incoming":
			_ui.button(line, "Decline", _net.unfriend.bind(id))
		_ui.button(line, "Report", _net.report.bind(id))
		_ui.button(line, "Block", _net.block.bind(id))
	_ui.column = original
