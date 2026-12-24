extends Node
## What grows between the player and a resident beyond friendship (locals.gd counts that):
## love, rivalry, gifts, favours, dates and being a couple. Everybody here is an adult,
## says yes or no for reasons of their own, and stays a friend after a no.
## profile.bonds = {"partner": id, "since": day, "with": {id: {...}}}; clean() checks a save.
signal changed(id: String)
signal date_over(id: String, hearts: int)

const Cast := preload("res://world/resident_cast.gd")
const Mind := preload("res://world/mind.gd")
const Lore := preload("res://world/lore.gd")
const Phrases := preload("res://world/phrases.gd")
const Kit := preload("res://ui/kit.gd")
const LIME := Color("d5ff61")
const SOFT := Color("bcbec9")
const COUPLE := 45           # love it takes to become a couple, and two dates
const WAR := 40              # rivalry from which nobody wants a date
const FAVOURS_AT_ONCE := 3
const MOST_LOVE := 100

## Who is not looking for anybody, in their own words.
const ALONE := {"tomas":"That's kind of you. But I was married to the right one, and I still am, in a way. Come out on the boat as my friend."}

## Places for two. at: a name in ANCHORS of the place, or a spot on its ground.
const PLACES := [
	{"id":"pavilion","title":"Rose Pavilion","place":"park","at":"date_1","tags":["plants","seedlings","rain","art","stories","quiet windows","dogs","animals"],"say":"Roses on one side, the lake on the other. You planned this, didn't you?"},
	{"id":"lights","title":"Lights of Merrylight Quay","place":"fair","at":"date_1","tags":["dancing","games","winning","colour","slow songs","fashion","riding"],"say":"All these lights, and somehow it's the quiet end I like best. Good choice."},
	{"id":"springs","title":"Warm springs in Tannfell","place":"village","at":"date_2","tags":["cold water","rainy mornings","soup","tea","swimming","butter"],"say":"Snow in the air and warm steam. If I start talking nonsense, it's the warmth."},
	{"id":"lookout","title":"Star Lookout","place":"village","at":"date_1","tags":["comets","dark skies","science","evening light","wind","dawn","straight lines"],"say":"Look up. No, higher. That's what I wanted to show you, and you brought me here."},
	{"id":"moon","title":"Moon Pool","place":"glasshouse","at":"date_2","tags":["music","Bach","jazz","silence before a note","strange calls","night buses","secrets","old records"],"say":"Everything glows in here. Even you, a bit. Don't let it go to your head."},
	{"id":"roof","title":"Halcyon Roof","place":"roof","at":Vector3(0,0,4),"tags":["good tailoring","espresso","old buildings","bridges","clean glass","cooking"],"say":"The whole city's down there and nobody knows we're up here."},
	{"id":"beach","title":"Coral Beach","place":"coast","at":Vector3(0,0,-2),"tags":["the sea","surfing","crabs","volleyball","low tide","limes","knots","mangoes","travel"],"say":"I left my shoes over there. You should, too. It's a rule."}]

## Small presents, bought when they are given. tags: what somebody must love.
const GIFTS := {
	"bouquet":{"title":"Bunch of flowers","price":40,"tags":["plants","art","colour","evening light"],"romantic":true},
	"chocolates":{"title":"Box of chocolates","price":30,"tags":["cooking","butter","feeding people","good cups"],"romantic":true},
	"record":{"title":"Old record","price":60,"tags":["music","old records","jazz","Bach","bass lines","slow songs","slow songs"]},
	"pencils":{"title":"Tin of pencils","price":35,"tags":["pencils","art","straight lines","notebooks","paper"]},
	"lemons":{"title":"Bag of limes","price":10,"tags":["limes","cooking","ramen","soup","noodles","mangoes"]},
	"shell":{"title":"Perfect seashell","price":15,"tags":["the sea","crabs","low tide","animals","surfing"]},
	"starmap":{"title":"Map of the stars","price":55,"tags":["comets","dark skies","science","travel","strange calls"]},
	"mug":{"title":"Handmade cup","price":25,"tags":["good cups","the first pot of the day","espresso","tea","rainy mornings"]},
	"ball":{"title":"Signed volleyball","price":45,"tags":["volleyball","sports","winning","football","sunrise runs"]},
	"novel":{"title":"Worn paperback","price":20,"tags":["stories","secrets","night buses","quiet windows"]},
	"seeds":{"title":"Packet of seeds","price":12,"tags":["plants","seedlings","tomatoes","worms"]},
	"tokens":{"title":"Bag of arcade tokens","price":25,"tags":["games","winning","bridges"]},
	"ribbon":{"title":"Silk ribbon","price":50,"tags":["fashion","good tailoring","colour","dancing"],"romantic":true},
	"rope":{"title":"Good rope","price":18,"tags":["knots","wind","cold water","riding","shortcuts"]}}

