extends RefCounted
## The online panel: join page, then Chat, People, Places, Shop and Account.
## Built once per tab; lists refresh at most once per frame and never while typing.

const Protocol := preload("res://online/protocol.gd")
const TABS := ["Chat", "People", "Places", "Shop", "Account"]
const MUTED := Color("bcbec9")
const IVORY := Color("fff9eb")
const WIDTH := 616.0
const REPORTS := {"chat": "Chat messages", "name": "Name", "behaviour": "Behaviour", "other": "Something else"}
const KINDS := {"garments": "Clothes", "accessories": "Accessories"}
const CHARACTERS := {"female": "Woman", "male": "Man", "street": "Street 01", "": "Custom"}

## Follows the on-screen keyboard so the text field stays visible.
class Frame extends PanelContainer:
	var _lift := 0.0
	## A page of fields cannot shrink above the keyboard, so it moves up instead, just
	## far enough to show the field being typed in.
	func _keep_field(raised: float) -> void:
		var lift := 0.0
		var field := get_viewport().gui_get_focus_owner()
		if raised > 0 and field is LineEdit and is_ancestor_of(field):
			var bottom: float = field.get_global_rect().end.y + _lift
			lift = maxf(0, bottom + 14 - (get_viewport_rect().size.y - raised))
		_lift = lift
		offset_top = 20 - lift
		offset_bottom -= lift

	func _process(_delta: float) -> void:
		var raised := 0.0
		if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
			var window := float(maxi(DisplayServer.window_get_size().y, 1))
			raised = DisplayServer.virtual_keyboard_get_height() / window * get_viewport_rect().size.y
		offset_bottom = -20 - raised
		_keep_field(raised)

var _game
var _ui
var _net
var _frame: Frame
var _head: Label
var _people: Button
var _body: VBoxContainer
var _log: RichTextLabel
var _message: LineEdit
var _tab := "Chat"
var _thread := ""      # friend id while a private conversation is open
var _person := ""      # player whose options are open
var _reporting := false
var _kind := "character"
var _age := false
var _recovering := false
var _other_server := false
var _code := ""        # recovery code, shown until the panel closes
var _dirty := false
var _staged := false


func open(game) -> void:
	close()
	_game = game
	_ui = game.sheet
	_net = game.net
	_net.link_changed.connect(_rebuild)
	_net.contacts_changed.connect(_changed)
	_net.roster_changed.connect(_changed)
	_net.wallet_changed.connect(_changed)
	_net.look_changed.connect(_changed)
	_net.home_changed.connect(_changed)
	_net.room_changed.connect(_changed)
	_net.chat_line.connect(_chat)
	_net.direct_line.connect(_direct)
	_net.recovery_code.connect(_recovery)
	_rebuild()


func close() -> void:
	if is_instance_valid(_net):
		for entry: Array in [[_net.link_changed, _rebuild], [_net.contacts_changed, _changed], [_net.roster_changed, _changed],
				[_net.wallet_changed, _changed], [_net.look_changed, _changed], [_net.home_changed, _changed],
				[_net.room_changed, _changed], [_net.chat_line, _chat], [_net.direct_line, _direct], [_net.recovery_code, _recovery]]:
			if entry[0].is_connected(entry[1]):
				entry[0].disconnect(entry[1])
		_stage(false)
	_net = null
	_code = ""
	_person = ""
	_reporting = false


func show_tab(tab: String) -> void:
	_tab = tab
	_thread = ""
	_person = ""
	_reporting = false
	_rebuild()


func _changed(_value = null) -> void:
	_mark()
	if _dirty or not _net or not _net.connected or _tab == "Chat" and _thread.is_empty():
		return
	_dirty = true
	_refresh.call_deferred()


func _refresh() -> void:
	_dirty = false
	if not _net or not is_instance_valid(_frame) or not _net.connected:
		return
	if _thread and not _net.contacts.get(_thread, {}).get("online", false):
		_thread = ""
		_rebuild()
		return
	if _thread or _game.get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		# Not between a finger going down and up: the button would vanish under it.
		_dirty = true
		_game.get_tree().create_timer(.25).timeout.connect(_refresh)
		return
	_fill()


