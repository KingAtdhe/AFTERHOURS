extends RefCounted
## Words for the residents. answer() reads whatever the player typed: it looks for what
## is meant, keeps what it learns, and answers out of the resident's own needs, mood,
## opinions, memories and life story (lore.gd). It asks back, remembers the answers and
## comes back to them on another day. exchange() lets residents talk to each other,
## hints() suggests what the player could say next. It is a set of rules on the device,
## no online service: it can misunderstand, and says so.
const Cast := preload("res://world/resident_cast.gd")
const Mind := preload("res://world/mind.gd")
const Lore := preload("res://world/lore.gd")
const Say := preload("res://world/phrases.gd")
const LONGEST := 320

## Where the hangouts are, in words.
const PLACES := {"cafe":"at Café Sol","terrace":"on the café terrace","plaza":"on the plaza","club":"at After Dark","luma":"in front of Luma","pier":"on the pier","bench":"on a bench","walk":"on the promenade","surf":"by the surf","sand":"on the sand","lounger":"on a lounger","fire":"by the fire","bar":"at the bar","sofa":"on the sofas","net":"at the volleyball net","garden":"in the garden","view":"at the railing with the view","pool":"by the pool"}
const DISTRICT := {"downtown":"downtown","coast":"at the beach","roof":"up on Halcyon Roof","village":"up in Tannfell","fair":"at the funfair","park":"in the park","glasshouse":"in the Moonfern House"}
const STOP := ["the","a","an","and","or","but","to","of","in","on","at","is","are","am","be","it","that","this","i","you","me","my","your","we","he","she","they","do","does","did","have","has","had","was","were","will","would","can","could","so","just","very","really","with","for","not","no","yes","what","who","how","why","when","where","about","there","here","some","any","like","love","hate","think","know","want","get","got","go","going","tell","say","said","one","thing","things","something","anything","much","many","more","too","also","well","oh","ok","okay","dont","im","its","ive","been","from","up","out","if","then","than","now","today"]

## Subjects anybody can say something about.
const SUBJECTS := {
	"music":[["music","song","songs","band","guitar","piano","singing","sing"],["Music is the only thing here that never closes.","I judge a day by the song stuck in my head. Today's isn't bad.","A city without music is just parking."]],
	"food":[["food","eat","hungry","dinner","lunch","breakfast","pizza","noodles","cake","cook","cooking","soup"],["I think better after eating. Most people do, they just don't admit it.","Never trust a plan made on an empty stomach.","Somebody within a hundred metres is frying onions. I can feel it."]],
	"love":[["dating","date","crush","romance","boyfriend","girlfriend","relationship","marry","married"],["Love? Start with somebody who listens to the end of your sentence.","I've seen people fall in love over a shared umbrella. Terrible umbrella.","I like watching other people be brave about it."]],
	"sleep":[["sleep","tired","insomnia","dream","dreams","bed"],["Sleep is free and still nobody takes enough of it.","I dreamt the trams could talk. They mostly complained."]],
	"work":[["work","job","boss","school","study","exam","exams","office"],["Work's fine as long as it knows when to go home.","Do it well, then stop. The second half is the hard one."]],
	"animals":[["cat","cats","dog","dogs","pet","pets","bird","birds","animal","animals"],["Animals are good judges. They never ask what you do for a living.","I'd trust a cat with my keys. Not with my lunch."]],
	"weather":[["weather","rain","sun","sunny","snow","cold","hot","wind"],["The weather does what it likes. I respect that.","Give me ten minutes of good light over a week of sunshine."]],
	"games":[["game","games","gaming","arcade","play"],["Losing on purpose is an art. I'm not an artist.","Everybody plays something. Some just call it a career."]],
	"money":[["money","rich","poor","credits","cash","expensive"],["Money comes and goes. Mostly it goes, and it never waves.","The best things here cost nothing. The second best are at Luma."]],
	"fashion":[["clothes","outfit","fashion","dress","shoes","style","jacket"],["Wear it like you meant it. That's the whole trick.","Good shoes first. The rest is opinion."]],
	"future":[["future","tomorrow","plan","plans","someday","dreaming"],["I make small plans. The big ones scare each other.","Ask me again next year. I'll have a better coat and the same answer."]],
	"city":[["city","town","place","neighbourhood","neighborhood"],["This city's like a good friend. Loud, late, and there when it counts.","Walk without a map once. That's when the city talks back."]]}
const QUESTION := ["what","who","whose","how","why","when","where","which","do","does","did","are","is","can","could","would","will","have","has","should","shall"]
const FEELS := {"sad":["sad","down","depressed","unhappy","crying","heartbroken","miserable","empty","hurt","awful","terrible","horrible","disappointed","bad"],"tired":["tired","exhausted","sleepy","drained"],"stressed":["stressed","overwhelmed","burnt","pressure"],"lonely":["lonely","alone"],"sick":["sick","ill","unwell"],"angry":["angry","mad","furious","annoyed","frustrated"],"worried":["worried","anxious","scared","nervous","afraid"],"bored":["bored"],"happy":["happy","great","amazing","excited","good","fine","glad","proud","relaxed","better","wonderful","fantastic","okay","ok","well"]}
const DANGER := ["kill myself","killing myself","suicide","suicidal","want to die","wish i was dead","wish i were dead","end my life","ending my life","take my life","hurt myself","hurting myself","cut myself","cutting myself","harm myself","self harm","dont want to live","not want to live","dont want to be alive","no reason to live","better off dead","better off without me","end it all"]
const THREAT := ["hits me","beats me","hit me","touches me","abuses me","abused me","abusing me","raped","forces me","threatens me","threatened me"]

# ------------------------------------------------------------------ reading words
static func _words(text: String) -> PackedStringArray:
	var plain := ""
	for letter in text.to_lower().replace("’","'").replace("'",""):
		plain += letter if letter.to_lower() != letter.to_upper() or letter.is_valid_int() else " "
	return plain.split(" ",false)

## The same sentence written out: "wanna", "u" and "I am" all become one form.
static func _plain(text: String) -> String:
	var result: Array[String] = []
	var before := ""
	for word: String in _words(text):
		var long: String = word if word == "ill" and before in ["im","am","feel","feeling","so","very","really"] else Say.SHORT.get(word,word)
		result.append(long)
		before = word
	return (" "+" ".join(result)+" ").replace(" i am "," im ").replace(" you are "," youre ").replace(" do not "," dont ").replace(" can not "," cannot ").strip_edges()

static var _known := {} # first letter -> words the rules listen for

static func _vocabulary() -> Dictionary:
	if _known.is_empty():
		var all := ["remember","thinking","follow","dance","dancing","together","sorry","thanks","please","people","because","tomorrow","friends","beautiful","riddle","gossip","joke","story","secret","another","really","morning","evening","goodbye","hello","where","would","could","should","about","there","their","going","doing","never","always","something","anything","nothing","someone","everyone","myself","yourself","today","weather","again","think","thing","things","great","small","right","still","place","world","house","horse","water","money","heart","happy","tired","lonely","bored","angry","favourite"]
		for groups: Dictionary in [Say.FACTS,FEELS]:
			for list: Array in groups.values():
				all += list
		for groups: Dictionary in [SUBJECTS,Say.SUBJECTS]:
			for row: Array in groups.values():
				all += row[0]
		for row: Array in Say.GUIDE:
			all += row[0]
		all.append(Say.COMMON)
		for phrase: String in all:
			for word in phrase.split(" ",false):
				if word.length() > 3:
					_known.get_or_add(word[0],{})[word] = true
	return _known

## A slip of the finger does not keep them from understanding: one letter may be wrong.
static func _mend(line: String) -> String:
	var result: Array[String] = []
	for word in line.split(" ",false):
		var near: Dictionary = _vocabulary().get(word[0],{})
		if word.length() > 3 and not near.has(word) and Cast.find(word).is_empty():
			for other: String in near:
				if other.length() > 4 and other.length() >= word.length()-1 and _one_off(word,other):
					word = other
					break
		result.append(word)
	return " ".join(result)

static func _one_off(a: String, b: String) -> bool:
	if absi(a.length()-b.length()) > 1 or a == b:
		return false
	# An ending is grammar, not a slip.
	if a.begins_with(b) or b.begins_with(a):
		return false
	var i := 0
	while i < mini(a.length(),b.length()) and a[i] == b[i]:
		i += 1
	if a.length() == b.length():
		return a.substr(i+1) == b.substr(i+1) or (i+1 < a.length() and a[i] == b[i+1] and a[i+1] == b[i] and a.substr(i+2) == b.substr(i+2))
	return a.substr(i+1) == b.substr(i) if a.length() > b.length() else a.substr(i) == b.substr(i+1)

static func _any(words: PackedStringArray, list: Array) -> bool:
	for word: String in list:
		if word in words:
			return true
	return false

static func _has(line: String, phrases: Array) -> bool:
	for phrase: String in phrases:
		if (" "+line+" ").contains(" "+phrase+" "):
			return true
	return false

## The words after a phrase, up to a joining word: "i like old films and" -> "old films".
static func _after(line: String, phrases: Array, most := 4) -> String:
	for phrase: String in phrases:
		var at := (" "+line+" ").find(" "+phrase+" ")
		if at < 0:
			continue
		var rest := (" "+line+" ").substr(at+phrase.length()+2).split(" ",false)
		var kept: Array[String] = []
		for word: String in rest:
			if word in ["and","but","because","so","when","if","or","too","very","much","haha","please","though","today","yesterday","now","a lot","as","that","which","who"] and not (kept.is_empty() and word in ["that","so","very"]) or kept.size() >= most:
				break
			kept.append(word)
		while kept and kept[0] in ["to","the","a","an","really","it","that","this","my","some","so","very"]:
			kept.pop_front()
		while kept and kept[-1] in ["to","the","a","an","of","in","on","at","with","for","my","your","is"]:
			kept.pop_back()
		if kept:
			return " ".join(kept)
	return ""

static func _cap(text: String) -> String:
	return text.left(1).to_upper()+text.substr(1)

static func _fill(line: String, x: String) -> String:
	return _cap(line.replace(". {x}",". "+_cap(x)).replace("! {x}","! "+_cap(x)).replace("{x}",x))

static func name_of(id: String) -> String:
	return Cast.find(id).get("name",id.capitalize())

