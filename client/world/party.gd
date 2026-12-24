extends Node
## An evening with guests in the player's home. main.gd owns one (`party`).
##   begin(["mara","theo"], {"tune":"club","light":"party"})   they come one after another
##   finish()                                                 they write in the guest book
## The score is read from what really is in the room: music, food, seats, light, a place
## to dance, and what each guest loves or cannot stand (mind.gd NATURE).
signal began(guests: Array)
signal came(id: String)                     ## one more guest is through the door
signal changed(score: int)
signal over(score: int, entries: Array)     ## entries: what was written, {"who","words"}

const Cast := preload("res://world/resident_cast.gd")
const Mind := preload("res://world/mind.gd")
const Residents := preload("res://world/residents.gd")
const Furniture := preload("res://world/furniture.gd")
const Kit := preload("res://ui/kit.gd")
const MOST := 5                             ## guests at once, as many as residents.gd draws
const PARTS := {"music":["Music",20],"food":["Food and drinks",20],"seats":["Places to sit",15],"light":["Light",15],"dance":["Room to dance",10],"tastes":["What your guests love",20]}
## What a word in somebody's loves or hates means for a room: ids, kinds, sets, tunes, "pet".
const MEANS := {
	"cat":["pet:cat","cat_tree","cat_sleeping"],"cats":["pet:cat","cat_tree","cat_sleeping"],"dogs":["pet:dog","dog_bed","dog_sleeping"],"animals":["pet","aquarium","cat_tree","dog_bed"],
	"music":["use:tune","piano","guitar"],"bass":["tune:club","club_speaker","dj_console"],"records":["console_record","rack_vinyl"],"jazz":["tune:night","piano","console_record"],"bach":["piano","tune:night"],"songs":["tune:coast","guitar","console_record"],"note":["piano"],
	"dancing":["dance_floor","tune:club","tune:downtown"],"cup":["coffee_machine"],"cups":["coffee_machine","books_stack"],"pot":["coffee_machine"],"espresso":["coffee_machine"],"tea":["coffee_machine","dinner_two"],"coffee":["coffee_machine"],
	"tailoring":["mannequin","sewing_table"],"colour":["easel","art_paper","rug_arcs"],"fashion":["mannequin","clothes_rail","sewing_table"],"quiet":["tune:home","tune:"],
	"riding":["scooter"],"football":["football_table"],"games":["arcade_machine","football_table","desk_gaming"],"winning":["football_table","arcade_machine","punching_bag"],"volleyball":["set:sport"],"sports":["set:sport","football_table"],"runs":["treadmill"],
	"noodles":["food"],"ramen":["food"],"soup":["food","stove_cream"],"cooking":["stove_cream","buffet","barbecue"],"feeding":["buffet","barbecue"],"butter":["buffet"],"tomatoes":["crop:tomato","buffet"],"mangoes":["buffet"],"limes":["bar_cart","cocktail_bar"],
	"light":["light:cosy","light:candle"],"fountains":["bird_bath","aquarium"],"art":["easel","art_bay","art_paper","art_citrus"],"pencils":["easel","workbench"],"paper":["easel","screen_paper","lamp_paper"],"stories":["bookshelf","books_stack"],"notebooks":["bookshelf","books_stack"],
	"night":["light:cosy","view_city"],"sea":["view_sea","aquarium","surfboard"],"water":["bathtub","aquarium","view_sea"],"swimming":["bathtub","aquarium"],"surfing":["surfboard"],"crabs":["aquarium"],"tide":["aquarium","view_sea"],"knots":["hammock"],"bridges":["view_canal"],
	"seedlings":["raised_bed","terrarium"],"plants":["kind:plant","terrarium"],"rain":["kind:plant"],"worms":["raised_bed"],"comets":["telescope"],"skies":["telescope"],"science":["telescope","terrarium"],
	"lines":["set:japandi","set:nordic","panel_slat"],"shade":["blind_wood","parasol"],"buildings":["wall_brick","panel_frames"],"glass":["cocktail_bar","bar_cart"],"travel":["view_peaks","telescope"],"swallows":["bird_bath"],"wind":["hammock"],
	"smoke":[],"umbrella":["parasol"],"lamps":["lamp_arc"],"concrete":["floor_concrete"],"polyester":["bed_velvet"],"beige":["wall_sand","sofa_cloud"],"silence":["tune:"],"glasses":["-food"],"shouting":["tune:club"],"noise":["tune:club"],"mushrooms":["lamp_mushroom"],"cold":["-light"]}