func _rebuild(_value = null) -> void:
	if not _net:
		return
	_ui.clear()
	_ui.root.show()
	_frame = Frame.new()
	_ui.root.add_child(_frame)
	_frame.add_theme_stylebox_override("panel", _ui.plate(Color("10131df5")))
	_frame.anchor_bottom = 1.0
	_frame.offset_left = 24
	_frame.offset_top = 20
	_frame.offset_right = 24 + WIDTH
	_frame.offset_bottom = -20
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_frame.add_child(column)
	var top := _line(column)
	_head = _text(top, "", 26, _ui.LIME)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_small(_ui.button(top, "Close", _game._play), 110)
	if _net.connected:
		var tabs := _line(column)
		tabs.add_theme_constant_override("separation", 6)
		for title: String in TABS:
			var button: Button = _ui.button(tabs, title, show_tab.bind(title), _tab == title)
			if title == "People":
				_people = button
		_mark()
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_body)
	_fill()


## A dot on People while a request or private message waits.
func _mark() -> void:
	if _net and _net.connected and is_instance_valid(_people):
		_people.text = "People •" if not _net.unread.is_empty() or _invited() else "People"


func _invited() -> bool:
	return _net.contacts.values().any(func(entry: Dictionary) -> bool: return entry.status == "incoming")


func _fill() -> void:
	var scrolled := 0
	for old in _body.get_children():
		if old is ScrollContainer:
			scrolled = old.scroll_vertical
		_body.remove_child(old)
		old.queue_free()
	_log = null
	_message = null
	_stage(_net.connected and _tab == "Shop")
	if not _net.connected:
		_head.text = "Play online"
		if _net.pending():
			_note("Connecting to the server…")
			_ui.button(_line(_body), "Cancel", _net.leave)
		else:
			_join_page()
		return
	_head.text = _game.link.title() if _net.room else "Online"
	match _tab:
		"Chat": _chat_page()
		"People":
			if _thread: _private_page()
			elif _person: _person_page()
			else: _people_page()
		"Places": _places_page()
		"Shop": _shop_page()
		"Account": _account_page()
	for list in _body.get_children():
		if list is ScrollContainer:
			list.set_deferred("scroll_vertical", scrolled)


# Building blocks

