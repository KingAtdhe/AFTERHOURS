extends SceneTree
## The solo game loop: rules on their own, then the real main scene, then a
## simulated player that checks the pace promised in client/game/balance.gd.
const Balance := preload("res://game/balance.gd")
const Barista := preload("res://ui/barista.gd")
const Life := preload("res://game/life.gd")
var game
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("ERROR: play: " + what)

func run() -> void:
	if OS.get_environment("AFTERHOURS_TEST") != "1":
		printerr("ERROR: Set AFTERHOURS_TEST=1 with an isolated XDG_DATA_HOME")
		quit(1)
		return
	for path in ["user://life.json", "user://life.json.old"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	rules()
	shift_rules()
	pace()
	await session()
	print("PLAY PASS" if failed == 0 else "PLAY FAILED %d" % failed)
	quit(mini(failed, 1))

func fresh() -> Array:
	var profile = load("res://profile.gd").new()
	return [profile, load("res://game/progress.gd").new(profile)]

func rules() -> void:
	var made := fresh()
	var life = made[0].life
	var progress = made[1]
	life.reward(-50, -50)
	check(life.credits == Balance.START and life.xp == 0, "negative rewards must do nothing")
	check(life.buy("cap") == "" and life.credits == Balance.START - 50, "buying takes the price once")
	check(life.buy("cap") != "" and life.credits == Balance.START - 50, "an owned item cannot be bought again")
	check(life.buy("hoodie").begins_with("You need") and not life.owns("hoodie"), "short of Credits")
	life.credits = 9000
	check(life.buy("long_coat").begins_with("Reach level") and life.credits == 9000, "level lock")
	life.credits = Life.MAX_CREDITS
	life.reward(500, 0)
	check(life.credits == Life.MAX_CREDITS, "Credits stay under the cap")
	check(Balance.lock({"price": 1200, "level": 2}) == 2 and Balance.lock({"price": 0}) == 1, "own level beats price lock")

	progress.roll("2026-12-22")
	check(progress.tasks().size() == 3, "three daily tasks")
	var first: Array = progress.tasks().keys()
	check(progress.tasks().keys() == first and fresh()[1].tasks() != null, "tasks are stable")
	var twin := fresh()
	twin[1].roll("2026-12-22")
	check(twin[1].tasks().keys() == first, "same date gives the same tasks")
	var kinds := {}
	for day in range(1, 29):
		twin[1].roll("2027-01-%02d" % day)
		kinds[str(twin[1].tasks().keys())] = true
	check(kinds.size() > 12, "tasks change from day to day")
	var id: String = first[0]
	var task: Array = progress.tasks()[id]
	check(not progress.claim_task(id), "an unfinished task cannot be claimed")
	progress.did(task[1], task[2])
	var before: int = life.xp
	check(progress.claim_task(id) and life.xp == before + task[4], "a finished task pays")
	check(not progress.claim_task(id) and life.xp == before + task[4], "a task pays once")
	check(not progress.claim_task("unknown") and not progress.claim_goal("unknown"), "unknown ids are refused")
	check(progress.roll("2026-12-23") and progress.today(task[1]) == 0 and progress.value(task[1]) == task[2], "a new day clears today only")
	check(not progress.roll("2026-12-22") and not progress.roll("2026-12-23"), "the calendar never goes back")
	check(progress.claim_goal("first_buy") == false, "goal needs its counter")
	progress.did("buy")
	check(progress.claim_goal("first_buy") and not progress.claim_goal("first_buy"), "a goal pays once")
	for key: String in progress.GOALS:
		check(progress.GOALS[key].size() == 5 and ("goal_" + key).length() <= 40, "goal format " + key)
	check(progress.GOALS.size() >= 20, "about 20 goals")
	check(progress.claim_bonus("2026-12-22") == 60 and progress.claim_bonus("2026-12-22") == 0, "daily bonus once")
	check(progress.claim_bonus("2026-12-23") == 80 and progress.claim_bonus("2026-12-25") == 60, "streak grows and breaks")
	check(progress.value("streak") == 2, "best streak is remembered")

	made = fresh()
	life = made[0].life
	progress = made[1]
	progress.roll("2026-12-22")
	var paid := []
	for i in 10:
		paid.append(progress.finish("cafe", 60, 30, 0).x)
	check(paid[0] == 60 and paid[2] == 60 and paid[3] < 60 and paid[9] == 15, "pay falls over a day " + str(paid))
	check(progress.finish("delivery", 60, 30, 3).x == 60, "each job has its own count")
	progress.roll("2026-12-23")
	check(progress.finish("cafe", 60, 30, 3).x == 60, "full pay again next day")
	var runs: int = progress.value("job_cafe")
	check(progress.finish("cafe", 0, 0, 0, false) == Vector2i.ZERO and progress.today("runs_cafe") == 1, "an empty abort costs nothing")
	check(progress.finish("cafe", 20, 4, 3, false).x == 20 and progress.value("job_cafe") == runs and progress.today("runs_cafe") == 2, "an early exit pays the work but is no finished run")
	check(progress.skill("cafe") == 1 and progress.skill("delivery") == 1, "skill starts at 1")
	progress.finish("cafe", 1, 1, 3)
	check(progress.skill("cafe") == 2 and progress.finish("cafe", 100, 0, 0).x > 100 * Balance.FADE[3], "stars raise skill and pay")
	check(Balance.dance(399) == Vector2.ZERO and Balance.dance(99999).x == Balance.DANCE.pay, "dance pay is bounded")

## Plays a shift the way a person does: reaction error, one hand, no clairvoyance.
func play_shift(level: int, dice_seed: int, care: float) -> Dictionary:
	var shift = Barista.new()
	shift.setup(level, null, Vector3.ZERO, dice_seed)
	var dice := RandomNumberGenerator.new()
	dice.seed = dice_seed + 99
	var aim := 0.0
	var wait := 0.5
	var last := ""
	var tap := 0.0
	var results := []
	shift.finished.connect(func(result): results.append(result))
	while not shift.over and shift.time < 200:
		shift.advance(1.0 / 30)
		var now := "%d %s %d" % [shift.active, shift.step(), shift.served]
		if now != last:
			last = now
			aim = shift.target() + dice.randfn(0, care)
			wait = 0.8
		wait -= 1.0 / 30
		tap -= 1.0 / 30
		if wait > 0 or shift.step().is_empty():
			continue
		match shift.step():
			"grind", "pour":
				if not shift.held:
					shift.press()
				elif shift.value >= aim:
					shift.release()
			"tamp":
				if absf(shift.value - 0.5) < 0.05 + absf(aim - 0.5):
					shift.press()
			"milk":
				if tap <= 0 and shift.value < 0.57:
					shift.press()
					tap = 0.16
	drop(shift)
	return results[0]

func drop(shift) -> void:
	shift._bench.free()
	shift.free()

func shift_rules() -> void:
	var shift = Barista.new()
	var results := []
	shift.setup(1, null, Vector3.ZERO, 3)
	shift.finished.connect(func(result): results.append(result))
	for i in 60 * 60:
		shift.advance(1.0 / 60)
	check(shift.lost >= 2 and shift.served == 0, "guests leave when nobody works")
	shift.end(false)
	shift.end(true)
	check(results.size() == 1 and results[0].credits == 0 and not results[0].complete, "leaving pays nothing for nothing, once")
	shift.press()
	shift.advance(1)
	check(shift.time < 61, "nothing runs after the end")
	drop(shift)
	shift = Barista.new()
	shift.setup(1, null, Vector3.ZERO, 3)
	while shift.active < 0:
		shift.advance(1.0 / 60)
	shift.press()
	for i in 300:
		shift.advance(1.0 / 60)
	check(shift.orders[shift.active].marks == [0.1] and shift.step() == "tamp", "holding too long spoils the grind and moves on")
	shift.pick(2 if shift.active != 2 else 1)
	shift.pick(9)
	check(shift.step() == "tamp", "empty places cannot be picked")
	drop(shift)

func pace() -> void:
	var cafe := []
	for level in range(1, 6):
		var sum := {"credits": 0.0, "xp": 0.0, "stars": 0.0, "good": 0.0, "lost": 0.0}
		for i in 8:
			var result := play_shift(level, level * 100 + i, 0.05)
			for key: String in sum:
				sum[key] += float(result[key]) / 8
		cafe.append(sum)
		print("  café skill %d: %.1f good, %.1f lost, %.0f Credits, %.0f XP, %.1f stars before skill rise" % [level, sum.good, sum.lost, sum.credits, sum.xp, sum.stars])
	check(cafe[0].good >= 5 and cafe[0].stars >= 1.5, "a first shift goes well with some care")
	check(play_shift(1, 7, 0.4).credits < cafe[0].credits * 0.75, "sloppy work pays clearly less")
	var tight := play_shift(5, 7, 0.05)
	check(tight.good >= 3, "the top skill stays playable")

	# One long day with one player who mixes everything: the slowest case for pay.
	var made := fresh()
	var profile = made[0]
	var life = profile.life
	var progress = made[1]
	progress.roll("2026-12-22")
	life.levelled.connect(func(level): life.reward(Balance.LEVEL_GIFT * level, 0))
	var minutes := 0.0
	var first := -1.0
	var reached := {}
	var bought := []
	var turn := 0
	while minutes < 60 * 12 and not reached.has(10):
		minutes += 0.75
		match turn % 4:
			0:
				var shift: Dictionary = cafe[progress.skill("cafe") - 1]
				minutes += 1.6
				progress.did("drinks", int(shift.good))
				progress.finish("cafe", shift.credits, shift.xp, int(shift.stars))
			1:
				minutes += 0.9
				var drops: int = Balance.DELIVERY.drops + (progress.skill("delivery") - 1) / 2
				var late := 1 if turn % 3 == 0 else 0
				progress.did("drops", drops - late)
				progress.finish("delivery", (drops - late) * (Balance.DELIVERY.drop + Balance.DELIVERY.speedy * 0.6) + Balance.DELIVERY.bonus, (drops - late) * Balance.DELIVERY.xp + Balance.DELIVERY.bonus_xp, 3 - late)
			2:
				minutes += 0.5
				var score: int = mini(3000, 1300 + turn * 40)
				profile.best_score = maxi(profile.best_score, score)
				var worth := Balance.dance(score)
				progress.finish("dance", worth.x, worth.y, Balance.stars(Balance.DANCE.stars, score))
			3:
				# Walking about, photos, wardrobe, home, coast.
				minutes += 2.5
				for work: Array in [["walk", 250], ["photo", 2], ["wave", 1], ["dance_time", 15], ["calls", 1], ["home_visit", 1], ["outfit", 1]]:
					progress.did(work[0], work[1])
				if turn > 8:
					progress.did("decorate")
				var stops: Array = progress.DOWNTOWN + progress.COAST
				for stop: String in stops.slice(0, turn / 2):
					if stop not in profile.stamps:
						profile.stamps.append(stop)
		if turn == 0:
			progress.claim_bonus("2026-12-22")
		if turn == 4:
			life.reward(Balance.INTRO.credits, Balance.INTRO.xp)
		for id: String in progress.tasks():
			progress.claim_task(id)
		for id: String in progress.GOALS:
			progress.claim_goal(id)
		for path: String in Life.CATALOGS.slice(0, 2):
			var items: Dictionary = load(path).get_script_constant_map().ITEMS
			for id: String in items:
				if life.buy(id) == "":
					progress.did("buy")
					bought.append(id)
					if first < 0 and items[id].has("for"):
						first = minutes
		for level in [2, 3, 5, 10]:
			if life.level() >= level and not reached.has(level):
				reached[level] = minutes
		turn += 1
	for link: Dictionary in life.levelled.get_connections():
		life.levelled.disconnect(link.callable)
	print("  pace: first clothes %.0f min, levels %s, earned %d Credits, %d pieces, %d left" % [first, reached, life.stats.earned, bought.size(), life.credits])
	check(first > 0 and first <= 10, "first new clothes within 10 minutes")
	check(reached.get(5, 0) >= 40 and reached.get(5, 999) <= 80, "level 5 in about an hour")
	check(reached.get(10, 0) >= 180 and reached.get(10, 9999) <= 480, "level 10 in several hours")

func frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func session() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	var play = game.play
	var life = game.profile.life
	check(game.screen == "menu" and life.credits == Balance.START, "a new game starts at the menu with the starting Credits")
	game.command("play")
	await frames(3)
	check(play._card_id == "intro0" and game.player.active, "the first step shows and the player can move")
	# First steps check what is really done.
	play._intro_done(3)
	check(play.intro_step() == 0, "a later step does not skip the current one")
	game.player._stick.axis = Vector2(0, -1)
	await frames(100)
	game.player._stick.axis = Vector2.ZERO
	check(play.intro_step() == 1, "walking finishes step 1")
	game.player._turn(Vector2(200, 0))
	await frames(3)
	check(play.intro_step() == 2, "looking finishes step 2")
	await frames(2)
	check(is_instance_valid(play.guide), "the café is marked")
	game.player.position = Vector3(-9, 0, -8.6)
	await frames(5)
	check(play.intro_step() == 4 and play._prompt_ids == ["cafe", "delivery"], "the café offers work, and a step done earlier is not asked again")
	game.command("wardrobe")
	await frames(2)
	check(play.intro_step() == 4, "opening the wardrobe finishes step 4")

	# Trying on is free, keeping is not.
	if game.avatar.model_available("female"):
		game._select_model("female")
		var tried := "hoodie"
		game.closet.open_tab("top")
		game.closet._pick(tried)
		check(game.avatar.clothes.top == tried and game.profile.clothes.top == "", "clothes can be tried on")
		var stored = load("res://profile.gd").new()
		stored.restore()
		check(stored.clothes.top == "", "a trial is not saved")
		check(game.closet._tag(tried) == str(int(Life.item(tried).price)), "the trial shows its price")
		game._play()
		check(game.profile.clothes.top == "" and game.avatar.clothes.top == "", "unpaid clothes stay in the shop")
	game._play()
	await frames(2)

	# A shift through the real screen, left early and then finished.
	game.command("cafe")
	await frames(3)
	check(game.screen == "job" and not game.player.active and is_instance_valid(play.barista), "the shift opens")
	var before: int = life.credits
	game._back()
	await frames(3)
	check(game.screen == "result" and life.credits == before and play.barista == null and play.progress.value("job_cafe") == 0, "leaving at once pays nothing")
	game._play()
	play.start_cafe(11)
	await frames(2)
	var bar = play.barista
	bar.served = 6
	bar.good = 6
	bar.raw = 34.0
	bar.tips = 15.0
	bar.time = Balance.CAFE.seconds - 0.05
	await frames(8)
	check(game.screen == "result" and life.credits == before + 57 and play.progress.value("job_cafe") == 1, "a finished shift pays once, got %d" % (life.credits - before))
	check(play.intro_step() == 5, "a finished job finishes step 5")
	game.command("play")
	await frames(2)
	check(game.avatar.visible and game.player.active and game.screen == "game", "back in the world after work")

	# Shop.
	game.command("shop")
	await frames(3)
	check(play.intro_step() == -1 and life.done.has("intro"), "opening the shop ends the first steps")
	var shop = play.shop
	check(shop._cards.size() >= 6 and root.disable_3d, "clothes are listed and the city rests")
	life.credits = 130
	shop.select("hoodie")
	check(shop._buy.text == "Earn Credits" and shop._note.text.contains("10 more"), "the shop says how much is missing")
	life.credits = 400
	shop._refresh()
	shop._buy.pressed.emit()
	check(life.owns("hoodie") and life.credits == 260 and shop._buy.text in ["Wear now", "Owned"], "buying through the button")
	if shop._buy.text == "Wear now":
		shop._buy.pressed.emit()
		check(game.profile.clothes.top == "hoodie" and game.avatar.clothes.top == "hoodie", "new clothes go on")
	shop._pressed_buy()
	check(life.credits == 260, "pressing again costs nothing")
	life.credits = 5000
	life.xp = 0
	shop.select("long_coat")
	shop._refresh()
	check(shop._buy.disabled and not life.owns("long_coat"), "locked items cannot be bought")
	life.xp = Balance.needed(Balance.lock(Life.item("long_coat")))
	life.changed.emit()
	check(not shop._buy.disabled, "the lock opens with the level")
	life.credits = 260
	shop.open_tab("Accessories")
	await frames(2)
	check(shop._cards.has("cap"), "accessories are listed")
	shop.open_tab("Furniture")
	await frames(2)
	check(shop._cards.size() > 0 or shop._empty.text != "", "the furniture tab never breaks")
	game._back()
	await frames(2)
	check(game.screen == "game" and not root.disable_3d and play.shop == null, "leaving the shop")

	# Delivery: every drop place can be reached; finish, give up, travel away.
	game.player.position = Vector3(9.0, 0.05, 3)
	await frames(5)
	check(play._prompt_ids == ["delivery"], "the food cart offers a run")
	before = life.credits
	var someone = game.locals.residents.people[0]
	someone.global_position = game.player.global_position + Vector3(0.1, 0, 0)
	play.start_delivery(21)
	await frames(2)
	var run = play.delivery
	check(run.places.size() > 400, "there is room to deliver, %d cells" % run.places.size())
	check(run.places.has(Vector2i(roundi(-9 / 0.6), roundi(-12.6 / 0.6))), "the café inside is reachable")
	check(not run.places.keys().any(func(cell): return absf(cell.x * 0.6) > 13.6 or cell.y * 0.6 > 11.7), "nothing beyond the railing")
	check(game.avatar.worn.back == "backpack" and game.profile.worn.back == "", "the parcel bag is only borrowed")
	for i in run.total:
		check(run.limit > run._mark.distance() / 4.65 + 2.0, "enough time for a fair run")
		game.player.position = run._mark.goal + Vector3(0, 0.05, 0)
		await frames(3)
		check(run.in_time == i + 1, "parcel %d counts" % (i + 1))
		await frames(90)
	check(game.screen == "result" and life.credits > before + 40 and play.progress.value("job_delivery") == 1, "a full run pays")
	check(game.avatar.worn.back == "", "the bag is handed back")
	game._play()
	before = life.credits
	play.start_delivery(5)
	await frames(2)
	game.command("map")
	await frames(2)
	var left: float = play.delivery.left
	await frames(20)
	check(play.delivery.left == left, "the clock waits while the map is open")
	game._travel("home")
	await frames(4)
	check(play.delivery == null and life.credits == before and game.screen == "game", "going home ends the run without pay")
	game._travel("downtown")
	play.start_delivery(6)
	await frames(5)
	check(play.delivery.places.size() > 400, "a run may start right after travelling")
	play.delivery.left = 0.0
	await frames(2)
	check(play.delivery.late == 1 and play.delivery.in_time == 0, "a late parcel is lost")
	play.delivery.end(false)
	await frames(2)
	check(life.credits == before, "late parcels are not paid")

	# Dance: pay per finished round.
	game._dance_game()
	await frames(2)
	game.rhythm.set_process(false)
	game.rhythm.cursor = 32
	game.rhythm.score = 3200
	before = life.credits
	game.rhythm._advance(18.2)
	check(life.credits == before + int(Balance.DANCE.pay) and game.rhythm.earned.contains("Credits"), "a round pays by score")
	game.rhythm._start()
	game._back()
	await frames(2)
	check(life.credits == before + int(Balance.DANCE.pay) and game.screen == "game", "an unfinished round does not")

	# Daily bonus card, tasks and goals through the journal.
	check(play._card_id == "bonus" and game.player.active, "the bonus is offered and does not block")
	before = life.credits
	play.claim_bonus()
	play.claim_bonus()
	await frames(2)
	check(life.credits == before + 60 and play._card_id == "", "the bonus is paid once")
	game.command("wave")
	await frames(2)
	check(play.progress.value("wave") == 1, "waving counts")
	for id in ["Today", "Jobs", "Goals", "Passport"]:
		play.tab = id
		game.command("quests")
		await frames(2)
		check(game.sheet.root.get_child(0).size.y <= 712, "%s fits the screen, %d px" % [id, game.sheet.root.get_child(0).size.y])
		game._play()
	check(play.progress.goal_ready("first_shift") and play.progress.claim_goal("first_shift"), "real play completes goals")
	game.command("home")
	await frames(2)
	game._edit()
	await frames(2)
	var moved := false
	for i in 8:
		game.room.next_item()
		for way in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
			moved = moved or game.room.move_item(way.x, way.y)
	check(moved, "furniture can be moved")
	game.decorator.shop_wanted.emit()
	await frames(2)
	check(game.screen == "shop" and play.shop.tab == "Furniture", "decorating leads to the furniture shop")
	life.credits = 500
	play.shop.select("pouf_sage")
	play.shop._pressed_buy()
	check(play.shop._put.visible, "a bought piece can be placed from the shop")
	var stood: int = game.room.save_layout().size()
	play.shop.place.emit("pouf_sage")
	await frames(2)
	check(game.screen == "edit" and game.room.save_layout().size() == stood + 1, "the new piece stands in the room")
	play.command("shop")
	await frames(1)
	game._back()
	await frames(2)
	check(game.screen == "edit", "closing the shop leads back to decorating")
	game._play()
	await frames(2)
	check(play.progress.value("decorate") >= 1 and play.progress.value("home_visit") >= 1, "decorating counts")

	# Online nothing of this is paid.
	game.command("city")
	game.net.connected = true
	before = life.credits
	play.did("wave")
	game.command("shop")
	play._process(0.01)
	check(game.screen != "shop" and play.shop == null and life.credits == before and play.progress.value("wave") == 1 and not play.purse.visible, "online the solo shop, jobs and progress rest")
	game.net.connected = false

	game._save()
	var again = load("res://profile.gd").new()
	again.restore()
	var mine: Dictionary = life.pack()
	for key: String in mine:
		check(again.life.pack()[key] == mine[key], "%s changed in the save, %s, %s" % [key, again.life.pack()[key], mine[key]])
	check(again.life.credits == life.credits, "everything survives a restart")
	check(again.life.owns("hoodie") and again.life.done.has("goal_first_shift") and again.life.done.has("intro"), "owned items and claims are saved")
	check(not load("res://game/progress.gd").new(again).roll(), "a restart on the same day must not clear today's counters")
	game.queue_free()
	await frames(2)
