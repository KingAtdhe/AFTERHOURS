extends "res://play/round.gd"
## The city quiz: eight questions made from what is written about the city and its people
## (world/resident_cast.gd, mind.gd, places). The resident answers too; quick right
## answers count more. Nothing is asked that the game itself does not know.
const Cast := preload("res://world/resident_cast.gd")
const Mind := preload("res://world/mind.gd")
const COUNT := 8
const SECONDS := 12.0
const WHERE := {"downtown":"Downtown","coast":"the Coastline","roof":"Halcyon Roof"}
var questions: Array = []        # [question, [answers], index of the right one, a word more]
var index := -1
var stage := "intro"             # intro, ask, told, over
var time := 0.0
var scores := [0,0]
var picks := [-1,-1]
var _their_time := 5.0
var _their_pick := -1
var right := 0
var _panel: PanelContainer
var _answers: Array[Button] = []
var _clock_bar: Kit.Bar
var _note: Label


func begin() -> void:
	cast()
	face_off(1.7)
	var eye := clear_view(centre.origin+Vector3.UP*1.2,centre.basis.x,[0.0,PI,.5,-.5,PI-.5,PI+.5],2.6,.25)
	var way := ((eye-centre.origin)*Vector3(1,0,1)).normalized()
	# Both on the right of the picture, the questions on the left.
	var side := way.cross(Vector3.UP)
	view(centre.origin+way*3.2+Vector3.UP*1.45,centre.origin+Vector3.UP*1.12+side*.80,44.0,8.0)
	questions = make(dice,COUNT)
	for one: Figure in people: one.act("")
	word("City quiz",Kit.LIME,1.2)
	say(["I never know these.","I read a lot.","I live here, you know."][strength])


# ---------------------------------------------------------------- the questions

static func everybody() -> Array:
	var all := []
	for place: String in Cast.PLACES:
		for person: Dictionary in Cast.PLACES[place]:
			all.append(person.merged({"place":place}))
	return all


static func make(dice_: RandomNumberGenerator, count: int) -> Array:
	var people_ := everybody()
	var pool := []
	for person: Dictionary in people_:
		var nature: Dictionary = Mind.NATURE.get(person.id,Mind.PLAIN)
		var others := people_.filter(func(one): return one.id != person.id)
		pool.append(["job",person.id,"What does %s do?"%person.name,person.job,others.map(func(one): return one.job)])
		pool.append(["who",person.id,"Who is this: %s?"%person.job,person.name,others.map(func(one): return one.name)])
		if WHERE.has(person.place):
			pool.append(["place",person.id,"Where do you usually meet %s?"%person.name,WHERE[person.place],WHERE.values()+["at sea"]])
		for thing: String in nature.loves.slice(0,2):
			if others.any(func(one): return thing in Mind.NATURE.get(one.id,Mind.PLAIN).loves): continue
			pool.append(["loves",person.id,"Who loves %s?"%thing,person.name,others.map(func(one): return one.name)])
		for thing: String in nature.hates.slice(0,1):
			if others.any(func(one): return thing in Mind.NATURE.get(one.id,Mind.PLAIN).hates): continue
			pool.append(["hates",person.id,"Who cannot stand %s?"%thing,person.name,others.map(func(one): return one.name)])
	var stops := {"downtown":["Café Sol","Luma","West Pier","After Dark"],"coast":["Tide Club","Coral Beach","Sun Deck"],"roof":["Glass Pool","Fire Lounge","Lantern Garden"]}
	for place: String in stops:
		for stop: String in stops[place]:
			pool.append(["stop",stop,"Where is %s?"%stop,WHERE[place],WHERE.values()+["at sea"]])
	var result := []
	var used := {}
	while result.size() < count and not pool.is_empty():
		var at := dice_.randi()%pool.size()
		var row: Array = pool[at]
		pool.remove_at(at)
		if used.has(row[1]) or used.get(row[0],0) >= 2: continue
		used[row[1]] = true
		used[row[0]] = used.get(row[0],0)+1
		var wrong: Array = []
		for one: Variant in row[4]:
			if one != row[3] and one not in wrong: wrong.append(one)
		var answers := [row[3]]
		while answers.size() < 4 and not wrong.is_empty():
			var k := dice_.randi()%wrong.size()
			answers.append(wrong[k])
			wrong.remove_at(k)
		for k in range(answers.size()-1,0,-1):
			var j := dice_.randi()%(k+1)
			var keep: Variant = answers[k]
			answers[k] = answers[j]
			answers[j] = keep
		result.append([row[2],answers,answers.find(row[3]),row[1]])
	return result