## Little things residents ask for. key: a counter in life.stats that has to grow by n.
const FAVOURS := [
	{"key":"g_fish","n":1,"ask":"I've got a craving for something fresh. Would you go fishing for me?","done":"Fresh from the water! You didn't have to look so proud. Yes, you did."},
	{"key":"photo","n":2,"ask":"I'd love two photos of the city, to hang on my wall. Would you take them?","done":"These are lovely. That one goes over my bed."},
	{"key":"g_dance","n":1,"ask":"Somebody has to show this city how to dance. Do one dance battle for me?","done":"I heard about it! Word gets round fast when somebody moves like that."},
	{"key":"g_trivia","n":1,"ask":"I bet you don't know the city as well as you think. Play the city quiz?","done":"So you do listen. I take it back."},
	{"key":"g_hunt","n":1,"ask":"There's a chest hidden somewhere again. Would you find it before somebody else does?","done":"You found it! What was in it? No, don't tell me. Tell me."},
	{"key":"g_race","n":1,"ask":"My legs won't do it today. Run a race and tell me how it felt?","done":"You're still out of breath. Beautiful. Exactly like that."},
	{"key":"g_fashion","n":1,"ask":"Be brave for me. Go on that catwalk once.","done":"I saw the pictures. You looked like you meant it."},
	{"key":"g_four","n":1,"ask":"Play somebody at four in a row. I want to know if my trick works.","done":"It's all in the middle column, isn't it? I knew it."},
	{"key":"tasks","n":2,"ask":"You've got things to do, I can see it on you. Finish two of today's tasks, then come and brag.","done":"Done already? You make the rest of us look bad."},
	{"key":"greet","n":1,"ask":"Would you say hello to {who} from me? We keep missing each other.","done":"You did it? What did they say? Never mind, I'll ask myself. Thank you."}]

## A date in moments. For every kind of person: what goes down best.
const OPENERS := [["You look wonderful.","warm"],["Race you to that corner!","lively"],["What are you thinking about?","curious"]]
const OPENED := {"best":["You always know what to say. Today, anyway.","Oh, you're good.","That's exactly what I hoped you'd say."],"fine":["Thank you. That's sweet.","Ha. All right.","We'll see about that."]}
const LISTEN := [["That's beautiful. Tell me more.",3],["I'd never have guessed.",2],["Funny. Let's look at the view.",1]]
const PARTING := {"great":["I don't want to go home yet. But if I don't, I'll have nothing to look forward to.","That was one of those evenings. You know the kind.","I'm going to be useless tomorrow. Worth it."],"good":["That was nice. Really nice. Let's do it again.","You're good company. Better than good."],"poor":["Well. It was an evening. Next time I choose.","I had half a good time. Bring the other half next time."]}

## Five hearts, so many of them full.
class Hearts extends Control:
	var full := 0
	func _init() -> void:
		custom_minimum_size = Vector2(5*32,30)
	func _draw() -> void:
		for i in 5:
			var shape := PackedVector2Array()
			for k in 25:
				var t := TAU*k/24.0
				shape.append(Vector2(16+i*32,14)+Vector2(16*pow(sin(t),3),-(13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t)))*.78)
			if i < full:
				draw_colored_polygon(shape.slice(0,24),Color("ff5d7e"))
			else:
				draw_polyline(shape,Color("6d7386"),2.0,true)

var game
var room_for := ""           ## whose page is open
var _date := {}              ## the date that is on: {"id","place","one","stage","points","guest"}
var _await := ""             ## the emote for two that must end first
var _turn := 0               ## a new number for every date, so that nothing old goes on


func _ready() -> void:
	game.games.over.connect(_played)
	game.together.finished.connect(_together_done)
	game.party.over.connect(_party_over)
	game.locals.talked.connect(func(id: String) -> void: greeted(id))


# ------------------------------------------------------------------- what is kept

static func clean(raw: Variant) -> Dictionary:
	var result := {"partner":"","since":0,"with":{}}
	if not raw is Dictionary:
		return result
	if raw.get("with") is Dictionary:
		for id: Variant in raw["with"]:
			if not id is String or Cast.find(id).is_empty() or not raw["with"][id] is Dictionary:
				continue
			var one := _blank()
			var old: Dictionary = raw["with"][id]
			for key: String in ["love","rival","dates","gift","date","flirt","flirts","fav","fav_from","fav_day"]:
				if typeof(old.get(key)) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(old[key])):
					one[key] = clampi(int(old[key]),-1 if key == "fav" else 0,MOST_LOVE if key in ["love","rival"] else 9_999_999)
			if one.fav >= FAVOURS.size():
				one.fav = -1
			for key: String in ["last","who"]:
				if old.get(key) is String:
					one[key] = String(old[key]).left(20)
			if one.who and Cast.find(one.who).is_empty():
				one.who = ""
				one.fav = -1
			result["with"][id] = one
	if raw.get("partner") is String and result["with"].has(raw.partner):
		result.partner = raw.partner
		if typeof(raw.get("since")) in [TYPE_INT,TYPE_FLOAT]:
			result.since = maxi(0,int(raw.since))
	return result

