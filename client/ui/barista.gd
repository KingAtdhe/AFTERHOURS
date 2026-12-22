extends CanvasLayer
## A shift behind the bar at Café Sol. Three regulars queue with orders; every
## drink is a short row of timed steps. The rules (advance, press, release, pick)
## know nothing about drawing, so tests can play a shift.
signal finished(result: Dictionary)
## Something worth a sound: "espresso" when coffee starts to run.
signal cue(id: String)

const Kit := preload("res://ui/kit.gd")
const Balance := preload("res://game/balance.gd")
const LocalAvatar := preload("res://actor/local_avatar.gd")
## Drink: steps, how full the cup goes, and how long the milk is steamed.
const DRINKS := {
	"Espresso": {"steps": ["grind", "tamp", "pour"], "fill": 0.55, "steam": 0.0},
	"Lungo": {"steps": ["grind", "tamp", "pour"], "fill": 0.82, "steam": 0.0},
	"Flat white": {"steps": ["grind", "tamp", "pour", "milk"], "fill": 0.45, "steam": 1.5},
	"Cappuccino": {"steps": ["grind", "tamp", "pour", "milk"], "fill": 0.5, "steam": 2.2}}
const MENU := [["Espresso", "Lungo"], ["Espresso", "Lungo", "Flat white"], ["Espresso", "Lungo", "Flat white", "Cappuccino"]]
const GRIND := 0.72
const STEAM := 0.6
const ACTIONS := {"grind": "Hold to grind", "tamp": "Tap to tamp", "pour": "Hold to pour", "milk": "Tap to steam"}
const TIPS := {"grind": "Let go inside the green band", "tamp": "Tap when the needle is in the green band",
	"pour": "Let go when the coffee reaches the band", "milk": "Keep tapping to hold the heat in the band"}
const WORDS := [[0.95, "Perfect"], [0.7, "Good"], [0.35, "Rough"], [0.0, "Spoiled"]]
const REGULARS := ["female", "male", "street"]
const PLACES := [Vector3(0.78, 0, 1.3), Vector3(-0.36, 0, 1.45), Vector3(-1.5, 0, 1.3)]

var skill := 1
var counter := Vector3(-10, 0, -15.4)
var stage: Camera3D
var time := 0.0
var over := false
var orders := [null, null, null]
var active := -1
var value := 0.0          # needle, fill or heat of the current step
var held := false
var steamed := 0.0
var steaming := 0.0
var pause := 0.0
var verdict := ""
var served := 0
var good := 0
var lost := 0
var raw := 0.0
var tips := 0.0
var _next := 1.2
var _dice := RandomNumberGenerator.new()
var _people := []
var _tickets := []
var _clock: Label
var _money: Label
var _bench := Control.new()
var _act: Button
var _hint: Label
var _flash := 0.0

func setup(level: int, camera: Camera3D, bar: Vector3, dice_seed := 0) -> void:
	skill = level
	stage = camera
	counter = bar
	if dice_seed:
		_dice.seed = dice_seed
	else:
		_dice.randomize()

# ---- rules ----

func zone() -> float:
	return Balance.CAFE.zone - Balance.CAFE.zone_skill * (skill - 1)

func step() -> String:
	if active < 0 or not orders[active]:
		return ""
	return DRINKS[orders[active].drink].steps[orders[active].step]

func target() -> float:
	match step():
		"grind": return GRIND
		"pour": return DRINKS[orders[active].drink].fill
		"milk": return STEAM
	return 0.5

func advance(delta: float) -> void:
	if over:
		return
	time += delta
	_flash = maxf(0, _flash - delta)
	if time >= Balance.CAFE.seconds:
		end(true)
		return
	_next -= delta
	if _next <= 0 and orders.count(null) > 0 and time < Balance.CAFE.seconds - 12:
		_arrive()
		_next = Balance.CAFE.every - Balance.CAFE.every_skill * (skill - 1)
	# Nobody waiting: the next guest comes sooner.
	if orders.count(null) == 3:
		_next = minf(_next, 2.2)
	for i in 3:
		if orders[i]:
			orders[i].left -= delta
			if orders[i].left <= 0:
				_leave(i, false)
	if pause > 0:
		pause -= delta
		return
	match step():
		"grind":
			if held:
				value += delta * (0.52 + 0.05 * skill)
				if value >= 1.0:
					release()
		"tamp":
			steaming += delta
			value = 0.5 + 0.5 * sin(steaming * (2.5 + 0.35 * skill) - PI / 2)
		"pour":
			if held:
				value += delta * (0.36 + 0.04 * skill)
				if value >= 1.0:
					release()
		"milk":
			steaming += delta
			value = maxf(0, value - delta * (0.42 + 0.05 * skill))
			if absf(value - STEAM) <= zone() * 1.6:
				steamed += delta
			if steamed >= DRINKS[orders[active].drink].steam:
				_score(clampf(1.3 - (steaming - steamed) * 0.22, 0.4, 1.0))
			elif steaming > 9.0:
				_score(0.2)