var game
var on := false
var guests: Array = []
var minutes := 0.0
var _inside := {}                           ## id -> true once through the door
var _queue: Array = []
var _next := 0.0
var _count := 0.0
var _sum := 0.0
var _times := 0
var _said := 0.0
var _last := -1
var _door := Vector3.ZERO
var _badge: PanelContainer
var _words: Label
var _layer := CanvasLayer.new()

func _ready() -> void:
	process_priority = 3    # after the residents have been drawn up
	_layer.layer = 7
	add_child(_layer)

# ---- what the room offers ----------------------------------------------------

## Everything in the home that a guest could care for, as words of MEANS.
func offers(room: Node3D) -> Dictionary:
	var found := {}
	for row: Array in room.save_layout():
		var entry: Dictionary = Furniture.ITEMS[row[0]]
		found[row[0]] = entry.title
		found["kind:"+entry.kind] = entry.title
		if entry.has("set"):
			found["set:"+entry.set] = entry.title
		if entry.has("use"):
			found["use:"+entry.use] = entry.title
		if entry.has("food"):
			found["food"] = entry.title
		if entry.has("light") and int(room.switched.get(room._place_of(row),0)) == 0:
			found["light"] = entry.title
	found["tune:"+room.tune] = "the music" if room.tune else "the silence"
	found["light:"+room.style.get("light","")] = "the light"
	for id: String in [room.view_id(),room.style.get("curtain",""),room.floor_finish]:
		if Furniture.ITEMS.has(id):
			found[id] = Furniture.ITEMS[id].title
	for wall: int in room.HOMES[room.home_id].walls:
		found[room.wall_of(wall)] = Furniture.ITEMS[room.wall_of(wall)].title
		var panel: String = room.style.get("panel",{}).get(str(wall),"")
		if panel:
			found[panel] = Furniture.ITEMS[panel].title
	if game and is_instance_valid(game.pets.body):
		found["pet"] = game.pets.entry.name
		found["pet:"+game.pets.entry.kind] = game.pets.entry.name
	if room.has_method("ripe"):
		for crop: String in room.ripe():
			found["crop:"+crop] = crop
	return found

## Everything in `line` ("dancing", "good cups") that is, or is missing, here.
static func _matches(line: String, found: Dictionary) -> Array:
	var result := []
	for word: String in line.to_lower().replace(","," ").split(" ",false):
		for sign_: String in MEANS.get(word,[]):
			if sign_.begins_with("-"):
				if not found.has(sign_.substr(1)):
					result.append("no "+sign_.substr(1))
			elif found.has(sign_) and found[sign_] not in result:
				result.append(found[sign_])
	return result

## How much one guest likes it: {"value": 0 to 1, "likes": [things], "minds": [things]}.
func taste(id: String, room: Node3D, found := {}) -> Dictionary:
	if found.is_empty():
		found = offers(room)
	var nature: Dictionary = Mind.NATURE.get(id,Mind.PLAIN)
	var likes := []
	var minds := []
	for love: String in nature.loves:
		likes.append_array(_matches(love,found).filter(func(thing: String) -> bool: return thing not in likes))
	for hate: String in nature.hates:
		minds.append_array(_matches(hate,found))
	# The lively want to dance, the quiet want to hear each other.
	var tune: String = room.tune
	if nature.lively >= .8 and tune in ["club","downtown"] or nature.lively <= .45 and tune in ["night","home","coast"]:
		if "the music" not in likes:
			likes.append("the music")
	return {"value":clampf(.35+.26*likes.size()-.2*minds.size(),0.0,1.0),"likes":likes,"minds":minds}