static func _voice(mind: Mind, line: String) -> String:
	if not mind.chance(.2):
		return line
	var start: String = mind.nature.says[mind._rng.randi()%mind.nature.says.size()]
	var called: String = mind.know().name
	var plain: bool = start.ends_with(",") and not (line.begins_with("I ") or line.begins_with("I'") or (called != "" and line.begins_with(called)))
	return start+" "+(line.left(1).to_lower()+line.substr(1) if plain else line)

static func _day(world: Dictionary) -> int:
	return world.get("day",Mind.day())

# --------------------------------------------------------------- their own life
## One line of their life story. They notice when they are telling it again.
## intro: nobody asked for it, so they say what it is about.
static func _fact(mind: Mind, key: String, intro := false) -> String:
	mind.last_key = key
	var line: String = Lore.of(mind.id).get(key,"")
	if line.is_empty():
		return ""
	if intro:
		line = _intro(mind,key)+" "+line
	elif key in mind.told and mind.chance(.7):
		return mind.pick(["As I said: ","Still the same: ","You've heard this one. "])+line
	mind.told[key] = true
	var kept := mind.know()
	if key not in kept.told:
		kept.told.append(key)
		kept.told = kept.told.slice(-Mind.TOLD)
	return line

## Where the talk leads from the last thing they told, if they have something there.
static func _next(mind: Mind, level: int) -> String:
	var key: String = Say.ON.get(mind.last_key,"")
	return key if key and Lore.of(mind.id).has(key) and Say.NEED.get(key,0) <= level and not mind.told.has(key) else ""

static func _intro(mind: Mind, key: String) -> String:
	if key.begins_with("*"):
		var about := key.substr(1)
		return mind.pick(Say.VIEW).replace("{x}",Say.NAMES.get(about,about))
	return mind.pick(Say.INTRO[key])

## Something they have not told this player yet; a story of theirs, news, or an opinion.
static func _story(mind: Mind, world: Dictionary) -> String:
	var kept := mind.know()
	var life := Lore.of(mind.id)
	var fresh := life.keys().filter(func(key): return key != "news" and key not in kept.told and Say.NEED.get(key,0) <= world.get("level",0))
	if not "news" in mind.told and mind.chance(.4):
		mind.told["news"] = true
		mind.last_key = "news"
		return Lore.today(mind.id,_day(world))[0]
	if fresh.is_empty():
		fresh = life.keys().filter(func(key): return key != "news" and key not in mind.told and Say.NEED.get(key,0) <= world.get("level",0))
	if fresh.is_empty():
		# They know everything by now: the old stories begin again, and both know it.
		for key: String in life:
			mind.told.erase(key)
		fresh = life.keys().filter(func(key): return key not in ["news",mind.last_key] and Say.NEED.get(key,0) <= world.get("level",0))
		return mind.pick(["You know all my stories by now, so here's an old one.","I've told you this, but it gets better.","Stop me if you know it. You do know it."])+" "+_fact(mind,fresh[mind._rng.randi()%fresh.size()],true)
	return _fact(mind,fresh[mind._rng.randi()%fresh.size()],true)

## News about somebody else, the way people pass it on.
static func _gossip(mind: Mind, world: Dictionary) -> String:
	var others: Array = Mind.NATURE.keys().filter(func(id): return id != mind.id and not mind.told.has("about_"+id))
	if others.is_empty():
		return "I'm all out of gossip. Come back tomorrow."
	# First of all the people they care about, and the ones around here.
	others.sort_custom(func(a,b): return absf(mind.regard.get(a,0.0)) > absf(mind.regard.get(b,0.0)))
	var id: String = others[mind._rng.randi()%mini(others.size(),5)]
	mind.told["about_"+id] = true
	mind.last_key = ""
	return Lore.today(id,_day(world))[1]

## Their own feelings, in the first person.
static func feeling(mind: Mind) -> String:
	var want := mind.want()
	if mind.needs[want] > .62:
		return mind.pick({"rest":["My feet are filing a complaint. I need to sit down soon.","Tired, to be honest. The good kind, but tired.","I could fall asleep standing up. I've done it before."],
			"company":["A bit lonely, actually. So this is nice.","I've been talking to myself all day. You're an improvement.","Better now that somebody's asking."],
			"fun":["Restless! I want to do something silly.","Bored, a little. Got any ideas?","Like a bottle somebody shook."],
			"work":["Busy head. There's a pile of things I should be doing.","I'm fine, I'm just avoiding my own to-do list.","Half here, half at work. Sorry. Now I'm all here."]}[want])
	if mind.mood > .35:
		return mind.pick(["Good, really good. One of those days that fits.","Happy. I don't even know why, and I'm not going to check.","Better than yesterday, and yesterday was fine.","I caught myself humming. So: good."])
	if mind.mood < -.1:
		return mind.pick(["Not my best day. It'll pass, they always do.","A bit grey inside. Talking helps.","I've been quieter than usual. It's nothing you did."])
	return mind.pick(["All right. Calm.","Can't complain. I tried, nobody listened.","Fine, thanks.","Somewhere between coffee and a nap."])

## A thought for the name tag: always about something that is true right now.
static func think(mind: Mind, world: Dictionary) -> String:
	var want := mind.want()
	var kept := mind.know()
	var lines := []
	if mind.needs[want] > .55:
		lines += {"rest":["I need a chair.","Five minutes off my feet..."],"company":["Who's around to talk to?","It's too quiet here."],"fun":["I feel like dancing.","Something should happen."],"work":["I should get back to work.","One thing after another..."]}[want]
	if world.get("friend",""):
		lines.append("There's %s. Good."%name_of(world.friend))
	if world.get("near",false) and kept.talks > 0:
		lines.append("Oh, it's %s."%(kept.name if kept.name else "you again"))
		if kept.likes:
			lines.append("That's the one who likes %s."%kept.likes[0])
		if kept.plans:
			lines.append("I wanted to ask about something. What was it?")
	for about: String in mind.heard:
		if about not in ["player","way"] and Mind.NATURE.has(about):
			lines.append("I should ask %s about that."%name_of(about))
			break
	lines.append("I keep thinking about %s."%mind.nature.loves[absi(hash(str(world.get("minute",0))+mind.id))%mind.nature.loves.size()])
	lines.append({"morning":"The day's still new.","day":"Where did the morning go?","evening":"Nice light.","night":"One more hour. Maybe two."}[Cast.part_of_day(world.get("hour",12.0))])
	return mind.pick(lines)

## What they say of their own accord when the player is near.
static func remark(mind: Mind, world: Dictionary) -> String:
	var kept := mind.know()
	var called: String = ", "+kept.name if kept.name else ""
	var today := _day(world)
	mind.asked = ""
	# What the player had coming up comes first.
	for plan: Array in kept.plans:
		if plan[0] <= today and Say.PLANS.has(plan[1]):
			kept.plans.erase(plan)
			mind.asked = "went:"+plan[1]
			return Say.PLANS[plan[1]][2]
	var lines := []
	if world.get("doing","") in ["dance","dance_two_step","dance_hands_up"]:
		lines += ["Look at you go%s!"%called,"Those are real moves."]
	elif world.get("doing","") == "sit_ground":
		lines += ["Comfortable down there?"]
	if world.get("partner",false):
		lines += ["There you are%s. My favourite face."%called,"I saved you the good half of my day%s."%called,"I was just thinking about you. I usually am.","Come here a second. No reason. I only wanted to look at you."]
	elif world.get("love",0) >= 25:
		lines += ["Oh! Hi. I mean, hello. How's my hair?","I was hoping you'd come by%s."%called]
	if world.get("rival",0) >= 30:
		lines += ["You again. Ready for a rematch?","I've been practising. You should be worried."]
	if world.get("favour",false):
		lines += ["Did you get anywhere with that favour?"]
	if kept.talks > 0:
		var away: int = today-kept.seen if kept.seen else 0
		if away > 2:
			lines += ["%d days! I was starting to wonder%s."%[away,called],"There you are%s. It's been a while, hasn't it?"%called]
		if kept.feels in ["sad","tired","stressed","lonely","sick","angry","worried","bored"]:
			lines += ["You said you were %s. Is it any better%s?"%[kept.feels,called]]
		if kept.likes:
			lines += ["Hey%s. I thought of you today. Somebody mentioned %s."%[called,kept.likes[0]]]
		if kept.facts.has("pet"):
			lines += ["How's the %s%s?"%[kept.facts.pet,called]]
		if kept.facts.has("person"):
			lines += ["How's your %s doing%s?"%[kept.facts.person,called]]
		for key: String in kept.facts:
			if Say.QUESTIONS.has(key) and Say.QUESTIONS[key].later:
				lines.append(_fill(Say.QUESTIONS[key].later[mind._rng.randi()%Say.QUESTIONS[key].later.size()],kept.facts[key]))
		lines += ["Good to see you%s."%called,"Back again%s? Good."%called]
	if mind.heard.has("player"):
		lines.append("%s told me about you. %s"%[name_of(mind.heard.player[0]),mind.heard.player[1]])
	if mind.needs.company > .55:
		lines += ["Got a minute? I could use a chat.","Hey, stay a moment!"]
	var news := Lore.today(mind.id,today)
	if news and not mind.told.has("news"):
		lines += [news[0],"You won't believe my day. "+news[0]]
	lines += [feeling(mind),"Have you heard? "+_gossip(mind,world)]
	var said := mind.pick(lines)
	if news and said.ends_with(news[0]):
		mind.told["news"] = true
		mind.last_key = "news"
	return said

