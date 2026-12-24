extends Node
## Ties the solo game together: it watches what happens in main.gd, keeps the
## counters, opens the shop and the jobs, pays, and shows tasks and hints.
## The rules are in progress.gd and the numbers in balance.gd.

const Kit := preload("res://ui/kit.gd")
const Balance := preload("res://game/balance.gd")
const Progress := preload("res://game/progress.gd")
const Life := preload("res://game/life.gd")
const Shop := preload("res://ui/shop.gd")
const Barista := preload("res://ui/barista.gd")
const Delivery := preload("res://game/delivery.gd")
const Waypoint := preload("res://ui/waypoint.gd")
const Purse := preload("res://ui/purse.gd")
const Rewards := preload("res://ui/rewards.gd")
## Downtown places. Areas are x/z on the floor.
const CAFE_AREA := Rect2(-14.8, -17, 9.6, 10)
const LUMA_AREA := Rect2(5.2, -17, 7.6, 10.5)
const CLUB_AREA := Rect2(-4.2, -18, 8.4, 7)
const CART := Vector3(10.6, 0, 3)
const CAFE_COUNTER := Vector3(-10, 0, -15.4)
const JOB_PLACES := {"cafe": ["Café Sol", Vector3(-9, 0, -9.6)], "delivery": ["Food cart", Vector3(9.0, 0, 3)], "dance": ["After Dark", Vector3(0, 0, -13)]}
## First steps: [what to do, detail]
const INTRO := [["Take a walk", "Push the stick at the bottom left."],
	["Look around", "Drag anywhere on the right side of the screen."],
	["Visit Café Sol", "Follow the green marker."],
	["Open the wardrobe", "Tap Wardrobe on the right."],
	["Do your first job", "Work a shift at the café, or run parcels from the food cart."],
	["See what Credits buy", "Tap Shop on the right."]]

var main
var profile
var life
var progress
var purse
var rewards = Rewards.new()
var shop
var barista
var delivery
var guide
var tab := "Today"
var _dock := VBoxContainer.new()
var _dock_layer := CanvasLayer.new()
var _row := HBoxContainer.new()
var _prompts := HBoxContainer.new()
var _prompt_ids := []
var _card: PanelContainer
var _card_id := ""
var _bonus_hidden := false
var _card_time := 0.0
var _seen := {"screen": "", "district": "", "nearby": "", "action": ""}
var _style := 0
var _pieces := 0
var _from_decor := false
var _layout := ""
var _sums := {}
var _yaw := 0.0
var _looked := 0.0
var _walked := 0.0
var _dirty := false
var _save_in := 0.0
var _scroll_at := 0

func setup(session) -> void:
	main = session
	profile = main.profile
	life = profile.life
	progress = Progress.new(profile)
	progress.roll()

func _ready() -> void:
	process_priority = 1
	add_child(rewards)
	rewards.ready_to_show = func() -> bool: return main.screen == "game"
	purse = Purse.new()
	main.hud._game.add_child(purse)
	purse.setup(progress)
	main.hud.bake(purse, purse.live())
	purse.pressed.connect(func():
		tab = "Today"
		main.command("quests"))
	add_child(_dock_layer)
	_dock_layer.add_child(_dock)
	Kit.place(_dock, Rect2(0, -24, 0, 0), Vector2(0.5, 1))
	_dock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dock.alignment = BoxContainer.ALIGNMENT_END
	_dock.add_theme_constant_override("separation", 12)
	_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock.add_child(_row)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 12)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_child(_prompts)
	_prompts.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompts.add_theme_constant_override("separation", 12)
	_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pieces = progress.pieces()
	life.changed.connect(_changed)
	life.levelled.connect(_levelled)
	main.locals.talked.connect(func(_id): did("chat"))
	# Talking and sitting share one row with the work and shop offers.
	main.locals._bar.reparent(_row, false)
	_style = _look_id()

## Credits belong to the solo save. In an online room the server keeps the ledger.
func solo() -> bool:
	return not main.net.connected

