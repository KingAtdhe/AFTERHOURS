extends RefCounted
## Words for the residents. answer() reads whatever the player typed: it looks for what
## is meant, keeps what it learns, and answers out of the resident's own needs, mood,
## opinions and memories. exchange() lets two residents talk to each other. It is a set
## of rules on the device, no online service: it can misunderstand, and says so.
const Cast := preload("res://world/resident_cast.gd")
const Mind := preload("res://world/mind.gd")

## Where the hangouts are, in words.
const PLACES := {"cafe":"at Café Sol","terrace":"on the café terrace","plaza":"on the plaza","club":"at After Dark","luma":"in front of Luma","pier":"on the pier","bench":"on a bench","walk":"on the promenade","surf":"by the surf","sand":"on the sand","lounger":"on a lounger","fire":"by the fire","bar":"at the bar","sofa":"on the sofas","net":"at the volleyball net","garden":"in the garden","view":"at the railing with the view","pool":"by the pool"}
const DISTRICT := {"downtown":"downtown","coast":"at the beach","roof":"up on Halcyon Roof"}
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
const JOKES := ["I told the tram a joke once. It didn't stop.","Why did the lamp post apply for a day job? It was tired of the night shift.","I tried to write a book about standing still. It's going nowhere.","My umbrella and I broke up. It couldn't handle the pressure.","A pigeon asked me for directions. I said: you've got wings, figure it out."]

static func _words(text: String) -> PackedStringArray:
	var plain := ""
	for letter in text.to_lower().replace("’","'").replace("'",""):
		plain += letter if letter.to_lower() != letter.to_upper() or letter.is_valid_int() else " "
	return plain.split(" ",false)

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
			if word in ["and","but","because","so","when","if","or","too","very","much","lol","please"] or kept.size() >= most:
				break
			kept.append(word)
		while kept and kept[0] in ["to","the","a","an","really","it","that","this"]:
			kept.pop_front()
		if kept:
			return " ".join(kept)
	return ""

static func name_of(id: String) -> String:
	return Cast.find(id).get("name",id.capitalize())

static func _voice(mind: Mind, line: String) -> String:
	if not mind.chance(.28):
		return line
	var start: String = mind.nature.says[mind._rng.randi()%mind.nature.says.size()]
	var called: String = mind.know().name
	var plain: bool = start.ends_with(",") and not (line.begins_with("I ") or line.begins_with("I'") or (called != "" and line.begins_with(called)))
	return start+" "+(line.left(1).to_lower()+line.substr(1) if plain else line)

## Their own feelings, in the first person.
static func feeling(mind: Mind) -> String:
	var want := mind.want()
	if mind.needs[want] > .62:
		return mind.pick({"rest":["My feet are filing a complaint. I need to sit down soon.","Tired, to be honest. The good kind, but tired."],
			"company":["A bit lonely, actually. So this is nice.","I've been talking to myself all day. You're an improvement."],
			"fun":["Restless! I want to do something silly.","Bored, a little. Got any ideas?"],
			"work":["Busy head. There's a pile of things I should be doing.","I'm fine, I'm just avoiding my own to-do list."]}[want])
	if mind.mood > .35:
		return mind.pick(["Good, really good. One of those days that fits.","Happy. I don't even know why, and I'm not going to check.","Better than yesterday, and yesterday was fine."])
	if mind.mood < -.1:
		return mind.pick(["Not my best day. It'll pass, they always do.","A bit grey inside. Talking helps."])
	return mind.pick(["All right. Calm. You?","Can't complain. I tried, nobody listened.","Fine, thanks. And you?"])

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
	lines.append("I keep thinking about %s."%mind.nature.loves[absi(hash(str(world.get("minute",0))+mind.id))%mind.nature.loves.size()])
	return mind.pick(lines)