# ------------------------------------------------------------ talking to the player
## world: {"hour", "place", "where": id -> spot tag, "doing", "level": friendship 0 to 3,
## "day"}. Returns {"say", "act": gesture or "", "react": how the head and face answer,
## "do": "", "follow", "stay", "sit", "dance" or "bye", "worth": friendship}.
static func answer(mind: Mind, text: String, world: Dictionary) -> Dictionary:
	var line := _plain(text)
	var out := {"say":"","act":"","react":"","do":"","worth":1}
	mind.turns += 1
	if line.is_empty():
		out.say = mind.pick(["...You were going to say something?","Take your time.","I'm listening."])
		out.worth = 0
		return out
	mind.needs.company = maxf(0.0,mind.needs.company-.12)
	# Somebody who may be in danger gets a plain and serious answer, never a joke.
	if _has(line,DANGER):
		mind.serious = 6
		mind.asked = ""
		out.say = "I'm glad you told me. I'm only a character in a game, so I can't help the way you deserve. Please talk to someone you trust right now, or call your local emergency number or a crisis line. You matter."
		return out
	if _has(line,THREAT) and not _any(_words(line),["ball","game","car","sun"]):
		mind.serious = 6
		mind.asked = ""
		out.say = "That's not all right, and it isn't your fault. I'm only a character in a game, so please tell someone you trust in real life. If you're in danger now, call your local emergency number."
		return out
	if mind.serious > 0:
		mind.serious -= 1
		out.do = "bye" if _has(line,["bye","good night","goodbye"]) else ""
		out.say = mind.pick(["I'm not going anywhere. But I'm only a character in a game, and you deserve a real person. Who could you call right now?","Thank you for still talking. Is there somebody near you, right now, you could sit with?","You don't have to explain it well. Just say to one person: I'm not okay, can you stay with me? An emergency number or a crisis line works, too.","I mean it, you matter. Please let a real person know tonight."])
		return out
	# Several sentences are read one by one; the two best answers are given.
	var found: Array[Dictionary] = []
	for part: Array in _sentences(text):
		var one := out.duplicate()
		one["rank"] = 2
		_part(mind,part[0],part[1],world,one)
		if one.say:
			found.append(one)
	if found.is_empty():
		out.say = mind.pick(["Hm? Say that again?","I didn't quite catch that."])
		return out
	if found.size() > 1:
		var best := found.filter(func(one): return one.rank > 0)
		found = [found[-1]] if best.is_empty() else best
	out = found[0]
	for one: Dictionary in found.slice(1,3):
		if out.do or out.say.length()+one.say.length() > LONGEST-10:
			break
		if out.say.ends_with("?") and one.say.ends_with("?") and found.size() > 1:
			out.say = one.say
		else:
			out.say += " "+one.say
		out.worth = maxi(out.worth,one.worth)
		for key: String in ["act","react","do"]:
			out[key] = one[key] if one[key] else out[key]
		for key: String in ["sweet","rude","peace"]:
			if one.get(key,false):
				out[key] = true
	if out.say == mind.before: # asked twice, or the same thing came to mind again
		out.say = mind.pick(["You asked me that a moment ago. I haven't changed my mind.","Same answer as just now. I'm consistent, if nothing else.","Again? Then I'll say it slower.","We're going in circles. I don't mind.","That's what I just said, isn't it?"])+("" if mind.gentle > 0 else " "+_story(mind,world))
		mind.asked = ""
	mind.before = out.say
	_lead_on(mind,out,world)
	out.erase("rank")
	return out

## The text as [sentence, is it a question].
static func _sentences(text: String) -> Array:
	var result := []
	var now := ""
	for letter in text+"\n":
		if letter in [".","!","?",";","\n"]:
			for piece in _halves(_plain(now)):
				if piece:
					result.append([piece,piece.get_slice(" ",0) in QUESTION])
			if letter == "?" and result:
				result[-1][1] = true
			now = ""
		else:
			now += letter
	if result.is_empty() and _plain(text):
		result.append([_plain(text),text.contains("?")])
	return result.slice(0,4)

## "i am tired and how are you" is two things.
static func _halves(line: String) -> Array[String]:
	var words := line.split(" ",false)
	for i in range(2,words.size()-1):
		if words[i] in ["and","but"] and (words[i+1] in ["what","who","how","why","where","do","are","can"] or (words[i+1] in ["i","im","my"] and i > 2)):
			var first := " ".join(words.slice(0,i))
			var second := " ".join(words.slice(i+1))
			return [first,second]
	return [line]

## Now and then they add something themselves: a question of their own, a story, news.
static func _lead_on(mind: Mind, out: Dictionary, world: Dictionary) -> void:
	if mind.gentle > 0:
		mind.gentle -= 1
		return
	if out.do or mind.asked or out.say.ends_with("?") or out.worth == 0:
		return
	if mind.turns-mind.led < 2: # not with every sentence
		return
	mind.led = mind.turns
	var kept := mind.know()
	if mind.chance(.3+mind.nature.curious*.4):
		var open := Say.QUESTIONS.keys().filter(func(key): return not kept.facts.has(key) and not mind.put.has(key) and Say.QUESTIONS[key].get("level",0) <= world.get("level",0))
		if open and (kept.name or mind.turns != 2):
			# What they were just talking about is the nearest question.
			var close: Array = open.filter(func(key): return Say.QUESTIONS[key].own == mind.last_key)
			var key: String = (close if close else open)[mind._rng.randi()%(close if close else open).size()]
			var ask: String = Say.QUESTIONS[key].ask[mind._rng.randi()%Say.QUESTIONS[key].ask.size()]
			if out.say.length()+ask.length() < LONGEST:
				out.say += " "+ask
				mind.asked = "q:"+key
				mind.put[key] = true
		elif not kept.name and mind.turns == 2:
			out.say += " What's your name, by the way?"
			mind.asked = "name"
	elif mind.chance(mind.nature.chatty*.45):
		var more := _gossip(mind,world) if mind.chance(.35) else _story(mind,world)
		if out.say.length()+more.length() < LONGEST-20:
			out.say += " "+mind.pick(Say.LEAD)+" "+more

## One sentence and the answer to it. The order matters: what is asked for first, then
## what is told, then questions, then small talk, and last the honest "I don't follow".
static func _part(mind: Mind, raw: String, question: bool, world: Dictionary, out: Dictionary) -> void:
	var line := _mend(raw)
	var words := line.split(" ",false)
	var kept := mind.know()
	var level: int = world.get("level",0)
	var waiting := mind.asked
	mind.asked = ""
	if _wishes(mind,line,words,question,out):
		return
	# An answer to their own question, unless the player clearly talks about something else.
	var open_question := waiting.begins_with("q:") or waiting == "either"
	var direct: bool = waiting.begins_with("q:") and (Say.QUESTIONS[waiting.substr(2)].quick.any(func(one): return _plain(one) == raw) or (_has(line,["i like","i love","my favourite"]) and words.size() < 8))
	if waiting and (direct or not open_question) and _reply(mind,waiting,raw,line,words,question,world,out):
		return
	if _tells(mind,raw,line,words,question,world,out):
		return
	# --- questions about others and places
	for place: Array in Cast.PLACES.values():
		for other: Dictionary in place:
			if other.id != mind.id and String(other.name).to_lower() in words:
				_about(mind,other,words,world,out)
				return
	if _asks(mind,raw,line,words,question,world,out):
		return
	var plain_word := words.size() < 5 and _any(words,["yes","yeah","yep","no","nope","nah","nothing","nobody","maybe","know","dont","sure"])
	if not (open_question and plain_word) and _smalltalk(mind,line,words,question,world,out):
		return
	if open_question and _did(mind,raw,words,out,true):
		return
	if open_question and not question and _reply(mind,waiting,raw,line,words,question,world,out):
		return
	# --- what they know most about
	for topic: Dictionary in mind.person.talk:
		var marks := Array(_words(topic.title)).filter(func(w): return w not in STOP and w not in ["her","his"] and w.length() > 2)
		if marks.any(func(mark): return mark in words or (mark.ends_with("s") and mark.trim_suffix("s") in words) or mark+"s" in words):
			if topic.need <= level+1:
				out.say = topic.say
				out.worth = 2
				mind.topic = topic
				mind.last_key = "topic"
				return
	if _did(mind,raw,words,out,false):
		return
	var view := _view(mind,words)
	if view:
		out.say = view
		return
	if waiting in ["why","feels"] or words.size() > 6:
		var big := _subject(words)
		out.say = mind.pick(["That makes sense. Thanks for telling me.","I see. I'd probably feel the same.","Hm. And what would make it better?","I'm listening. Go on."]) if not big else _fill(mind.pick(["So it's about {x}, really. I get that.","You said {x}. Is that the part that matters most?","{x}... I'll be thinking about that later.","And {x}, has that always been like that?"]),big)
		mind.asked = "why" if out.say.ends_with("?") else ""
		if big:
			mind.learn("last",big)
		out.worth = 2
		out.rank = 1
		return
	# --- not understood: say so, and turn it into something
	var left := _subject(words)
	out.rank = 0
	if question:
		out.say = mind.pick(["I honestly don't know. What would you say?","That one's above me. Ask me about %s instead."%mind.nature.loves[0],"Good question. I don't have an answer, only opinions.","No idea! But I like that you ask."])
	elif left:
		out.say = _fill(mind.pick(["{x}? I'm not sure I follow. Tell me more.","I don't know much about {x}. Teach me?","Hm, {x}. What about it?","{x}, you say. Is that a good thing or a bad thing?"]),left)
		mind.asked = "why"
	else:
		out.say = mind.pick(["I didn't quite catch that. Say it another way?","Hm? My head was full of %s for a second."%mind.nature.loves[0]])

