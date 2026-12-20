extends SceneTree

var first = preload("res://net.gd").new()
var second = preload("res://net.gd").new()
var room: Dictionary
var line := ""
var endpoint := OS.get_environment("TEST_ROOM")
var stage := 0
var panel = preload("res://ui/social.gd").new()
var sheet = preload("res://ui/sheet.gd").new()
var friend_id: String


func _initialize() -> void:
	root.add_child(first)
	root.add_child(second)
	first.snapshot.connect(func(peers): room = peers)
	first.notice.connect(print)
	second.notice.connect(print)
	first.chat_line.connect(func(message): line = message)
	root.add_child(sheet)
	panel.open(sheet, first, {}, quit, func(): pass)
	var fields = sheet.column.find_children("*", "LineEdit", true, false)
	fields[0].text = endpoint + "/first"
	fields[1].text = "Ira"
	panel._join(fields[0], fields[1])
	second.join(endpoint + "/second", "Remy")


func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() > 9000:
		printerr(first.contacts, room, first.connected)
		printerr("Network test stalled at stage ", stage)
		quit(1)
		return false
	if second.connected:
		second.send_pose(Vector3(1, 0, 6), 0.2,
			{"skin":2, "hair":1, "top":0, "bottom":3, "style":0, "eyes":3, "face":1}, "dance")
	match stage:
		0:
			if not room.is_empty():
				var peer = room.values()[0]
				if peer.name == "Remy" and peer.action == "dance" and peer.x == 1 and peer.look.eyes == 3 and peer.look.face == 1:
					second.say("By the pier")
					stage = 1
		1:
			if line.ends_with("By the pier"):
				friend_id = room.keys()[0]
				var invalid := room.duplicate(true)
				invalid[friend_id].look.face = 4
				if first._valid_list(invalid, true):
					printerr("Out-of-range appearance accepted")
					quit(1)
					return false
				panel._switch("Nearby")
				first.befriend(friend_id)
				stage = 2
		2:
			if not second.contacts.is_empty():
				second.befriend(second.contacts.keys()[0])
				panel._switch("Friends")
				stage = 3
		3:
			if first.contacts.has(friend_id) and first.contacts[friend_id].online:
				panel._open_thread(friend_id)
				panel._message.text = "Private hello"
				panel._send()
				stage = 7
		7:
			if second.threads.size() and first.threads.size():
				if second.threads.values()[0][0].ends_with("Private hello"):
					stage = 8
		8:
				second._peer.close()
				stage = 4
		4:
			if room.is_empty():
				stage = 5
		5:
			if room.has(friend_id) and first.contacts[friend_id].online:
				first.block(friend_id)
				stage = 6
		6:
			if room.is_empty() and first.connected and first.contacts.is_empty():
				panel.close()
				second.leave()
				first.leave()
				quit(0)
	return false
