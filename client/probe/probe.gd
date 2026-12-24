extends Node
## Eyes for tests/android_steps, never hands. It exists only in the "Android test"
## export (custom feature "probe"); the preset that players get leaves this folder
## out. It answers questions over a local socket (adb forward) about what is on the
## screen; every action of the test is a real touch sent by Android.
const PORT := 8765

var game: Node
var _server := TCPServer.new()
var _peers: Array[StreamPeerTCP] = []
var _text := {}
var _frames := PackedFloat32Array()
var _process_ms := PackedFloat32Array()
var _physics_ms := PackedFloat32Array()
var _render_ms := PackedFloat32Array()
var _draws := 0
var _triangles := 0
var _last := 0
var _touches: Array = []


## Runs before every other script, so that the time in between is the game's own.
class First extends Node:
	var idle := 0
	var physics := 0
	func _process(_delta: float) -> void: idle = Time.get_ticks_usec()
	func _physics_process(_delta: float) -> void: physics = Time.get_ticks_usec()

var _first := First.new()


func _physics_process(_delta: float) -> void:
	_physics_ms.append((Time.get_ticks_usec()-_first.physics)/1000.0)


func _ready() -> void:
	process_physics_priority = 1000
	_first.process_priority = -1000
	_first.process_physics_priority = -1000
	add_child(_first)
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	game = get_parent()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(),true)
	print("PROBE ","listening" if _server.listen(PORT,"127.0.0.1") == OK else "no port")


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touches.append([event.index,event.pressed,roundi(event.position.x),roundi(event.position.y),event.canceled,Time.get_ticks_msec()])
		if _touches.size() > 40:
			_touches.pop_front()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_touches.append(["back",Time.get_ticks_msec(),Engine.get_process_frames()])


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last and _frames.size() < 20000:
		_frames.append((now-_last)/1000.0)
		_process_ms.append((now-_first.idle)/1000.0)
		_render_ms.append(RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid())+RenderingServer.get_frame_setup_time_cpu())
		_draws = maxi(_draws,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		_triangles = maxi(_triangles,int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	_last = now
	while _server.is_connection_available():
		var fresh := _server.take_connection()
		_peers.append(fresh)
		_text[fresh] = ""
	for peer in _peers.duplicate():
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_peers.erase(peer)
			_text.erase(peer)
			continue
		if peer.get_available_bytes() > 0:
			_text[peer] += peer.get_utf8_string(peer.get_available_bytes())
		while "\n" in _text[peer]:
			var line: String = _text[peer].get_slice("\n",0)
			_text[peer] = _text[peer].substr(line.length()+1)
			peer.put_data((JSON.stringify(_answer(line.strip_edges()))+"\n").to_utf8_buffer())


func _answer(line: String) -> Variant:
	match line.get_slice(" ",0):
		"state": return _state()
		"perf": return _perf()
		"reset": _clear(); return {}
		"scale":
			# A software graphics chip is slow: the course walks with fewer pixels.
			var was := get_viewport().scaling_3d_scale
			get_viewport().scaling_3d_scale = line.get_slice(" ",1).to_float()
			return {"was":was}
		"touches":
			var seen := _touches
			_touches = []
			return seen
		"world":
			var p := line.split_floats(" ")
			return _on_screen(Vector3(p[1],p[2],p[3]))
		"route":
			# The way residents would walk; empty where there is no path.
			var p := line.split_floats(" ")
			if not is_instance_valid(game.locals.residents) or not game.locals.residents.grid:
				return []
			return Array(game.locals.residents._route(game.player.position,Vector3(p[1],0,p[2]))).map(func(at): return [at.x,at.z])
	return {"error":"unknown question"}


func _clear() -> void:
	_frames = PackedFloat32Array()
	_process_ms = PackedFloat32Array()
	_physics_ms = PackedFloat32Array()
	_render_ms = PackedFloat32Array()
	_draws = 0
	_triangles = 0


func _spread(list: PackedFloat32Array) -> Dictionary:
	if list.is_empty():
		return {}
	var sorted := list.duplicate()
	sorted.sort()
	var sum := 0.0
	for value in sorted:
		sum += value
	return {"mean":snappedf(sum/sorted.size(),.01),"p50":snappedf(sorted[sorted.size()/2],.01),"p95":snappedf(sorted[int(sorted.size()*.95)],.01),"max":snappedf(sorted[-1],.01)}


func _perf() -> Dictionary:
	var over := 0
	for value in _frames:
		over += int(value > 100.0)
	var result := {"frames":_frames.size(),"over_100ms":over,"frame_ms":_spread(_frames),"process_ms":_spread(_process_ms),"physics_ms":_spread(_physics_ms),"render_cpu_ms":_spread(_render_ms),
		"draw_calls":_draws,"triangles":_triangles,
		"static_mb":snappedf(Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0,.1),
		"video_mb":snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.0,.1),
		"texture_mb":snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.0,.1),
		"nodes":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),"orphans":int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"pipelines":int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)+Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)+Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH))}
	return result


## Pixel on the phone for a point in the interface.
func _pixel(at: Vector2) -> Array:
	var p := get_viewport().get_final_transform()*at+Vector2(DisplayServer.window_get_position())
	return [roundi(p.x),roundi(p.y)]