## What they say of their own accord when the player is near.
static func remark(mind: Mind, world: Dictionary) -> String:
	var kept := mind.know()
	var called: String = ", "+kept.name if kept.name else ""
	var lines := []
	if world.get("doing","") in ["dance","dance_two_step","dance_hands_up"]:
		lines += ["Look at you go%s!"%called,"Those are real moves."]
	elif world.get("doing","") == "sit_ground":
		lines += ["Comfortable down there?"]
	if kept.talks > 0:
		if kept.feels in ["sad","tired","stressed","lonely","sick","angry","worried","bored"]:
			lines += ["You said you were %s. Is it any better%s?"%[kept.feels,called]]
		if kept.likes:
			lines += ["Hey%s. I thought of you today. Somebody mentioned %s."%[called,kept.likes[0]]]
		if kept.facts.has("pet"):
			lines += ["How's the %s%s?"%[kept.facts.pet,called]]
		lines += ["Good to see you%s."%called,"Back again%s? Good."%called]
	for about: String in mind.heard:
		if about == "player":
			lines.append("%s told me about you. %s"%[name_of(mind.heard[about][0]),mind.heard[about][1]])
	if mind.needs.company > .55:
		lines += ["Got a minute? I could use a chat.","Hey, stay a moment!"]
	lines += [feeling(mind)]
	return mind.pick(lines)