func did(key: String, by := 1) -> void:
	if solo():
		progress.did(key, by)

## Counts purchases wherever they are made: shop, wardrobe or decorating.
func _changed() -> void:
	_dirty = true
	var pieces: int = progress.pieces()
	var gained := pieces - _pieces
	_pieces = pieces
	if gained > 0:
		did("buy", gained)

func _sum(key: String, amount: float, unit: int) -> void:
	_sums[key] = float(_sums.get(key, 0)) + amount
	if _sums[key] >= unit:
		_sums[key] -= unit
		did(key, unit)

func _levelled(level: int) -> void:
	life.reward(Balance.LEVEL_GIFT * level, 0)
	var opened := PackedStringArray()
	for path: String in Life.CATALOGS:
		var items: Dictionary = Shop.catalog(path)
		for id: String in items:
			if int(items[id].get("price", 0)) > 0 and Balance.lock(items[id]) == level:
				opened.append(items[id].title)
	rewards.level(level, Balance.LEVEL_GIFT * level, opened)

# ---- called from main.gd ----

## True when the command was one of the solo game's own.
func command(id: String) -> bool:
	if id not in ["shop", "cafe", "delivery", "dance_job"]:
		return false
	if not solo() and id == "shop":
		main.command("online")
		main.social.show_tab("Shop")
		return true
	if not solo():
		main.sheet.flash("Jobs are part of solo play")
		return true
	match id:
		"shop": open_shop()
		"cafe": start_cafe()
		"delivery": start_delivery()
		"dance_job": main._dance_game()
	return true

func back() -> bool:
	match main.screen:
		"shop": _leave_shop()
		"job": barista.end(false)
		_: return false
	return true

## main._play() is the way back to the world from anywhere.
func leave_screen() -> void:
	if is_instance_valid(shop):
		shop.queue_free()
		shop = null
	if is_instance_valid(barista):
		barista.queue_free()
		barista = null
	if main.screen == "rhythm" and is_instance_valid(main.rhythm):
		main.rhythm.queue_free()

## Things being tried on are never written to the save.
func save_owned_only(save: Callable) -> bool:
	var worn: Dictionary = profile.worn
	profile.worn = _owned_only(worn)
	var ok: bool = save.call()
	profile.worn = worn
	_dirty = false
	return ok

func _owned_only(items: Dictionary) -> Dictionary:
	var kept := items.duplicate()
	for slot: String in kept:
		if not life.owns(kept[slot]):
			kept[slot] = ""
	return kept

# ---- shop ----

## Opened while decorating it leads back to decorating.
func open_shop(tab_id := "People") -> void:
	_from_decor = main.screen == "edit"
	if _from_decor:
		main._play()
	main._pause("shop")
	main.audio.play("door")
	shop = Shop.new()
	shop.setup(profile, main.avatar.get_model())
	shop.tab = tab_id
	shop.from_decor = _from_decor
	add_child(shop)
	shop.closed.connect(_leave_shop)
	shop.bought.connect(func(id):
		main.sheet.flash("Yours now   /   %s" % Life.item(id).title)
		main._save())
	shop.wear.connect(_wear)
	shop.work.connect(func(): lead_to("cafe"))
	shop.place.connect(_place)
	_intro_done(5)

func _leave_shop() -> void:
	main._play()
	if _from_decor and main.home:
		main._edit()

## Straight from the shop to the bought piece in the room.
func _place(id: String) -> void:
	if main.home and not main.room.has_meta("visited"):
		main._play()
	else:
		main._travel("home")
	if not main.home:
		return
	main._edit()
	var kind: String = Life.item(id).get("kind", "")
	main.decorator.show_tab(kind if kind in main.Home.Style.KINDS else "all")
	if main.room.spare(id) > 0 or kind in main.Home.Style.KINDS:
		main.decorator._choose(id)