func _on_screen(at: Vector3) -> Dictionary:
	var camera := get_viewport().get_camera_3d()
	if not camera or camera.is_position_behind(at):
		return {}
	return {"at":_pixel(camera.unproject_position(at)),"gap":camera.global_position.distance_to(at)}


func _words(node: Node) -> String:
	var result := PackedStringArray()
	if node is Button and node.text:
		result.append(node.text)
	for label: Label in node.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text:
			result.append(label.text)
	return " | ".join(result)


func _state() -> Dictionary:
	var view := get_viewport().get_visible_rect()
	var buttons: Array = []
	var fields: Array = []
	for node: Control in get_tree().root.find_children("*","Control",true,false):
		if not (node is BaseButton or node is LineEdit or node is Slider) or not node.is_visible_in_tree():
			continue
		var layer := node.get_canvas_layer_node()
		if layer and not layer.visible or node.get_viewport() != get_viewport():
			continue
		var area := node.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,node.size)
		var shown := area.intersection(view)
		var up: Node = node.get_parent()
		while up is Control:
			if up is ScrollContainer or up.clip_contents:
				shown = shown.intersection(up.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,up.size))
			up = up.get_parent()
		var entry := {"name":String(node.name),"rect":[roundi(area.position.x),roundi(area.position.y),roundi(area.size.x),roundi(area.size.y)],
			"at":_pixel(shown.get_center()),"shown":snappedf(shown.get_area()/maxf(area.get_area(),1.0),.01),"layer":layer.layer if layer else 0}
		if node is LineEdit:
			entry.text = node.text
			entry.hint = node.placeholder_text
			entry.focus = node.has_focus()
			fields.append(entry)
		else:
			entry.text = _words(node)
			if node is Slider:
				entry.value = node.value
			else:
				entry.off = node.disabled
				entry.held = node.is_pressed()
			buttons.append(entry)
	var labels: Array = []
	for label: Label in get_tree().root.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text and label.get_viewport() == get_viewport():
			labels.append(label.text)
	var player: Node = game.player
	var result := {"screen":game.screen,"covered":"cover" in game and game.cover.busy,"creator":"closet" in game and is_instance_valid(game.closet) and game.closet.first,"duet":game.together.mine.get("kind","") if "together" in game else "","district":game.district,"action":game.action,"buttons":buttons,"fields":fields,"labels":labels,
		"player":[player.position.x,player.position.y,player.position.z],"yaw":player._orbit_yaw,"stick":[player._stick.axis.x,player._stick.axis.y],"speed":player.velocity.length(),
		"stick_at":_pixel(player._stick.global_position+player._stick.size*.5),"stick_reach":player._stick.RADIUS*get_viewport().get_final_transform().get_scale().x,
		"credits":game.profile.life.credits,"model":game.profile.model_id,"title":String(game.profile.get("name") if game.profile.get("name") else ""),"level":game.quality.level if "quality" in game else "","nearby":game.nearby,"connected":game.net.connected,
		"view":[view.size.x,view.size.y],"window":[DisplayServer.window_get_size().x,DisplayServer.window_get_size().y],"screen_px":[DisplayServer.screen_get_size().x,DisplayServer.screen_get_size().y],
		"scale":get_viewport().get_final_transform().get_scale().x,"safe":_rect(DisplayServer.get_display_safe_area()),"cutouts":DisplayServer.get_display_cutouts().map(_rect),
		"keyboard":DisplayServer.virtual_keyboard_get_height(),"fps":Engine.get_frames_per_second(),"max_fps":Engine.max_fps,"scale_3d":get_viewport().scaling_3d_scale,
		"rotation":DisplayServer.screen_get_orientation(),"muted":AudioServer.is_bus_mute(0),"ticks":Time.get_ticks_msec(),"people":[]}
	if is_instance_valid(game.locals.residents):
		for one in game.locals.residents.people:
			var spot := _on_screen(one.global_position+Vector3.UP*1.1)
			result.people.append({"id":one.person.id,"name":one.person.name,"pos":[one.global_position.x,one.global_position.z],"shown":one.shown,"at":spot.get("at",[]),"state":one.state})
	if "seats" in game.room:
		result.seats = game.room.seats.map(func(s): return [s.at.x,s.at.z])
	if is_instance_valid(game.play.barista):
		var shift = game.play.barista
		result.shift = {"step":shift.step(),"value":shift.value,"target":shift.target(),"zone":shift.zone(),"time":shift.time,"active":shift.active,"held":shift.held}
	if is_instance_valid(game.play.delivery):
		var goal: Vector3 = game.play.delivery._guest.global_position
		result.parcel = {"goal":[goal.x,goal.z],"index":game.play.delivery.index,"left":game.play.delivery.left}
	if is_instance_valid(game.rhythm):
		result.rhythm = {"elapsed":game.rhythm.elapsed,"score":game.rhythm.score,"ended":game.rhythm.ended}
	if game.home and is_instance_valid(game.room):
		result.pieces = []
		for row: Array in game.room.save_layout():
			result.pieces.append([row[0],_on_screen(game.room._placed(row).origin+Vector3.UP*.3).get("at",[]),row])
	return result


func _rect(area: Variant) -> Array:
	return [roundi(area.position.x),roundi(area.position.y),roundi(area.size.x),roundi(area.size.y)]
