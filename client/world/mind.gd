extends RefCounted
## The inner life of one resident: needs that rise and fall, a mood, feelings about the
## others and a memory of the player. residents.gd asks it where to go, what to think
## and whom to talk to; talk.gd puts it into words. Everything happens on the device.
## What they remember of the player is kept in user://residents.json.
const FILE := "user://residents.json"
const Cast := preload("res://world/resident_cast.gd")
const MOST := 32 # remembered things of one kind
const TOLD := 60 # their own stories the player already knows
const PLANS := 6

## chatty, lively, warm, curious: 0 to 1. loves and hates: what they bring up by
## themselves. says: how they begin a sentence. close: people they like from the start.
const NATURE := {
	"mara":{"chatty":.8,"lively":.4,"warm":.9,"curious":.6,"loves":["the first pot of the day","rainy mornings","good cups","cats"],"hates":["cold coffee","shouting","plastic spoons"],"says":["Honestly?","Between us,","Mm."],"close":["rafael","lena"]},
	"theo":{"chatty":.5,"lively":.9,"warm":.6,"curious":.7,"loves":["bass lines","old records","rain on a roof","dancing"],"hates":["silence in lifts","bad speakers","early mornings"],"says":["Listen,","Okay, so,","Yeah."],"close":["noor","lena"]},
	"ines":{"chatty":.6,"lively":.4,"warm":.5,"curious":.6,"loves":["good tailoring","colour","quiet windows","fashion"],"hates":["shiny polyester","being rushed","beige"],"says":["Darling,","Well.","Look,"],"close":["celeste","mara"]},
	"kofi":{"chatty":.8,"lively":.9,"warm":.8,"curious":.7,"loves":["shortcuts","riding","mangoes","football"],"hates":["cobblestones","red lights","sitting still"],"says":["Quick one:","Hey,","Man,"],"close":["lena","mara"]},
	"lena":{"chatty":.8,"lively":.8,"warm":.7,"curious":.9,"loves":["games","bridges","noodles","cats"],"hates":["group projects","losing","mushrooms"],"says":["Wait,","Okay okay,","Fun fact:"],"close":["kofi","theo"]},
	"rafael":{"chatty":.5,"lively":.2,"warm":.7,"curious":.8,"loves":["evening light","fountains","pencils","art"],"hates":["umbrellas in a drawing","hurry","erasers"],"says":["Hm.","You know,","Hold still."],"close":["mara","ines"]},
	"noor":{"chatty":.7,"lively":.4,"warm":.7,"curious":.9,"loves":["night buses","strange calls","music","stories"],"hates":["alarm clocks","small talk","noon"],"says":["Funny you say that.","Tell you what,","So,"],"close":["theo","rafael"]},
	"tomas":{"chatty":.6,"lively":.4,"warm":.9,"curious":.4,"loves":["the sea","knots","soup","dogs"],"hates":["jet skis","dry land","plastic in the water"],"says":["Aye.","Well now,","Look here,"],"close":["bea","andre"]},
	"yuki":{"chatty":.6,"lively":.9,"warm":.7,"curious":.6,"loves":["cold water","dawn","surfing","ramen"],"hates":["shoes","excuses","flat days"],"says":["Easy.","So,","Breathe."],"close":["salome","elio"]},
	"bea":{"chatty":.8,"lively":.5,"warm":.8,"curious":1.0,"loves":["crabs","low tide","notebooks","animals"],"hates":["litter","nets left behind","loud boats"],"says":["Did you know,","Oh!","Actually,"],"close":["tomas","elio"]},
	"andre":{"chatty":.9,"lively":.6,"warm":.9,"curious":.7,"loves":["limes","slow songs","cooking","stories"],"hates":["empty glasses","bad ice","people who don't tip"],"says":["My friend,","Ha!","Sit, sit."],"close":["tomas","salome"]},
	"salome":{"chatty":.6,"lively":1.0,"warm":.6,"curious":.5,"loves":["winning","volleyball","sunrise runs","sports"],"hates":["excuses","flat balls","giving up"],"says":["Right,","Come on,","Focus."],"close":["yuki","andre"]},
	"elio":{"chatty":.5,"lively":.6,"warm":.8,"curious":.8,"loves":["wind","paper","swallows","travel"],"hates":["tangled string","still air","rush"],"says":["Imagine this:","Ah,","Look up."],"close":["bea","yuki"]},
	"juno":{"chatty":.5,"lively":.5,"warm":.9,"curious":.7,"loves":["seedlings","rain","worms","plants"],"hates":["concrete","people who pick flowers","weed killer"],"says":["Psst.","Well,","See,"],"close":["owen","priya"]},
	"marcus":{"chatty":.6,"lively":.4,"warm":.6,"curious":.8,"loves":["jazz","clean glass","secrets","music"],"hates":["umbrella drinks","gossip he didn't hear first","noise"],"says":["Off the record,","Hmm.","Between you and the ice,"],"close":["dario","celeste"]},
	"priya":{"chatty":.6,"lively":.4,"warm":.7,"curious":1.0,"loves":["comets","dark skies","tea","science"],"hates":["street lamps","clouds","horoscopes"],"says":["Technically,","Oh, good question.","Think of it like this:"],"close":["juno","dario"]},
	"dario":{"chatty":.6,"lively":.3,"warm":.5,"curious":.7,"loves":["straight lines","shade","espresso","old buildings"],"hates":["false ceilings","budget meetings","crooked tiles"],"says":["You see,","In principle,","No, but,"],"close":["marcus","priya"]},
	"celeste":{"chatty":.4,"lively":.5,"warm":.6,"curious":.6,"loves":["Bach","silence before a note","swimming","music"],"hates":["phones in concerts","humid air","applause between movements"],"says":["Quietly now,","Ah.","Perhaps."],"close":["ines","marcus"]},
	"owen":{"chatty":.9,"lively":.7,"warm":.9,"curious":.6,"loves":["butter","tomatoes","feeding people","cooking"],"hates":["dull knives","wasted bread","diets"],"says":["Taste this idea:","Right then,","Oh mate,"],"close":["juno","marcus"]}}
