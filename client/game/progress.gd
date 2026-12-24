extends RefCounted
## Counters, daily tasks, one-time goals and job pay on top of life.gd.
## No nodes in here, so the rules can be tested and simulated on their own.
## Counters live in life.stats: "photo" for ever, "d_photo" for today only.

const Balance := preload("res://game/balance.gd")
const JOBS := {"cafe": "Barista", "delivery": "Courier", "dance": "Dancer"}

## One task of each group is offered every day: [title, counter, amount, Credits, XP]
const POOL := {
	"work": {
		"shifts": ["Finish 2 café shifts", "job_cafe", 2, 45, 20],
		"drinks": ["Serve 8 good drinks", "drinks", 8, 45, 20],
		"rounds": ["Finish 2 delivery runs", "job_delivery", 2, 45, 20],
		"parcels": ["Deliver 6 parcels in time", "drops", 6, 45, 20],
		"stage": ["Finish 3 dance challenges", "job_dance", 3, 40, 15]},
	"out": {
		"stroll": ["Walk 600 metres", "walk", 600, 30, 10],
		"snaps": ["Take 3 photos", "photo", 3, 30, 10],
		"chats": ["Talk to 2 residents", "chat", 2, 30, 10],
		"tour": ["Call at 4 stops", "calls", 4, 35, 10],
		"seaside": ["Spend a minute at the Coastline", "coast_time", 60, 30, 10],
		"late": ["Spend a minute Downtown at night", "night_time", 60, 35, 10]},
	"self": {
		"moves": ["Dance for 45 seconds", "dance_time", 45, 30, 10],
		"hello": ["Wave 5 times", "wave", 5, 25, 10],
		"rest": ["Sit down for 20 seconds", "sit_time", 20, 25, 10],
		"rearrange": ["Rearrange your home", "decorate", 1, 35, 10],
		"outfit": ["Change what you are wearing", "outfit", 1, 25, 10]}}

## One-time goals: [title, counter, amount, Credits, XP]
const GOALS := {
	"first_stamp": ["Collect your first passport stamp", "stamps", 1, 20, 10],
	"downtown": ["Stamp every stop Downtown", "stamps_downtown", 4, 40, 20],
	"coast": ["Stamp every stop on the Coastline", "stamps_coast", 3, 50, 20],
	"roof": ["Stamp every stop on Halcyon Roof", "stamps_roof", 3, 50, 20],
	"village": ["Stamp every stop in Tannfell", "stamps_village", 4, 50, 20],
	"fair": ["Stamp every stop on Merrylight Quay", "stamps_fair", 4, 50, 20],
	"park": ["Stamp every stop in Alderwater Park", "stamps_park", 4, 50, 20],
	"glasshouse": ["Stamp every stop in the Moonfern House", "stamps_glasshouse", 4, 50, 20],
	"first_trip": ["Take a ride: wheel, carousel, sled or boat", "trips", 1, 20, 10],
	"trips": ["Take 12 rides", "trips", 12, 70, 30],
	"first_chat": ["Have a chat with a resident", "chat", 1, 20, 10],
	"friends": ["Have 12 chats with residents", "chat", 12, 80, 35],
	"homecoming": ["Go home to Atelier 06", "home_visit", 1, 20, 10],
	"first_shift": ["Finish a café shift", "job_cafe", 1, 30, 15],
	"first_run": ["Finish a delivery run", "job_delivery", 1, 30, 15],
	"first_round": ["Finish a dance challenge", "job_dance", 1, 20, 10],
	"drinks_25": ["Serve 25 good drinks", "drinks", 25, 80, 30],
	"drinks_100": ["Serve 100 good drinks", "drinks", 100, 220, 75],
	"drops_25": ["Deliver 25 parcels in time", "drops", 25, 90, 30],
	"dance_2000": ["Score 2,000 in the dance challenge", "best_dance", 2000, 60, 25],
	"skill_3": ["Reach skill 3 in any job", "skill", 3, 120, 45],
	"first_buy": ["Buy something for yourself", "buy", 1, 30, 15],
	"own_5": ["Own 5 pieces", "owned", 5, 80, 30],
	"own_10": ["Own 10 pieces", "owned", 10, 150, 60],
	"first_photo": ["Take a photo", "photo", 1, 20, 10],
	"photo_15": ["Take 15 photos", "photo", 15, 60, 25],
	"decorate": ["Rearrange your home", "decorate", 1, 30, 15],
	"dancer": ["Dance for 3 minutes in all", "dance_time", 180, 40, 20],
	"friendly": ["Wave 15 times", "wave", 15, 30, 15],
	"walker": ["Walk 5 kilometres", "walk", 5000, 90, 35],
	"level_3": ["Reach level 3", "level", 3, 50, 0],
	"level_5": ["Reach level 5", "level", 5, 120, 0],
	"level_10": ["Reach level 10", "level", 10, 400, 0],
	"streak_3": ["Collect the daily bonus 3 days in a row", "streak", 3, 80, 20],
	"streak_7": ["Collect the daily bonus 7 days in a row", "streak", 7, 200, 50]}

