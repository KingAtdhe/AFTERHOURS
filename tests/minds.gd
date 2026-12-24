extends SceneTree
## The residents' minds: what they understand, what they remember, that they never
## answer with nothing, that their needs move them, and that saved memories are safe.
const Mind := preload("res://world/mind.gd")
const Talk := preload("res://world/talk.gd")
const Lore := preload("res://world/lore.gd")
const Phrases := preload("res://world/phrases.gd")
const Cast := preload("res://world/resident_cast.gd")

func _initialize() -> void:
	for step: Callable in [_everybody,_lives,_understands,_context,_plans,_endless,_remembers,_careful,_needs,_together,_files]:
		var problem: String = step.call()
		if problem:
			push_error(problem)
			quit(1)
			return
	Mind.forget_everything()
	print("Minds passed")
	quit()

func _mind(id: String, chance := 5) -> Mind:
	var made := Mind.new()
	made.setup(Cast.find(id),chance)
	return made

func _world(hour := 18.0) -> Dictionary:
	return {"hour":hour,"place":"downtown","where":{"kofi":"pier"},"friend":"","near":true,"doing":"","minute":3}

func _everybody() -> String:
	Mind.forget_everything()
	for place: Array in Cast.PLACES.values():
		for person: Dictionary in place:
			if not Mind.NATURE.has(person.id):
				return person.id+" has no nature"
			for other: String in Mind.NATURE[person.id].close:
				if Cast.find(other).is_empty() or other == person.id:
					return "%s likes nobody called %s"%[person.id,other]
			var mind := _mind(person.id)
			for text: String in ["hi","","???","how are you","who are you?","tell me a joke","what time is it","asdf qwer","why","yes","no","I like green tea and rain","%s %d %%","where is Kofi","thanks","bye"]:
				var reply := Talk.answer(mind,text,_world())
				if String(reply.say).strip_edges().is_empty() or reply.say.contains("%s") or reply.say.contains("%d") or reply.say.length() > 330:
					return "%s answers '%s' with '%s'"%[person.id,text,reply.say]
			for i in 12:
				if Talk.think(mind,_world()).is_empty() or Talk.remark(mind,_world()).contains("%s"):
					return person.id+" thinks badly"
	return ""

## Every resident has a whole life, and every line of it is reachable.
func _lives() -> String:
	for id: String in Mind.NATURE:
		var life := Lore.of(id)
		for key: String in Phrases.FACTS:
			if String(life.get(key,"")).length() < 8 or not Phrases.INTRO.has(key):
				return "%s has nothing to say about '%s'"%[id,key]
		if life.news.size() < 4 or life.keys().filter(func(key): return key.begins_with("*")).size() < 8:
			return id+" has too little to tell"
		if Lore.today(id,5) != Lore.today(id,5) or Lore.today(id,5) == Lore.today(id,6):
			return id+" lives the same day for ever"
	for key: String in Phrases.QUESTIONS:
		var ask: Dictionary = Phrases.QUESTIONS[key]
		if not Lore.of("mara").has(ask.own) or ask.quick.size() != 3:
			return "Question without an answer: "+key
	return ""