func press() -> void:
	if over or pause > 0:
		return
	match step():
		"grind", "pour":
			if step() == "pour" and not held:
				cue.emit("espresso")
			held = true
		"tamp": _judge()
		"milk": value = minf(1, value + 0.13)

func release() -> void:
	var was := held
	held = false
	if was and pause <= 0 and step() in ["grind", "pour"]:
		_judge()

func pick(i: int) -> void:
	if i == active or i < 0 or i > 2 or not orders[i]:
		return
	active = i
	_reset()

func _reset() -> void:
	held = false
	value = 0
	steamed = 0
	steaming = 0
	pause = 0.0

func _judge() -> void:
	var miss := absf(value - target())
	var half := zone()
	_score(1.0 if miss <= half * 0.45 else (0.75 if miss <= half else (0.4 if miss <= half * 2.2 else 0.1)))

func _score(mark: float) -> void:
	var order: Dictionary = orders[active]
	order.marks.append(mark)
	for word: Array in WORDS:
		if mark >= word[0]:
			verdict = word[1]
			break
	_flash = 0.9
	order.step += 1
	if order.step >= DRINKS[order.drink].steps.size():
		_serve()
		return
	var shown := value
	_reset()
	pause = 0.4
	value = shown if step() == "tamp" else 0.0

func _serve() -> void:
	var order: Dictionary = orders[active]
	var quality: float = order.marks.reduce(func(a, b): return a + b, 0.0) / order.marks.size()
	served += 1
	raw += Balance.CAFE.drink * (0.4 + 0.6 * quality)
	if quality >= 0.6:
		good += 1
		tips += Balance.CAFE.tip * quality * clampf(order.left / order.patience * 1.25, 0, 1)
	_leave(active, true)

func _arrive() -> void:
	var free := range(3).filter(func(i): return not orders[i] and _free(i))
	if free.is_empty():
		return
	var i: int = free[_dice.randi() % free.size()]
	var menu: Array = MENU[mini(skill - 1, MENU.size() - 1)]
	var drink: String = menu[_dice.randi() % menu.size()]
	var patience: float = Balance.CAFE.patience - Balance.CAFE.patience_skill * (skill - 1)
	orders[i] = {"drink": drink, "patience": patience, "left": patience, "step": 0, "marks": []}
	if i < _people.size():
		_people[i].coming = true
	if active < 0:
		active = i
		_reset()

func _leave(i: int, happy: bool) -> void:
	orders[i] = null
	if not happy:
		lost += 1
	if i < _people.size():
		_people[i].coming = false
		_people[i].wave = 1.3 if happy else 0.0
	if i == active:
		active = -1
		_reset()
		pause = 0.35
		var best := INF
		for k in 3:
			if orders[k] and orders[k].left < best:
				best = orders[k].left
				active = k

func result(complete: bool) -> Dictionary:
	var xp: float = Balance.CAFE.xp * good + (Balance.CAFE.bonus_xp if complete and served else 0)
	return {"job": "cafe", "complete": complete and served > 0, "served": served, "good": good, "lost": lost, "tips": tips,
		"credits": raw + tips + (Balance.CAFE.bonus if complete and served else 0), "xp": xp,
		"stars": Balance.stars(Balance.CAFE.stars, good - lost)}

func end(complete: bool) -> void:
	if over:
		return
	over = true
	finished.emit(result(complete))

# ---- picture ----

