extends RefCounted
## Solo progress: Credits, experience, owned items and daily streak. It lives in
## the local save and is never sent to, or accepted from, an online room: the
## server keeps its own ledger (server/economy.py).
signal changed
signal levelled(level: int)

const Balance := preload("res://game/balance.gd")
const START := Balance.START
const MAX_CREDITS := 9_999_999
const DAILY := Balance.DAILY
## Every purchasable thing, by globally unique id. Each catalogue is a script with
## `const ITEMS := {id: {"title": String, "price": int, ...}}`; price 0 is free.
const CATALOGS := ["res://actor/garments.gd", "res://actor/accessories.gd", "res://world/furniture.gd", "res://actor/looks.gd"]

## True while online. Nothing can be earned, bought or counted here then.
var paused := false
var credits := START
var xp := 0
var owned := {}
var streak := 0
var last_day := ""
var done := {}          # finished tasks and one-time rewards, id -> true
var stats := {}         # counters for jobs and tasks, id -> int

static func item(id: String) -> Dictionary:
	for path: String in CATALOGS:
		if ResourceLoader.exists(path):
			var items: Dictionary = (load(path) as GDScript).get_script_constant_map().get("ITEMS", {})
			if items.has(id):
				return items[id]
	return {}

## Total experience needed to reach a level: 0, 100, 250, 450, 700 ...
static func needed(level: int) -> int:
	return Balance.needed(level)

func level() -> int:
	var value := 1
	while value < 60 and xp >= needed(value + 1):
		value += 1
	return value

func owns(id: String) -> bool:
	return id.is_empty() or owned.has(id) or int(item(id).get("price", 0)) == 0

func reward(amount: int, experience: int) -> void:
	if paused:
		return
	var before := level()
	credits = clampi(credits + maxi(amount, 0), 0, MAX_CREDITS)
	xp = clampi(xp + maxi(experience, 0), 0, 9_999_999)
	changed.emit()
	if level() > before:
		levelled.emit(level())

## Empty string on success, otherwise the reason to show.
func buy(id: String) -> String:
	var entry := item(id)
	if paused:
		return "Solo Credits rest while you are online"
	if entry.is_empty():
		return "This item is not available"
	if owns(id) and not entry.has("stack"):
		return "You already own this"
	if level() < Balance.lock(entry):
		return "Reach level %d first" % Balance.lock(entry)
	if credits < int(entry.price):
		return "You need %d more Credits" % (int(entry.price) - credits)
	credits -= int(entry.price)
	owned[id] = true
	# Countable furniture: every purchase is one more piece.
	if entry.has("stack"):
		stats["have_" + id] = mini(int(stats.get("have_" + id, 0)) + 1, 99)
	changed.emit()
	return ""

func count(id: String, by := 1) -> int:
	if paused:
		return int(stats.get(id, 0))
	stats[id] = mini(int(stats.get(id, 0)) + by, 9_999_999)
	changed.emit()
	return stats[id]

## Returns today's bonus once per calendar day, 0 if already taken.
func daily(today := Time.get_date_string_from_system()) -> int:
	if paused or today <= last_day:
		return 0
	var gap := 99
	if not last_day.is_empty():
		gap = int((Time.get_unix_time_from_datetime_string(today) - Time.get_unix_time_from_datetime_string(last_day)) / 86400)
	streak = streak % DAILY.size() + 1 if gap == 1 else 1
	last_day = today
	var amount: int = DAILY[streak - 1]
	reward(amount, Balance.DAILY_XP)
	return amount

func pack() -> Dictionary:
	return {"credits": credits, "xp": xp, "owned": owned.keys(), "streak": streak, "last_day": last_day, "done": done.keys(), "stats": stats}

func unpack(data: Variant) -> void:
	if not data is Dictionary:
		return
	credits = _number(data.get("credits"), START)
	xp = _number(data.get("xp"), 0)
	streak = clampi(_number(data.get("streak"), 0), 0, DAILY.size())
	if data.get("last_day") is String and RegEx.create_from_string("^\\d{4}-\\d\\d-\\d\\d$").search(data.last_day):
		last_day = data.last_day
	owned = _ids(data.get("owned"))
	done = _ids(data.get("done"))
	stats = {}
	if data.get("stats") is Dictionary:
		for id: Variant in data.stats:
			if id is String and id.length() <= 40 and stats.size() < 400:
				stats[id] = _number(data.stats[id], 0)

static func _number(value: Variant, fallback: int) -> int:
	return clampi(int(value), 0, 9_999_999) if typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value)) else fallback

static func _ids(value: Variant) -> Dictionary:
	var result := {}
	if value is Array:
		for id: Variant in value.slice(0, 500):
			if id is String and id.length() <= 40:
				result[id] = true
	return result