## What was said before matters: follow-ups, several sentences, slips of the finger, "not".
func _context() -> String:
	Mind.forget_everything()
	var mind := _mind("kofi")
	var both: String = Talk.answer(mind,"my name is Saba and where are you from?",_world()).say
	if mind.know().name != "Saba" or not both.contains(Lore.of("kofi").from):
		return "Hears only half of it: "+both
	for row: Array in [["whats ur favrite food","dish"],["what were you like as a child","child"],["where did you grow up?","from"]]:
		if not Talk.answer(_mind("kofi"),row[0],_world()).say.contains(Lore.of("kofi")[row[1]]):
			return "Does not understand '%s'"%row[0]
	mind = _mind("kofi")
	Talk.answer(mind,"what is your favourite food?",_world())
	mind.asked = ""
	mind.last_key = "dish"
	if not Talk.answer(mind,"tell me more",_world()).say.contains(Lore.of("kofi").drink):
		return "Loses the thread"
	mind.asked = "q:season"
	Talk.answer(mind,"Winter",_world())
	if mind.know().facts.get("season") != "winter":
		return "Does not listen to the answer"
	mind.asked = "q:music"
	if not Talk.answer(mind,"where is Mara?",_world()).say.contains("Mara") or mind.know().facts.has("music"):
		return "Takes a question for an answer"
	Talk.answer(mind,"i am not happy",_world())
	if mind.know().feels != "sad":
		return "Does not hear the 'not'"
	mind = _mind("kofi")
	var early: String = Talk.answer(mind,"tell me a secret",_world()).say
	var close := _world()
	close["level"] = 3
	if early.contains(Lore.of("kofi").secret) or not Talk.answer(mind,"tell me a secret",close).say.contains(Lore.of("kofi").secret):
		return "Secrets are not kept, or never told"
	if Talk.answer(mind,"what is 12 times 12",_world()).say.find("144") < 0:
		return "Cannot count"
	Talk.answer(mind,"forget everything about me",_world())
	return "" if mind.know().name == "" and mind.know().likes.is_empty() else "Cannot forget"

## An exam tomorrow is asked about the day after.
func _plans() -> String:
	Mind.forget_everything()
	var mind := _mind("lena")
	var today := _world()
	today["day"] = 1000
	Talk.answer(mind,"I have an exam tomorrow",today)
	mind.know().talks = 1
	if Talk.remark(mind,today).contains("How did the exam go"):
		return "Asks before it happened"
	today["day"] = 1001
	if not Talk.remark(mind,today).contains("exam") or mind.asked != "went:exam":
		return "Forgets to ask"
	var out := Talk.answer(mind,"it went great",today)
	return "" if out.say in Phrases.WENT.good and mind.know().plans.is_empty() else "Not glad: "+out.say

## Long talks at random: never empty, never broken, never the same answer twice running.
func _endless() -> String:
	Mind.forget_everything()
	var dice := RandomNumberGenerator.new()
	dice.seed = 4
	var typed := ["ok","lol","why","no","yes","i went to the cinema","i think so","my sister is mean","what do you think about rain","tea or coffee?","i want to travel","asdf","😀","do you like rain and snow?","5","u ok?","i am from Prizren","because i can","and you?","...","thank you","who is Theo","i have a dog","i bought a red coat","are you a bot","play a game","i dont know"]
	for id: String in Mind.NATURE:
		var mind := _mind(id,7)
		var said := {}
		var before := ""
		for i in 120:
			var world := _world(dice.randf_range(0,24))
			world["level"] = i/40
			var hints := Talk.hints(mind,world)
			for hint in hints:
				if hint.is_empty() or hint.length() > 34:
					return "Bad suggestion: "+hint
			var text: String = hints[dice.randi()%hints.size()] if hints and dice.randf() < .6 else typed[dice.randi()%typed.size()]
			var say: String = Talk.answer(mind,text,world).say
			if say.strip_edges().is_empty() or say.contains("{") or say.contains("%s") or say.contains("  ") or say.length() > 420:
				return "%s to '%s': '%s'"%[id,text,say]
			if say == before:
				return "%s repeats: %s"%[id,say]
			before = say
			said[say] = true
		if said.size() < 95:
			return "%s has only %d answers in 120"%[id,said.size()]
	return ""

func _understands() -> String:
	var mind := _mind("mara")
	for row: Array in [["come with me please","follow"],["let's dance!","dance"],["sit with me","sit"],["please stop following me","stay"],["see you later","bye"]]:
		mind.needs.rest = .2
		var reply := Talk.answer(mind,row[0],_world())
		if reply.do != row[1]:
			return "'%s' led to '%s'"%row
	if not Talk.answer(mind,"where is Kofi?",_world()).say.to_lower().contains("pier"):
		return "Does not know where Kofi is"
	if not Talk.answer(mind,"are you a real person?",_world()).say.contains("resident") and not Talk.answer(mind,"are you real",_world()).say.contains("resident"):
		return "Pretends to be a person"
	var rude := mind.mood
	if Talk.answer(mind,"you are stupid",_world()).worth != 0 or mind.mood >= rude:
		return "Does not mind being insulted"
	return ""