## {"total": 0 to 100, "parts": {part: points}, "tips": [what would help]}.
func score(who := guests) -> Dictionary:
	var room = game.room
	var found := offers(room)
	var count := maxi(who.size(),1)
	var parts := {}
	var tips := []
	var player: bool = found.has("use:tune") or found.has("piano")
	parts.music = 0.0 if room.tune == "" and not player else (.45 if room.tune else .0)+(.35 if player else 0.0)+(.2 if room.tune in ["club","downtown"] and room.style.get("light","") == "party" or room.tune not in ["club","downtown",""] else 0.0)
	if parts.music < .6:
		tips.append("A record player, a speaker or a DJ booth would get people moving")
	var food := 0.0
	for row: Array in room.save_layout():
		food += float(Furniture.ITEMS[row[0]].get("food",0))
	parts.food = clampf(food/(2.0+count*1.6),0.0,1.0)
	if parts.food < .6:
		tips.append("Something to eat and drink: a buffet, a bar cart, a coffee machine")
	parts.seats = clampf(float(room.seats.size())/(count+1.0),0.0,1.0)
	if parts.seats < .8:
		tips.append("%d more seats with room for the legs"%maxi(count+1-room.seats.size(),1))
	var preset: String = room.style.get("light","")
	var dark: bool = room.hour >= 17.0 or room.hour < 6.0
	var lamps: int = room.save_layout().filter(func(row: Array) -> bool: return Furniture.ITEMS[row[0]].has("light") and int(room.switched.get(room._place_of(row),0)) == 0).size()
	parts.light = clampf({"party":.75,"cosy":.65,"candle":.65,"cinema":.3,"studio":.25,"morning":.3}.get(preset,.3)+lamps*.09+(.1 if dark else 0.0),0.0,1.0)
	if parts.light < .6:
		tips.append("Warm or coloured light, and a few lamps that are on")
	var floor_: int = room.hangouts().filter(func(s: Dictionary) -> bool: return s.act == "dance").size()
	parts.dance = clampf(floor_/4.0*(1.0 if found.has("dance_floor") else .75),0.0,1.0)
	if parts.dance < .5:
		tips.append("A free corner to dance in, or a dance floor")
	var liked := 0.0
	for id: String in who:
		liked += taste(id,room,found).value
	parts.tastes = liked/count if who else .5
	var total := 0.0
	for part: String in PARTS:
		parts[part] = roundi(parts[part]*PARTS[part][1])
		total += parts[part]
	return {"total":clampi(roundi(total),0,100),"parts":parts,"tips":tips}

# ---- the evening ------------------------------------------------------------------

## ids: residents of any district. Returns why not, or "".
func begin(ids: Array, wishes := {}) -> String:
	var room = game.room
	if game.district != "home" or room.has_meta("visited") or game.net.connected:
		return "Guests come to your own home"
	if on:
		return "Your guests are already here"
	guests = ids.filter(func(id: Variant) -> bool: return id is String and not Cast.find(id).is_empty()).slice(0,MOST)
	if guests.is_empty():
		return "Nobody is invited"
	if room.hangouts().size() < guests.size()+2:
		return "There is no room for guests: put a few things away"
	if wishes.has("tune"):
		room.tune = wishes.tune
	if wishes.has("light"):
		room.set_style("light",wishes.light,"",false)
	on = true
	minutes = 0.0
	_inside = {}
	_queue = guests.duplicate()
	_next = 1.2
	_sum = 0.0
	_times = 0
	_last = -1
	_said = 12.0
	var locals = game.locals
	if is_instance_valid(locals.residents):
		locals._end()
		locals.residents.queue_free()
	var residents := Residents.new()
	locals.residents = residents
	room.add_child(residents)
	residents.ready_to_walk.connect(_wait_outside.bind(residents))
	residents.open("home",room,game.player,guests)
	game.player.collision_mask |= 2
	_show_badge()
	began.emit(guests)
	return ""

## Everybody stands on the landing until it is their turn to ring.
func _wait_outside(residents: Node3D) -> void:
	var room = game.room
	for i in residents.people.size():
		var one = residents.people[i]
		if _inside.has(one.person.id):
			continue
		if one.state == "sitting":
			residents.taken.erase(one.seat)
			one.body.process_mode = Node.PROCESS_MODE_INHERIT
		one.state = "stay"
		one.action = ""
		one.held = true
		one.left = INF
		one.spot = {}
		one.path = PackedVector3Array()
		one.global_position = Vector3(-1.6+i*.8,0,room.HOMES[room.home_id].z[1]+2.2)