static func _blank() -> Dictionary:
	return {"love":0,"rival":0,"dates":0,"gift":0,"date":0,"flirt":0,"flirts":0,"last":"","fav":-1,"fav_from":0,"fav_day":0,"who":""}

func with(id: String) -> Dictionary:
	var all: Dictionary = game.profile.bonds["with"]
	if not all.has(id):
		all[id] = _blank()
	return all[id]

func partner() -> String:
	return game.profile.bonds.partner

func _love(id: String, by: int) -> void:
	var one := with(id)
	one.love = clampi(one.love+by,0,MOST_LOVE)
	changed.emit(id)

func _friend(id: String, by: int) -> void:
	var before: int = game.locals.level(id)
	game.profile.life.count("friend_"+id,by)
	if game.locals.level(id) != before or by:
		game.locals.friendship_changed.emit(id,game.locals.points(id),game.locals.level(id))

## What talk.gd and the residents need to know.
func world(id: String) -> Dictionary:
	var one := with(id)
	return {"love":one.love,"rival":one.rival,"dates":one.dates,"partner":partner() == id,"taken":partner() if partner() != id else "","favour":one.fav >= 0}

## What they are to each other, in two words.
func title(id: String) -> String:
	var one := with(id)
	if partner() == id:
		return "Your partner"
	if one.rival >= WAR:
		return "Rival"
	if one.love >= COUPLE:
		return "In love"
	if one.love >= 20:
		return "Something in the air"
	return Cast.TITLES[game.locals.level(id)]

## Nice words count, a little, three times a day.
func flirted(id: String) -> void:
	var one := with(id)
	if one.flirt != Mind.day():
		one.flirt = Mind.day()
		one.flirts = 0
	if one.flirts < 3 and not ALONE.has(id):
		one.flirts += 1
		_love(id,1)


# ------------------------------------------------------------------ yes or no

## Why there will be no date with them now; "" when they say yes.
func no_date(id: String) -> String:
	var one := with(id)
	var name: String = Cast.find(id).name
	var mind: Mind = _mind(id)
	if game.net.connected or game.profile.life.paused:
		return "Dates are part of solo play."
	if ALONE.has(id):
		return ALONE[id]
	if partner() and partner() != id:
		return "Aren't you with %s? I like you, but not like that. Not while you're with somebody."%Cast.find(partner()).name
	if one.rival >= WAR:
		return "A date? We can't even share a pavement. Make peace with me first."
	if game.locals.level(id) < 1:
		return "I hardly know you. Talk to me a few more times, then ask again."
	if one.date == Mind.day():
		return "Twice in one day? I need something to look forward to. Tomorrow."
	if mind and mind.needs.rest > .9:
		return "I'd fall asleep on your shoulder. Ask me when I've had a rest."
	return ""

func no_couple(id: String) -> String:
	var one := with(id)
	if ALONE.has(id):
		return ALONE[id]
	if partner() == id:
		return "We already are. Did you forget? I'm teasing."
	if partner():
		return "You're with %s. Be honest with them first."%Cast.find(partner()).name
	if one.dates < 2 or one.love < COUPLE:
		return "Ask me that after a few more evenings. I like where this is going, though."
	return ""

func become(id: String) -> void:
	game.profile.bonds.partner = id
	game.profile.bonds.since = Mind.day()
	_love(id,10)
	game.profile.life.done["partner_"+id] = true
	game.audio.play("confirm")
	game._save()

## Friends afterwards; it takes a while until it could be more again.
func part() -> void:
	var id := partner()
	if not id:
		return
	game.profile.bonds.partner = ""
	with(id).love = mini(with(id).love,15)
	changed.emit(id)
	game._save()

func _mind(id: String) -> Mind:
	var one: Node3D = game.games.resident(id)
	return one.mind if one else null


# ----------------------------------------------------------------- games, favours

func _played(kind: String, id: String, result: Dictionary) -> void:
	if not id or not result.done or Cast.find(id).is_empty():
		return
	game.locals.shared(id)
	var one := with(id)
	var fierce: bool = game.games.KINDS[kind].get("sport",false)
	if result.won == true:
		one.rival = clampi(one.rival+(5 if fierce else 2),0,MOST_LOVE)
	elif result.won == false:
		one.rival = clampi(one.rival+1,0,MOST_LOVE)
	else: # a draw makes friends
		one.rival = maxi(0,one.rival-3)
	changed.emit(id)

func insulted(id: String) -> void:
	with(id).rival = mini(with(id).rival+8,MOST_LOVE)
	_love(id,-4)

func make_peace(id: String) -> void:
	with(id).rival = maxi(0,with(id).rival-25)
	changed.emit(id)

## Somebody was talked to: favours of the kind "say hello to" count it.
func greeted(id: String) -> void:
	game.profile.life.count("greet_"+id)

func _key(one: Dictionary) -> String:
	var favour: Dictionary = FAVOURS[one.fav]
	return "greet_"+one.who if favour.key == "greet" else favour.key

