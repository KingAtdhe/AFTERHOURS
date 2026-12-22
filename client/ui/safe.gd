extends Node
## Keeps everything that is read or pressed out of a camera hole or rounded corner.
## The picture still fills the whole glass. Controls placed directly on a CanvasLayer
## are moved inwards: those tied to the left edge by the left margin, those tied to the
## right edge by the right one, full-width ones shrink by both. New screens need no call.
##
## Backgrounds (ColorRect, TextureRect) stay full width and their children move instead.
## set_meta("bleed",true) does the same for another control; on a CanvasLayer it means
## that the layer follows the 3D picture and must not be moved at all.
var margins := Vector2.ZERO    # left and right, in interface units
var _known: Array[WeakRef] = []
var _look_in := 0.0


func _enter_tree() -> void:
	get_tree().node_added.connect(_added)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_added)


func _ready() -> void:
	for layer in get_tree().root.find_children("*","CanvasLayer",true,false):
		for child in layer.get_children():
			_added(child)
	get_viewport().size_changed.connect(measure)
	measure()


func _added(node: Node) -> void:
	if node is Control and node.get_parent() is CanvasLayer:
		# After the script that made it has placed it.
		_adopt.call_deferred(node)


func _adopt(node: Variant) -> void:
	if not is_instance_valid(node) or not node.get_parent() or node.get_parent().has_meta("bleed"):
		return
	if node is ColorRect or node is TextureRect or node.has_meta("bleed"):
		for child in node.get_children():
			if child is Control:
				_adopt(child)
		return
	if node.has_meta("safe_shift"):
		return
	node.set_meta("safe_shift",Vector2.ZERO)
	_known.append(weakref(node))
	_place(node)


func _place(node: Control) -> void:
	var want := Vector2(_shift(node.anchor_left),_shift(node.anchor_right))
	var had: Vector2 = node.get_meta("safe_shift")
	if want == had:
		return
	node.set_meta("safe_shift",want)
	node.offset_left += want.x-had.x
	node.offset_right += want.y-had.y


func _shift(anchor: float) -> float:
	return lerpf(margins.x,-margins.y,anchor)


func _process(delta: float) -> void:
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = 1.0      # turning the phone over moves the hole without a new size
		measure()


func measure() -> void:
	var window := DisplayServer.window_get_size()
	var zoom := get_viewport().get_final_transform().get_scale().x
	if OS.get_name() == "Android" or OS.get_name() == "iOS":
		var area := DisplayServer.get_display_safe_area()
		if area.size.x > 0 and window.x > 0:
			set_margins(maxf(area.position.x,0)/zoom,maxf(window.x-area.end.x,0)/zoom)


func set_margins(left: float, right: float) -> void:
	var now := Vector2(minf(left,140),minf(right,140))
	if now.is_equal_approx(margins):
		return
	margins = now
	var alive: Array[WeakRef] = []
	for ref in _known:
		var node: Control = ref.get_ref()
		if node:
			_place(node)
			alive.append(ref)
	_known = alive