# ------------------------------------------------------------ talking to the player
## world: {"hour", "place", "where": id -> spot tag, "doing"}.
## Returns {"say", "act": gesture or "", "do": "", "follow", "stay", "sit", "dance" or "bye", "worth": friendship}.
static func answer(mind: Mind, text: String, world: Dictionary) -> Dictionary:
	var words := _words(text)
	var line := " ".join(words)
	var kept := mind.know()
	var out := {"say":"","act":"","do":"","worth":1}
	var waiting := mind.asked
	mind.asked = ""
	if words.is_empty():
		out.say = mind.pick(["...You were going to say something?","Take your time."])
		out.worth = 0
		return out
	mind.needs.company = maxf(0.0,mind.needs.company-.12)
	# Somebody who may be in danger gets a plain and serious answer, never a joke.
	if _has(line,["kill myself","killing myself","suicide","suicidal","want to die","wanna die","end my life","hurt myself","hurting myself","cut myself","self harm","dont want to live","better off dead"]):
		out.say = "I'm glad you told me. I'm only a character in a game, so I can't help the way you deserve. Please talk to someone you trust right now, or call your local emergency number or a crisis line. You matter."
		return out
	# --- what the player tells about themselves
	var named := _after(line,["my name is","my names","call me","im called","i am called"],2)
	if named:
		mind.learn("name",named.get_slice(" ",0).capitalize())
		var also := _after(line,["i like","i love","i really like","i really love"])
		if also:
			mind.learn("likes",also)
		out.say = _voice(mind,mind.pick(["%s. That suits you. I'm %s.","%s! I'll remember that. %s, by the way."])%[kept.name,mind.person.name])
		out.act = "wave"
		out.worth = 2
		return out
	for pair: Array in [["sad",["sad","down","depressed","unhappy","crying","heartbroken"]],["tired",["tired","exhausted","sleepy"]],["stressed",["stressed","overwhelmed","burnt out"]],["lonely",["lonely","alone"]],["sick",["sick","ill"]],["angry",["angry","mad","furious"]],["worried",["worried","anxious","scared","nervous"]],["bored",["bored"]],["happy",["happy","great","amazing","excited","good","fine"]]]:
		for feel: String in pair[1]:
			if _has(line,["im "+feel,"i am "+feel,"i feel "+feel,"im so "+feel,"im very "+feel,"im really "+feel,"i am so "+feel,"feeling "+feel,"im a bit "+feel]):
				mind.learn("feels",pair[0])
				if pair[0] == "happy":
					out.say = mind.pick(["Good! Keep some of it for later.","Look at that face. It's contagious.","That's the best news I've had all day."])
					mind.mood = minf(1.0,mind.mood+.1)
				elif pair[0] == "bored":
					out.say = mind.pick(["Then let's do something. Come on, dance with me.","Bored? In this city? Walk with me, I'll fix that."])
				else:
					out.say = mind.pick(["I'm sorry you're feeling %s. Do you want to tell me what happened?","That's hard. You don't have to fix it tonight. What made you %s?","%s is allowed. Stay here a bit, no hurry."])
					out.say = out.say%pair[0] if out.say.contains("%s") else out.say
					out.say = out.say.left(1).to_upper()+out.say.substr(1)
					mind.asked = "why"
				out.worth = 2
				return out
	var liked := _after(line,["i like","i love","i really like","i really love","i enjoy","im into","i adore","my favourite is","my favorite is"])
	if liked and liked != "you":
		mind.learn("likes",liked)
		var shared: bool = mind.nature.loves.any(func(own): return _any(_words(own),Array(_words(liked)).filter(func(w): return w not in STOP)))
		if shared:
			out.say = mind.pick(["%s? Me too! Finally somebody with taste.","You like %s as well? We're going to get along."])%liked
			out.worth = 3
		else:
			out.say = _voice(mind,mind.pick(["%s, good. I'm keeping that in mind. What do you like about it?","%s? Tell me more, I know nothing about it.","I wouldn't have guessed %s. I like being wrong."])%liked)
			mind.asked = "why"
			out.worth = 2
		out.say = out.say.left(1).to_upper()+out.say.substr(1)
		return out
	var hated := _after(line,["i hate","i dont like","i cant stand","i dislike"])
	if hated and hated != "you":
		mind.learn("hates",hated)
		out.say = mind.pick(["Noted. No %s when you're around.","%s? Fair. My own list starts with "+mind.nature.hates[0]+".","I won't mention %s again. Starting now."])%hated
		out.say = out.say.left(1).to_upper()+out.say.substr(1)
		out.worth = 2
		return out
	var pet := ""
	for animal: String in ["cat","dog","rabbit","bird","hamster","horse","fish","parrot"]:
		if _has(line,["my "+animal,"have a "+animal,"got a "+animal,"have an "+animal]):
			pet = animal
	if pet:
		mind.learn("pet",pet)
		out.say = mind.pick(["You have a %s! What's the name? No, wait, let me guess. Captain.","A %s! Bring a photo next time, I'm serious."])%pet
		out.worth = 2
		return out
	var works := _after(line,["i work as","i work in","i work at","im studying","i study"],3)
	if works:
		mind.learn("job",works)
		out.say = mind.pick(["%s? Do you like it, or do you just do it well?","%s. I bet you've got stories."])%works
		out.say = out.say.left(1).to_upper()+out.say.substr(1)
		mind.asked = "why"
		out.worth = 2
		return out
	# --- what the player wants done
	if _has(line,["follow me","come with me","come along","walk with me","lets walk","lets go","come here"]):
		if mind.needs.rest > .8:
			out.say = "I'd love to, but my legs say no. Sit with me instead?"
		else:
			out.say = mind.pick(["Sure. Lead the way.","All right, I'm right behind you.","Finally, an adventure."])
			out.do = "follow"
			out.worth = 2
		return out
	if _has(line,["stop following","stay here","wait here","go away","leave me alone"]):
		out.say = mind.pick(["Okay. I'll be around.","Understood. No hard feelings."])
		out.do = "stay"
		out.worth = 0
		return out
	if _has(line,["dance with me","lets dance","want to dance","wanna dance","can you dance","dance"]) and words.size() < 7:
		mind.needs.fun = 0.0
		out.say = mind.pick(["You start, I'll make it look good.","Yes! Quick, before I think about it.","Only if nobody films it."])
		out.do = "dance"
		out.worth = 2
		return out
	if _has(line,["sit down","sit with me","take a seat","have a seat"]):
		out.say = mind.pick(["Good idea. My feet agree.","With pleasure."])
		out.do = "sit"
		return out
	# --- questions about others and places
	for place: Array in Cast.PLACES.values():
		for other: Dictionary in place:
			if other.id != mind.id and String(other.name).to_lower() in words:
				return _about(mind,other,words,world,out)
	if _has(line,["who are you","your name","about yourself","about you","who you are","your story"]):
		out.say = "%s. %s. I like %s, and I can't stand %s."%[mind.person.name,mind.person.job,mind.nature.loves[0],mind.nature.hates[0]]
		if not kept.name:
			out.say += " And you are?"
			mind.asked = "name"
		return out
	if _has(line,["remember me","know me","my name","who am i","what do you know about me","remember about me"]):
		out.say = _recall(mind)
		out.worth = 2 if kept.talks > 0 else 1
		return out
	if _has(line,["are you real","are you a bot","are you ai","are you an ai","are you human","are you a robot","are you a player"]):
		out.say = "I'm a resident, I belong to this city. No person behind me. But I do remember what you tell me."
		return out
	if _has(line,["how are you","how you doing","how are things","whats up","wassup","how do you feel","hows it going","you okay","you ok"]):
		out.say = feeling(mind)
		mind.asked = "feels"
		return out
	if _has(line,["what are you thinking","your mind","thinking about","penny for"]):
		out.say = _voice(mind,mind.pick(["About %s, mostly.","%s. It won't leave me alone today."])%mind.nature.loves[mind._rng.randi()%mind.nature.loves.size()])
		out.say = out.say.left(1).to_upper()+out.say.substr(1)
		return out
	if _has(line,["what are you doing","what you doing","why are you here","what brings you"]):
		out.say = {"rest":"Resting. It's an underrated activity.","company":"Hoping somebody would come by. It worked.","fun":"Looking for trouble. The small, harmless kind.","work":"Pretending to be on a break from work."}[mind.want()]
		return out
	if _has(line,["what time","the time","how late"]):
		out.say = "About %d:%02d. %s"%[int(world.get("hour",12.0)),int(fmod(world.get("hour",12.0),1.0)*60.0),{"morning":"Early, if you ask me.","day":"The middle of everything.","evening":"The best part starts now.","night":"Late enough for honest answers."}[Cast.part_of_day(world.get("hour",12.0))]]
		return out
	if _has(line,["what should i do","what can i do","im new","any tips","recommend","where should i go","anything to do","help me"]):
		out.say = mind.pick(["Take a job from one of the pins, spend it at Luma, and dance it off at After Dark.","Go to the beach before sunset. Then come back and tell me about it.","Talk to people. Everyone here has a story they only tell the third time.","Take the lift to Halcyon Roof at night. Don't look at your phone for ten minutes."])
		return out
	if _has(line,["joke","make me laugh","something funny"]):
		out.say = mind.pick(JOKES)
		out.act = "laugh"
		return out
	if _has(line,["do you like me","are we friends","be my friend","friends with me"]):
		out.say = mind.pick(["We're getting there. Come by more often.","Would I tell you all this otherwise?"]) if kept.talks < 6 else mind.pick(["Of course we are%s."%(", "+kept.name if kept.name else ""),"You're one of my people. That's settled."])
		out.worth = 2
		return out
	if _has(line,["i love you","marry me","kiss me","will you date","go out with me","be my girlfriend","be my boyfriend"]):
		out.say = mind.pick(["That's sweet. I'm better as a friend, though. A loud, loyal one.","You're lovely. Let's stay the kind of friends who share dessert."])
		return out
	if _any(words,["stupid","ugly","idiot","dumb","loser","shut","fuck","bitch","asshole"]) or _has(line,["i hate you","you suck"]):
		mind.mood = maxf(-1.0,mind.mood-.25)
		out.say = mind.pick(["That wasn't kind. Try again when you mean me, not your day.","Ouch. I'll give you a second go at that.","No. You don't get to talk to me like that."])
		out.worth = 0
		return out
	if _any(words,["sorry","apologise","apologize"]):
		mind.mood = minf(1.0,mind.mood+.2)
		out.say = mind.pick(["Thank you. Forgotten.","It's all right. Takes more to say it than people think."])
		return out
	if _has(line,["you look","beautiful","pretty","handsome","nice outfit","cool outfit","youre cool","you are cool","youre nice","you are nice","youre funny","you are funny"]):
		mind.mood = minf(1.0,mind.mood+.15)
		out.say = mind.pick(["Oh, stop. No, actually, go on.","Thank you! I'm going to be unbearable all day now.","That's kind. I'll keep it."])
		out.act = "heart_hands" if mind.nature.warm > .75 else ""
		out.worth = 2
		return out
	if _any(words,["thanks","thank","thx","cheers"]):
		out.say = mind.pick(["Any time.","Don't mention it.","You're welcome. Really."])
		return out
	if _any(words,["bye","goodbye","cya","later","goodnight"]) or _has(line,["good night","see you","got to go","gotta go","have to go"]):
		out.say = mind.person.bye
		out.act = "wave"
		out.do = "bye"
		return out
	# --- an answer to the question they asked before
	if waiting == "name" and words.size() <= 3:
		mind.learn("name",words[-1].capitalize())
		out.say = mind.pick(["Nice to meet you, %s.","%s. Good. I'm bad with faces, but I keep names."])%kept.name
		out.worth = 2
		return out
	if _any(words,["hi","hello","hey","hiya","yo","morning","evening"]) and words.size() <= 4:
		out.say = ("%s! " %kept.name if kept.name else "")+mind.person.hello[Cast.part_of_day(world.get("hour",12.0))]
		out.act = "wave"
		return out
	# --- the answer to "what happened?"
	if waiting == "why" and kept.feels in ["sad","tired","stressed","lonely","sick","angry","worried"] and words.size() > 2:
		out.say = mind.pick(["That sounds hard. I'd have felt the same.","No wonder. Be a little kinder to yourself tonight than you have to be.","Thank you for telling me. You don't have to carry that around alone.","Ugh. I'm on your side, for what it's worth."])
		mind.learn("last",_subject(words))
		out.worth = 3
		return out
	# --- what they know most about
	for topic: Dictionary in mind.person.talk:
		var marks := Array(_words(topic.title)).filter(func(w): return w not in STOP and w not in ["her","his"] and w.length() > 2)
		if marks.any(func(mark): return mark in words or (mark.ends_with("s") and mark.trim_suffix("s") in words) or mark+"s" in words):
			out.say = topic.say
			out.worth = 2
			return out
	for subject: String in SUBJECTS:
		if _any(words,SUBJECTS[subject][0]):
			var own: Array = mind.nature.loves.filter(func(love): return _any(_words(love),SUBJECTS[subject][0]+[subject]))
			out.say = "You're asking the right one: I love %s. You too?"%own[0] if own else _voice(mind,mind.pick(SUBJECTS[subject][1]))
			mind.learn("last",subject)
			return out
	if waiting in ["why","feels"] or words.size() > 6:
		var big := _subject(words)
		out.say = mind.pick(["That makes sense. Thanks for telling me.","I see. I'd probably feel the same.","Hm. And what would make it better?","I'm listening. Go on."]) if not big else mind.pick(["So it's about %s, really. I get that.","You said %s. Is that the part that matters most?","%s... I'll be thinking about that later."])%big
		out.say = out.say.left(1).to_upper()+out.say.substr(1)
		mind.asked = "why" if out.say.ends_with("?") else ""
		if big:
			mind.learn("last",big)
		out.worth = 2
		return out
	if _any(words,["yes","yeah","yep","sure"]):
		out.say = mind.pick(["Good. I like a clear yes.","Then that's settled."])
		return out
	if _any(words,["no","nope","nah"]):
		out.say = mind.pick(["Fair enough.","Honest. Good."])
		return out
	# --- not understood: say so, and turn it into something
	var left := _subject(words)
	if text.strip_edges().ends_with("?"):
		out.say = mind.pick(["I honestly don't know. What would you say?","That one's above me. Ask me about %s instead."%mind.nature.loves[0],"Good question. I don't have an answer, only opinions."])
	elif left:
		out.say = mind.pick(["%s? I'm not sure I follow. Tell me more.","I don't know much about %s. Teach me?","Hm, %s. What about it?"])%left
		out.say = out.say.left(1).to_upper()+out.say.substr(1)
		mind.asked = "why"
	else:
		out.say = mind.pick(["I didn't quite catch that. Say it another way?","Hm? My head was full of %s for a second."%mind.nature.loves[0]])
	return out

