extends CanvasLayer
## Asking and answering: the card of a request, the list of things to do with one
## person (player or resident), choosing a gift and unwrapping one.

const Duets := preload("res://actor/duets.gd")
const Kit := preload("res://ui/kit.gd")
const Protocol := preload("res://online/protocol.gd")
const Thumbs := preload("res://ui/thumbs.gd")
const Cast := preload("res://world/resident_cast.gd")
const NEAR := 2.6

var game
var _pill := Kit.button(self,"",func() -> void: pass,true,20)
var _near := ""
var _card: PanelContainer
var _asker := ""
var _until := 0
var _time: Kit.Bar
var _present: Control
var _thumbs := Thumbs.new()
var _press := Vector2.INF
var _press_time := 0


func _ready() -> void:
	layer = 12
	add_child(_thumbs)
	_thumbs.ready_for.connect(func(key: String) -> void:
		for rect: TextureRect in get_tree().get_nodes_in_group(key):
			rect.texture = _thumbs.picture(key,{}))
	_pill.hide()
	_pill.custom_minimum_size = Vector2(190,64)
	_pill.pressed.connect(func() -> void:
		if _near: open_player(_near))
	game.net.asked.connect(_asked)
	game.net.answered.connect(func(_id: String, yes: bool) -> void:
		if yes: game.audio.play("confirm"))
	game.together.finished.connect(func(_kind: String, id: String) -> void: game.locals.shared(id))
	game.net.link_changed.connect(func() -> void:
		if not game.net.connected:
			_drop_card()
			_drop_present())


func _process(_delta: float) -> void:
	if _pill.get_parent() == self and game.play._dock.is_inside_tree():
		_pill.reparent(game.play._dock)
		_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var there: bool = game.net.connected and game.screen == "game" and not game.together.holds()
	_near = game.link.crowd.nearest(game.player.global_position,NEAR) if there else ""
	_pill.visible = _near != ""
	if _near:
		_pill.text = "With "+game.link.crowd.people[_near].name
	if _card:
		var left := _until-Time.get_ticks_msec()
		_time.ratio = clampf(left/15000.0,0,1)
		_time.queue_redraw()
		if left <= 0:
			_drop_card()
	if game.net.connected and not _present and game.screen in ["game","online"] and not game.net.gifts.is_empty():
		_show_present(game.net.gifts[0])


# A short tap on a player opens their card; drags still turn the camera.
func _input(event: InputEvent) -> void:
	if not game.net.connected or game.screen != "game" or game.together.holds():
		_press = Vector2.INF
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press = event.position if not get_viewport().gui_get_hovered_control() else Vector2.INF
			_press_time = Time.get_ticks_msec()
		elif _press.is_finite():
			if _press.distance_to(event.position) < 14.0 and Time.get_ticks_msec()-_press_time < 320:
				var id: String = game.link.crowd.person_at(event.position)
				if id:
					open_player(id)
			_press = Vector2.INF


# ------------------------------------------------------------------- requests