## {"words","at","n"} of the favour they asked for, {} without one.
func favour(id: String) -> Dictionary:
	var one := with(id)
	if one.fav < 0:
		return {}
	var row: Dictionary = FAVOURS[one.fav]
	return {"words":String(row.ask).replace("{who}",name_of(one.who)),"done":row.done,"at":clampi(int(game.profile.life.stats.get(_key(one),0))-one.fav_from,0,row.n),"n":row.n}

static func name_of(id: String) -> String:
	return Cast.find(id).get("name","")

func favours() -> Array:
	return game.profile.bonds["with"].keys().filter(func(id): return with(id).fav >= 0)

## Something new they would like done, or why not.
func ask_favour(id: String) -> String:
	var one := with(id)
	if one.fav >= 0:
		return ""
	if one.fav_day == Mind.day():
		return "You've done enough for one day. Come back tomorrow, I'll think of something."
	if favours().size() >= FAVOURS_AT_ONCE:
		return "You're already running around for three people. Finish that first."
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(id)+Mind.day()
	one.fav = dice.randi()%FAVOURS.size()
	one.who = ""
	if FAVOURS[one.fav].key == "greet":
		var others: Array = Mind.NATURE.keys().filter(func(other): return other != id)
		one.who = others[dice.randi()%others.size()]
	one.fav_from = int(game.profile.life.stats.get(_key(one),0))
	changed.emit(id)
	game._save()
	return ""

## Done? Then thanks, Credits and friendship. The words, or "" when it is not done yet.
func finish_favour(id: String) -> String:
	var now := favour(id)
	if now.is_empty() or now.at < now.n:
		return ""
	var one := with(id)
	one.fav = -1
	one.who = ""
	one.fav_day = Mind.day()
	game.profile.life.reward(35,20)
	game.profile.life.count("favours")
	_friend(id,2)
	_love(id,2)
	game._save()
	return now.done

func drop_favour(id: String) -> void:
	with(id).fav = -1
	with(id).who = ""
	with(id).fav_day = Mind.day()
	game._save()


# -------------------------------------------------------------------------- gifts

func no_gift(id: String) -> String:
	if game.net.connected or game.profile.life.paused:
		return "Gifts to residents are part of solo play."
	return "You already gave me something today. Let me enjoy that first." if with(id).gift == Mind.day() else ""

## {"say","how"}: loved, liked, again or refused.
func give(id: String, gift: String) -> Dictionary:
	var item: Dictionary = GIFTS[gift]
	var life = game.profile.life
	if no_gift(id):
		return {"say":no_gift(id),"how":"refused"}
	if life.credits < item.price:
		return {"say":"You need %d more Credits"%(item.price-life.credits),"how":"poor"}
	life.credits -= item.price
	life.count("gifts")
	life.changed.emit()
	var one := with(id)
	var again: bool = one.last == gift
	one.gift = Mind.day()
	one.last = gift
	var nature: Dictionary = Mind.NATURE[id]
	var how := "again" if again else ("loved" if nature.loves.any(func(love): return love in item.tags) else "liked")
	_friend(id,{"loved":3,"liked":1,"again":1}[how])
	if not ALONE.has(id):
		_love(id,{"loved":5,"liked":2,"again":1}[how]+(2 if item.get("romantic",false) and one.love >= 10 else 0))
	one.rival = maxi(0,one.rival-10)
	var mind := _mind(id)
	if mind:
		mind.mood = minf(1.0,mind.mood+.25)
	game._save()
	var what := String(item.title).to_lower()
	var love := ""
	for thing: String in nature.loves:
		if thing in item.tags:
			love = thing
	return {"how":how,"say":{"loved":["You remembered! There's nothing I love more than %s. Thank you."%love,"For me? You know me. %s, I could cry. I won't. Maybe a bit."%(love.left(1).to_upper()+love.substr(1))],"liked":["Oh! That's kind of you. Nobody's given me a %s before."%what.trim_prefix("bag of ").trim_prefix("bunch of "),"Thank you. You didn't have to. I'm glad you did."],"again":["Another one! Now I've got a pair. Thank you."]}[how].pick_random()}


# -------------------------------------------------------------------------- dates

## Three places they would like, the best one first.
func places(id: String) -> Array:
	var loves: Array = Mind.NATURE[id].loves
	var all := PLACES.duplicate()
	all.sort_custom(func(a,b): return _fits(a,loves,id) > _fits(b,loves,id))
	return all.slice(0,3)

static func _fits(spot: Dictionary, loves: Array, id: String) -> float:
	return loves.filter(func(love): return love in spot.tags).size()+absi(hash(id+spot.id)%100)/250.0

func on_date() -> bool:
	return not _date.is_empty()