static func _subject(words: PackedStringArray) -> String:
	var best := ""
	for word in words:
		if word not in STOP and word.length() > best.length() and word.length() > 3:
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
		parts.append("You have a %s."%kept.facts.pet)
	if kept.facts.has("job"):
		parts.append("Your days are about %s."%kept.facts.job)
	if kept.feels and kept.feels != "happy":
		parts.append("Last time you were %s. I hope that's over."%kept.feels)
	if parts.is_empty():
		return "I know your face, but you've never told me much. Start with your name." if kept.talks > 0 else "We've only just met. Tell me your name and one thing you love."
	return " ".join(parts)+" See? I listen."

static func _about(mind: Mind, other: Dictionary, words: PackedStringArray, world: Dictionary, out: Dictionary) -> Dictionary:
	if _any(words,["where","find","seen"]):
		var tag: String = world.get("where",{}).get(other.id,"")
		if tag:
			out.say = "%s? %s right now, last I saw."%[other.name,PLACES.get(tag,"Somewhere around here").left(1).to_upper()+PLACES.get(tag,"Somewhere around here").substr(1)]
		else:
			for where: String in Cast.PLACES:
				if Cast.PLACES[where].any(func(one): return one.id == other.id):
					out.say = "%s is usually %s. Not my corner of town."%[other.name,DISTRICT[where]]
		return out
	var feel: float = mind.regard.get(other.id,0.0)
	var job := String(other.job).left(1).to_lower()+String(other.job).substr(1)
	if feel > .45:
		out.say = mind.pick(["%s! One of my favourite people. %s.","I'd trust %s with my keys. %s, if you didn't know."])%[other.name,String(other.job)]
	elif feel < .05:
		out.say = mind.pick(["%s and I are... polite. The %s and me, we don't have much to say to each other.","%s. Talented, sure. But we don't always agree. It's the %s."])%[other.name,job]
	else:
		out.say = mind.pick(["%s? Nice enough. The %s. We say hello.","I like %s. I just don't know the %s that well yet."])%[other.name,job]
	if mind.heard.has(other.id):
		out.say += " "+mind.heard[other.id][1]
	return out