func _asked(request: Dictionary) -> void:
	_drop_card()
	_asker = request.id
	_until = Time.get_ticks_msec()+int(request.ms)
	game.audio.play("message")
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel",Kit.box(Color("10131df5"),22,16,Kit.LIME))
	add_child(_card)
	Kit.place(_card,Rect2(0,96,0,0),Vector2(.5,0))
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	_card.add_child(column)
	Kit.text(column,request.name+" "+Duets.ITEMS[request.duet].ask,21,Kit.IVORY,true)
	_time = Kit.Bar.new(6)
	column.add_child(_time)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	column.add_child(row)
	for choice: Array in [["Yes",true],["Not now",false]]:
		var button := Kit.button(row,choice[0],_reply.bind(choice[1]),choice[1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var quiet := Kit.button(row,"No requests",func() -> void:
		_reply(false)
		var card: Dictionary = game.net.card.duplicate()
		card.asks = "none"
		game.net.set_card(card)
		game.sheet.flash("Requests are off. Change it in Social, Profile"),false,16)
	quiet.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _reply(yes: bool) -> void:
	game.net.answer(_asker,yes)
	_drop_card()


func _drop_card() -> void:
	if _card:
		_card.queue_free()
	_card = null
	_asker = ""


# -------------------------------------------------------- together with someone

func _list(title: String, wide := 470.0) -> VBoxContainer:
	game._pause("company")
	var sheet = game.sheet
	sheet.open(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(wide,470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 12
	sheet.column.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",8)
	scroll.add_child(list)
	return list


func _pass(button: Button) -> Button:
	button.mouse_filter = Control.MOUSE_FILTER_PASS   # a drag on a button still scrolls
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func open_player(id: String) -> void:
	var peer: Dictionary = game.net.peers.get(id,{})
	if peer.is_empty():
		return
	var list := _list(peer.name)
	profile_lines(list,peer.card)
	var person = game.link.crowd.people.get(id)
	if person and person.action == "sit":
		_pass(Kit.button(list,"Sit next to "+peer.name,sit_next_to.bind(person.root.global_position),true))
	if not peer.card.asks:
		_say(list,"%s takes no requests right now."%peer.name)
	elif peer.look.model not in Duets.MODELS or game.avatar.get_model() not in Duets.MODELS:
		_say(list,"Emotes for two need the Woman or the Man on both sides.")
	else:
		_moves(list,func(kind: String) -> void: _ask(id,kind))
	var friend: bool = game.net.contacts.get(id,{}).get("status","") == "friend"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	list.add_child(row)
	if friend:
		_pass(Kit.button(row,"Give a gift",open_gifts.bind(id)))
	else:
		_pass(Kit.button(row,"Add friend",func() -> void:
			game.net.about("befriend",id)
			game._play()))
	_pass(Kit.button(row,"Mute, block, report",func() -> void:
		game.command("online")
		game.social.show_tab("People")
		game.social._open_person(id),false,17))
	game.sheet.button(game.sheet.column,"Back",game._play)


## Status line and passport badges, also used by the social panel.
static func profile_lines(parent: Control, card: Dictionary) -> void:
	if card.status:
		var line := Kit.text(parent,"“"+Protocol.STATUSES[card.status]+"”",20,Kit.IVORY)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if not card.badges.is_empty():
		var badges := HFlowContainer.new()
		badges.add_theme_constant_override("h_separation",6)
		badges.add_theme_constant_override("v_separation",6)
		parent.add_child(badges)
		for place: String in card.badges:
			var tag := PanelContainer.new()
			tag.add_theme_stylebox_override("panel",Kit.box(Kit.RAISED,12,7))
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badges.add_child(tag)
			Kit.text(tag,place,16,Kit.LIME)


func _say(list: Control, words: String) -> void:
	var label := Kit.text(list,words,17,Kit.MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 200


func _moves(list: Control, chosen: Callable) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	list.add_child(grid)
	for kind: String in Duets.ITEMS:
		var item: Dictionary = Duets.ITEMS[kind]
		_pass(Kit.button(grid,("Photo: " if item.has("photo") else "")+item.title,chosen.bind(kind),false,18)).name = kind


func _ask(id: String, kind: String) -> void:
	var person = game.link.crowd.people.get(id)
	game._play()
	if person == null:
		return
	if person.action == "sit":
		game.sheet.flash("Wait until %s stands up"%person.name)
		return
	if person.root.global_position.distance_to(game.player.global_position) > 4.5:
		game.sheet.flash("Come a little closer first")
		return
	var place: Array = game.together.find_place(kind,game.player.global_position,person.root.global_position)
	if place.is_empty():
		game.sheet.flash("There is not enough room here")
		return
	game.net.ask(id,kind,place[0].origin,place[0].basis.get_euler().y)


# --------------------------------------------------------------------- seats

## The free seat closest to somebody who sits: the same sofa or bench if possible.
func sit_next_to(at: Vector3) -> bool:
	game._play()
	var best := INF
	var choice := []
	if game.home:
		for piece in game.room._layout.size():
			for seat in game.room.Furniture.ITEMS[game.room._layout[piece][0]].get("seats",[]).size():
				var spot: Vector3 = (game.room.global_transform*game.room.seat_transform(piece,seat)).origin
				var gap := spot.distance_to(at)
				if gap > .3 and gap < minf(best,1.7) and game.room.seat_open(piece,seat) and not game.link.someone_on(spot):
					best = gap
					choice = [piece,seat]
	else:
		for i: int in game.room.seats.size():
			var spot: Vector3 = (game.room.global_transform*game.room.seat_pose(i)).origin
			var gap := spot.distance_to(at)
			var used: bool = is_instance_valid(game.locals.residents) and game.locals.residents.taken.has(i)
			if gap > .3 and gap < minf(best,1.7) and not used and not game.link.someone_on(spot):
				best = gap
				choice = [i]
	if choice.is_empty():
		game.sheet.flash("There is no free seat beside them")
		return false
	if choice.size() == 2:
		game._sit(choice[0],choice[1])
	else:
		game.locals.sit(choice[0])
	return true


# --------------------------------------------------------------------- gifts

func open_gifts(id: String) -> void:
	var contact: Dictionary = game.net.contacts.get(id,{})
	if contact.is_empty():
		return
	var list := _list("A gift for "+contact.name,520.0)
	_say(list,"You can give %d Credits. Gifts are paid with online Credits from your daily bonuses, three a day at most."%game.net.giftable)
	var model: String = game.net.peers.get(id,{}).get("look",{}).get("model","")
	var kinds: Dictionary = Protocol.catalogue().kinds
	var shown := 0
	for kind: String in ["accessories","garments"]:
		for item: String in kinds[kind]:
			var entry: Dictionary = kinds[kind][item]
			if entry.price <= 0 or entry.price > game.net.giftable or (model and entry.has("for") and model not in entry["for"]):
				continue
			shown += 1
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation",12)
			list.add_child(row)
			row.add_child(_picture(item,model if model else "female",56))
			var words := VBoxContainer.new()
			words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			words.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_child(words)
			Kit.text(words,Protocol.Life.item(item).title,19)
			Kit.text(words,"%d Credits"%entry.price,16,Kit.GOLD)
			var give := Kit.button(row,"Give",_confirm_gift.bind(id,item,entry.price),true)
			give.custom_minimum_size.x = 100
			give.mouse_filter = Control.MOUSE_FILTER_PASS
	if shown == 0:
		_say(list,"Collect your daily bonus in the online shop, then come back.")
	game.sheet.button(game.sheet.column,"Back",game._play)


func _confirm_gift(id: String, item: String, price: int) -> void:
	var sheet = game.sheet
	var contact: Dictionary = game.net.contacts.get(id,{})
	sheet.open("Give this away?")
	sheet.column.add_child(_picture(item,"female",150))
	sheet.label("%s for %s   ·   %d Credits"%[Protocol.Life.item(item).title,contact.get("name",""),price])
	sheet.label("A gift cannot be taken back.",16)
	sheet.button(sheet.column,"Wrap it and send",func() -> void:
		game.net.give(id,item,price)
		game._play(),true)
	sheet.button(sheet.column,"Back",open_gifts.bind(id))


func _picture(item: String, model: String, size: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(size,size)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var garment: bool = Thumbs.Garments.ITEMS.has(item)
	if garment and model not in Thumbs.Garments.ITEMS[item]["for"]:
		model = Thumbs.Garments.ITEMS[item]["for"][0]
	var key := "gift:%s:%s"%[model,item]
	var request := {"kind":"garment","model":model,"id":item,"color":""} if garment else {"kind":"prop","id":item}
	rect.texture = _thumbs.picture(key,request)
	if not rect.texture:
		rect.add_to_group(key)
	return rect


## A present drawn in the colours of the game; the lid lifts when it is opened.
class Present extends Control:
	var lift := 0.0:
		set(value):
			lift = value
			queue_redraw()
	func _draw() -> void:
		var w := size.x
		var box := Rect2(w*.12,w*.40,w*.76,w*.56)
		draw_style_box(Kit.box(Color("5a4fcf"),14),box)
		draw_rect(Rect2(w*.44,box.position.y,w*.12,box.size.y),Kit.LIME)
		draw_set_transform(Vector2(w*.5,w*.40-lift*w*.42),-lift*.5)
		draw_style_box(Kit.box(Color("7468ea"),12),Rect2(-w*.43,-w*.15,w*.86,w*.17))
		draw_rect(Rect2(-w*.06,-w*.15,w*.12,w*.17),Kit.LIME)
		for side in [-1,1]:
			var loop := PackedVector2Array()
			for i in 17:
				var a := TAU*i/16.0
				loop.append(Vector2(side*(w*.13+w*.12*cos(a)),-w*.23+w*.075*sin(a)+w*.03*side*cos(a)*side))
			draw_polyline(loop,Kit.LIME,w*.035,true)


func _show_present(gift: Dictionary) -> void:
	_present = ColorRect.new()
	_present.color = Color(.04,.05,.09,.72)
	add_child(_present)
	_present.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	_present.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation",18)
	var title := Kit.text(column,"A present from "+gift.name,30,Kit.IVORY,true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(300,260)
	column.add_child(stage)
	var thing := _picture(gift.item,game.avatar.get_model() if game.avatar.get_model() in Duets.MODELS else "female",230)
	stage.add_child(thing)
	thing.position = Vector2(35,20)
	thing.size = Vector2(230,230)
	thing.pivot_offset = Vector2(115,115)
	thing.scale = Vector2.ZERO
	var box := Present.new()
	stage.add_child(box)
	box.position = Vector2(30,0)
	box.size = Vector2(240,240)
	box.pivot_offset = Vector2(120,200)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",12)
	column.add_child(row)
	var open := Kit.button(row,"Unwrap",func() -> void: pass,true,22)
	open.custom_minimum_size = Vector2(220,64)
	open.pressed.connect(func() -> void:
		open.disabled = true
		game.net.unwrap(gift.n)
		game.audio.play("cloth")
		var show := create_tween()
		show.tween_property(box,"rotation",.05,.08)
		show.tween_property(box,"rotation",-.05,.1)
		show.tween_property(box,"rotation",0.0,.08)
		show.tween_property(box,"lift",1.0,.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		show.parallel().tween_property(box,"modulate:a",0.0,.45).set_delay(.25)
		show.parallel().tween_property(thing,"scale",Vector2.ONE,.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(.2)
		show.tween_callback(func() -> void:
			game.audio.play("purchase")
			title.text = Protocol.Life.item(gift.item).title
			open.hide()
			var kind := "garments" if Thumbs.Garments.ITEMS.has(gift.item) else "accessories"
			Kit.button(row,"Put it on",func() -> void:
				_drop_present()
				_put_on(kind,gift.item),true).custom_minimum_size.x = 160
			Kit.button(row,"Later",_drop_present).custom_minimum_size.x = 130))


func _put_on(kind: String, item: String) -> void:
	var entry: Dictionary = Protocol.Life.item(item)
	if entry.has("for") and game.avatar.get_model() not in entry["for"]:
		game.sheet.flash("It is in your online wardrobe, for another character")
		return
	var next: Dictionary = game.net.look.duplicate(true)
	next.wear[kind][entry.slot] = item
	game.net.wear(next)


func _drop_present() -> void:
	if _present:
		_present.queue_free()
	_present = null


# ----------------------------------------------------------------- residents

## Moves with somebody of the solo game who knows the player well enough.
func open_resident(id: String) -> void:
	var one: Node3D
	for other in game.locals.residents.people:
		if other.person.id == id:
			one = other
	if one == null:
		return
	var name: String = one.person.name
	var list := _list("With "+name)
	if game.avatar.get_model() not in Duets.MODELS:
		_say(list,"Emotes for two need the Woman or the Man. Change character in the wardrobe.")
	else:
		_moves(list,func(kind: String) -> void:
			game._play()
			if one.state == "sitting":
				one.rise()
				game.sheet.flash(name+" is getting up")
				await get_tree().create_timer(1.0).timeout
			if game.screen == "game" and not game.together.begin_solo(kind,one):
				game.sheet.flash("There is not enough room here"))
	if not game.home:
		_pass(Kit.button(list,"Invite home",func() -> void:
			game.locals.invited = id
			game._play()
			game.sheet.flash(name+" comes along when you go home"),true))
	game.sheet.button(game.sheet.column,"Back",game._play)
