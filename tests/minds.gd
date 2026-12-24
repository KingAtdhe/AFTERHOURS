extends SceneTree
## The residents' minds: what they understand, what they remember, that they never
## answer with nothing, that their needs move them, and that saved memories are safe.
const Mind := preload("res://world/mind.gd")
const Talk := preload("res://world/talk.gd")
const Cast := preload("res://world/resident_cast.gd")

func _initialize() -> void:
	for step: Callable in [_everybody,_understands,_remembers,_careful,_needs,_together,_files]:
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
	return "" if a.regard.rafael > .6 else "Friends do not grow closer"

func _files() -> String:
	Mind.forget_everything()
	_mind("bea").learn("likes","low tide")
	Mind.save()
	Mind._store = {}
	Mind._loaded = false
	if _mind("bea").know().likes != ["low tide"]:
		return "Memories are not saved"
	for bad: String in ["","[]","{\"bea\":4}","{\"bea\":{\"likes\":[1,{}],\"facts\":[],\"talks\":\"x\",\"name\":7}}","{"]:
		var file := FileAccess.open(Mind.FILE,FileAccess.WRITE)
		file.store_string(bad)
		file.close()
		Mind._store = {}
		Mind._loaded = false
		var kept := _mind("bea").know()
		if kept.likes != [] or kept.talks != 0 or kept.name != "":
			return "Bad memories were believed: "+bad
	return ""