func _let_in(id: String) -> void:
	var residents = game.locals.residents
	var room = game.room
	for one in residents.people:
		if one.person.id != id:
			continue
		one.global_position = _door
		one.rotation.y = 0.0
		one.facing = 0.0
		one.held = false
		one.left = .4
		one.greeted = 30.0
		one.mind.chat = 14.0
		_inside[id] = true
		game.audio.play("doorbell",one.global_position+Vector3.UP,-3.0)
		one.greet = 1.8
		one.say(_hello(id))
		came.emit(id)

func _process(delta: float) -> void:
	if not on:
		return
	if game.district != "home" or not is_instance_valid(game.locals.residents):
		_clear()
		return
	var residents = game.locals.residents
	if not residents.is_physics_processing():
		return          # they are still getting dressed
	# Nobody stands in the picture with the back of the head.
	var lens := get_viewport().get_camera_3d()
	if lens:
		for one in residents.people:
			if Vector2(one.global_position.x-lens.global_position.x,one.global_position.z-lens.global_position.z).length() < .8:
				one.visible = false
	minutes += delta/60.0
	_next -= delta
	if _queue and _next <= 0.0:
		# The doorway must be free, or two would stand in each other.
		var at: Vector3 = game.room.threshold()
		var eye := get_viewport().get_camera_3d()
		var free: bool = game.player.global_position.distance_to(at) > .9
		# Not right in front of the eye: the door is often behind the player.
		if eye and Vector2(eye.global_position.x-at.x,eye.global_position.z-at.z).length() < 1.5:
			at.x = 1.55 if eye.global_position.x <= 0.0 else -1.55
		_door = at
		for one in residents.people:
			free = free and one.global_position.distance_to(at) > .9
		if free:
			_let_in(_queue.pop_front())
			_next = 4.5
	_count -= delta
	if _count <= 0.0:
		_count = 2.0
		var now: int = score(_inside.keys() if _inside else guests).total
		if _inside:
			_sum += now
			_times += 1
		if now != _last:
			_last = now
			changed.emit(now)
			if _words:
				_words.text = "%s   ·   %d"%[_mood(now),now]
	_said -= delta
	if _said <= 0.0 and _inside and game.screen in ["game","sit"]:
		_said = randf_range(9.0,16.0)
		var one = residents.people.pick_random()
		if _inside.has(one.person.id) and not one.busy and not one.speaking() and one.state != "walk":
			one.say(remark(one.person.id))

static func _mood(points: int) -> String:
	return "A night to remember" if points >= 85 else "A good party" if points >= 65 else "People are having fun" if points >= 45 else "It is getting going" if points >= 25 else "A quiet evening"

# ---- words -----------------------------------------------------------------------------

func _hello(id: String) -> String:
	var nature: Dictionary = Mind.NATURE.get(id,Mind.PLAIN)
	return (["Hey! I followed the music.","Finally, a door that opens.","I came hungry and early."] if nature.lively > .65 else ["Thank you for having me.","Oh, this is your place? It suits you.","Good evening. Shoes on or off?"]).pick_random()

## Something about this very room, for this very guest.
func remark(id: String) -> String:
	var nature: Dictionary = Mind.NATURE.get(id,Mind.PLAIN)
	var mine := taste(id,game.room)
	var state := score()
	var says: String = nature.says.pick_random()+" "
	var lines := []
	for thing: String in mine.likes:
		lines.append(["%s! I could look at that all night.","You have good taste. I mean %s.","I am not leaving before I have had enough of %s."].pick_random()%_the(thing))
	for thing: String in mine.minds:
		lines.append("Everything is lovely. Even if %s is not for me."%_the(thing))
	if state.parts.food < 8: lines.append("Is there something to eat? Just asking for everybody.")
	else: lines.append(["The food will not survive me.","Who made all this? I will marry them."].pick_random())
	if state.parts.seats < 8: lines.append("I have been standing for a while. It is good for the back, they say.")
	if state.parts.dance >= 7 and nature.lively > .6: lines.append("Come on, the floor is waiting!")
	if state.parts.light >= 11: lines.append("Everybody looks ten years happier in this light.")
	var line: String = lines.pick_random()
	return says+line if randf() < .4 else line

static func _the(thing: String) -> String:
	return thing if thing.begins_with("the ") or thing.begins_with("no ") or thing in ["the music"] else "the "+thing.to_lower()