func _ready() -> void:
	layer = 12
	_build_people()
	if stage:
		stage.fov = 52
		stage.look_at_from_position(counter + Vector3(-0.36, 1.74, -1.2), counter + Vector3(-0.36, 1.25, 1.55))
		stage.make_current()
	var bar := Panel.new()
	bar.add_theme_stylebox_override("panel", Kit.box(Color("10131de6"), 18))
	add_child(bar)
	Kit.place(bar, Rect2(24, 20, 270, 62))
	_clock = Kit.text(bar, "", 24, Kit.IVORY, true)
	Kit.place(_clock, Rect2(20, 0, 80, 62))
	var coin := Kit.Coin.new(24)
	bar.add_child(coin)
	Kit.place(coin, Rect2(112, 19, 24, 24))
	_money = Kit.text(bar, "", 21, Kit.GOLD, true)
	Kit.place(_money, Rect2(144, 0, 120, 62))
	var leave := Kit.button(self, "Leave shift", end.bind(false))
	Kit.place(leave, Rect2(-184, 20, 160, 62), Vector2(1, 0))
	for i in 3:
		var ticket := Button.new()
		ticket.focus_mode = Control.FOCUS_NONE
		ticket.size = Vector2(236, 92)
		ticket.pressed.connect(pick.bind(i))
		ticket.draw.connect(_paint_ticket.bind(ticket, i))
		add_child(ticket)
		_tickets.append(ticket)
	var bench := Panel.new()
	bench.add_theme_stylebox_override("panel", Kit.box(Color("10131df2"), 26))
	add_child(bench)
	Kit.place(bench, Rect2(-420, -262, 840, 242), Vector2(0.5, 1))
	bench.add_child(_bench)
	_bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench.draw.connect(_paint_bench)
	_hint = Kit.text(bench, "", 17, Kit.MUTED)
	Kit.place(_hint, Rect2(28, 198, 500, 32))
	_act = Kit.button(bench, "", func(): pass, true, 23)
	Kit.place(_act, Rect2(560, 24, 256, 194))
	_act.button_down.connect(press)
	_act.button_up.connect(release)

func _build_people() -> void:
	if not stage:
		return
	for i in 3:
		var person = LocalAvatar.new()
		add_child(person)
		person.dress({"skin": i, "style": i, "hair": i, "top": i, "bottom": i, "eyes": i, "face": i})
		if person.model_available(REGULARS[i]):
			person.set_model(REGULARS[i])
		_people.append({"node": person, "coming": false, "wave": 0.0, "spot": counter + PLACES[i], "door": counter + Vector3(-0.1 + PLACES[i].x * 0.3, 0, 5.6)})
		person.global_position = _people[i].door
		_change_clothes(i)
		person.hide()

func _free(i: int) -> bool:
	return i >= _people.size() or not _people[i].node.visible

func _change_clothes(i: int) -> void:
	var person = _people[i].node
	var clothes := {}
	for slot in ["top", "bottom"]:
		var choices: Array = LocalAvatar.Garments.choices(slot, REGULARS[i])
		clothes[slot] = choices[_dice.randi() % choices.size()]
	person.dress_studio(clothes)
	var worn := {}
	for slot: String in LocalAvatar.Accessories.SLOTS:
		var choices: Array = LocalAvatar.Accessories.SLOTS[slot]
		worn[slot] = choices[_dice.randi() % choices.size()] if _dice.randf() < 0.4 else ""
	person.wear(worn)

func _walk_people(delta: float) -> void:
	for i in _people.size():
		var p: Dictionary = _people[i]
		var node: Node3D = p.node
		p.wave -= delta
		var goal: Vector3 = p.spot if p.coming or p.wave > 0 else p.door
		if p.coming and not node.visible:
			_change_clothes(i)
			node.show()
		var gap: Vector3 = goal - node.global_position
		var speed := 0.0
		if gap.length() > 0.04:
			speed = 1.6
			node.global_position += gap.limit_length(speed * delta)
			node.rotation.y = lerp_angle(node.rotation.y, atan2(-gap.x, -gap.z), 1 - exp(-9 * delta))
		else:
			if goal == p.door:
				node.hide()
			node.rotation.y = lerp_angle(node.rotation.y, 0.0, 1 - exp(-9 * delta))
		if node.visible:
			node.animate(speed, "wave" if p.wave > 0 else "", delta)

func _process(delta: float) -> void:
	advance(minf(delta, 0.1))
	_walk_people(delta)
	var left := ceili(Balance.CAFE.seconds - time)
	_clock.text = "%d:%02d" % [left / 60, left % 60]
	_clock.add_theme_color_override("font_color", Kit.CORAL if left <= 10 else Kit.IVORY)
	_money.text = "%d" % roundi(raw + tips)
	var now := step()
	_act.text = ACTIONS.get(now, "Next guest")
	_act.disabled = now.is_empty()
	_hint.text = TIPS.get(now, "Wait for the next order")
	for i in 3:
		var ticket: Button = _tickets[i]
		ticket.visible = orders[i] != null
		if ticket.visible:
			var x := float(ticket.get_viewport_rect().size.x) * (0.5 + (i - 1) * 0.225)
			if stage:
				x = stage.unproject_position(counter + PLACES[i] + Vector3.UP * 1.6).x
			ticket.position = Vector2(clampf(x - 118, 20.0, ticket.get_viewport_rect().size.x - 256), 98)
			var style := Kit.box(Color("fff9ebf5"), 14, 0, Kit.LIME if i == active else Color.TRANSPARENT)
			for state in ["normal", "hover", "pressed"]:
				ticket.add_theme_stylebox_override(state, style)
			ticket.queue_redraw()
	_bench.queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		if event.pressed:
			press()
		else:
			release()
		get_viewport().set_input_as_handled()