func go(id: String, spot: String) -> void:
	if no_date(id) or on_date():
		return
	var place: Dictionary = PLACES.filter(func(one): return one.id == spot)[0]
	_turn += 1
	var turn := _turn
	with(id).date = Mind.day()
	game._play()
	if game.district != place.place:
		game._ride(place.place)
		for i in 1200:
			await get_tree().process_frame
			if game.district == place.place and not game.cover.busy:
				break
	var crowd = game.locals.residents
	for i in 900:
		if not is_instance_valid(crowd) or crowd.is_physics_processing():
			break
		await get_tree().process_frame
	if turn != _turn or game.district != place.place or not is_instance_valid(crowd) or game.screen != "game":
		with(id).date = 0
		return
	var at: Vector3 = place.at if place.at is Vector3 else game.room.ANCHORS[place.at]
	var one: Node3D = crowd.bring(id,at)
	if one == null:
		with(id).date = 0
		game.sheet.flash("There is no room there right now")
		return
	var side: Vector3 = crowd.beside(one,1.25)
	game.player.global_position = Vector3(side.x,game.player.global_position.y,side.z)
	game.player.velocity = Vector3.ZERO
	_date = {"id":id,"place":place,"one":one,"stage":"open","points":0,"turn":turn}
	if _fits(place,Mind.NATURE[id].loves,id) >= 1.0:
		_date.points += 2
	one.follows = 0.0
	one.mind.needs.rest = minf(one.mind.needs.rest,.6)
	_look_at_two()
	_say(place.say,OPENERS.map(func(row): return [row[0],_opened.bind(row[1])]))

func _look_at_two() -> void:
	var one: Node3D = _date.one
	one.busy = true
	one.set_near(false)
	var me: Vector3 = game.player.global_position
	var them := one.global_position
	them.y = 0
	var way := me-them
	way.y = 0
	way = way.normalized() if way.length() > .05 else Vector3.BACK
	game.player.facing = atan2(way.x,way.z)
	game.avatar.position = Vector3.ZERO
	game.locals._frame((me*Vector3(1,0,1)+them)*.5+Vector3.UP*1.04,way.cross(Vector3.UP).normalized(),[0.0,PI,.45,-.45,PI-.45,PI+.45],2.9,.3)

## Their words, and what the player can answer: [[words, what happens], ...].
func _say(line: String, answers: Array) -> void:
	var one: Node3D = _date.one
	game._pause("date")
	_look_at_two()
	var sheet = game.sheet
	sheet.open("",true)
	sheet.column.custom_minimum_size.x = 780
	var top = sheet.row()
	var who := Kit.text(top,"%s   ·   %s"%[one.person.name,_date.place.title],22,LIME)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _date.stage == "end":
		var row_of := Hearts.new()
		row_of.full = _date.hearts
		top.add_child(row_of)
	var words: Label = sheet.label(line,21)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(780,58)
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	one.voice(line)
	var row = sheet.row()
	for answer: Array in answers:
		var button: Button = sheet.button(row,answer[0],answer[1],answers.size() == 1)
		button.add_theme_font_size_override("font_size",17)
	if _date.stage != "end":
		var last = sheet.row()
		sheet.button(last,"I have to go",func() -> void: leave())

func _opened(way: String) -> void:
	var nature: Dictionary = Mind.NATURE[_date.id]
	var best := "warm"
	for kind: String in ["lively","curious"]:
		if nature[kind] > nature[best]:
			best = kind
	_date.points += 3 if way == best else 1
	_date.one.avatar.react("laugh" if way == "lively" else "smile")
	_date.stage = "quiz"
	# Who has listened knows this.
	var right: String = nature.loves[randi()%nature.loves.size()]
	var wrong := []
	for other: String in Mind.NATURE:
		for love: String in Mind.NATURE[other].loves:
			if love not in nature.loves and love not in wrong and other != _date.id:
				wrong.append(love)
	wrong.shuffle()
	var choices := [[right.left(1).to_upper()+right.substr(1),_guessed.bind(true)],[wrong[0].left(1).to_upper()+wrong[0].substr(1),_guessed.bind(false)],[wrong[1].left(1).to_upper()+wrong[1].substr(1),_guessed.bind(false)]]
	choices.shuffle()
	_say(OPENED["best" if way == best else "fine"].pick_random()+" Now tell me. Do you remember what I love?",choices)

func _guessed(right: bool) -> void:
	_date.points += 3 if right else 0
	_date.one.avatar.react("surprise" if right else "shake")
	_date.stage = "move"
	var line: String = "You really do listen. " if right else "No! But I like that you tried. "
	_say(line+"And now? We can't just stand here.",[["Raise a glass",_move.bind("toast")],["Ask for a dance",_move.bind("dance_turn")],["Give a flower",_move.bind("offer_flower")]])

func _move(kind: String) -> void:
	var nature: Dictionary = Mind.NATURE[_date.id]
	var best: String = "dance_turn" if nature.lively >= .6 else ("offer_flower" if nature.warm >= .75 else "toast")
	_date.points += 3 if kind == best else 2
	_date.stage = "talk"
	_two(kind,7.5,_after_move)