func _entry(id: String, points: int) -> String:
	var mine := taste(id,game.room)
	var person: Dictionary = Cast.find(id)
	var first: String = ["What a night.","I had a really good time.","Thank you for a warm evening.","I stayed longer than I planned."].pick_random() if points >= 55 else ["A calm evening among friends.","Thank you for opening your door.","Short, but nice."].pick_random()
	var second := ""
	if mine.likes:
		second = ["I keep thinking about %s.","%s alone was worth the way.","Next time I sit down beside %s and stay there."].pick_random()%_the(mine.likes.pick_random())
		second = second.left(1).to_upper()+second.substr(1)
	else:
		var tips: Array = score().tips
		second = "Next time I bring the food." if tips and "eat" in tips[0] else "I will bring a record next time." if tips else "See you soon."
	return "%s %s"%[first,second] if person else first

## The evening is over: everybody writes a line and leaves. Pays a little, three times a day.
func finish() -> Array:
	if not on:
		return []
	var room = game.room
	var points := roundi(_sum/maxi(_times,1))
	var entries := []
	var day := Time.get_date_string_from_system()
	for id: String in _inside:
		var line := {"who":Cast.find(id).name,"words":_entry(id,points),"day":day,"score":points}
		entries.append(line)
		room.book.push_front(line)
	room.book = room.book.slice(0,40)
	if entries and minutes >= .5:
		var life = game.profile.life
		var held: int = life.count("party_"+day)
		life.count("parties")
		if held <= 3:
			life.reward(10+points/4,8+points/10)
	_clear()
	game._save()
	over.emit(points,entries)
	return entries

func _clear() -> void:
	on = false
	_queue = []
	if is_instance_valid(game.locals.residents) and game.district == "home":
		game.locals._end()
		game.locals.residents.queue_free()
		game.locals.residents = null
	if _badge:
		_badge.queue_free()
	_badge = null
	_words = null

func _show_badge() -> void:
	_badge = PanelContainer.new()
	_badge.add_theme_stylebox_override("panel",Kit.box(Color("10131de0"),20,10))
	_layer.add_child(_badge)
	Kit.place(_badge,Rect2(0,84,0,0),Vector2(.5,0))
	_badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	_badge.add_child(row)
	_words = Kit.text(row,"Your guests are on their way",18,Kit.LIME,true)
	Kit.button(row,"End the party",page,false,16)
	set_process(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PROCESS and _badge:
		_badge.visible = game.screen in ["game","sit"]

# ---- pages -----------------------------------------------------------------------------------

## How ready the home is, or how the party goes, with the guest book. The lead adds the
## invitations: any Control can be put into game.sheet.column after this.
func page() -> void:
	game._pause("party")
	var sheet = game.sheet
	sheet.open("The party" if on else "Guests at home")
	var state := score()
	sheet.label("%s   ·   %d of 100"%[_mood(state.total),state.total] if on else "Ready for guests: %d of 100"%state.total,20)
	for part: String in PARTS:
		var row: HBoxContainer = sheet.row()
		var words := Kit.text(row,PARTS[part][0],17,Kit.IVORY)
		words.custom_minimum_size = Vector2(210,30)
		var bar := Kit.Bar.new(10)
		bar.ratio = float(state.parts[part])/PARTS[part][1]
		bar.custom_minimum_size.x = 190
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
	for tip: String in state.tips.slice(0,2):
		var line: Label = sheet.label(tip,16,Kit.MUTED)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = 410
	if not on:
		sheet.button(sheet.column,"Invite guests",game.bonds.open_invites,true)
	sheet.button(sheet.column,"Guest book   ·   %d"%game.room.book.size(),read_book)
	if on:
		sheet.button(sheet.column,"Say goodbye to everybody",func() -> void:
			finish()
			read_book(),true)
	sheet.button(sheet.column,"Back",game._play)

func read_book() -> void:
	game._pause("party")
	var sheet = game.sheet
	sheet.open("Guest book")
	if game.room.book.is_empty():
		sheet.label("Nobody has written in it yet.",18,Kit.MUTED)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",14)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(414,mini(game.room.book.size()*96,430))
	sheet.column.add_child(scroll)
	scroll.add_child(list)
	for line: Dictionary in game.room.book:
		var words := Kit.text(list,"“%s”\n%s   ·   %s"%[line.words,line.who,line.day],17,Kit.IVORY)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x = 400
	sheet.button(sheet.column,"Close",game._play,true)