const DOWNTOWN := ["Café Sol", "Luma", "West Pier", "After Dark"]
const Places := preload("res://world/places.gd")
const ROOF := ["Glass Pool", "Fire Lounge", "Lantern Garden"]
const COAST := ["Tide Club", "Coral Beach", "Sun Deck"]

var profile
var life

func _init(owner_profile) -> void:
	profile = owner_profile
	life = profile.life

## Clears today's counters when the calendar moves forward. Setting the clock back
## does nothing, so a day cannot be repeated.
func roll(today := Time.get_date_string_from_system()) -> bool:
	# Days since 1970: a calendar date as a number would not fit under the counter cap.
	var day := int(Time.get_unix_time_from_datetime_string(today) / 86400)
	if day <= int(life.stats.get("day", 0)):
		return false
	for key: String in life.stats.keys():
		if key.begins_with("d_"):
			life.stats.erase(key)
	life.stats["day"] = day
	life.changed.emit()
	return true

func did(key: String, by := 1) -> void:
	life.count(key, by)
	life.count("d_" + key, by)

func today(key: String) -> int:
	return int(life.stats.get("d_" + key, 0))

## Everything owned, with furniture counted piece by piece.
func pieces() -> int:
	var total := 0
	for id: String in life.owned:
		total += maxi(1, int(life.stats.get("have_" + id, 1)))
	return total

func value(key: String) -> int:
	match key:
		"level": return life.level()
		"streak": return maxi(life.streak, int(life.stats.get("best_streak", 0)))
		"owned": return pieces()
		"best_dance": return profile.best_score
		"stamps": return profile.stamps.size()
		"stamps_downtown": return DOWNTOWN.filter(func(id): return id in profile.stamps).size()
		"stamps_coast": return COAST.filter(func(id): return id in profile.stamps).size()
		"stamps_roof": return ROOF.filter(func(id): return id in profile.stamps).size()
		"stamps_village", "stamps_fair", "stamps_park", "stamps_glasshouse":
			var place := key.trim_prefix("stamps_")
			return Places.stops(place).keys().filter(func(id): return id in profile.stamps).size() if Places.has(place) else 0
		"skill": return JOBS.keys().map(skill).max()
	return int(life.stats.get(key, 0))

## Three tasks, the same for everybody on the same date.
func tasks() -> Dictionary:
	var pick := RandomNumberGenerator.new()
	pick.seed = int(life.stats.get("day", 0)) * 7919
	var result := {}
	for group: String in POOL:
		var ids: Array = POOL[group].keys()
		var id: String = ids[pick.randi() % ids.size()]
		result[id] = POOL[group][id]
	return result

func task_ready(id: String) -> bool:
	var list := tasks()
	return list.has(id) and not today("claim_" + id) and today(list[id][1]) >= int(list[id][2])

func claim_task(id: String) -> bool:
	if not task_ready(id):
		return false
	life.stats["d_claim_" + id] = 1
	var task: Array = tasks()[id]
	life.count("tasks")
	life.reward(task[3], task[4])
	return true

func goal_done(id: String) -> bool:
	return life.done.has("goal_" + id)

func goal_ready(id: String) -> bool:
	return GOALS.has(id) and not goal_done(id) and value(GOALS[id][1]) >= int(GOALS[id][2])

func claim_goal(id: String) -> bool:
	if not goal_ready(id):
		return false
	life.done["goal_" + id] = true
	life.reward(GOALS[id][3], GOALS[id][4])
	return true

func waiting() -> int:
	return tasks().keys().filter(task_ready).size() + GOALS.keys().filter(goal_ready).size() + int(bonus_ready())

func bonus_ready(date := Time.get_date_string_from_system()) -> bool:
	return date > life.last_day

func claim_bonus(date := Time.get_date_string_from_system()) -> int:
	var amount: int = life.daily(date)
	life.stats["best_streak"] = maxi(life.streak, int(life.stats.get("best_streak", 0)))
	return amount

func skill(job: String) -> int:
	return Balance.skill(int(life.stats.get("stars_" + job, 0)))

func fade(job: String) -> float:
	return Balance.FADE[mini(today("runs_" + job), Balance.FADE.size() - 1)]

## Books one run. A run left early still pays for the work done, but it earns no
## stars and does not count as finished; it does count towards today's pay fade.
func finish(job: String, credits: float, xp: float, stars: int, complete := true) -> Vector2i:
	var pay := Balance.pay(credits, xp, skill(job), today("runs_" + job))
	if complete or pay != Vector2i.ZERO:
		life.count("d_runs_" + job)
	if complete:
		did("job_" + job)
		life.count("stars_" + job, clampi(stars, 0, 3))
	if pay != Vector2i.ZERO:
		life.count("earned", pay.x)
		life.reward(pay.x, pay.y)
	return pay