func _paint_ticket(ticket: Control, i: int) -> void:
	if not orders[i]:
		return
	var order: Dictionary = orders[i]
	var font := Kit.bold()
	ticket.draw_string(font, Vector2(16, 31), order.drink, HORIZONTAL_ALIGNMENT_LEFT, 200, 21, Kit.INK)
	var steps: Array = DRINKS[order.drink].steps
	for k in steps.size():
		var x := 16.0 + k * 52
		var fill := Color("d8d2c4")
		if k < order.marks.size():
			fill = Color("5c8f3a") if order.marks[k] >= 0.7 else (Color("c98a2b") if order.marks[k] >= 0.35 else Color("c9503d"))
		ticket.draw_style_box(Kit.box(fill, 5), Rect2(x, 44, 46, 10))
	var share: float = order.left / order.patience
	ticket.draw_style_box(Kit.box(Color("d8d2c4"), 5), Rect2(16, 68, 204, 10))
	ticket.draw_style_box(Kit.box(Color("5c8f3a") if share > 0.5 else (Color("c98a2b") if share > 0.25 else Color("c9503d")), 5), Rect2(16, 68, maxf(10, 204 * share), 10))

func _paint_bench() -> void:
	var font := Kit.bold()
	var now := step()
	if active >= 0 and orders[active]:
		var steps: Array = DRINKS[orders[active].drink].steps
		var x := 28.0
		for k in steps.size():
			var here: bool = k == orders[active].step
			_bench.draw_string(font, Vector2(x, 42), String(steps[k]).capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Kit.LIME if here else (Kit.IVORY if k < orders[active].step else Kit.MUTED))
			x += font.get_string_size(String(steps[k]).capitalize(), HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 26
	if _flash > 0:
		_bench.draw_string(font, Vector2(380, 42), verdict, HORIZONTAL_ALIGNMENT_RIGHT, 150, 22, Color(Kit.LIME if verdict in ["Perfect", "Good"] else Kit.CORAL, minf(1, _flash * 3)))
	if now.is_empty():
		_cup(Vector2(280, 125), 0, -1)
		return
	var half := zone()
	match now:
		"grind":
			_basket(Vector2(120, 122), value)
			_gauge(Rect2(228, 106, 300, 34), value, GRIND, half, true)
		"tamp":
			_tamper(Vector2(120, 122))
			_gauge(Rect2(228, 106, 300, 34), value, 0.5, half, false)
		"pour":
			_cup(Vector2(280, 125), value, target())
		"milk":
			_pitcher(Vector2(120, 122))
			_gauge(Rect2(228, 88, 300, 34), value, STEAM, half * 1.6, false)
			_bench.draw_style_box(Kit.box(Color("3a4055"), 6), Rect2(228, 150, 300, 12))
			_bench.draw_style_box(Kit.box(Kit.IVORY, 6), Rect2(228, 150, maxf(12, 300 * minf(1, steamed / DRINKS[orders[active].drink].steam)), 12))

func _gauge(rect: Rect2, at: float, middle: float, half: float, filling: bool) -> void:
	_bench.draw_style_box(Kit.box(Color("2b3044"), 12), rect)
	if filling and at > 0.02:
		_bench.draw_style_box(Kit.box(Color("8a5a3c"), 12), Rect2(rect.position, Vector2(maxf(24, rect.size.x * at), rect.size.y)))
	_bench.draw_rect(Rect2(rect.position + Vector2(rect.size.x * (middle - half), 0), Vector2(rect.size.x * half * 2, rect.size.y)), Color(Kit.LIME, 0.42))
	_bench.draw_rect(Rect2(rect.position + Vector2(rect.size.x * (middle - half * 0.45), 0), Vector2(rect.size.x * half * 0.9, rect.size.y)), Color(Kit.LIME, 0.6))
	var x := rect.position.x + rect.size.x * at
	_bench.draw_line(Vector2(x, rect.position.y - 8), Vector2(x, rect.end.y + 8), Kit.IVORY, 5, true)

func _basket(c: Vector2, fill: float) -> void:
	_bench.draw_line(c + Vector2(42, 0), c + Vector2(84, 6), Color("5b3a2c"), 15, true)
	var bowl := PackedVector2Array([c + Vector2(-46, -22), c + Vector2(46, -22), c + Vector2(34, 32), c + Vector2(-34, 32)])
	_bench.draw_colored_polygon(bowl, Color("9aa3b5"))
	if fill > 0.02:
		var top := 32 - 48 * minf(fill, 1)
		var wide := lerpf(31, 41, minf(fill, 1))
		_bench.draw_colored_polygon(PackedVector2Array([c + Vector2(-wide, top), c + Vector2(wide, top), c + Vector2(31, 29), c + Vector2(-31, 29)]), Color("6b4028"))
	if held:
		for i in 5:
			_bench.draw_circle(c + Vector2(sin(time * 31 + i * 2.1) * 20, -64 + fmod(time * 190 + i * 13, 44)), 2.6, Color("6b4028"))

func _tamper(c: Vector2) -> void:
	_bench.draw_colored_polygon(PackedVector2Array([c + Vector2(-46, 2), c + Vector2(46, 2), c + Vector2(34, 46), c + Vector2(-34, 46)]), Color("9aa3b5"))
	var y := -20 + 18 * (1.0 - absf(value - 0.5) * 2.0)
	_bench.draw_rect(Rect2(c + Vector2(-36, y), Vector2(72, 13)), Color("d6dce8"))
	_bench.draw_rect(Rect2(c + Vector2(-7, y - 20), Vector2(14, 20)), Color("b8bfce"))
	_bench.draw_circle(c + Vector2(0, y - 28), 17, Color("5b3a2c"), true, -1, true)

func _cup(c: Vector2, fill: float, line: float) -> void:
	var high := 96.0
	var top := c.y - 50
	var half_at := func(share: float) -> float: return lerpf(50, 72, share)
	_bench.draw_arc(c + Vector2(76, -8), 24, -PI * 0.55, PI * 0.55, 24, Kit.IVORY, 10, true)
	_bench.draw_colored_polygon(PackedVector2Array([Vector2(c.x - 78, top - 3), Vector2(c.x + 78, top - 3), Vector2(c.x + 53, top + high + 6), Vector2(c.x - 53, top + high + 6)]), Kit.IVORY)
	_bench.draw_colored_polygon(PackedVector2Array([Vector2(c.x - 71, top), Vector2(c.x + 71, top), Vector2(c.x + 49, top + high), Vector2(c.x - 49, top + high)]), Color("cfc7b6"))
	if held and line > 0:
		_bench.draw_rect(Rect2(c.x - 4, top - 24, 8, high + 20), Color("4a2a1a"))
	if fill > 0.015:
		var level := top + high * (1 - minf(fill, 1))
		var wide: float = half_at.call(minf(fill, 1))
		_bench.draw_colored_polygon(PackedVector2Array([Vector2(c.x - wide + 1, level), Vector2(c.x + wide - 1, level), Vector2(c.x + 49, top + high), Vector2(c.x - 49, top + high)]), Color("4a2a1a"))
		_bench.draw_line(Vector2(c.x - wide + 1, level), Vector2(c.x + wide - 1, level), Color("b9793f"), 4)
	if line > 0:
		var half := zone()
		for band: Array in [[half, 0.45], [half * 0.45, 0.65]]:
			var y0: float = top + high * (1 - line - band[0])
			var reach: float = half_at.call(line)
			_bench.draw_rect(Rect2(c.x - reach, y0, reach * 2, high * band[0] * 2), Color("7fae1e", band[1]))
		_bench.draw_string(Kit.bold(), Vector2(c.x + 112, top + high * (1 - line) + 7), "Stop here", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Kit.LIME)

func _pitcher(c: Vector2) -> void:
	_bench.draw_arc(c + Vector2(44, 6), 22, -PI * 0.5, PI * 0.5, 20, Color("9aa3b5"), 9, true)
	_bench.draw_colored_polygon(PackedVector2Array([c + Vector2(-48, -34), c + Vector2(34, -34), c + Vector2(44, 44), c + Vector2(-44, 44)]), Color("c3cad8"))
	_bench.draw_colored_polygon(PackedVector2Array([c + Vector2(-40, -26), c + Vector2(28, -26), c + Vector2(29, -14), c + Vector2(-41, -14)]), Kit.IVORY)
	_bench.draw_line(c + Vector2(10, -66), c + Vector2(-6, -22), Color("7b8497"), 7, true)
	for i in 3:
		var rise := fmod(time * 0.9 + i * 0.33, 1.0)
		_bench.draw_circle(c + Vector2(-20 + i * 14 + sin(time * 4 + i) * 4, -34 - rise * 34), 4 + rise * 5, Color(1, 1, 1, 0.34 * (1 - rise) * (0.4 + value)))