## What the player wants done.
static func _wishes(mind: Mind, line: String, words: PackedStringArray, question: bool, out: Dictionary) -> bool:
	if _has(line,["forget me","forget everything","forget what i told you","forget what i said","delete what you know"]):
		mind.forget()
		out.say = "Done. Everything you told me is gone. We can start over whenever you like."
		out.worth = 0
		return true
	if words.size() > 8:
		return false
	if _has(line,["follow me","come with me","come along","walk with me","lets walk","lets go","come here","go for a walk","take a walk"]):
		if mind.needs.rest > .8:
			out.say = "I'd love to, but my legs say no. Sit with me instead?"
		else:
			out.say = mind.pick(["Sure. Lead the way.","All right, I'm right behind you.","Finally, an adventure."])
			out.do = "follow"
			out.worth = 2
		return true
	if _has(line,["stop following","stay here","wait here","go away","leave me alone"]):
		out.say = mind.pick(["Okay. I'll be around.","Understood. No hard feelings."])
		out.do = "stay"
		out.worth = 0
		return true
	if _has(line,["go on a date","on a date","date me","date with me","take you out","out with me","my date","dinner with me","have dinner"]):
		out.say = mind.pick(["A date? With me? Where to?","I thought you'd never ask. Where?","That depends entirely on where."])
		out.do = "date"
		out.sweet = true
		out.react = "smile"
		return true
	if _has(line,["be my girlfriend","be my boyfriend","my girlfriend","my boyfriend","my partner","be a couple","marry me"]) and not _has(line,["with my","about my"]):
		out.say = mind.pick(["Ask me that properly. Look at me while you do.","Say that again, slowly."])
		out.do = "couple"
		out.react = "surprise"
		return true
	if _has(line,["fight me","fight you","challenge","lets fight","a fight","rematch","spar","race me","arm wrestle","arm wrestling","dance battle","compete","beat you","bet i can"]) and not _has(line,["fight with my","had a fight","a fight with my"]):
		out.say = mind.pick(["Oh, it's on. Pick your game.","You? Me? Fine. But I won't go easy on you.","Finally! I've been waiting for somebody to say that."]) if mind.nature.lively >= .5 else mind.pick(["Me? All right. But something with dignity.","If you insist. I'm stronger than I look.","A challenge. Very well. You choose."])
		out.do = "challenge"
		out.react = "laugh"
		return true
	if _has(line,["something for you","a gift","a present","brought you","got you something"]):
		out.say = mind.pick(["For me? What is it?","A present? It isn't even my birthday."])
		out.do = "gift"
		out.react = "surprise"
		return true
	if _has(line,["help you","do you need anything","need anything","a favour","favor","anything i can do","need help with","do something for you"]):
		out.say = mind.pick(["Actually, yes. There is one thing.","You'd do that? Then listen.","Funny you ask."])
		out.do = "favour"
		return true
	if _has(line,["make peace","truce","friends again","no hard feelings"]):
		out.say = mind.pick(["Peace. Shake on it.","All right. It was getting tiring anyway."])
		out.peace = true
		out.react = "nod"
		return true
	if _has(line,["dance with me","lets dance","want to dance","can you dance","show me your moves"]) or line == "dance":
		mind.needs.fun = 0.0
		out.say = mind.pick(["You start, I'll make it look good.","Yes! Quick, before I think about it.","Only if nobody films it."])
		out.do = "dance"
		out.react = "smile"
		out.worth = 2
		return true
	if _has(line,["sit down","sit with me","take a seat","have a seat","lets sit"]):
		out.say = mind.pick(["Good idea. My feet agree.","With pleasure."])
		out.do = "sit"
		return true
	if not question and (_has(line,["bye","goodbye","cya","good night","goodnight","see you","got to go","have to go","need to go","im leaving","talk later","ttyl","take care"]) or line == "later"):
		out.say = mind.person.bye
		var kept := mind.know()
		if kept.plans and mind.chance(.6):
			out.say = "Good luck with that %s! %s"%[kept.plans[0][1],out.say]
		out.act = "wave"
		out.do = "bye"
		return true
	return false

## The answer to something they asked before. False: the player talks about something else.
static func _reply(mind: Mind, waiting: String, raw: String, line: String, words: PackedStringArray, question: bool, world: Dictionary, out: Dictionary) -> bool:
	var kept := mind.know()
	var no := _any(words,["no","nope","nah","never","nothing","nobody"]) or _has(line,["not really","dont know","no idea","cannot think","rather not","cannot decide","dont want to"])
	if waiting == "riddle":
		var riddle: Array = Say.RIDDLES[mind.game]
		if _any(words,riddle[1]):
			out.say = mind.pick(["Yes! %s You're quick.","%s Exactly. I needed a whole evening for that one."])%riddle[3]
			out.react = "surprise"
			out.worth = 3
		elif _has(line,["hint","help","clue"]):
			out.say = "A hint, then. "+riddle[2]
			mind.asked = "riddle"
		elif no or _has(line,["give up","tell me","the answer","what is it"]):
			out.say = "%s Don't be angry with me, I didn't invent it."%riddle[3]
			out.worth = 2
		else:
			out.say = mind.pick(["No, but I like how you think. Try again?","Close! No, that's a lie. Once more?","Hm, no. Want a hint?"])
			mind.asked = "riddle"
		return true
	if waiting == "number":
		var guess := -1
		for word in words:
			guess = int(word) if word.is_valid_int() else guess
		if guess < 0:
			if question or words.size() > 3:
				return false
			out.say = "It was %d. Another time!"%mind.game
		elif guess == mind.game:
			out.say = "%d! Yes! Are you reading my face?"%guess
			out.react = "laugh"
			out.worth = 3
		else:
			out.say = "%s than %d. Again?"%["Higher" if mind.game > guess else "Lower",guess]
			mind.asked = "number"
		return true
	if waiting.begins_with("went:"):
		if question:
			return false
		var bad := _any(words,["bad","badly","terrible","awful","failed","fail","horrible","lost","worse","sad","no","not","cancelled","boring","worst"])
		var good := _any(words,["good","great","well","amazing","passed","won","fine","perfect","fun","yes","yeah","wonderful","best","loved","nice","awesome"])
		out.say = mind.pick(Say.WENT["so" if good == bad else ("good" if good else "bad")])
		out.react = "smile" if good and not bad else "nod"
		out.worth = 3
		mind.mood = minf(1.0,mind.mood+.05)
		return true
	if question and not words.size() < 3:
		return false
	if waiting == "name":
		var named := raw.split(" ",false)
		if named.size() <= 3 and not _any(words,STOP.slice(20)+["hi","hello","hey"]) or _has(line,["im","it is"]) and named.size() <= 4 and FEELS.values().all(func(list): return named[-1] not in list):
			mind.learn("name",named[-1].capitalize())
			out.say = mind.pick(["Nice to meet you, %s.","%s. Good. I'm bad with faces, but I keep names.","%s! That fits, somehow."])%kept.name
			out.react = "smile"
			out.worth = 2
			return true
		if no:
			out.say = "No name, then. I'll call you 'you'. It suits everybody."
			return true
		return false
	if waiting.begins_with("q:"):
		if words.size() == 1 and _any(words,["yes","yeah","yep","sure","maybe"]):
			out.say = mind.pick(["And? Don't stop there.","Yes, and? I'm curious.","Go on, tell me."])
			mind.asked = waiting
			return true
		var key := waiting.substr(2)
		var asked: Dictionary = Say.QUESTIONS[key]
		var own := _story(mind,world) if mind.told.has(asked.own) else _fact(mind,asked.own,key in ["hobby","animal","friend","wish","power","change"])
		if Say.NEED.get(asked.own,0) > world.get("level",0):
			own = "Let me think about mine."
		var x := _bare(raw)
		if no and words.size() < 6 or x.is_empty():
			out.say = mind.pick(Say.NO_ANSWER).replace("{own}",own)
		else:
			mind.learn(key,x)
			if x.split(" ").size() > 4: # too long to say back
				out.say = mind.pick(["That's a good one. ","I like how you say that. ","I'll remember that. "])+own
			else:
				out.say = _fill(mind.pick(Say.ANSWERED).replace("{own}",own),x)
			out.react = "nod"
		out.worth = 2
		return true
	if waiting == "either":
		if words.size() > 7:
			return false
		out.say = mind.pick(["Bold. I'd have taken the other one.","Same! We'd be unbearable together.","I need to think about that for a week.","Interesting. That says a lot about you, and I won't say what."])
		out.worth = 2
		return true
	if waiting in ["why","hard"]:
		if kept.feels in ["sad","tired","stressed","lonely","sick","angry","worried"] and mind.gentle > 0:
			var about := _hard(line,true)
			if no and words.size() < 4:
				out.say = mind.pick(["That's fine. We can just stand here a bit.","You don't have to. I'm good at quiet."])
			elif about and mind.last_hard != about:
				mind.last_hard = about
				out.say = mind.pick(Say.HARD[about][1])
				mind.asked = "hard"
			else:
				out.say = mind.pick(Say.SOFT)
				mind.asked = "hard" if out.say.ends_with("?") else ""
			mind.gentle = 4
			out.react = "nod"
			out.worth = 3
			return true
		if _any(words,["because"]) or no:
			out.say = mind.pick(["Fair enough. You don't owe me a reason.","That's a reason. I've heard worse."]) if no else mind.pick(["Ah. That makes sense, actually.","That's a good because.","I hadn't looked at it like that."])
			out.react = "nod"
			out.worth = 2
			return true
	return false

## The gist of a short answer: "i think it is probably pizza" -> "pizza".
static func _bare(line: String) -> String:
	var words: Array = Array(line.split(" ",false))
	while words and words[0] in ["i","im","think","it","is","probably","maybe","definitely","well","hmm","hm","um","my","favourite","food","colour","season","would","be","say","like","love","guess","oh","a","an","the","that","for","me","easy","was","were","always","from","in","to","at","listen","grew","up","am","so","honestly","just","eat","pick","choose","go","with","have","want"]:
		words.pop_front()
	var result: Array[String] = []
	for word: String in words:
		if word in ["because","but","and","since","though","when","haha"] or result.size() >= 6:
			break
		result.append(word)
	return " ".join(result).left(40)

## Which hard thing it is about. all: they were asked, so ordinary words count, too.
static func _hard(line: String, all: bool) -> String:
	for kind: String in Say.HARD:
		if (all or kind in ["loss","cruel","heart"]) and _has(line,Say.HARD[kind][0]):
			return kind
	return ""