# --------------------------------------------------------------- among themselves
## A short talk between two residents: [[0 or 1, line], ...]. It changes how they feel
## about each other, and things one of them knows travel on to the other.
static func exchange(a: Mind, b: Mind, world: Dictionary) -> Array:
	var lines := []
	var like: float = (a.regard.get(b.id,0.0)+b.regard.get(a.id,0.0))*.5
	var part: String = Cast.part_of_day(world.get("hour",12.0))
	var known := a.know()
	var ways := ["story","story","story","how","love","joke","part","opinion","plan"]
	if known.talks > 0 and (known.name or known.likes) and not b.heard.has("player"):
		ways = ["player","player","story"]
	elif like < .05 and a.chance(.5):
		ways = ["quarrel"]
	var way: String = ways[a._rng.randi()%ways.size()]
	if way == a.heard.get("way","") : # not the same kind of talk twice running
		way = ways[a._rng.randi()%ways.size()]
	a.heard["way"] = way
	match way:
		"story":
			# Something of their own: the same stories they tell the player.
			var topic: Dictionary = a.person.talk[a._rng.randi()%a.person.talk.size()]
			var turn: Array = topic.ask[a._rng.randi()%topic.ask.size()]
			lines = [[0,topic.say],[1,turn[0]],[0,turn[1]]]
			b.heard[a.id] = [a.id,"Ask about this one: %s."%String(topic.title).to_lower()]
		"opinion":
			var about: String = SUBJECTS.keys()[a._rng.randi()%SUBJECTS.size()]
			var views: Array = SUBJECTS[about][1].duplicate()
			var first: String = a.pick(views)
			views.erase(first)
			lines = [[0,first],[1,b.pick(["You always say that.","Hm. I'd never thought of it like that.","That's either wise or nonsense.","Who told you that?"])],[0,a.pick(["Think about it.","You'll thank me later.","I read it on a tram ticket.","Experience."])]]
		"plan":
			var want: String = a.want()
			lines = [[0,{"rest":"I need to sit down. Join me?","company":"Stay a minute, I'm tired of my own company.","fun":"Let's go dancing later.","work":"I should be working right now."}[want]],
				[1,{"rest":"Go ahead, I'll keep you awake.","company":"I've got time.","fun":"Only if you pick the song.","work":"So should I. Look at us."}[want]],[0,a.pick(["Deal.","That's why I like you.","Say that again and I'll believe it."])]]
		"player":
			var who: String = known.name if known.name else "that newcomer"
			var what := "They like %s."%known.likes[0] if known.likes else "Friendly, if you ask me."
			lines = [[0,a.pick(["Have you met %s yet?","Do you know %s?"])%who],[1,b.pick(["Not properly. What are they like?","Only seen them walk past. Why?"])],[0,what],[1,b.pick(["Good to know.","Then I'll say hello."])]]
			b.heard["player"] = [a.id,"You like %s, right?"%known.likes[0] if known.likes else "Only good things."]
		"quarrel":
			var sore: String = a.nature.hates[a._rng.randi()%a.nature.hates.size()]
			lines = [[0,"I'm just saying, %s should be banned."%sore],[1,b.pick(["You say that about everything.","And who decides that? You?"])],[0,a.pick(["Somebody has to.","I knew you'd say that."])],[1,b.pick(["Let's agree to walk away.","Fine. Coffee's still on you."])]]
			a.regard[b.id] = clampf(a.regard.get(b.id,0.0)-.03,-1.0,1.0)
			like = -1.0
		"love":
			var love: String = a.nature.loves[a._rng.randi()%a.nature.loves.size()]
			var both: bool = love in b.nature.loves
			lines = [[0,a.pick(["I can't stop thinking about %s.","You know what's underrated? I'd say %s.","Give me %s and I'm happy."])%love],[1,"Me too! Every single day." if both else b.pick(["You and %s. It's a love story.","I'll never understand %s, but I like how you talk about it."])%love],[0,a.pick(["Come with me next time.","One day you'll see."])]]
			b.heard[a.id] = [a.id,"Never stops talking about %s."%love]
		"joke":
			lines = [[0,a.pick(JOKES)],[1,b.pick(["That's terrible. Tell me another.","I'm walking away now.","Ha! No. Okay, ha."])]]
		"part":
			lines = [[0,{"morning":"Up already?","day":"Busy today?","evening":"Beautiful light, isn't it?","night":"Still awake?"}[part]],[1,feeling(b)],[0,a.pick(["Same here.","I know that one.","Then stay a while."])]]
		_:
			lines = [[0,a.pick(["How are you, %s?","%s! How's life?"])%b.person.name],[1,feeling(b)],[0,feeling(a)]]
	if like >= 0.0:
		a.regard[b.id] = clampf(a.regard.get(b.id,0.0)+.04,-1.0,1.0)
		b.regard[a.id] = clampf(b.regard.get(a.id,0.0)+.04,-1.0,1.0)
	for one: Mind in [a,b]:
		one.needs.company = maxf(0.0,one.needs.company-.35)
		one.chat = one._rng.randf_range(16.0,42.0)
	return lines