func _wear(id: String) -> void:
	var entry := Life.item(id)
	if entry.get("slot", "") == "outfit":
		if profile.model_id in entry["for"]:
			profile.person.outfit = id if id.substr(2) != String(profile.person.face).substr(2) else ""
			profile.person.legs = ""
			for part: String in ["top", "under", "bottom", "shoes"]:
				profile.person[part] = ""
	elif entry.get("slot", "") == "legs":
		if profile.model_id in entry["for"]:
			profile.person.merge({"legs": id, "bottom": "", "shoes": ""}, true)
	elif profile.worn.has(entry.get("slot", "")):
		profile.worn[entry.slot] = id
	else: # a person
		profile.model_id = entry.model
		profile.person = load("res://actor/looks.gd").person(id)
	main._sync_avatar_model()
	_check_style()
	main._save()

# ---- jobs ----

## Plays a named effect when the game has a sound system (main.audio).
func _sound(id: String) -> void:
	var player: Variant = main.get("audio")
	if player is Object and player.has_method("play"):
		player.play(id)

## Puts a marker on a workplace and returns to the world.
func lead_to(job: String) -> void:
	if main.district != "downtown":
		main._travel("downtown")
	else:
		main._play()
	_guide_to(JOB_PLACES[job][1], JOB_PLACES[job][0])

func _guide_to(place: Vector3, title: String) -> void:
	_end_guide()
	guide = Waypoint.new()
	guide.walker = main.player
	guide.aim(place, title)
	add_child(guide)

func _end_guide() -> void:
	if is_instance_valid(guide):
		guide.queue_free()
	guide = null

func start_cafe(dice_seed := 0) -> void:
	if main.district != "downtown" or is_instance_valid(delivery):
		return
	_end_guide()
	main._pause("job")
	main.avatar.visible = false
	barista = Barista.new()
	barista.setup(progress.skill("cafe"), main.stage, CAFE_COUNTER, dice_seed)
	barista.finished.connect(_job_over)
	barista.cue.connect(_sound)
	add_child(barista)

func start_delivery(dice_seed := 0) -> void:
	if main.district != "downtown" or is_instance_valid(delivery):
		return
	_end_guide()
	if main.screen != "game":
		main._play()
	delivery = Delivery.new()
	var known := {"the food cart": CART, "the fountain": Vector3(0, 0, -2)}
	for place: String in main.SPOTS:
		known[place] = main.SPOTS[place]
	delivery.setup(progress.skill("delivery"), main.player, known, dice_seed)
	delivery.finished.connect(_job_over)
	delivery.people = func() -> Array:
		var crowd = main.locals.residents
		return crowd.people.map(func(one): return one.global_position) if is_instance_valid(crowd) else []
	add_child(delivery)
	var loaded: Dictionary = profile.worn.duplicate()
	loaded.back = "backpack"
	main.avatar.wear(loaded)

## Every job ends here, finished or not, and is paid here and nowhere else.
func _job_over(result: Dictionary) -> void:
	var before: int = progress.skill(result.job)
	var fade: float = progress.fade(result.job)
	did("drinks", result.get("good", 0))
	did("drops", result.get("drops", 0))
	var pay: Vector2i = progress.finish(result.job, result.credits, result.xp, result.stars, result.complete)
	if result.job == "delivery":
		delivery = null
		if solo(): main.avatar.wear(profile.worn)
		else: main.link._dress()
	if result.complete:
		_intro_done(4)
	main._save()
	if result.job == "delivery" and not result.complete:
		if pay != Vector2i.ZERO:
			rewards.gain("Parcels delivered", pay.x, pay.y)
		return
	_show_result(result, pay, before, fade)