## An emote for two, and what comes after it.
func _two(kind: String, seconds: float, then: Callable) -> void:
	var turn := _turn
	var one: Node3D = _date.one
	one.busy = false
	_await = kind
	game.sheet.clear()
	game.screen = "game"
	if not game.together.begin_solo(kind,one):
		_await = ""
		then.call()
		return
	_date["then"] = then
	await get_tree().create_timer(seconds).timeout
	if turn == _turn and _await == kind and game.together.holds():
		game.together.stop()

func _together_done(kind: String, id: String) -> void:
	if not on_date() or _await == "" or id != _date.id or kind != _await:
		return
	_await = ""
	var then: Callable = _date.then
	_date.erase("then")
	(func() -> void:
		if on_date():
			then.call()).call_deferred()

func _after_move() -> void:
	var life := Lore.of(_date.id)
	var love: int = with(_date.id).love
	var key: String = "secret" if love >= COUPLE else ("fear" if love >= 25 else ["dream","child","proud"][with(_date.id).dates%3])
	_date.stage = "listen"
	_date.one.mind.told[key] = true
	_say(Phrases.INTRO[key][0]+" "+life[key],LISTEN.map(func(row): return [row[0],_listened.bind(row[1])]))

func _listened(points: int) -> void:
	_date.points += points
	var hearts := clampi(roundi(_date.points/14.0*5.0),1,5)
	var id: String = _date.id
	_date.stage = "end"
	_date["hearts"] = hearts
	with(id).dates += 1
	_love(id,4+hearts*3)
	_friend(id,1+int(hearts >= 4))
	with(id).rival = maxi(0,with(id).rival-10)
	game.profile.life.reward(0,25)
	game.profile.life.count("dates")
	game._save()
	date_over.emit(id,hearts)
	if hearts >= 4:
		_two("hug",6.0,_goodbye)
	else:
		_goodbye()

func _goodbye() -> void:
	var hearts: int = _date.hearts
	var line: String = PARTING["great" if hearts >= 4 else ("good" if hearts >= 3 else "poor")].pick_random()
	_say(line,[["Stay together a while",_stroll],["Say goodbye",func() -> void: leave(true)]])

## Arm in arm through the place, for as long as the player likes.
func _stroll() -> void:
	var one: Node3D = _date.one
	leave(true)
	one.follows = 180.0
	if is_instance_valid(one) and not game.together.begin_solo("walk_arm",one):
		game.sheet.flash("%s stays with you for a while"%one.person.name)

## Over, finished or not. Nothing is lost by leaving early, except the evening.
func leave(done := false) -> void:
	if not on_date():
		return
	var one: Node3D = _date.one
	var stage: String = _date.stage
	_turn += 1
	_date = {}
	_await = ""
	if is_instance_valid(one):
		one.busy = false
		one.left = maxf(one.left,20.0)
		if not done and stage != "end":
			one.say("Oh. All right. Another time, then.")
	if game.together.holds():
		game.together.stop()
	if game.screen == "date":
		game._play()

func _process(_delta: float) -> void:
	# The back button, travel or anything else that closed the panel ends the evening.
	if on_date() and _await == "" and (game.screen != "date" or not is_instance_valid(_date.one)):
		leave()
	elif on_date() and _await and not game.together.holds() and game.screen not in ["game","together"]:
		leave()


# -------------------------------------------------------------------------- pages

func _open(id: String, head: String) -> VBoxContainer:
	room_for = id
	game._pause("bonds")
	game.sheet.open(head)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(560,430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	game.sheet.column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8)
	scroll.add_child(list)
	return list

func _button(list: Control, words: String, line: String, call: Callable, open := true) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0,68)
	button.disabled = not open
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.add_theme_stylebox_override("normal",Kit.box(Color("272c3d"),16,10))
	button.add_theme_stylebox_override("hover",Kit.box(Color("3a4158"),16,10))
	button.add_theme_stylebox_override("pressed",Kit.box(Color("454c60"),16,10))
	button.add_theme_stylebox_override("disabled",Kit.box(Color("1b1f2c"),16,10))
	button.set_meta("words",words)
	button.pressed.connect(call)
	list.add_child(button)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 16
	column.offset_right = -16
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",0)
	button.add_child(column)
	for row: Array in [[words,19,Kit.IVORY if open else SOFT],[line,16,SOFT]]:
		if row[0]:
			var label := Kit.text(column,row[0],row[1],row[2])
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.clip_text = true
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return button

func hearts(id: String) -> String:
	return "Love %d of 5"%clampi(ceili(with(id).love/20.0),0,5)