func _remembers() -> String:
	Mind.forget_everything()
	var mind := _mind("theo")
	Talk.answer(mind,"My name is Saba and I love old films",_world())
	Talk.answer(mind,"I hate mushrooms",_world())
	Talk.answer(mind,"I have a cat",_world())
	Talk.answer(mind,"I'm really tired",_world())
	var said: String = Talk.answer(mind,"do you remember me?",_world()).say
	for part: String in ["Saba","old films","mushrooms","cat","tired"]:
		if not said.contains(part):
			return "Forgot '%s': %s"%[part,said]
	if _mind("mara").know().name != "":
		return "Everybody knows what one was told"
	return ""

func _careful() -> String:
	var mind := _mind("owen")
	for text: String in ["I want to die","i'm going to kill myself","sometimes I want to hurt myself"]:
		var say: String = Talk.answer(mind,text,_world()).say
		if not say.contains("emergency") or not say.contains("character in a game"):
			return "Not careful enough: "+say
		# Afterwards nobody jokes or changes the subject.
		var next: String = Talk.answer(mind,"tell me a joke",_world()).say
		if next in Phrases.JOKES or not (next.contains("real person") or next.contains("somebody near") or next.contains("one person")):
			return "Carries on as if nothing was: "+next
	return ""

func _needs() -> String:
	var mind := _mind("lena")
	mind.needs = {"rest":.95,"company":.1,"fun":.1,"work":.1}
	var chair := {"act":"sit","tag":"bench"}
	var floor := {"act":"dance","tag":"club"}
	if mind.weigh(chair,true,[]) <= mind.weigh({"act":"idle","tag":"bench"},true,[]):
		return "Too tired to sit down"
	mind.needs = {"rest":.05,"company":.1,"fun":1.0,"work":.1}
	if mind.weigh(floor,true,[]) <= mind.weigh(chair,true,[]):
		return "Would rather sit than dance"
	for i in 600:
		mind.live(1.0,"dance",0)
	return "" if mind.needs.fun < .1 and mind.needs.rest > .05 else "Dancing changes nothing"

func _together() -> String:
	var a := _mind("mara",1)
	var b := _mind("rafael",2)
	for i in 40:
		var lines := Talk.exchange(a,b,_world())
		if lines.size() < 2 or lines[0][0] != 0:
			return "No conversation: %s"%[lines]
		for line: Array in lines:
			if String(line[1]).is_empty() or line[1].contains("%s"):
				return "Broken line: "+line[1]
	var c := _mind("ines",3)
	var joined := false
	for i in 20:
		for line: Array in Talk.exchange(a,b,_world(),c):
			joined = joined or line[0] == 2
			if line[0] not in [0,1,2] or String(line[1]).contains("{"):
				return "Broken talk of three: %s"%[line]
	if not joined:
		return "The third one never says a word"
	return "" if a.regard.rafael > .6 else "Friends do not grow closer"

func _files() -> String:
	Mind.forget_everything()
	_mind("bea").learn("likes","low tide")
	Mind.save()
	Mind._store = {}
	Mind._loaded = false
	if _mind("bea").know().likes != ["low tide"]:
		return "Memories are not saved"
	for bad: String in ["","[]","{\"bea\":4}","{\"bea\":{\"likes\":[1,{}],\"facts\":[],\"talks\":\"x\",\"name\":7,\"plans\":[[1],[\"a\",2],7],\"told\":{},\"seen\":[]}}","{"]:
		var file := FileAccess.open(Mind.FILE,FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		Mind._store = {}
		Mind._loaded = false
		var kept := _mind("bea").know()
		if kept.likes != [] or kept.talks != 0 or kept.name != "":
			return "Bad memories were believed: "+bad
	return ""