# --------------------------------------------------------------------- the round

func _ask() -> void:
	index += 1
	stage = "ask"
	time = 0.0
	picks = [-1,-1]
	var row: Array = questions[index]
	# They know more about themselves and their friends.
	var knows: float = [.42,.60,.78][strength]
	if row[3] == with: knows = 1.0
	_their_pick = row[2] if dice.randf() < knows else (row[2]+1+dice.randi()%(row[1].size()-1))%row[1].size()
	_their_time = dice.randf_range(3.0,8.0)*[1.15,1.0,.8][strength]
	if is_instance_valid(_panel): _panel.queue_free()
	_answers.clear()
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel",Kit.box(Color("10131df2"),24,22))
	ui.add_child(_panel)
	Kit.place(_panel,Rect2(34,-232,540,0),Vector2(0,.5))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",10)
	_panel.add_child(column)
	Kit.text(column,"Question %d of %d"%[index+1,questions.size()],17,Kit.LIME)
	var title := Kit.text(column,row[0],25,Kit.IVORY,true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size = Vector2(496,64)
	_clock_bar = Kit.Bar.new(8)
	column.add_child(_clock_bar)
	for k in row[1].size():
		var button := Kit.button(column,row[1][k],func() -> void: answer(k),false,20)
		button.custom_minimum_size = Vector2(496,60)
		button.set_meta("sound","")
		_answers.append(button)
	_note = Kit.text(column,"",18,Kit.MUTED)
	people[1].act("think")


func answer(k: int) -> void:
	if stage != "ask" or picks[0] >= 0: return
	picks[0] = k
	var good: bool = k == questions[index][2]
	if good:
		right += 1
		scores[0] += 50+roundi(50.0*(1.0-time/SECONDS))
	sound("confirm" if good else "error")
	if _their_time > time: _their_time = minf(_their_time,time+.6)
	Kit.paint(_answers[k],false)
	_answers[k].add_theme_stylebox_override("normal",Kit.box(Color("4a5670"),18,12))


func step(delta: float) -> void:
	time += delta
	match stage:
		"intro":
			if time > 1.6: _ask()
		"ask":
			_clock_bar.ratio = 1.0-time/SECONDS
			if picks[1] < 0 and time >= _their_time:
				picks[1] = _their_pick
				people[1].act("")
				_note.text = "%s has an answer"%rival_name()
				if _their_pick == questions[index][2]: scores[1] += 50+roundi(50.0*(1.0-time/SECONDS))
			if picks[0] >= 0 and picks[1] >= 0 or time >= SECONDS: _tell()
		"told":
			if time > 2.1:
				if index+1 >= questions.size(): _close()
				else: _ask()
		"over":
			if time > 2.4:
				end({"won":true if scores[0] > scores[1] else false if scores[1] > scores[0] else null,"score":scores[0],"lines":["%d of %d right"%[right,questions.size()],"%d : %d points"%scores],
					"stars":int(right >= 4)+int(right >= 6)+int(right == questions.size()),"back":false})
	bar("You   %d"%scores[0],"","%s   %d"%[rival_name(),scores[1]])


func _tell() -> void:
	stage = "told"
	time = 0.0
	var row: Array = questions[index]
	for k in _answers.size():
		_answers[k].disabled = true
		var fill := Color("5f8f2c") if k == row[2] else (Color("8c3a40") if k == picks[0] else Color("222636"))
		_answers[k].add_theme_stylebox_override("disabled",Kit.box(fill,18,12,Kit.CORAL if k == picks[1] else Color.TRANSPARENT))
		_answers[k].add_theme_color_override("font_disabled_color",Kit.IVORY)
	_note.text = "%s %s"%[rival_name(),"was right" if picks[1] == row[2] else "was wrong" if picks[1] >= 0 else "did not know"]
	people[0].avatar.react("smile" if picks[0] == row[2] else "sigh")
	people[1].act("")
	people[1].avatar.react("nod" if picks[1] == row[2] else "shrug")


func _close() -> void:
	stage = "over"
	time = 0.0
	if is_instance_valid(_panel): _panel.queue_free()
	var mine: bool = scores[0] >= scores[1]
	people[0].act("celebrate" if mine else "clap")
	people[1].act("clap" if mine else "celebrate")
	sound("crowd_cheer",null,-6)


func demo(_delta: float, skill: float) -> void:
	if stage == "ask" and picks[0] < 0 and time > .8 and skill > .2:
		answer(questions[index][2] if skill > .5 else (questions[index][2]+1)%4)
