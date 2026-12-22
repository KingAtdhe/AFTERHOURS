extends Node
## A courier run through Downtown: pick up at the start, then carry each parcel to
## a random place that can be walked to, against the clock.
signal finished(result: Dictionary)
signal dropped(in_time: bool, spare: float)

const Kit := preload("res://ui/kit.gd")
const Balance := preload("res://game/balance.gd")
const Waypoint := preload("res://ui/waypoint.gd")
const LocalAvatar := preload("res://actor/local_avatar.gd")
const CELL := 0.6
const REACH := 1.35

var skill := 1
var walker: CharacterBody3D
var running := true      # false while another screen is open
var total := 3
var index := 0
var in_time := 0
var late := 0
var left := 0.0
var limit := 1.0
var raw := 0.0
var over := false
var places := {}         # cell -> steps from the pick-up
var landmarks := {}
## Where residents stand right now.
var people := func() -> Array: return []
var _dice := RandomNumberGenerator.new()
var _mark := Waypoint.new()
var _layer := CanvasLayer.new()
var _title: Label
var _count: Label
var _bar := Kit.Bar.new(8)
var _guest
var _guest_time := 0.0
var _stay := 0.0
var _last := Vector3.INF

func setup(level: int, courier: CharacterBody3D, known_places: Dictionary, dice_seed := 0) -> void:
	skill = level
	walker = courier
	landmarks = known_places
	total = Balance.DELIVERY.drops + (skill - 1) / 2
	if dice_seed:
		_dice.seed = dice_seed
	else:
		_dice.randomize()

## Every spot on foot from here, found with the courier's own body size. Cells are
## smaller than the body, so the search cannot step through a wall.
static func reachable(space: PhysicsDirectSpaceState3D, from: Vector3, skip: Array[RID], radius := 32.0) -> Dictionary:
	var body := CapsuleShape3D.new()
	body.radius = 0.42
	body.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.exclude = skip
	# Buildings and furniture only. Residents (layer 2) walk about: counted as walls
	# they could shut the courier in wherever one happened to stand.
	query.collision_mask = 1
	var origin := Vector2i(roundi(from.x / CELL), roundi(from.z / CELL))
	var found := {origin: 0}
	var line := [origin]
	var head := 0
	while head < line.size() and found.size() < 6000:
		var cell: Vector2i = line[head]
		head += 1
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + way
			if found.has(next) or Vector2(next - origin).length() * CELL > radius:
				continue
			var at := Vector3(next.x * CELL, 0, next.y * CELL)
			query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.0)
			if not space.intersect_shape(query, 1).is_empty():
				continue
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.4, 1)
			ray.exclude = skip
			if space.intersect_ray(ray).is_empty():
				continue
			found[next] = found[cell] + 1
			line.append(next)
	return found

func _ready() -> void:
	_survey()
	_mark.walker = walker
	add_child(_mark)
	_guest = LocalAvatar.new()
	add_child(_guest)
	_build_card()
	if places.size() < 40:
		# The district was loaded this very frame and has no colliders yet.
		set_process(false)
		await get_tree().physics_frame
		await get_tree().physics_frame
		_survey()
		set_process(true)
	_next()

func _survey() -> void:
	places = reachable(walker.get_world_3d().direct_space_state, walker.global_position, [walker.get_rid()])

func _build_card() -> void:
	_layer.layer = 1
	add_child(_layer)
	var card := Panel.new()
	card.add_theme_stylebox_override("panel", Kit.box(Color("10131de6"), 18))
	_layer.add_child(card)
	Kit.place(card, Rect2(-240, -112, 480, 88), Vector2(0.5, 1))
	_count = Kit.text(card, "", 16, Kit.LIME, true)
	Kit.place(_count, Rect2(20, 8, 300, 24))
	_title = Kit.text(card, "", 20, Kit.IVORY, true)
	Kit.place(_title, Rect2(20, 32, 330, 28))
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(_bar)
	Kit.place(_bar, Rect2(20, 68, 326, 8))
	var stop := Kit.button(card, "End run", end.bind(false), false, 17)
	Kit.place(stop, Rect2(364, 14, 102, 60))