## Everything one can do with somebody who stands there.
func open_with(id: String) -> void:
	var one := with(id)
	var name := name_of(id)
	var list := _open(id,"%s   ·   %s"%[name,title(id)])
	var refused := no_date(id)
	_button(list,"Ask on a date","%s   %s"%[hearts(id),"Three places they would like" if not refused else "They may say no"],func() -> void: open_date(id))
	_button(list,"Challenge","Sparring, dancing, racing, arm wrestling and more"+("   ·   rivalry %d"%one.rival if one.rival > 9 else ""),func() -> void: open_challenge(id))
	_button(list,"Give a present","Something small from your bag   ·   %d Credits left"%game.profile.life.credits,func() -> void: open_gifts(id))
	var now := favour(id)
	_button(list,"Ask what they need" if now.is_empty() else ("Tell them it is done" if now.at >= now.n else "The favour   ·   %d of %d"%[now.at,now.n]),"Favours pay in friendship and Credits" if now.is_empty() else now.words,func() -> void: open_favour(id))
	_button(list,"Hug, hold hands, dance, take a photo","Emotes for two" if game.locals.level(id) >= 1 else "Get to know each other first",func() -> void: game.company.open_resident(id),game.locals.level(id) >= 1)
	if game.locals.level(id) >= 1 and not game.home:
		_button(list,"Invite home","They come along when you go home",func() -> void:
			game.locals.invited = id
			game._play()
			game.sheet.flash(name+" comes along when you go home"))
	if one.love >= COUPLE and partner() != id and not ALONE.has(id):
		_button(list,"Ask to be a couple",hearts(id),func() -> void: _answer(id,no_couple(id),"couple"))
	if partner() == id:
		_button(list,"Part ways","You stay friends",func() -> void: _part_page(id))
	game.sheet.button(game.sheet.column,"Back",game._play)

## Their answer in their own words, with one way on.
func _answer(id: String, no: String, what := "") -> void:
	var yes := no == ""
	game._pause("bonds")
	game.sheet.open(name_of(id))
	var line := no
	if yes and what == "couple":
		become(id)
		line = "Yes. Of course, yes. I've been waiting for you to ask, and I'd have asked you on Friday."
	var words: Label = game.sheet.label(line,21)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = 520
	var one: Node3D = game.games.resident(id)
	if one:
		one.voice(line)
		one.avatar.react("smile" if yes else "shake")
	game.sheet.button(game.sheet.column,"All right",game._play,true)

func _part_page(id: String) -> void:
	game._pause("bonds")
	game.sheet.open("Part ways with %s?"%name_of(id))
	game.sheet.label("You stay friends. Your evenings together are not forgotten.",18,SOFT)
	var row = game.sheet.row()
	game.sheet.button(row,"No, stay",func() -> void: open_with(id),true)
	game.sheet.button(row,"Part ways",func() -> void:
		part()
		_answer(id,"I thought so. I'm sad, and I'm not angry. Give me a few days, then come by for a coffee."))

func open_date(id: String) -> void:
	var no := no_date(id)
	if no:
		_answer(id,no)
		return
	var list := _open(id,"An evening with %s"%name_of(id))
	for spot: Dictionary in places(id):
		_button(list,spot.title,{"park":"Alderwater Park","fair":"Merrylight Quay","village":"Tannfell","glasshouse":"Moonfern House","roof":"Up on the roof","coast":"Coastline"}[spot.place],func() -> void: go(id,spot.id))
	game.sheet.button(game.sheet.column,"Back",open_with.bind(id))

func open_challenge(id: String) -> void:
	var list := _open(id,"Challenge %s"%name_of(id))
	for kind: String in game.games.KINDS:
		var item: Dictionary = game.games.KINDS[kind]
		if not item["with"]:
			continue
		var no: String = game.games.why_not(kind,id)
		_button(list,item.title,no if no else item.line,func() -> void: game.games.start(kind,id),no == "")
	if with(id).rival > 9:
		_button(list,"Make peace","Shake hands on it",func() -> void:
			make_peace(id)
			_answer(id,"Peace. Until the next match, then it's war again."))
	game.sheet.button(game.sheet.column,"Back",open_with.bind(id))

func open_gifts(id: String) -> void:
	var no := no_gift(id)
	if no:
		_answer(id,no)
		return
	var list := _open(id,"Something for %s   ·   %d Credits"%[name_of(id),game.profile.life.credits])
	var known: Array = Mind.NATURE[id].loves.filter(func(love): return game.locals.level(id) >= 1)
	if known:
		var note := Kit.text(list,"You know they love %s."%known[0],17,LIME)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for gift: String in GIFTS:
		var item: Dictionary = GIFTS[gift]
		_button(list,item.title,"%d Credits"%item.price,func() -> void: _hand_over(id,gift),game.profile.life.credits >= item.price)
	game.sheet.button(game.sheet.column,"Back",open_with.bind(id))

func _hand_over(id: String, gift: String) -> void:
	var result := give(id,gift)
	if result.how == "poor":
		game.sheet.flash(result.say)
		return
	var one: Node3D = game.games.resident(id)
	game.audio.play("confirm")
	_answer(id,result.say)
	if one:
		one.avatar.react({"loved":"surprise","liked":"smile","again":"laugh"}.get(result.how,"nod"))