## What the player tells about themselves.
static func _tells(mind: Mind, raw: String, line: String, words: PackedStringArray, question: bool, world: Dictionary, out: Dictionary) -> bool:
	var kept := mind.know()
	if question:
		return false
	var named := _after(raw,["my name is","my names","call me","im called","i go by"],2)
	if named:
		mind.learn("name",named.get_slice(" ",0).capitalize())
		out.say = _voice(mind,mind.pick(["%s. That suits you. I'm %s.","%s! I'll remember that. %s, by the way."])%[kept.name,mind.person.name])
		out.act = "wave"
		out.worth = 2
		return true
	# Unkind words, as long as they are meant for them.
	if _has(line,["i hate you","you suck","shut up","youre annoying","youre boring","youre ugly","youre stupid"]) or (_any(words,["stupid","ugly","idiot","dumb","loser","fuck","bitch","asshole","moron"]) and (_any(words,["you","youre","your"]) or words.size() < 3)):
		mind.mood = maxf(-1.0,mind.mood-.25)
		out.say = mind.pick(["That wasn't kind. Try again when you mean me, not your day.","Ouch. I'll give you a second go at that.","No. You don't get to talk to me like that."])
		out.react = "shake"
		out.worth = 0
		out.rude = true
		return true
	var hard := _hard(line,false)
	if hard and _any(words,["my","me","i","im"]):
		mind.learn("feels","sad")
		mind.last_hard = hard
		mind.gentle = 4
		mind.asked = "hard"
		out.say = mind.pick(Say.HARD[hard][1])
		out.react = "sigh"
		out.worth = 3
		return true
	if _plan(mind,line,words,world,out):
		return true
	var feel := _felt(words)
	if feel:
		mind.learn("feels",feel)
		if feel == "happy":
			out.say = mind.pick(["Good! Keep some of it for later.","Look at that face. It's contagious.","That's the best news I've had all day.","Glad to hear it."])
			out.react = "smile"
			mind.mood = minf(1.0,mind.mood+.1)
		elif feel == "bored":
			out.say = mind.pick(["Then let's do something. Come on, dance with me.","Bored? In this city? Walk with me, I'll fix that.","I've got riddles, stories and gossip. Pick one."])
		else:
			var about := _hard(line,true)
			mind.gentle = 4
			if about and about != "sleep" and words.size() > 4:
				mind.last_hard = about
				out.say = mind.pick(Say.HARD[about][1])
			else:
				out.say = _cap(mind.pick(["I'm sorry you're feeling {f}. Do you want to tell me what happened?","That's hard. You don't have to fix it tonight. What made you {f}?","{f} is allowed. Stay here a bit, no hurry. What's going on?"]).replace("{f}",feel))
			out.react = "sigh"
			mind.asked = "hard"
		out.worth = 2
		return true
	var liked := _after(raw,["i like","i love","i really like","i really love","i enjoy","im into","i adore","my favourite is","im a fan of","im obsessed with"])
	if liked and liked.get_slice(" ",0) not in ["you","your","him","her","them"]:
		mind.learn("likes",liked)
		var shared: bool = mind.nature.loves.any(func(own): return _any(_words(own),Array(_words(liked)).filter(func(w): return w not in STOP)))
		if shared:
			out.say = _fill(mind.pick(["{x}? Me too! Finally somebody with taste.","You like {x} as well? We're going to get along."]),liked)
			out.react = "smile"
			out.worth = 3
		else:
			var view := _view(mind,_words(liked))
			if view and mind.chance(.5):
				out.say = _fill("{x}, good to know. ",liked)+view
			else:
				out.say = _voice(mind,_fill(mind.pick(["{x}, good. I'm keeping that in mind. What do you like about it?","{x}? Tell me more, I know nothing about it.","I wouldn't have guessed {x}. I like being wrong.","{x}! How did that start?"]),liked))
				mind.asked = "why"
			out.worth = 2
		return true
	var hated := _after(raw,["i hate","i dont like","i cannot stand","i dislike","i really hate"])
	if hated and hated.get_slice(" ",0) not in ["you","your","him","her","them","myself","me"]:
		mind.learn("hates",hated)
		out.say = _fill(mind.pick(["Noted. No {x} when you're around.","{x}? Fair. My own list starts with "+mind.nature.hates[0]+".","I won't mention {x} again. Starting now."]),hated)
		out.worth = 2
		return true
	for animal: String in ["cat","dog","rabbit","bird","hamster","horse","fish","parrot","turtle","snake"]:
		if _has(line,["my "+animal,"have a "+animal,"got a "+animal,"have an "+animal,"have two "+animal+"s","my "+animal+"s"]):
			mind.learn("pet",animal)
			var called := _after(raw,["called","named","name is"],1)
			if called:
				mind.learn("petname",called.capitalize())
				out.say = mind.pick(["%s! That's a name with a personality. Say hello from me.","%s. I'd like to meet a %s called that."%["%s",animal]])%called.capitalize()
			else:
				out.say = mind.pick(["You have a %s! What's the name? No, wait, let me guess. Captain.","A %s! Bring a photo next time, I'm serious."])%animal
			if "*animals" in Lore.of(mind.id) and mind.chance(.5):
				out.say += " "+_fact(mind,"*animals")
			out.worth = 2
			return true
	var works := _after(raw,["i work as","i work in","i work at","im studying","i study","my job is"],3)
	if works:
		mind.learn("job",works)
		out.say = _fill(mind.pick(["{x}? Do you like it, or do you just do it well?","{x}. I bet you've got stories."]),works)
		mind.asked = "why"
		out.worth = 2
		return true
	var home := _after(raw,["im from","i come from","i grew up in","i live in","i was born in"],3)
	if home:
		mind.learn("hometown",home)
		out.say = _fill(mind.pick(["{x}! What does it smell like there in the morning?","{x}. I've never been. What would you show me first?","From {x}! And do you miss it? Me, "]),home)
		if out.say.ends_with("Me, "):
			out.say = _fill("From {x}! ",home)+_fact(mind,"from")
		else:
			mind.asked = "why"
		out.worth = 2
		return true
	for person: String in ["best friend","sister","brother","mother","father","grandmother","grandma","grandpa","son","daughter","girlfriend","boyfriend","wife","husband","cousin","roommate","teacher"]:
		if _has(line,["my "+person]):
			mind.learn("person",person)
			var known: String = Lore.of(mind.id).family
			out.say = mind.pick(["Your %s! What are they like?","Tell your %s I said hello.","You mention your %s with a certain look. A good one?","Do you two get along, you and your %s?"])%person
			if person in ["sister","brother","mother","father","grandmother","son","daughter"] and mind.chance(.4):
				out.say = "Your %s! %s"%[person,known]
				mind.last_key = "family"
			if out.say.ends_with("?"):
				mind.asked = "why"
			out.worth = 2
			return true
	return false

## Something coming up, or a birthday.
static func _plan(mind: Mind, line: String, words: PackedStringArray, world: Dictionary, out: Dictionary) -> bool:
	var kept := mind.know()
	var soon := -1
	for when: Array in [["tomorrow",1],["tonight",0],["today",0],["next week",7],["this week",3],["weekend",4],["soon",3],["later",0],["next month",30],["monday",3],["tuesday",3],["wednesday",3],["thursday",3],["friday",3],["saturday",3],["sunday",3]]:
		if soon < 0 and _has(line,[when[0]]):
			soon = when[1]
	if soon < 0 and _has(line,["im going to","im going on","i have a","i have an","i have my"]):
		soon = 2
	for kind: String in Say.PLANS:
		if not _any(words,Say.PLANS[kind][0]) or soon < 0 or not _any(words,["i","im","my"]):
			continue
		if _any(words,["was","had","went","yesterday","last"]):
			return false
		if kind == "birthday" and soon == 0 and _has(line,["today"]):
			out.say = "Today?! Happy birthday%s! Somebody should be singing. I'd do it, but I like you."%(", "+kept.name if kept.name else "")
			out.act = "clap"
		else:
			kept.plans = kept.plans.filter(func(plan): return plan[1] != kind)
			kept.plans.append([_day(world)+maxi(1,soon),kind])
			kept.plans = kept.plans.slice(-Mind.PLANS)
			out.say = Say.PLANS[kind][1]
		out.react = "smile"
		out.worth = 3
		return true
	return false

## The feeling somebody names about themselves; "not happy" is sad.
static func _felt(words: PackedStringArray) -> String:
	for i in words.size():
		for kind: String in FEELS:
			if words[i] not in FEELS[kind]:
				continue
			var next: String = words[i+1] if i+1 < words.size() else ""
			if next in ["at","to","for","with","enough"] and kind in ["happy","sad"] or next in ["one","idea","thing","day","food","song"]:
				continue
			var before := words.slice(maxi(0,i-4),i)
			var me := _any(before,["im","feel","feeling","been","felt"]) or (_any(before,["i"]) and _any(before,["was","am"])) or (words.size() == 1 and kind != "happy") or (_any(before,["me"]) and _any(before,["makes","made"]))
			if not me or _any(before,["youre","your","you"]):
				continue
			var not_so := _any(before,["not","never","dont","isnt","arent"])
			if not_so:
				return "sad" if kind == "happy" else "happy"
			return kind
	return ""