const PLAIN := {"chatty":.5,"lively":.5,"warm":.6,"curious":.6,"loves":["the city"],"hates":["hurry"],"says":["Well,"],"close":[]}

static var _store := {}      ## id -> what is kept
static var _loaded := false

var id := ""
var person := {}
var nature := PLAIN
## 0 content, 1 urgent.
var needs := {"rest":.3, "company":.4, "fun":.4, "work":.5}
var mood := .3               ## -1 to 1
var regard := {}             ## other resident -> -1 to 1
var heard := {}              ## things others told: subject -> [who said it, what]
var thought := ""
var last_said: Array[String] = []
var asked := ""              ## the question waiting for the player's answer
var spoke := 0.0             ## seconds until they speak up by themselves again
var chat := 0.0              ## seconds until the next talk with another resident
## The conversation going on: what was said last, what they have told and asked.
var last_key := ""           ## which line of their life (lore.gd) came last
var topic := {}              ## a story with more to tell
var told := {}
var put := {}                ## questions already asked
var shown: Array[String] = []## suggestions already offered
var before := ""             ## their last answer
var turns := 0
var led := 0                 ## the turn in which they last added something
var game := 0                ## the riddle or number being guessed
var gentle := 0              ## no jokes and no new subjects for so many answers
var serious := 0             ## the player may be in danger
var last_hard := ""
var _rng := RandomNumberGenerator.new()
var _think := 0.0

func setup(data: Dictionary, chance: int) -> void:
	id = data.id
	person = data
	nature = NATURE.get(id,PLAIN)
	_rng.seed = hash(id)+chance if chance else randi()
	for need: String in needs:
		needs[need] = _rng.randf_range(.15,.75)
	mood = _rng.randf_range(-.1,.6)
	for place: Array in Cast.PLACES.values():
		for other: Dictionary in place:
			if other.id != id:
				regard[other.id] = .6 if other.id in nature.close else _rng.randf_range(-.1,.35)
	spoke = _rng.randf_range(6.0,20.0)
	chat = _rng.randf_range(4.0,18.0)

# ------------------------------------------------------------------ everyday life
## at: what they are doing: {"act", "tag"}; around: how many people are near.
func live(delta: float, act: String, around: int) -> void:
	var minutes := delta/60.0
	needs.rest = clampf(needs.rest+minutes*(-.9 if act == "sit" else (.35 if act == "dance" else .12)),0.0,1.0)
	needs.company = clampf(needs.company+minutes*(-.35*around if around else .22*(.4+nature.chatty)),0.0,1.0)
	needs.fun = clampf(needs.fun+minutes*(-1.1 if act == "dance" else .16*(.4+nature.lively)),0.0,1.0)
	needs.work = clampf(needs.work+minutes*.1,0.0,1.0)
	var goal: float = .55-.5*maxf(needs.rest,maxf(needs.company*.9,needs.fun*.7))+.2*nature.warm
	mood = move_toward(mood,goal,minutes*.5)
	spoke = maxf(0.0,spoke-delta)
	chat = maxf(0.0,chat-delta)

## What presses most right now: rest, company, fun or work.
func want() -> String:
	var best := "work"
	for need: String in needs:
		if needs[need] > needs[best]+.02:
			best = need
	return best