func open_favour(id: String) -> void:
	var thanks := finish_favour(id)
	if thanks:
		_answer(id,thanks+"\n+35 Credits   +20 XP")
		return
	var no := ask_favour(id)
	if no:
		_answer(id,no)
		return
	var now := favour(id)
	game._pause("bonds")
	game.sheet.open("A favour for %s"%name_of(id))
	var words: Label = game.sheet.label(now.words,20)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = 520
	game.sheet.label("%d of %d   ·   come back when it is done"%[now.at,now.n],17,SOFT)
	var row = game.sheet.row()
	game.sheet.button(row,"I'll do it",game._play,true)
	game.sheet.button(row,"Not this one",func() -> void:
		drop_favour(id)
		game._play())

# ------------------------------------------------------------------------ parties

var _list_of: Array = []     ## who is ticked on the invitation
var _mood := "party"

## Who may come home: everybody who is more than a stranger, the dearest first.
func guests_known() -> Array:
	var known: Array = Mind.NATURE.keys().filter(func(id): return game.locals.level(id) >= 1)
	known.sort_custom(func(a,b): return with(a).love+game.locals.points(a) > with(b).love+game.locals.points(b))
	return known

func open_invites() -> void:
	var most: int = game.party.MOST
	var known := guests_known()
	_list_of = _list_of.filter(func(id): return id in known)
	var list := _open("","Who shall come?   ·   %d of %d"%[_list_of.size(),most])
	if known.is_empty():
		var empty := Kit.text(list,"You need a few friends first. Talk to people in the city until they know your face.",18,SOFT)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size.x = 530
	for id: String in known:
		var coming := id in _list_of
		_button(list,("Invited   ·   " if coming else "")+name_of(id),title(id),func() -> void:
			if coming:
				_list_of.erase(id)
			elif _list_of.size() < most:
				_list_of.append(id)
			else:
				game.sheet.flash("%d guests at most"%most)
			open_invites())
	var row = game.sheet.row()
	for mood: Array in [["party","Party"],["cosy","Cosy"]]:
		game.sheet.button(row,mood[1],func() -> void:
			_mood = mood[0]
			open_invites(),_mood == mood[0])
	var last = game.sheet.row()
	game.sheet.button(last,"Back",game.party.page)
	if _list_of:
		game.sheet.button(last,"Open the door",_let_them_in,true)

func _let_them_in() -> void:
	var wishes := {"light":_mood,"tune":"club"} if _mood == "party" else {"light":_mood}
	var no: String = game.party.begin(_list_of,wishes)
	if no:
		game.sheet.flash(no)
		return
	game._play()
	game.sheet.flash("They are on their way")

## A good evening brings everybody closer.
func _party_over(score: int, entries: Array) -> void:
	# As with the pay: three evenings a day count.
	if int(game.profile.life.stats.get("party_"+Time.get_date_string_from_system(),0)) not in range(1,4):
		return
	for entry: Dictionary in entries:
		var id := String(entry.who).to_lower()
		if not Cast.find(id).is_empty():
			_friend(id,2 if score >= 60 else 1)
			if partner() == id:
				_love(id,3)

## Everybody the player knows: a page of the journal (play.gd).
func people_page(list: Control) -> void:
	var known: Array = Mind.NATURE.keys().filter(func(id): return game.locals.points(id) > 0 or game.profile.bonds["with"].get(id,{}).get("love",0) > 0)
	known.sort_custom(func(a,b): return game.locals.points(a)+with(a).love+int(partner() == a)*500 > game.locals.points(b)+with(b).love+int(partner() == b)*500)
	if known.is_empty():
		var empty := Kit.text(list,"Nobody yet. Walk up to somebody and say hello.",18,SOFT)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	for id: String in known:
		var now := favour(id)
		var line := "%s   ·   %s"%[title(id),hearts(id)]
		if with(id).rival > 9:
			line += "   ·   rivalry %d"%with(id).rival
		if now:
			line = "Favour %d of %d: %s"%[now.at,now.n,now.words]
		_button(list,name_of(id),line,func() -> void: person_page(id))

func person_page(id: String) -> void:
	var person := Cast.find(id)
	var list := _open(id,"%s   ·   %s"%[person.name,title(id)])
	var kept: Dictionary = Mind.new().peek(id)
	var lines := ["%s"%person.job,"Friendship %d   ·   %s   ·   rivalry %d   ·   %d dates"%[game.locals.points(id),hearts(id),with(id).rival,with(id).dates]]
	if partner() == id:
		lines.append("A couple for %d days"%maxi(1,Mind.day()-game.profile.bonds.since))
	if game.locals.level(id) >= 1:
		lines.append("Loves %s"%", ".join(Mind.NATURE[id].loves.slice(0,1+game.locals.level(id))))
	if game.locals.level(id) >= 2:
		lines.append("Cannot stand %s"%Mind.NATURE[id].hates[0])
	for key: String in kept.told:
		if Phrases.INTRO.has(key) and lines.size() < 12:
			lines.append("\u201c%s\u201d"%Lore.of(id)[key])
	if kept.name:
		lines.append("Knows you as %s"%kept.name)
	for line: String in lines:
		var label := Kit.text(list,line,17,Kit.IVORY)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 530
	game.sheet.button(game.sheet.column,"Back",func() -> void:
		game.play.tab = "People"
		game.command("quests"))