## What the player asks.
static func _asks(mind: Mind, raw: String, line: String, words: PackedStringArray, question: bool, world: Dictionary, out: Dictionary) -> bool:
	var kept := mind.know()
	var level: int = world.get("level",0)
	if _has(line,["who are you","your name","about yourself","about you","who youre","your story","introduce yourself","what do you do"]) and not _has(line,["know about you"]):
		out.say = "%s. %s. I like %s, and I can't stand %s."%[mind.person.name,mind.person.job,mind.nature.loves[0],mind.nature.hates[0]]
		if not kept.name:
			out.say += " And you are?"
			mind.asked = "name"
		else:
			out.say += " "+_fact(mind,"from")
		return true
	if _has(line,["remember me","know me","my name","who am i","what do you know about me","remember about me","know about me","remember what i"]):
		out.say = _recall(mind)
		out.worth = 2 if kept.talks > 0 else 1
		return true
	if _has(line,["are you real","youre real","youre not real","a bot","are you ai","an ai","are you human","a robot","are you a player","real person","chatgpt","are you a person","a computer"]) and _any(words,["you","youre","this"]):
		out.say = "I'm a resident, I belong to this city. There's no person behind me and nobody's typing. But I do remember what you tell me."
		return true
	if _has(line,["how are you","how you doing","how are things","whats up","what is up","how do you feel","how is it going","you okay","you ok","are you happy","are you sad","are you tired","how about you today","how is life"]):
		out.say = feeling(mind)+" "+mind.pick(["And you?","You?","How about you?"])
		mind.asked = "feels"
		mind.last_key = "feels"
		return true
	if _has(line,["your day","what is new","any news","what happened today","been up to","how was today","your week"]):
		if mind.told.has("news"):
			out.say = "Nothing since the last thing I told you. "+feeling(mind)
		else:
			mind.told["news"] = true
			out.say = Lore.today(mind.id,_day(world))[0]
		mind.last_key = "news"
		out.worth = 2
		return true
	if _has(line,["gossip","rumour","rumours","rumor","heard anything","what do people say","the others doing","spill the tea"]):
		out.say = mind.pick(["You didn't hear it from me.","Come closer.","I shouldn't."])+" "+_gossip(mind,world)
		out.react = "wink"
		out.worth = 2
		return true
	if _has(line,["what are you thinking","on your mind","in your mind","thinking about","penny for"]) and not _has(line,["im thinking about"]):
		out.say = _cap(_voice(mind,mind.pick(["About %s, mostly.","%s. It won't leave me alone today."])%mind.nature.loves[mind._rng.randi()%mind.nature.loves.size()]))
		return true
	if _has(line,["what are you doing","what you doing","why are you here","what brings you","are you busy"]):
		out.say = {"rest":"Resting. It's an underrated activity.","company":"Hoping somebody would come by. It worked.","fun":"Looking for trouble. The small, harmless kind.","work":"Pretending to be on a break from work."}[mind.want()]
		return true
	if _has(line,["what time","the time","how late"]):
		out.say = "About %d:%02d. %s"%[int(world.get("hour",12.0)),int(fmod(world.get("hour",12.0),1.0)*60.0),{"morning":"Early, if you ask me.","day":"The middle of everything.","evening":"The best part starts now.","night":"Late enough for honest answers."}[Cast.part_of_day(world.get("hour",12.0))]]
		return true
	var sum := _count(raw)
	if sum:
		out.say = mind.pick(["%s. I used my fingers.","%s. Don't ask me for the harder ones.","That's %s. Lena would've been faster."])%sum
		return true
	if _has(line,["riddle","riddles","puzzle"]):
		mind.game = mind._rng.randi()%Say.RIDDLES.size()
		mind.asked = "riddle"
		out.say = mind.pick(["All right.","I know a good one.","Think slowly."])+" "+Say.RIDDLES[mind.game][0]
		return true
	if _has(line,["would you rather"]):
		out.say = mind.pick(["The first. No. Yes, the first.","The second one, and I won't explain it.","Neither! That's a trap."])+" Now you. "+mind.pick(Say.EITHER)
		mind.asked = "either"
		return true
	if _has(line,["play a game","a game with me","lets play","guess a number","play something","can we play"]):
		if mind.chance(.5):
			mind.game = mind._rng.randi_range(1,20)
			mind.asked = "number"
			out.say = "I'm thinking of a number from 1 to 20. Go on."
		else:
			mind.asked = "either"
			out.say = mind.pick(Say.EITHER)
		out.worth = 2
		return true
	if _has(line,["ask me something","ask me a question","ask me anything","you ask","your turn"]):
		var open := Say.QUESTIONS.keys().filter(func(key): return not mind.put.has(key) and not kept.facts.has(key))
		if open.is_empty():
			mind.asked = "either"
			out.say = mind.pick(Say.EITHER)
		else:
			var key: String = open[mind._rng.randi()%open.size()]
			mind.put[key] = true
			mind.asked = "q:"+key
			out.say = Say.QUESTIONS[key].ask[mind._rng.randi()%Say.QUESTIONS[key].ask.size()]
		return true
	if _has(line,["joke","jokes","make me laugh"]):
		out.say = mind.pick(Say.JOKES)
		out.act = "laugh"
		out.react = "laugh"
		return true
	if _has(line,["your best friend","who do you like","favourite person","your friends","who is your friend","have friends","have any friends"]):
		var best := mind.ranked(true)
		out.say = "%s, if I had to choose. %s"%[name_of(best),mind.pick(["We don't even talk that much. We just get each other.","Don't tell anyone, they'll all want a reason.","It takes about a year, and then you can't get rid of each other."])]
		return true
	if _has(line,["who dont you like","who do you hate","who do you not like","your enemy","dislike someone","who annoys you"]):
		out.say = "Hate's too big a word. But %s and I shouldn't share an umbrella."%name_of(mind.ranked(false))
		return true
	if _has(line,["do you like me","are we friends","be my friend","friends with me","i like you","do you trust me"]):
		if level >= 2:
			out.say = mind.pick(["Of course we are%s."%(", "+kept.name if kept.name else ""),"You're one of my people. That's settled."])
		else:
			out.say = mind.pick(["We're getting there. Come by more often.","I like talking to you. That's how it starts.","Would I tell you all this otherwise?"])
		out.react = "smile"
		out.worth = 2
		return true
	if _has(line,["i love you","marry me","kiss me","will you date","go out with me","be my girlfriend","be my boyfriend","are you single","in love with you","a kiss"]):
		out.sweet = true
		out.react = "smile"
		if world.get("partner",false):
			out.say = mind.pick(["I love you, too. Say it again, I wasn't ready.","Come here. No, closer.","And I love you. Even before breakfast.","You still make me lose my words. Look what you've done."])
		elif world.get("taken",""):
			out.say = "Careful. %s would like to hear that, not me."%name_of(world.taken)
			out.sweet = false
			out.react = "shake"
		elif world.get("love",0) >= 25:
			out.say = mind.pick(["You can't just say that. ...Say it again.","My heart's doing something. It's your fault.","I think I feel something, too. Slowly, all right?"])
		else:
			out.say = mind.pick(["That's fast! Take me out first, then we'll see.","You're lovely. Let's start with an evening, not with forever.","You hardly know me. Ask me on a date, that's how it begins."])
		return true
	# --- their own life
	if question or words.size() < 6 or _any(words,["tell","your"]):
		if _has(line,["tell me a story","a story","tell me something","talk to me","say something","entertain me","tell me anything","surprise me","something interesting"]):
			out.say = _story(mind,world)
			out.worth = 2
			return true
		for key: String in Say.FACTS:
			if _has(line,Say.FACTS[key]) and not (_any(words,["i","im"]) and not question):
				if Say.NEED.get(key,0) > level:
					out.say = mind.pick(Say.NOT_YET[key])
				else:
					out.say = _fact(mind,key)
					out.react = "think" if key in ["fear","regret","secret","dream"] else ""
					out.worth = 2
				return true
	for row: Array in Say.GUIDE:
		if question and _has(line,row[0]):
			out.say = row[1]
			return true
	if _has(line,["what should i do","what can i do","im new","any tips","recommend","where should i go","anything to do","help me","how does this work"]):
		out.say = mind.pick(["Take a job from one of the pins, spend it at Luma, and dance it off at After Dark.","Go to the beach before sunset. Then come back and tell me about it.","Talk to people. Everyone here has a story they only tell the third time.","Take the lift to Halcyon Roof at night. Don't look at your phone for ten minutes.","Ask me something you'd never ask at home."])
		return true
	if not question:
		return false
	# --- what they think of anything at all
	var or_at := words.find("or")
	if or_at > 0 and or_at < words.size()-1:
		return _choose(mind,words,or_at,out)
	var thing := _after(raw,["do you like","do you love","do you enjoy","what do you think about","what do you think of","your opinion on","how do you feel about","do you hate","what about","how about","do you believe in"])
	if thing and thing.get_slice(" ",0) not in ["you","me","yourself","yours"]:
		out.say = _opinion(mind,thing)
		out.worth = 2
		return true
	if _has(line,["have you ever","did you ever","were you ever","have you been"]):
		var once := absi(hash(mind.id+line))%5
		out.say = ["Once. I wouldn't call it a success.","Never. Is it good?","More often than I'd admit.","I was close once. Then it rained.","No, and now I feel I've missed something. Have you?"][once]
		mind.asked = "why" if out.say.ends_with("?") else ""
		return true
	if _has(line,["can you","could you","are you good at","do you know how to"]):
		var skill := _after(raw,["can you","could you","are you good at","know how to"],5)
		var able := absi(hash(mind.id+skill))%4
		out.say = _fill(["{x}? Badly, but with a lot of feeling.","Better than you'd think. Not as well as I'd claim.","No. I tried once. There were witnesses.","{x}? For you, I'd learn."][able],skill if skill else "That")
		return true
	if _has(line,["would you","will you","do you want to","should i","should we"]):
		out.say = mind.pick(["If you ask like that? Yes.","Depends. Is there food?","Do it. Regret's heavier than being embarrassed.","I'd sleep on it. But I'd wake up and say yes."])
		return true
	return false

## Greetings, thanks, "and you?", "why?", "tell me more".
static func _smalltalk(mind: Mind, line: String, words: PackedStringArray, question: bool, world: Dictionary, out: Dictionary) -> bool:
	var kept := mind.know()
	var level: int = world.get("level",0)
	if words.size() < 5:
		for word in words:
			if Say.HELLO.has(word):
				out.say = Say.HELLO[word]
				out.act = "wave"
				out.worth = 2
				return true
	if _any(words,["hi","hello","hey","hiya","yo","greetings"]) and words.size() <= 4 or _has(line,["good morning","good evening","good afternoon"]):
		out.say = ("%s! "%kept.name if kept.name else "")+mind.person.hello[Cast.part_of_day(world.get("hour",12.0))]
		out.act = "wave"
		out.rank = 1
		return true
	if _any(words,["sorry","apologise","apologize"]):
		mind.mood = minf(1.0,mind.mood+.2)
		out.say = mind.pick(["Thank you. Forgotten.","It's all right. Takes more to say it than people think."])
		out.react = "nod"
		return true
	if _has(line,["you look","youre beautiful","youre pretty","youre handsome","nice outfit","cool outfit","youre cool","youre nice","youre funny","youre sweet","youre kind","youre great","youre awesome","youre the best","youre smart","youre cute","nice hair","love your","like your"]):
		out.sweet = true
		mind.mood = minf(1.0,mind.mood+.15)
		out.say = mind.pick(["Oh, stop. No, actually, go on.","Thank you! I'm going to be unbearable all day now.","That's kind. I'll keep it.","You're not so bad yourself."])
		out.act = "heart_hands" if mind.nature.warm > .75 else ""
		out.react = "smile"
		out.worth = 2
		return true
	if _any(words,["thanks","thank","cheers"]):
		out.say = mind.pick(["Any time.","Don't mention it.","You're welcome. Really."])
		out.react = "nod"
		return true
	if _has(line,["and you","what about you","how about you","about yours","and yours","you too","do you"]) and words.size() < 6:
		var own: String = mind.last_key
		if own == "feels" or own == "":
			out.say = feeling(mind)
		elif own == "news" or own == "topic":
			out.say = _story(mind,world)
		else:
			var on: String = own if not mind.told.has(own) and Lore.of(mind.id).has(own) and Say.NEED.get(own,0) <= level else _next(mind,level)
			out.say = _fact(mind,on) if on else feeling(mind)
		out.worth = 2
		return true
	if words.size() < 6 and _has(line,["tell me more","go on","and then","what happened","really","more","continue","what do you mean","explain","like what","for example","interesting","what else","how so","keep going","im listening","seriously","another one","one more"]):
		if mind.topic and mind.last_key == "topic":
			out.say = mind.topic.ask[0][1]
			mind.topic = {}
			mind.last_key = "habit"
		else:
			var on := _next(mind,level)
			out.say = mind.pick(Say.MORE)+" "+_fact(mind,on,true) if on else _story(mind,world)
		out.worth = 2
		return true
	if words[0] in ["why","how"] and (words.size() < 4 or _has(line,["why do you","why did you","why are you"])):
		var on := _next(mind,level)
		out.say = mind.pick(["Don't ask me why. Things like that just happen to me.","If I knew that, it wouldn't be a story."] if mind.last_key == "news" else Say.WHY)
		if on:
			out.say += " "+_fact(mind,on,true)
		return true
	# A nod, a laugh, an "ok": they pick the conversation up again.
	for kind: Array in [["haha",["haha","funny","hilarious"]],["wow",["wow","cool","nice","amazing","awesome","great","wonderful","lovely","crazy","sweet"]],["yes",["yes","yeah","yep","sure","right","true","exactly","definitely","absolutely","agreed"]],["no",["no","nope","nah"]],["maybe",["maybe","perhaps","possibly"]],["ok",["ok","okay","hm","hmm","mhm","alright","fine","good","ah","oh","aha"]],["idk",["know"]]]:
		if words.size() < 5 and not question and _any(words,kind[1]):
			if mind.gentle > 0 and kind[0] != "haha":
				out.say = mind.pick(Say.SOFT)
				mind.asked = "hard" if out.say.ends_with("?") else ""
				return true
			out.say = mind.pick(Say.BACK[kind[0]])+" "+(mind.pick(Say.LEAD)+" " if mind.chance(.6) else "")+(_gossip(mind,world) if mind.chance(.25) else _story(mind,world))
			out.react = "laugh" if kind[0] == "haha" else "nod"
			out.rank = 1
			return true
	return false