## How much a hangout suits them now. friends: residents standing near it.
func weigh(spot: Dictionary, dark: bool, friends: Array) -> float:
	var likes: Array = person.night if dark else person.likes
	var value := 3.0 if spot.tag in likes else .3
	if spot.act == "sit":
		value *= .25+2.6*needs.rest
	elif needs.rest > .75:
		value *= .5
	if spot.act == "dance":
		value *= (.1 if not dark else .35)+2.4*needs.fun*nature.lively
	if not likes.is_empty() and spot.tag == likes[0]:
		value *= 1.0+needs.work
	for other: String in friends:
		value *= clampf(1.0+(.35+regard.get(other,0.0))*needs.company*2.2,.3,3.2)
	return maxf(value,.02)

# ------------------------------------------------------------------------- memory
static func _read() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(FILE):
		return
	var text := FileAccess.get_file_as_string(FILE)
	var reader := JSON.new() # says nothing about a broken file
	var data: Variant = reader.data if text.length() < 400000 and reader.parse(text) == OK else null
	if not data is Dictionary:
		return
	for who: String in NATURE:
		if data.get(who) is Dictionary:
			_store[who] = _clean(data[who])

static func _clean(raw: Dictionary) -> Dictionary:
	var result := {"name":"", "likes":[], "hates":[], "facts":{}, "talks":0, "day":"", "feels":"", "last":"", "told":[], "plans":[], "seen":0}
	for key: String in ["name","day","feels","last"]:
		if raw.get(key) is String:
			result[key] = String(raw[key]).left(80)
	for key: String in ["likes","hates"]:
		if raw.get(key) is Array:
			for item: Variant in raw[key].slice(0,MOST):
				if item is String:
					result[key].append(String(item).left(40))
	if raw.get("facts") is Dictionary:
		for item: Variant in raw.facts.keys().slice(0,MOST):
			if item is String and raw.facts[item] is String:
				result.facts[String(item).left(24)] = String(raw.facts[item]).left(60)
	if raw.get("told") is Array:
		for item: Variant in raw.told.slice(0,TOLD):
			if item is String:
				result.told.append(String(item).left(24))
	if raw.get("plans") is Array:
		for item: Variant in raw.plans.slice(0,PLANS):
			if item is Array and item.size() == 2 and typeof(item[0]) in [TYPE_INT,TYPE_FLOAT] and item[1] is String:
				result.plans.append([int(item[0]),String(item[1]).left(24)])
	if typeof(raw.get("seen")) in [TYPE_INT,TYPE_FLOAT]:
		result.seen = maxi(0,int(raw.seen))
	if typeof(raw.get("talks")) in [TYPE_INT,TYPE_FLOAT]:
		result.talks = clampi(int(raw.talks),0,99999)
	return result

## What this resident knows of the player.
func know() -> Dictionary:
	_read()
	if not _store.has(id):
		_store[id] = _clean({})
	return _store[id]

## Days since 1970 where the player is.
static func day() -> int:
	return int((Time.get_unix_time_from_system()+Time.get_time_zone_from_system().bias*60)/86400.0)

## A new file first, then the name: a crash in between loses nothing.
static func save() -> void:
	var file := FileAccess.open(FILE+".new",FileAccess.WRITE)
	if not file:
		return
	file.store_string(JSON.stringify(_store))
	file.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(FILE+".new"),ProjectSettings.globalize_path(FILE))

## The player asked them to forget: everything this one resident knew of them.
func forget() -> void:
	_store[id] = _clean({})
	heard.erase("player")

static func forget_everything() -> void:
	_store = {}
	_loaded = true
	if FileAccess.file_exists(FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))

## The same about somebody who is not here at the moment.
func peek(who: String) -> Dictionary:
	id = who
	return know()

func learn(kind: String, what: String) -> void:
	what = what.strip_edges().left(40)
	if what.is_empty():
		return
	var mine := know()
	if kind in ["likes","hates"]:
		mine[kind].erase(what)
		mine[kind].push_front(what)
		mine[kind].resize(mini(mine[kind].size(),MOST))
		mine["hates" if kind == "likes" else "likes"].erase(what)
	elif kind in ["name","feels","last"]:
		mine[kind] = what
	else:
		mine.facts[kind] = what

## One of several lines, but none of the last ones again.
func pick(lines: Array) -> String:
	var fresh := lines.filter(func(line): return line not in last_said)
	var line: String = (fresh if fresh else lines)[_rng.randi_range(0,(fresh if fresh else lines).size()-1)]
	last_said.append(line)
	if last_said.size() > 60:
		last_said.pop_front()
	return line

## The one they like most, or least.
func ranked(most: bool) -> String:
	var best := ""
	for other: String in regard:
		if best.is_empty() or (regard[other] > regard[best]) == most and regard[other] != regard[best]:
			best = other
	return best

func chance(share: float) -> bool:
	return _rng.randf() < share