func _line(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


func _text(parent: Control, value: String, size := 18, color := IVORY) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _note(value: String, parent: Control = _body, color := MUTED) -> Label:
	var label := _text(parent, value, 17, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 200
	return label


func _small(button: Button, width: float) -> Button:
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.custom_minimum_size.x = width
	button.mouse_filter = Control.MOUSE_FILTER_PASS   # a drag on a button still scrolls
	return button


func _list() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(scroll)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column


## A name with one line of detail; buttons go to the right of it.
func _entry(parent: Control, title: String, detail: String, color := MUTED) -> HBoxContainer:
	var row := _line(parent)
	row.custom_minimum_size.y = 56
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", -2)
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(words)
	var name_label := _text(words, title, 20)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if detail:
		_text(words, detail, 16, color).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return row


func _field(parent: Control, value: String, hint: String, limit: int) -> LineEdit:
	var field: LineEdit = _ui.field(parent, value, hint, limit)
	field.custom_minimum_size.y = 56
	var plate: StyleBoxFlat = _ui.plate(Color("1d2130"))
	plate.set_border_width_all(1)
	plate.border_color = Color(IVORY, .28)
	field.add_theme_stylebox_override("normal", plate)
	var lit: StyleBoxFlat = plate.duplicate()
	lit.border_color = _ui.LIME
	field.add_theme_stylebox_override("focus", lit)
	return field


# Join

func _join_page() -> void:
	var known: String = _net.url if _net.url else Protocol.DEFAULT_SERVER
	var name_field: LineEdit
	_note("Meet other players in the same places. Use a nickname, and never share your real name, address, school or phone number.")
	_text(_body, "Nickname", 16, MUTED)
	name_field = _field(_body, _net.nickname, "2 to 20 letters or digits", 20)
	var address: LineEdit
	if Protocol.DEFAULT_SERVER.is_empty() or _other_server:
		_text(_body, "Server address", 16, MUTED)
		address = _field(_body, known, "wss://", 180)
		address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_URL
		if Protocol.DEFAULT_SERVER.is_empty():
			_note("There is no public AFTERHOURS server yet. Enter the address of a server run by someone you trust.")
	var code: LineEdit
	if _recovering:
		_text(_body, "Recovery code from your other phone", 16, MUTED)
		code = _field(_body, "", "XXXXX-XXXXX-XXXXX-XXXXX", 40)
		_note("The other phone is signed out when this code is used.")
	var age: Button = _ui.button(_body, "", func() -> void: pass, _age)
	var label := func() -> void: age.text = ("I am %d or older   ✓" if _age else "Tap to confirm: I am %d or older") % Protocol.MINIMUM_AGE
	label.call()
	age.pressed.connect(func() -> void:
		_age = not _age
		var fresh: Button = _ui.button(_body, "", func() -> void: pass, _age)
		for style: String in ["normal", "hover"]:
			age.add_theme_stylebox_override(style, fresh.get_theme_stylebox(style))
		for tint: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			age.add_theme_color_override(tint, fresh.get_theme_color(tint))
		fresh.free()
		label.call())
	_ui.button(_body, "Join", func() -> void:
		var target := address.text if address else Protocol.DEFAULT_SERVER
		_net.join(target, name_field.text, _age, _game.district, code.text if code else ""), true)
	var more := _line(_body)
	_ui.button(more, "Use my phone's guest" if _recovering else "I have a recovery code", func() -> void:
		_recovering = not _recovering
		_net.nickname = name_field.text
		if address: _net.url = address.text
		_rebuild())
	if not Protocol.DEFAULT_SERVER.is_empty():
		_ui.button(more, "Main server" if _other_server else "Other server", func() -> void:
			_other_server = not _other_server
			_net.url = ""
			_rebuild())


# Chat

func _chat_page() -> void:
	_note("Players near you can read this.")
	_write_area(func(message: String) -> void: _net.say(message))
	for entry: Array in _net.history:
		_add(entry[0], entry[1], entry[2])
	var quick := HFlowContainer.new()
	quick.add_theme_constant_override("h_separation", 6)
	quick.add_theme_constant_override("v_separation", 6)
	_body.add_child(quick)
	_body.move_child(quick, _body.get_child_count() - 2)
	for id: String in ["wave", "dance"]:
		_small(_ui.button(quick, id.capitalize(), _game.command.bind(id)), 84)
	_small(_ui.button(quick, "Emotes", func() -> void:
		_game._play()
		_game._pick_emote()), 84)
	for phrase: String in Protocol.QUICK:
		_small(_ui.button(quick, phrase, func() -> void: _net.say(phrase)), 70)


func _write_area(send: Callable) -> void:
	_log = RichTextLabel.new()
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", 19)
	_log.add_theme_color_override("default_color", IVORY)
	_body.add_child(_log)
	var row := _line(_body)
	_message = _field(row, "", "Say something", 160)
	_message.keep_editing_on_text_submit = true
	var submit := func(_text_value := "") -> void:
		if _message and _message.text.strip_edges():
			send.call(_message.text.strip_edges())
			_message.clear()
	_message.text_submitted.connect(submit)
	_small(_ui.button(row, "Send", submit, true), 110)


func _add(id: String, speaker: String, message: String) -> void:
	# add_text never reads markup, whatever another player writes.
	_log.push_color(_ui.LIME if id == _net.id else Color("9fd8ff"))
	_log.add_text(speaker + "   ")
	_log.pop()
	_log.add_text(message + "\n")


func _chat(id: String, speaker: String, message: String) -> void:
	if _tab == "Chat" and is_instance_valid(_log):
		_add(id, speaker, message)


func _private_page() -> void:
	_net.unread.erase(_thread)
	var row := _entry(_body, _net.contacts[_thread].name, "Private. The server passes messages on without storing them.")
	_small(_ui.button(row, "Back", show_tab.bind("People")), 100)
	var target := _thread
	_write_area(func(message: String) -> void: _net.whisper(target, message))
	for line: String in _net.threads.get(_thread, []):
		_log.add_text(line + "\n")


func _direct(id: String, line: String) -> void:
	if _tab == "People" and _thread == id and is_instance_valid(_log):
		_net.unread.erase(id)
		_log.add_text(line + "\n")
	else:
		_changed()


# People

func _open_thread(id: String) -> void:
	_tab = "People"
	_thread = id
	_person = ""
	_rebuild()


func _open_person(id: String) -> void:
	_person = id
	_reporting = false
	_fill()


func _people_page() -> void:
	var list := _list()
	var groups := {"Friend requests": [], "Friends": [], "Here now": [], "Requests you sent": []}
	for id: String in _net.contacts:
		groups[{"incoming": "Friend requests", "friend": "Friends", "outgoing": "Requests you sent"}[_net.contacts[id].status]].append(id)
	for id: String in _net.peers:
		if not _net.contacts.has(id):
			groups["Here now"].append(id)
	groups["Friends"].sort_custom(func(a: String, b: String) -> bool: return _net.contacts[a].online and not _net.contacts[b].online)
	var any := false
	for title: String in groups:
		if groups[title].is_empty():
			continue
		any = true
		_text(list, title, 17, _ui.LIME)
		for id: String in groups[title]:
			var contact: Dictionary = _net.contacts.get(id, {})
			var who: Dictionary = contact if contact else _net.peers[id]
			var detail := "Muted" if _net.muted.has(id) else ""
			if title == "Friends":
				detail = ("In this place" if _net.peers.has(id) else contact.place if contact.place else "Online") if contact.online else "Offline"
			var row := _entry(list, who.name, detail, _ui.LIME if contact.get("online", false) else MUTED)
			match title:
				"Friend requests":
					_small(_ui.button(row, "Accept", _net.about.bind("befriend", id), true), 100)
					_small(_ui.button(row, "Decline", _net.about.bind("unfriend", id)), 100)
				"Friends":
					if contact.online:
						_small(_ui.button(row, "New message" if _net.unread.has(id) else "Message", _open_thread.bind(id), _net.unread.has(id)), 110)
						if contact.join:
							_small(_ui.button(row, "Join", _net.visit.bind(id), true), 80)
				"Here now":
					_small(_ui.button(row, "Add friend", _net.about.bind("befriend", id), true), 120)
				_:
					_small(_ui.button(row, "Cancel", _net.about.bind("unfriend", id)), 100)
			_small(_ui.button(row, "More", _open_person.bind(id)), 84)
	if not any:
		_note("Nobody is here right now. Players you meet and your friends appear in this list.", list)


func _person_page() -> void:
	var id := _person
	var contact: Dictionary = _net.contacts.get(id, {})
	var who: Dictionary = contact if contact else _net.peers.get(id, {})
	if who.is_empty():
		_person = ""
		_people_page()
		return
	var row := _entry(_body, who.name, "Player %s" % id.left(4))
	_small(_ui.button(row, "Back", _open_person.bind("")), 100)
	if _reporting:
		_note("What is wrong? The report goes to the people who run this server. Message texts are not attached.")
		for reason: String in REPORTS:
			_ui.button(_body, REPORTS[reason], func() -> void:
				_net.report(id, reason)
				_open_person(""))
		return
	if contact.get("status") == "friend":
		if contact.home:
			_ui.button(_body, "Visit their home", _net.visit.bind(id, true), true)
		_ui.button(_body, "Remove friend", func() -> void:
			_net.about("unfriend", id)
			_open_person(""))
	if _net.room.get("owner") == _net.id and _net.peers.has(id):
		_ui.button(_body, "Remove from my home", func() -> void:
			_net.about("remove", id)
			_open_person(""))
	_ui.button(_body, "Unmute" if _net.muted.has(id) else "Mute", func() -> void:
		_net.mute(id, not _net.muted.has(id))
		_fill())
	_note("Muted players are not told. You do not see what they write.")
	_ui.button(_body, "Block", func() -> void:
		_net.about("block", id)
		_open_person(""))
	_note("You and a blocked player never see or hear each other.")
	_ui.button(_body, "Report", func() -> void:
		_reporting = true
		_fill())


# Places

func _places_page() -> void:
	var list := _list()
	_text(list, "Districts", 17, _ui.LIME)
	for id: String in Protocol.places():
		var here: bool = _net.room.get("place") == id
		var row := _entry(list, Protocol.places()[id], "You are here" if here else "", _ui.LIME)
		if not here:
			_small(_ui.button(row, "Go", _net.enter.bind(id), true), 100)
	_text(list, "My home", 17, _ui.LIME)
	var access: String = _net.home.get("access", "closed")
	var inside: bool = _net.room.get("owner") == _net.id
	var row := _entry(list, Protocol.Home.HOMES[_game.profile.homes.get("now", "atelier")].title, {"closed": "Closed. Only you can enter.", "friends": "Open to your friends",
		"code": "Open to friends and to anyone with the code"}[access])
	if not inside:
		_small(_ui.button(row, "Go", _net.enter.bind("home"), true), 100)
	if access == "code":
		var code: String = _net.home.code
		_text(list, "Invite code     " + code.left(4) + "-" + code.substr(4), 26, IVORY)
	var choices := _line(list)
	for option: Array in [["closed", "Closed"], ["friends", "Friends"], ["code", "New code" if access == "code" else "Invite code"]]:
		_ui.button(choices, option[1], func() -> void:
			_game.link.share_home(true)
			_net.open_home(option[0]), access == option[0]).mouse_filter = Control.MOUSE_FILTER_PASS
	_note("Closing the home sends every visitor back to Downtown. It also closes when you go offline.", list)
	_text(list, "Visit with an invite code", 17, _ui.LIME)
	var line := _line(list)
	var field: LineEdit = _field(line, "", "XXXX-XXXX", 12)
	_small(_ui.button(line, "Visit", func() -> void:
		field.release_focus()
		if field.text.strip_edges():
			_net.use_code(field.text), true), 100)


# Shop and online wardrobe

func _stage(on: bool) -> void:
	if on == _staged or not is_instance_valid(_game):
		return
	_staged = on
	_game.link.crowd.visible = not on
	if on:
		_game.screen = "fitting"
		_game.action = ""
		_game.turn = 0
		var base := Vector3(0, 0, 2 if _game.home else 4)
		_game.avatar.global_position = base + Vector3(.95, 0, 0)
		_game.stage.position = base + Vector3(0, 1.42, 2.85)
		_game.stage.fov = 43
		_game.stage.look_at(base + Vector3(0, 1, 0))
		_game.stage.make_current()
	else:
		_game.avatar.position = Vector3.ZERO
		if _game.screen == "fitting":
			_game.screen = "online"
			_game.player.camera.make_current()


func _look() -> Dictionary:
	return _net.look.duplicate(true) if _net.look else Protocol.clean_look(Protocol.look_of(_game.profile))


func _shop_page() -> void:
	var money := _entry(_body, "%d online Credits" % _net.balance, "")
	if _net.bonus:
		_small(_ui.button(money, "Daily bonus  +%d" % _net.bonus, _net.claim_bonus, true), 190)
	_note("Online Credits and clothes are kept by the server and stay separate from your solo Credits.")
	var kinds := _line(_body)
	var options := {"character": "Character"}
	var catalogue := Protocol.catalogue()
	for kind: String in ["garments", "accessories"]:   # homes are shown as decorated in solo play
		options[kind] = KINDS.get(kind, kind.capitalize())
	for kind: String in options:
		_ui.button(kinds, options[kind], func() -> void:
			_kind = kind
			_fill(), _kind == kind)
	var list := _list()
	var look := _look()
	if _kind == "character":
		_characters(list, look)
		return
	var shown := 0
	for id: String in catalogue.kinds.get(_kind, {}):
		var item: Dictionary = catalogue.kinds[_kind][id]
		var fits: bool = not item.has("for") or look.model in item["for"]
		var has: bool = item.price == 0 or _net.owned.has(id)
		if not fits and not has:
			continue
		shown += 1
		var worn: bool = look.wear.get(_kind, {}).get(item.get("slot", "")) == id
		var detail := "Owned online" if has else "%d Credits" % item.price
		if not fits:
			detail += ", for another character"
		var row := _entry(list, Protocol.Life.item(id).get("title", id), detail, _ui.LIME if worn else MUTED)
		if not has:
			var buy := _small(_ui.button(row, "Buying…" if _net.buying.has(id) else "Buy", func() -> void:
				_net.buy(id, item.price)
				_fill(), true), 120)
			buy.disabled = _net.buying.has(id)
		elif look.wear.has(_kind) and fits:
			if worn and not Protocol.palette(id).is_empty():
				_small(_ui.button(row, look.colors.get(id, "Original colour"), _dye.bind(id)), 150)
			_small(_ui.button(row, "Take off" if worn else "Wear", _wear.bind(_kind, item.slot, "" if worn else id), not worn), 120)
	if shown == 0:
		_note("Nothing here for this character yet.", list)


func _characters(list: VBoxContainer, look: Dictionary) -> void:
	for id: String in CHARACTERS:
		if not _game.avatar.model_available(id):
			continue
		var row := _entry(list, CHARACTERS[id], "Playing now" if look.model == id else "", _ui.LIME)
		if look.model != id:
			_small(_ui.button(row, "Choose", func() -> void:
				var next := _look()
				next.model = id
				_net.wear(next), true), 120)
	if look.model in ["female", "male"] and not Protocol.palette("hair").is_empty():
		var hair := _entry(list, "Hair colour", "")
		_small(_ui.button(hair, look.colors.get("hair", "Original"), _dye.bind("hair")), 120)
	var copy := _entry(list, "Solo look", "Character, face, hair and the items you also own online")
	_small(_ui.button(copy, "Copy", func() -> void: _net.wear(Protocol.look_of(_game.profile))), 120)


## The next colour; after the last one the original again.
func _dye(id: String) -> void:
	var next := _look()
	var names := [""] + Protocol.palette(id)
	var color: String = names[(names.find(next.colors.get(id, "")) + 1) % names.size()]
	next.colors.erase(id)
	if color:
		next.colors[id] = color
	_net.wear(next)


func _wear(kind: String, slot: String, id: String) -> void:
	var next := _look()
	next.wear[kind][slot] = id
	_net.wear(next)


# Account

func _account_page() -> void:
	_entry(_body, _net.nickname, "Player %s" % _net.id.left(4))
	_note("This guest lives on this phone. A recovery code moves it to another phone, with friends, Credits and clothes. No e-mail or personal data is needed.")
	if _code:
		_text(_body, _code, 28, _ui.LIME)
		_note("Write it down and keep it private: whoever has it can take over this guest. It is shown only now, and an older code no longer works.")
	else:
		_ui.button(_body, "Make a recovery code", _net.new_recovery_code, true)
	if not _net.blocked.is_empty():
		_text(_body, "Blocked players", 17, _ui.LIME)
		var list := _list()
		for id: String in _net.blocked:
			var row := _entry(list, _net.blocked[id], "Player %s" % id.left(4))
			_small(_ui.button(row, "Unblock", _net.about.bind("unblock", id)), 120)
	else:
		var space := Control.new()
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_body.add_child(space)
	_ui.button(_body, "Go offline", _net.leave)


func _recovery(code: String) -> void:
	_code = code
	if _tab == "Account":
		_fill()