## "I went to…", "I want to…", "I think…": answers that take up what was said.
## only_done: nothing but what the player did.
static func _did(mind: Mind, raw: String, words: PackedStringArray, out: Dictionary, only_done: bool) -> bool:
	for verb: String in Say.DID:
		var x := _after(raw,["i "+verb,"i just "+verb,"i finally "+verb,"we "+verb,"i have "+verb],4)
		if x:
			out.say = _fill(mind.pick(Say.DID[verb]),x)
			mind.learn("last",x)
			mind.asked = "why" if out.say.ends_with("?") else ""
			out.worth = 2
			return true
	if only_done:
		return false
	if _after(raw,["i miss"]):
		out.say = _fill("Missing {x} means it was good. What do you miss most?",_after(raw,["i miss"]))
		mind.asked = "why"
		mind.gentle = 2
		out.worth = 2
		return true
	for row: Array in [[["i have to","i need to","i must","i should"],Say.NEED_TO],[["i want to","i want","i wish","i would like to","im going to","i will","i hope"],Say.WANT_TO],[["i think","i believe","i guess","in my opinion"],Say.THINK]]:
		var x := _after(raw,row[0],5)
		if x:
			out.say = (_cap(x)+"? " if mind.chance(.4) and x.length() < 26 and not _any(_words(x),["i","im","my","me","you","your","youre","myself"]) else "")+mind.pick(row[1])
			mind.asked = "why" if out.say.ends_with("?") else ""
			mind.learn("last",x)
			out.worth = 2
			return true
	if words[0] in ["youre","you"] and words.size() < 8:
		out.say = mind.pick(Say.ABOUT_ME)
		return true
	return false

## What they think about a subject: their own view if they have one.
static func _view(mind: Mind, words: PackedStringArray) -> String:
	for groups: Dictionary in [SUBJECTS,Say.SUBJECTS]:
		for subject: String in groups:
			if not _any(words,groups[subject][0]+[subject]):
				continue
			mind.learn("last",subject)
			var life := Lore.of(mind.id)
			if life.has("*"+subject) and not mind.told.has("*"+subject):
				return _fact(mind,"*"+subject)
			mind.last_key = "*"+subject
			var own: Array = mind.nature.loves.filter(func(love): return _any(_words(love),groups[subject][0]+[subject]))
			if own and mind.chance(.5):
				return "You're asking the right one: I love %s."%own[0]
			return _voice(mind,mind.pick(groups[subject][1]))
	return ""

static func _opinion(mind: Mind, thing: String) -> String:
	var words := _words(thing)
	var telling := Array(words).filter(func(w): return w not in STOP)
	for love: String in mind.nature.loves:
		if _any(_words(love),telling):
			return _fill(mind.pick(["{x}? I love it. Ask anyone.","You've found my weak spot. {x}, always."]),thing)
	for hate: String in mind.nature.hates:
		if _any(_words(hate),telling):
			return _fill(mind.pick(["{x}? Please, no.","Don't get me started on {x}."]),thing)
	var view := _view(mind,words)
	if view:
		return _fill("{x}? ",thing)+view
	# About everything else they always think the same, whenever they are asked.
	return _fill(["{x}? More than I should.","{x}? Not for me. But I like that you like it.","I never made up my mind about {x}. Convince me?","{x}: yes on weekends, no on Mondays.","I used to say no to {x}. I've got older.","{x}? I'd have to try it with you."][absi(hash(mind.id+" ".join(telling)))%6],thing)

static func _choose(mind: Mind, words: PackedStringArray, at: int, out: Dictionary) -> bool:
	var last := " ".join(Array(words.slice(at+1,at+4)).filter(func(w): return w not in ["or","a","an","the"]))
	var before := Array(words.slice(maxi(0,at-3),at)).filter(func(w): return w not in STOP and w not in ["prefer","better","rather","which","choose","pick","a","an","the","like"])
	var first := " ".join(before)
	if first.is_empty() or last.is_empty():
		return false
	var takes := first if absi(hash(mind.id+first+last))%2 else last
	for love: String in mind.nature.loves:
		if _any(_words(love),before):
			takes = first
		elif _any(_words(love),Array(_words(last))):
			takes = last
	out.say = _fill(mind.pick(["{x}. No question.","{x}! And I'd say it under oath.","Hard one. I'd say {x}.","{x}, but only just."]),takes)+" "+mind.pick(["You?","And you?","What would you take?"])
	mind.asked = "either"
	out.worth = 2
	return true

## "what is 12 times 3" and "7+5".
static func _count(line: String) -> String:
	var words := line.replace("times","x").replace("multiplied by","x").replace("divided by","/").replace("plus","+").replace("minus","-").split(" ",false)
	for i in range(1,words.size()-1):
		if words[i] in ["x","+","-","/"] and words[i-1].is_valid_int() and words[i+1].is_valid_int() and words[i-1].length() < 7 and words[i+1].length() < 7:
			var a := int(words[i-1])
			var b := int(words[i+1])
			match words[i]:
				"x": return str(a*b)
				"+": return str(a+b)
				"-": return str(a-b)
				_: return "infinite trouble" if b == 0 else String.num(float(a)/b,2)
	return ""

static func _subject(words: PackedStringArray) -> String:
	var best := ""
	for word in words:
		if word not in STOP and word not in ["because","always","never","maybe","people","someone","everyone","everything","youre","cannot","really","going","doing","think"] and word.length() > best.length() and word.length() > 3:
			best = word
	return best

static func _recall(mind: Mind) -> String:
	var kept := mind.know()
	var parts: Array[String] = []
	if kept.name:
		parts.append("You're %s."%kept.name)
	if kept.likes:
		parts.append("You like %s."%(" and ".join(kept.likes.slice(0,2))))
	if kept.hates:
		parts.append("You can't stand %s."%kept.hates[0])
	if kept.facts.has("pet"):
		parts.append("You have a %s%s."%[kept.facts.pet," called "+kept.facts.petname if kept.facts.has("petname") else ""])
	if kept.facts.has("job"):
		parts.append("Your days are about %s."%kept.facts.job)
	if kept.facts.has("hometown"):
		parts.append("Where you grew up: %s."%kept.facts.hometown)
	if kept.facts.has("dream"):
		parts.append("Your dream: %s."%kept.facts.dream)
	if kept.facts.has("food"):
		parts.append("For food you'd pick %s."%kept.facts.food)
	if kept.plans:
		parts.append("And there's that %s coming up."%kept.plans[0][1])
	if kept.feels and kept.feels != "happy":
		parts.append("Last time you were %s. I hope that's over."%kept.feels)
	if parts.is_empty():
		return "I know your face, but you've never told me much. Start with your name." if kept.talks > 0 else "We've only just met. Tell me your name and one thing you love."
	while parts.size() > 1 and " ".join(parts).length() > LONGEST-30:
		parts.remove_at(parts.size()-2)
	return " ".join(parts)+" See? I listen."

static func _about(mind: Mind, other: Dictionary, words: PackedStringArray, world: Dictionary, out: Dictionary) -> void:
	if _any(words,["where","find","seen"]):
		var tag: String = world.get("where",{}).get(other.id,"")
		if tag:
			out.say = "%s? %s right now, last I saw."%[other.name,_cap(PLACES.get(tag,"Somewhere around here"))]
		else:
			for where: String in Cast.PLACES:
				if Cast.PLACES[where].any(func(one): return one.id == other.id):
					out.say = "%s is usually %s. %s"%[other.name,DISTRICT[where],"Not my corner of town." if where != world.get("place","") else "Can't be far."]
		return
	var feel: float = mind.regard.get(other.id,0.0)
	var job := String(other.job).left(1).to_lower()+String(other.job).substr(1)
	if feel > .45:
		out.say = mind.pick(["%s! One of my favourite people. %s.","I'd trust %s with my keys. %s, if you didn't know."])%[other.name,String(other.job)]
		out.react = "smile"
	elif feel < .05:
		out.say = mind.pick(["%s and I are... polite. The %s and me, we don't have much to say to each other.","%s. Talented, sure. But we don't always agree. It's the %s."])%[other.name,job]
		out.react = "tilt"
	else:
		out.say = mind.pick(["%s? Nice enough. The %s. We say hello.","I like %s. I just don't know the %s that well yet."])%[other.name,job]
	var news: Array = Lore.today(other.id,_day(world))
	if mind.heard.has(other.id) and mind.chance(.6):
		out.say += " "+mind.heard[other.id][1]
	elif not mind.told.has("about_"+other.id):
		mind.told["about_"+other.id] = true
		out.say += " "+mind.pick(["Have you heard?","And today, listen."])+" "+news[1]
	out.worth = 2

