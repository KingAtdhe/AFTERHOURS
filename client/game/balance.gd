extends RefCounted
## Every number that decides how fast the solo game moves, in one place.
## tests/play.gd plays several hours with these numbers and checks the pace:
## first new clothes within 10 minutes, level 5 in about an hour, level 10 in several.

const START := 100
const DAILY := [60, 80, 100, 130, 160, 200, 300]
const DAILY_XP := 10
## Total experience for a level is 25 * (level - 1) * (level + 2).
const LEVEL_XP := 25
## Credits on reaching a level: this times the level.
const LEVEL_GIFT := 20
## Clothes and accessories without their own "level" are locked by price: [from price, level].
const LOCKS := [[1000, 9], [700, 7], [450, 5], [300, 3], [200, 2]]

## Pay for the 1st, 2nd, 3rd ... run of one job on one day; the last value repeats.
const FADE := [1.0, 1.0, 1.0, 0.8, 0.65, 0.5, 0.35, 0.25]
const FADE_XP := [1.0, 1.0, 1.0, 1.0, 0.9, 0.8, 0.7, 0.6]
## Stars (0 to 3 per run) needed for job skill 1 to 5, and the pay rise per skill level.
const SKILL_STARS := [0, 4, 12, 24, 45]
const SKILL_PAY := 0.12

const CAFE := {"seconds": 90.0, "drink": 5.0, "tip": 3.5, "bonus": 8, "xp": 2, "bonus_xp": 6,
	"patience": 34.0, "patience_skill": 2.0, "every": 12.0, "every_skill": 1.0,
	"zone": 0.105, "zone_skill": 0.010, "stars": [3, 5, 8]}
const DELIVERY := {"drops": 3, "drop": 12.0, "speedy": 7.0, "bonus": 6, "xp": 4, "bonus_xp": 6,
	"pace": 2.3, "pace_skill": 0.22, "spare": 7.0, "spare_skill": 0.6}
const DANCE := {"pay": 28.0, "xp": 9.0, "least": 400, "top": 3200, "stars": [800, 1800, 2700]}
## Games (client/play): [Credits, XP] for a clear win; a loss pays about a third. Every
## further game of the same kind on one day pays less, then nothing, and all games
## together pay at most GAME_DAY Credits a day.
const GAMES := {"spar":[18,8], "dance":[16,8], "arm":[9,4], "rps":[4,2], "race":[16,8], "fish":[16,8], "hunt":[30,14],
	"fashion":[20,8], "snow":[14,7], "photo":[22,9], "trivia":[14,8], "four":[14,7]}
const GAME_FADE := [1.0, 1.0, 0.7, 0.45, 0.25, 0.1, 0.0]
const GAME_DAY := 160
const INTRO := {"credits": 60, "xp": 40}

static func needed(level: int) -> int:
	return LEVEL_XP * (level - 1) * (level + 2)

static func lock(entry: Dictionary) -> int:
	if entry.has("level"):
		return int(entry.level)
	if not entry.has("slot"):
		return 1
	for rule: Array in LOCKS:
		if int(entry.get("price", 0)) >= rule[0]:
			return rule[1]
	return 1

static func skill(stars: int) -> int:
	var value := 1
	for i in SKILL_STARS.size():
		if stars >= SKILL_STARS[i]:
			value = i + 1
	return value

## What a run really pays: skill raises it, repeating it on the same day lowers it.
static func pay(credits: float, xp: float, skill_level: int, runs_today: int) -> Vector2i:
	var rise := 1.0 + SKILL_PAY * (skill_level - 1)
	return Vector2i(roundi(maxf(credits, 0) * rise * FADE[mini(runs_today, FADE.size() - 1)]),
		roundi(maxf(xp, 0) * rise * FADE_XP[mini(runs_today, FADE_XP.size() - 1)]))

static func dance(score: int) -> Vector2:
	if score < DANCE.least:
		return Vector2.ZERO
	return Vector2(DANCE.pay, DANCE.xp) * clampf(float(score) / DANCE.top, 0, 1)

static func stars(marks: Array, value: int) -> int:
	return marks.filter(func(mark): return value >= mark).size()