func _show_result(result: Dictionary, pay: Vector2i, before: int, fade: float) -> void:
	leave_screen()
	main._pause("result")
	main.avatar.position = Vector3.ZERO
	main.avatar.visible = true
	var sheet = main.sheet
	var cafe: bool = result.job == "cafe"
	sheet.open(("Shift finished" if cafe else "Run finished") if result.complete else "Shift ended early")
	if result.complete:
		sheet.column.add_child(Kit.Stars.new(result.stars, 40))
	if cafe:
		sheet.label("%d drinks served   ·   %d guests lost" % [result.served, result.lost])
		sheet.label("Tips   %d" % roundi(result.tips), 18, Kit.MUTED)
	else:
		sheet.label("%d of %d parcels in time" % [result.drops, result.total])
	var row = sheet.row()
	row.add_child(Kit.Coin.new(28))
	Kit.text(row, "+%d" % pay.x, 28, Kit.GOLD, true)
	Kit.text(row, "    +%d XP" % pay.y, 22, Kit.LIME, true)
	if fade < 1.0:
		sheet.label("Repeated work pays %d%% today. Try another job." % roundi(fade * 100), 16, Kit.CORAL)
	var now: int = progress.skill(result.job)
	if now > before:
		sheet.label("%s skill %d   ·   harder, better paid" % [progress.JOBS[result.job], now], 18, Kit.LIME)
	var buttons = sheet.row()
	sheet.button(buttons, "Again", start_cafe if cafe else start_delivery)
	sheet.button(buttons, "Done", main._play, true)

## One finished round of the rhythm game. Returns the line for its end screen.
func dance_round(score: int) -> String:
	if not solo():
		return ""
	var worth := Balance.dance(score)
	var enough := worth != Vector2.ZERO
	var pay: Vector2i = progress.finish("dance", worth.x, worth.y, Balance.stars(Balance.DANCE.stars, score), enough)
	main._save()
	if not enough:
		return "Score %d to get paid" % Balance.DANCE.least
	_intro_done(4)
	return "+%d Credits     +%d XP" % [pay.x, pay.y]

# ---- journal ----