func place_name(at: Vector3) -> String:
	var best := ""
	var near := INF
	for id: String in landmarks:
		var gap: float = Vector2(at.x - landmarks[id].x, at.z - landmarks[id].z).length()
		if gap < near:
			near = gap
			best = id
	return "Guest near " + best if best else "Guest"

## Metres on foot between two cells. Steps go in four directions, so a diagonal
## walk is counted too long; 0.85 is the average over all headings.
func walk_length(from: Vector2i, to: Vector2i) -> float:
	var steps := {from: 0}
	var line := [from]
	var head := 0
	while head < line.size():
		var cell: Vector2i = line[head]
		head += 1
		if cell == to:
			return steps[cell] * CELL * 0.85
		for way: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + way
			if places.has(next) and not steps.has(next):
				steps[next] = steps[cell] + 1
				line.append(next)
	return Vector2(to - from).length() * CELL * 1.35

func _next() -> void:
	var here := Vector2i(roundi(walker.global_position.x / CELL), roundi(walker.global_position.z / CELL))
	# Room around the guest, not on top of the last one, and a proper walk away.
	var open := places.keys().filter(func(cell: Vector2i):
		var gap := Vector2(cell - here).length() * CELL
		return gap > 7.0 and [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].all(func(way): return places.has(cell + way)))
	# Not on top of somebody.
	var clear := open.filter(func(cell: Vector2i): return people.call().all(func(at: Vector3): return Vector2(at.x - cell.x * CELL, at.z - cell.y * CELL).length() > 1.2))
	if not clear.is_empty():
		open = clear
	if open.is_empty():
		end(false)
		return
	var cell: Vector2i = open[_dice.randi() % open.size()]
	var goal := Vector3(cell.x * CELL, 0, cell.y * CELL)
	limit = walk_length(here, cell) / (Balance.DELIVERY.pace + Balance.DELIVERY.pace_skill * (skill - 1)) + Balance.DELIVERY.spare - Balance.DELIVERY.spare_skill * (skill - 1)
	left = limit
	_mark.aim(goal, "Parcel %d" % (index + 1))
	_count.text = "Parcel %d of %d" % [index + 1, total]
	_title.text = place_name(goal)
	var who: String = ["female", "male", "street"][index % 3]
	_guest.dress({})
	if _guest.model_available(who):
		_guest.set_model(who)
	_guest.show()
	_guest.position = goal
	_guest.rotation.y = _dice.randf() * TAU
	_stay = 0.0

func _process(delta: float) -> void:
	_layer.visible = running
	_mark.shown(running and _stay <= 0)
	if not running or over:
		return
	var to: Vector3 = walker.global_position - _guest.global_position
	_guest.rotation.y = lerp_angle(_guest.rotation.y, atan2(-to.x, -to.z), 1 - exp(-6 * delta))
	_guest.animate(0, "wave" if to.length() < 6 or _stay > 0 else "", delta)
	if _stay > 0:
		_stay -= delta
		if _stay <= 0:
			if index >= total:
				end(true)
			else:
				_next()
		return
	left -= delta
	_bar.ratio = left / limit
	_bar.tint = Kit.LIME if left > limit * 0.35 else Kit.CORAL
	_count.text = "Parcel %d of %d   ·   %d s" % [index + 1, total, ceili(maxf(left, 0))]
	if _mark.distance() < REACH:
		_drop(true)
	elif left <= 0:
		_drop(false)

func _drop(good: bool) -> void:
	index += 1
	if good:
		in_time += 1
		raw += Balance.DELIVERY.drop + Balance.DELIVERY.speedy * clampf(left / limit * 1.6, 0, 1)
		_title.text = "Delivered. Thank you!"
	else:
		late += 1
		_title.text = "Too late. The guest has left."
		_guest.hide()
	dropped.emit(good, maxf(left, 0) / limit)
	_stay = 1.3

func result(complete: bool) -> Dictionary:
	return {"job": "delivery", "complete": complete and in_time > 0, "drops": in_time, "late": late, "total": total,
		"credits": raw + (Balance.DELIVERY.bonus if complete and in_time else 0),
		"xp": Balance.DELIVERY.xp * in_time + (Balance.DELIVERY.bonus_xp if complete and in_time else 0),
		"stars": 0 if in_time == 0 else clampi(3 - late, 0, 3)}

func end(complete: bool) -> void:
	if over:
		return
	over = true
	finished.emit(result(complete))
	queue_free()