## Three things the player could say next, to tap instead of typing.
static func hints(mind: Mind, world: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if mind.serious > 0:
		return ["I'll talk to someone"]
	if mind.asked.begins_with("q:"):
		result.assign(Say.QUESTIONS[mind.asked.substr(2)].quick)
		return result
	if mind.asked.begins_with("went:"):
		return ["It went well","Not so good","Somewhere in between"]
	match mind.asked:
		"riddle": return ["Give me a hint","I give up"]
		"number": return [str(mind._rng.randi_range(1,6)),str(mind._rng.randi_range(7,13)),str(mind._rng.randi_range(14,20))]
		"feels": return ["I'm good","I'm a bit tired","I'm not so happy today"]
		"hard": return ["It's been a long week","I'd rather not say","Thanks for asking"]
		"either": return ["The first one","The second one"]
		"name": return []
	if mind.last_key and mind.last_key != "feels":
		result.append(["Tell me more","Why?","Really?"][mind._rng.randi()%3])
	var others: Array = world.get("where",{}).keys().filter(func(id): return id != mind.id)
	var starts := ["How was your day?","Tell me a story","Any gossip?","Ask me something","Tell me a joke","Do you know a riddle?","Let's play a game","What were you like as a child?","What's your dream?","What's your favourite food?","Give me some advice","Who's your best friend?","What are you thinking about?","Where are you from?","What are you proud of?","What do you think about love?","I challenge you!","Do you need anything?","I have a present for you"]
	if world.get("level",0) >= 1:
		starts += ["What are you afraid of?","Do you regret anything?","Do you remember me?","Would you go on a date with me?"]
	if world.get("level",0) >= 2:
		starts += ["Tell me a secret"]
	if others:
		starts.append("What do you think of %s?"%name_of(others[mind._rng.randi()%others.size()]))
	starts = starts.filter(func(one): return one not in mind.shown)
	while result.size() < 3 and starts:
		var next: String = starts.pop_at(mind._rng.randi()%starts.size())
		result.append(next)
		mind.shown.append(next)
	mind.shown = mind.shown.slice(-10)
	return result

# --------------------------------------------------------------- among themselves
## A talk between residents: [[0 or 1, line], ...]. It changes how they feel about each
## other, and things one of them knows travel on. With a third one near, [2, line], too.
static func exchange(a: Mind, b: Mind, world: Dictionary, third: Mind = null) -> Array:
	var like: float = (a.regard.get(b.id,0.0)+b.regard.get(a.id,0.0))*.5
	var known := a.know()
	var ways := ["news","news","gossip","gossip","ask","ask","ask","debate","debate","story","how","love","joke","part","plan"]
	if known.talks > 0 and (known.name or known.likes) and not b.heard.has("player"):
		ways = ["player","player","story"]
	elif like < .05 and a.chance(.4):
		ways = ["quarrel"]
	var way: String = ways[a._rng.randi()%ways.size()]
	for again in 3: # not the same kind of talk twice running
		if way == a.heard.get("way",""):
			way = ways[a._rng.randi()%ways.size()]
	a.heard["way"] = way
	var lines := _segment(way,a,b,world,like)
	if way != "quarrel" and like > .1 and a.chance(.55):
		# Friends do not stop after one subject.
		var next: String = ["ask","debate","gossip","story","plan"][a._rng.randi()%5]
		if next != way:
			var more := _segment(next,b,a,world,like)
			for line: Array in more:
				lines.append([1-line[0],line[1]])
	if third:
		lines.insert(mini(lines.size(),a._rng.randi_range(2,3)),[2,third.pick(Say.CHIME)])
		third.needs.company = maxf(0.0,third.needs.company-.2)
		third.chat = third._rng.randf_range(20.0,45.0)
	if way != "quarrel" and a.chance(.45):
		lines.append([1-lines[-1][0] if lines[-1][0] < 2 else 0,a.pick(Say.CLOSE)])
	if way == "quarrel":
		a.regard[b.id] = clampf(a.regard.get(b.id,0.0)-.03,-1.0,1.0)
	elif like >= 0.0:
		a.regard[b.id] = clampf(a.regard.get(b.id,0.0)+.04,-1.0,1.0)
		b.regard[a.id] = clampf(b.regard.get(a.id,0.0)+.04,-1.0,1.0)
	else: # a good talk mends something
		a.regard[b.id] = clampf(a.regard.get(b.id,0.0)+.02,-1.0,1.0)
	for one: Mind in [a,b]:
		one.needs.company = maxf(0.0,one.needs.company-.35)
		one.chat = one._rng.randf_range(16.0,42.0)
	return lines

static func _segment(way: String, a: Mind, b: Mind, world: Dictionary, like: float) -> Array:
	var part: String = Cast.part_of_day(world.get("hour",12.0))
	var known := a.know()
	var day := _day(world)
	match way:
		"news":
			var news := Lore.today(a.id,day)
			if a.heard.get("told_"+b.id,-1) == day:
				return _segment("debate",a,b,world,like)
			a.heard["told_"+b.id] = day
			b.heard[a.id] = [a.id,news[1]]
			return [[0,news[0]],[1,b.pick(["No! Really?","That can only happen to you.","And you tell me that just like that?","I'd have paid to see it.","Good things come in odd boxes."] if like > .0 else Say.COLD)],[0,a.pick(["I swear.","I'm still not over it.","That's my life, yes.","I had to tell someone."])]]
		"gossip":
			var others: Array = Mind.NATURE.keys().filter(func(id): return id != a.id and id != b.id)
			var about: String = others[a._rng.randi()%others.size()]
			var news := Lore.today(about,day)
			var feel: float = b.regard.get(about,0.0)
			b.heard[about] = [a.id,news[1]]
			return [[0,a.pick(["Have you heard? ","You didn't hear it from me. ","Listen to this. ",""])+news[1]],[1,b.pick(["That's so %s. I love it.","Give %s my best.","Of all people, %s!"] if feel > .3 else ["Of course. %s.","%s again? What a surprise.","I'd have to hear that from %s."])%name_of(about)],[0,a.pick(["Go and ask, if you don't believe me.","I'm only passing it on.","Isn't it good?","Don't say it was me."])]]
		"ask":
			var keys: Array = Say.ASK.keys().filter(func(key): return Say.NEED.get(key,0) == 0 or like > .45)
			var key: String = keys[a._rng.randi()%keys.size()]
			var lines := [[0,a.pick(Say.ASK[key])],[1,Lore.of(b.id)[key]],[0,a.pick(Say.HEARD if like > .0 else Say.COLD)]]
			if like > .2 and a.chance(.5):
				lines += [[1,b.pick(["And you?","Your turn.","Now you."])],[0,Lore.of(a.id)[key]]]
			return lines
		"debate":
			var mine: Array = Lore.of(a.id).keys().filter(func(key): return key.begins_with("*"))
			var both: Array = mine.filter(func(key): return Lore.of(b.id).has(key))
			var key: String = both[a._rng.randi()%both.size()] if a.chance(.6) else mine[a._rng.randi()%mine.size()]
			var lines := [[0,_intro(a,key)+" "+Lore.of(a.id)[key]]]
			if key in both:
				lines.append([1,b.pick(Say.AGREE if like > .3 else Say.DIFFER)+" "+Lore.of(b.id)[key]])
			else:
				lines.append([1,b.pick(["You always say that.","Hm. I'd never thought of it like that.","That's either wise or nonsense.","Who told you that?"])])
			lines.append([0,a.pick(["Think about it.","You'll thank me later.","I read it on a tram ticket.","Experience.","We're both right. Let's not tell anyone."])])
			return lines
		"story":
			# Something of their own: the same stories they tell the player.
			var topic: Dictionary = a.person.talk[a._rng.randi()%a.person.talk.size()]
			var turn: Array = topic.ask[a._rng.randi()%topic.ask.size()]
			if not b.heard.has(a.id):
				b.heard[a.id] = [a.id,"Ask about this one: %s."%String(topic.title).to_lower()]
			return [[0,topic.say],[1,turn[0]],[0,turn[1]]]
		"plan":
			var want: String = a.want()
			return [[0,{"rest":"I need to sit down. Join me?","company":"Stay a minute, I'm tired of my own company.","fun":"Let's go dancing later.","work":"I should be working right now."}[want]],
				[1,{"rest":"Go ahead, I'll keep you awake.","company":"I've got time.","fun":"Only if you pick the song.","work":"So should I. Look at us."}[want]],[0,a.pick(["Deal.","That's why I like you.","Say that again and I'll believe it."])]]
		"player":
			var who: String = known.name if known.name else "that newcomer"
			var what := "They like %s."%known.likes[0] if known.likes else "Friendly, if you ask me."
			b.heard["player"] = [a.id,"You like %s, right?"%known.likes[0] if known.likes else "Only good things."]
			return [[0,a.pick(["Have you met %s yet?","Do you know %s?"])%who],[1,b.pick(["Not properly. What are they like?","Only seen them walk past. Why?"])],[0,what],[1,b.pick(["Good to know.","Then I'll say hello."])]]
		"quarrel":
			var sore: String = a.nature.hates[a._rng.randi()%a.nature.hates.size()]
			return [[0,"I'm just saying, %s should be banned."%sore],[1,b.pick(["You say that about everything.","And who decides that? You?"])],[0,a.pick(["Somebody has to.","I knew you'd say that."])],[1,b.pick(["Let's agree to walk away.","Fine. Coffee's still on you."])]]
		"love":
			var love: String = a.nature.loves[a._rng.randi()%a.nature.loves.size()]
			var second := "Me too! Every single day." if love in b.nature.loves else b.pick(["You and %s. It's a love story.","I'll never understand %s, but I like how you talk about it."])%love
			return [[0,a.pick(["I can't stop thinking about %s.","You know what's underrated? I'd say %s.","Give me %s and I'm happy."])%love],[1,second],[0,a.pick(["Come with me next time.","One day you'll see."])]]
		"joke":
			return [[0,a.pick(Say.JOKES)],[1,b.pick(["That's terrible. Tell me another.","I'm walking away now.","Ha! No. Okay, ha."])]]
		"part":
			return [[0,{"morning":"Up already?","day":"Busy today?","evening":"Beautiful light, isn't it?","night":"Still awake?"}[part]],[1,feeling(b)],[0,a.pick(["Same here.","I know that one.","Then stay a while."])]]
	return [[0,a.pick(["How are you, %s?","%s! How's life?"])%b.person.name],[1,feeling(b)],[0,feeling(a)]]