## Draws the tab row and the task tabs into the open sheet. False means the
## passport (or home) page should follow as before.
func journal() -> bool:
	if not solo():
		return false
	var sheet = main.sheet
	var last := "Home" if main.home else "Passport"
	if tab not in ["Today", "Jobs", "Goals", "People"]:
		tab = last
	var row = sheet.row()
	for id in ["Today", "Jobs", "Goals", "People", last]:
		sheet.button(row, id, func():
			tab = id
			_scroll_at = 0
			main._journal(), tab == id)
	if tab == last:
		return false
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(500, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	sheet.column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	match tab:
		"Today": _today_page(list)
		"Jobs": _jobs_page(list)
		"Goals": _goals_page(list)
		"People": main.bonds.people_page(list)
	scroll.get_v_scroll_bar().value_changed.connect(func(at): _scroll_at = int(at))
	var keep := _scroll_at
	scroll.set_deferred("scroll_vertical", keep)
	sheet.button(sheet.column, "Back", main._play)
	return true

func _today_page(list: Control) -> void:
	if progress.bonus_ready():
		_line(list, "Daily bonus", "Day %d of 7" % _next_day(), -1, true, false, func():
			claim_bonus()
			main._journal())
	var tasks: Dictionary = progress.tasks()
	for id: String in tasks:
		var task: Array = tasks[id]
		var claimed: bool = progress.today("claim_" + id) > 0
		_line(list, task[0], _gain_text(task), float(progress.today(task[1])) / task[2], progress.task_ready(id), claimed, func():
			if progress.claim_task(id):
				main.sheet.flash("+%d Credits   +%d XP" % [task[3], task[4]])
				main._save()
			main._journal())
	_line(list, "Need Credits?", "Three jobs pay Credits and XP", -1, true, false, func():
		tab = "Jobs"
		main._journal(), "See jobs")

const JOB_WORDS := {"cafe": "Make coffee to order for 90 seconds", "delivery": "Carry parcels to guests in time", "dance": "Hit the beat for 20 seconds"}

func _jobs_page(list: Control) -> void:
	for job: String in progress.JOBS:
		var share: float = progress.fade(job)
		_line(list, "%s   ·   %s" % [progress.JOBS[job], JOB_PLACES[job][0]], JOB_WORDS[job], -1, true, false, lead_to.bind(job), "Show way")
		var stars := int(life.stats.get("stars_" + job, 0))
		var level: int = progress.skill(job)
		var next := "best skill" if level >= Balance.SKILL_STARS.size() else "%d of %d stars for skill %d" % [stars, Balance.SKILL_STARS[level], level + 1]
		var words: Control = list.get_child(-1).get_child(0).get_child(0)
		Kit.text(words, "Skill %d   ·   %s   ·   %s" % [level, next, "full pay today" if share >= 1.0 else "%d%% pay today" % roundi(share * 100)], 16, Kit.GOLD if share >= 1.0 else Kit.CORAL)
	var note := Kit.text(list, "The first three runs of each job pay in full every day. Stars raise your skill: harder work, better pay.", 16, Kit.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

## Work is on the city map too.
func _jobs_on_map() -> void:
	if not solo() or not is_instance_valid(main.atlas):
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	main.atlas._panel.add_child(row)
	Kit.place(Kit.text(main.atlas._panel, "Work Downtown", 18, Kit.LIME, true), Rect2(394, 602, 300, 28))
	Kit.place(row, Rect2(390, 636, 600, 60))
	for job: String in progress.JOBS:
		Kit.button(row, "%s   ·   %s" % [progress.JOBS[job], JOB_PLACES[job][0]], lead_to.bind(job), false, 17)

func _goals_page(list: Control) -> void:
	var ids: Array = progress.GOALS.keys()
	var rank := func(id: String) -> int: return 0 if progress.goal_ready(id) else (2 if progress.goal_done(id) else 1)
	for wanted in 3:
		for id: String in ids:
			if rank.call(id) != wanted:
				continue
			var goal: Array = progress.GOALS[id]
			_line(list, goal[0], _gain_text(goal), float(progress.value(goal[1])) / goal[2], wanted == 0, wanted == 2, func():
				if progress.claim_goal(id):
					main.sheet.flash("+%d Credits   +%d XP" % [goal[3], goal[4]])
					main._save()
				main._journal())

func _gain_text(entry: Array) -> String:
	return "%d Credits" % entry[3] + ("   ·   %d XP" % entry[4] if entry[4] else "")

func _line(list: Control, title: String, detail: String, share: float, ready_now: bool, claimed: bool, handler: Callable, caption := "Claim") -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", Kit.box(Kit.PANEL, 14, 10))
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	list.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(words)
	Kit.text(words, title, 18, Kit.MUTED if claimed else Kit.IVORY).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Kit.text(words, detail, 16, Kit.MUTED if claimed or caption != "Claim" else Kit.GOLD)
	if share >= 0 and not claimed:
		var bar := Kit.Bar.new(6)
		bar.ratio = share
		words.add_child(bar)
	if ready_now:
		var btn := Kit.button(row, caption, handler, caption == "Claim", 17)
		btn.custom_minimum_size = Vector2(108, 56)
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
	else:
		var state := Kit.text(row, "Done" if claimed else "%d%%" % floori(minf(share, 1) * 100), 17, Kit.LIME if claimed else Kit.MUTED, true)
		state.custom_minimum_size = Vector2(108, 56)
		state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# ---- daily bonus and first steps ----

func _next_day() -> int:
	var today := Time.get_date_string_from_system()
	if life.last_day.is_empty():
		return 1
	var gap := int((Time.get_unix_time_from_datetime_string(today) - Time.get_unix_time_from_datetime_string(life.last_day)) / 86400)
	return life.streak % Balance.DAILY.size() + 1 if gap == 1 else 1

func claim_bonus() -> int:
	var amount: int = progress.claim_bonus()
	if amount:
		rewards.gain("Daily bonus, day %d" % life.streak, amount, Balance.DAILY_XP)
		main._save()
	_drop_card()
	return amount

func intro_step() -> int:
	return -1 if life.done.has("intro") else int(life.stats.get("intro", 0))

## Steps are shown in order, but one that was already done on the way is not asked
## for again.
func _intro_done(step: int) -> void:
	var now := intro_step()
	if now < 0 or not solo():
		return
	var mask := int(life.stats.get("intro_mask", 0)) | (1 << step)
	life.stats["intro_mask"] = mask
	if step == now:
		while now < INTRO.size() and mask & (1 << now):
			now += 1
	_dirty = true
	if now < INTRO.size():
		life.stats["intro"] = now
		return
	life.done["intro"] = true
	life.reward(Balance.INTRO.credits, Balance.INTRO.xp)
	rewards.gain("First steps done", Balance.INTRO.credits, Balance.INTRO.xp)
	main._save()

func skip_intro() -> void:
	life.done["intro"] = true
	_end_guide()
	main._save()

func _drop_card() -> void:
	if is_instance_valid(_card):
		_dock.remove_child(_card)
		_card.queue_free()
	_card = null
	_card_id = ""

func _update_card() -> void:
	var wanted := ""
	var step := intro_step()
	if solo() and not is_instance_valid(delivery):
		if step >= 0:
			wanted = "intro%d" % step
		elif progress.bonus_ready() and not _bonus_hidden:
			wanted = "bonus"
	if wanted == _card_id:
		return
	_drop_card()
	_card_id = wanted
	_card_time = 0.0
	if wanted.is_empty():
		return
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", Kit.box(Color("10131df0"), 22, 14, Color(Kit.LIME, 0.5)))
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_dock.add_child(_card)
	_dock.move_child(_card, 0)
	if step >= 0:
		_intro_card(step)
	else:
		_bonus_card()

func _intro_card(step: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_card.add_child(row)
	var words := VBoxContainer.new()
	words.custom_minimum_size.x = 440
	row.add_child(words)
	Kit.text(words, "First steps   %d / %d" % [step + 1, INTRO.size()], 16, Kit.LIME, true)
	Kit.text(words, INTRO[step][0], 22, Kit.IVORY, true)
	Kit.text(words, INTRO[step][1], 17, Kit.MUTED)
	Kit.button(row, "Skip", skip_intro, false, 17).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if step in [2, 4] and not CAFE_AREA.has_point(Vector2(main.player.position.x, main.player.position.z)) and main.district == "downtown":
		_guide_to(JOB_PLACES.cafe[1], "Café Sol")

func _bonus_card() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_card.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	column.add_child(top)
	var day := _next_day()
	var words := Kit.text(top, "Daily bonus", 22, Kit.IVORY, true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.button(top, "Collect %d" % Balance.DAILY[day - 1], claim_bonus, true)
	Kit.button(top, "Later", func():
		_bonus_hidden = true
		_drop_card(), false, 17)
	var days := HBoxContainer.new()
	days.add_theme_constant_override("separation", 8)
	column.add_child(days)
	for i in Balance.DAILY.size():
		var cell := PanelContainer.new()
		var past := i + 1 < day
		cell.add_theme_stylebox_override("panel", Kit.box(Color("3b4a22") if past else Kit.RAISED, 12, 6, Kit.LIME if i + 1 == day else Color.TRANSPARENT))
		cell.custom_minimum_size = Vector2(72, 54)
		days.add_child(cell)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 0)
		cell.add_child(inner)
		Kit.text(inner, "Day %d" % (i + 1), 16, Kit.MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Kit.text(inner, str(Balance.DAILY[i]), 18, Kit.GOLD, true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# ---- every frame ----

func _look_id() -> int:
	return hash([profile.model_id, profile.person, _owned_only(profile.worn)])

func _check_style() -> void:
	var now := _look_id()
	if now != _style:
		_style = now
		did("outfit")

func _offers() -> Array:
	if main.room.has_method("offers"):
		return main.room.offers(main.player.position)
	if not solo() or main.district != "downtown" or is_instance_valid(delivery):
		return []
	var at := Vector2(main.player.position.x, main.player.position.z)
	if CAFE_AREA.has_point(at):
		return [["cafe", "Start a shift"], ["delivery", "Delivery run"]]
	if LUMA_AREA.has_point(at):
		return [["shop", "Browse the shop"]]
	if CLUB_AREA.has_point(at):
		return [["dance_job", "Dance challenge"], ["dance", "Just dance"]]
	if at.distance_to(Vector2(CART.x, CART.z)) < 3.0:
		return [["delivery", "Delivery run"]]
	return []

func _update_prompts() -> void:
	var offers: Array = _offers()+main.games.offers()
	var ids := offers.map(func(offer): return offer[0])
	if ids == _prompt_ids:
		return
	_prompt_ids = ids
	for old in _prompts.get_children():
		_prompts.remove_child(old)
		old.queue_free()
	for i in offers.size():
		var btn := Kit.button(_prompts, offers[i][1], main.command.bind(offers[i][0]), i == 0, 20)
		btn.name = String(offers[i][0]).capitalize()
		btn.custom_minimum_size = Vector2(176, 64)

func _process(delta: float) -> void:
	var in_world: bool = main.screen == "game"
	_dock_layer.visible = in_world
	# The parcel card takes the bottom edge during a run.
	_dock.offset_bottom = -124 if is_instance_valid(delivery) else -24
	_dock.offset_top = _dock.offset_bottom
	purse.visible = solo()
	if is_instance_valid(guide):
		guide.shown(in_world)
		if main.district != "downtown" or guide.distance() < 1.6:
			_end_guide()
	if is_instance_valid(delivery):
		delivery.running = in_world
		if main.district != "downtown" or not solo():
			delivery.end(false)
	_watch(delta, in_world)
	if in_world:
		_update_prompts()
		_update_card()
		# The bonus offer steps aside after a while; it stays in the task list.
		_card_time += delta
		if _card_id == "bonus" and _card_time > 20.0:
			_bonus_hidden = true
	_save_in -= delta
	if _dirty and _save_in <= 0 and in_world:
		_save_in = 10.0
		main._save()

func _watch(delta: float, in_world: bool) -> void:
	if progress.roll():
		_bonus_hidden = false
	if main.district != _seen.district:
		_seen.district = main.district
		if main.district == "home":
			did("home_visit")
			_layout = str(main.room.save_layout())
	if main.screen == "map" and _seen.screen != "map":
		_jobs_on_map()
	if main.screen != _seen.screen:
		if _seen.screen == "edit" and main.home:
			var now := str(main.room.save_layout())
			if now != _layout:
				_layout = now
				did("decorate")
		if _seen.screen == "wardrobe":
			_check_style()
		_seen.screen = main.screen
		if main.screen == "wardrobe":
			_intro_done(3)
	if main.action != _seen.action:
		_seen.action = main.action
		if main.action == "wave":
			did("wave")
	if String(main.action).begins_with("sit") or main.screen == "sit":
		_sum("sit_time", delta, 5)
	if not in_world:
		return
	if String(main.action).begins_with("dance"):
		_sum("dance_time", delta, 5)
	if main.nearby != _seen.nearby:
		_seen.nearby = main.nearby
		if solo() and main.nearby and not progress.today("at_" + main.nearby):
			life.stats["d_at_" + main.nearby] = 1
			did("calls")
	if main.district == "coast":
		_sum("coast_time", delta, 5)
	elif main.district == "downtown" and (main.room.hour >= 20.0 or main.room.hour < 5.0):
		_sum("night_time", delta, 5)
	var pace := Vector2(main.player.velocity.x, main.player.velocity.z).length()
	_sum("walk", pace * delta, 10)
	if intro_step() < 0:
		return
	if not solo():
		_walked = 0.0
		_looked = 0.0
		_yaw = main.player._orbit_yaw
		return
	_walked += pace * delta
	_looked += absf(angle_difference(_yaw, main.player._orbit_yaw))
	_yaw = main.player._orbit_yaw
	if _walked > 2.5:
		_intro_done(0)
	if _looked > 0.7:
		_intro_done(1)
	if main.district == "downtown" and CAFE_AREA.has_point(Vector2(main.player.position.x, main.player.position.z)):
		_intro_done(2)
		_end_guide()
