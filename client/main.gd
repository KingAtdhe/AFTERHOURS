extends Node3D
const City=preload("res://world/city.gd")
const Home=preload("res://world/home.gd")
const Avatar=preload("res://actor/avatar.gd")
const Wearables=preload("res://actor/accessories.gd")
const Garments:=preload("res://actor/garments.gd")
const Emotes:=preload("res://actor/emotes.gd")
const SPOTS={"Café Sol":Vector3(-9,0,-8),"Luma":Vector3(10,0,-8),"West Pier":Vector3(-11,0,6),"After Dark":Vector3(0,0,-14)}
const BEACH={"Tide Club":Vector3(-10,0,-4),"Coral Beach":Vector3(10,0,-5),"Sun Deck":Vector3(0,0,-11)}
const ROOF={"Glass Pool":Vector3(0,0,-5.1),"Fire Lounge":Vector3(-6.4,0,1.2),"Lantern Garden":Vector3(9.4,0,3.4)}
const Places:=preload("res://world/places.gd")
var locals=preload("res://game/locals.gd").new()
var district:="downtown"
var atlas
var portrait:=false
var hour:=17.5
var stops:=SPOTS
const OPTIONS={
	"face":["Oval","Heart","Round","Square"],
	"eyes":["Cocoa","Jade","Glacier","Amber"],
	"skin":["Honey","Porcelain","Bronze","Espresso"],
	"style":["High bun","Bob","Ponytail","Curls"],
	"hair":["Midnight","Copper","Platinum","Violet"],
	"top":["Teal bomber","Ivory tank","Lilac hoodie","Varsity jacket"],
	"bottom":["Cargo","Leggings","Pleats","Flared jeans"]}
var profile=preload("res://profile.gd").new()
var player=preload("res://control/player.gd").new()
var avatar=preload("res://actor/local_avatar.gd").new()
var hud=preload("res://ui/hud.gd").new()
var sheet=preload("res://ui/sheet.gd").new()
var net=preload("res://net.gd").new()
var audio=preload("res://game/audio.gd").new()
var picker
var settings_back:="play"
var social
## Shared rooms, other players and the online look. See online/session.gd.
var link=preload("res://online/session.gd").new()
var play=preload("res://game/play.gd").new()
## Emotes for two, and the cards to ask, answer and give. See game/together.gd.
var together=preload("res://game/together.gd").new()
var company=preload("res://ui/company.gd").new()
## Animals at home and outdoors. See world/pets.gd.
var pets=preload("res://world/pets.gd").new()
## An evening with guests at home. See world/party.gd.
var party=preload("res://world/party.gd").new()
## Everything that is played, alone or with a resident. See play/games.gd.
var games=preload("res://play/games.gd").new()
var closet
## Phone matters: picture quality, safe edges, calls, loading cover.
var quality=preload("res://game/quality.gd").new()
var phone=preload("res://game/phone.gd").new()
var cover=preload("res://ui/cover.gd").new()
var stage:=Camera3D.new()
var room
var home:=false
var told_home:=false # the hint about using things, once each time the game runs
var screen:=""
var action:=""
var wave_time:=0.0
var turn:=0.0
var nearby:=""
var previous_hint:=""
var rhythm
var decorator
var shots:=PackedStringArray()
var photo_index:=0

func _ready():
	profile.restore()
	add_child(preload("res://ui/safe.gd").new())
	add_child(quality)
	quality.steady=func(): return screen=="game" and not cover.busy
	quality.setup(profile)
	add_child(cover)
	add_child(phone)
	add_child(audio)
	audio.apply(profile.audio)
	phone.setup(audio)
	add_child(player)
	player.add_child(avatar)
	avatar.dress(profile.look)
	add_child(stage)
	add_child(hud)
	add_child(sheet)
	add_child(net)
	add_child(link)
	link.setup(self)
	locals.game=self
	add_child(locals)
	avatar.wear(profile.worn)
	avatar.dress_studio(profile.clothes,profile.dyes)
	avatar.person=profile.person
	_sync_avatar_model()
	hud.command.connect(command)
	net.notice.connect(sheet.flash)
	net.chat_line.connect(func(id,_name,_text):
		if id!=net.id: audio.play("message"))
	net.direct_line.connect(func(_id,line):
		if not line.begins_with("You:"): audio.play("message"))
	play.setup(self)
	add_child(play)
	together.game=self
	add_child(together)
	company.game=self
	add_child(company)
	pets.game=self
	add_child(pets)
	party.game=self
	add_child(party)
	games.game=self
	add_child(games)
	_travel("downtown")
	command("menu")
	# The creator opens behind the loading picture, so it is there when that fades.
	if profile.fresh and OS.get_environment("AFTERHOURS_TEST")!="1":
		_welcome()
	cover.ride(self,"")
	if OS.has_feature("probe"): add_child(load("res://probe/probe.gd").new()) # only in the test build

func _save():
	if home and not room.has_meta("visited"):
		room.store(profile)
		link.share_home()
	if not play.save_owned_only(profile.save):
		sheet.flash("Local save failed")

func _spawn():
	player.position=Vector3(0,0,4 if home else 6)
	player.velocity=Vector3.ZERO
	player.facing=0.0
	action=""

func _map():
	_pause("map")
	atlas=load("res://ui/map.gd").new()
	add_child(atlas)
	atlas.configure(district,profile.stamps)
	atlas.travel.connect(_ride)
	atlas.closed.connect(_play)

## Travelling with the loading picture; online the server decides first.
func _ride(destination:String):
	if net.connected: _travel(destination)
	else: cover.ride(self,destination,_travel.bind(destination))

func _travel(destination:String):
	if link.travel(destination):
		return
	together.clear()
	games.clear()
	if room: audio.play("door")
	sheet.toast.hide()
	if room:
		_save()
		hour=room.hour
		room.free()
	district=destination
	home=district=="home"
	stops=Places.stops(district) if Places.has(district) else (BEACH if district=="coast" else (ROOF if district=="roof" else SPOTS))
	match district:
		"home":
			room=Home.new()
			if link.visiting: link.furnish(room)
			else: room.open(profile)
			room.seat_tapped.connect(_tap_seat)
			room.refused.connect(sheet.flash)
			room.piece_tapped.connect(_use_piece)
			room.guard=pets.hit
		"coast": room=load("res://world/coast.gd").new()
		"roof": room=load("res://world/roof.gd").new()
		_: room=load(Places.LIST[district].scene).new() if Places.has(district) else City.new()
	add_child(room)
	room.set_hour(hour)
	_spawn()
	locals.enter(district,room)
	if room.has_method("enter"): room.enter(self)
	pets.enter(district,room)
	previous_hint=""
	_play()
	if home and not told_home:
		told_home=true
		sheet.flash("Tap seats, lamps, screens and players to use them")

func _play():
	together.leave_screen()
	games.leave_screen()
	_close_picker()
	play.leave_screen()
	if is_instance_valid(atlas):
		atlas.queue_free()
		atlas=null
	if screen in ["sit","rhythm"]:
		action=""
		rhythm=null
	if screen=="edit":
		if is_instance_valid(decorator):
			decorator.close()
		room.end_edit()
		_spawn()
	if social:
		social.close()
	_close_closet()
	_close_creator()
	_tidy()
	if screen in ["wardrobe","edit"]:
		_save()
	screen="game"
	avatar.position=Vector3.ZERO
	avatar.visible=true
	player.active=true
	hud.show_screen("game")
	sheet.clear()
	_track()

func _pause(id:String):
	_close_picker()
	screen=id
	player.active=false
	player.camera.make_current()
	hud.show_screen("hidden")
	sheet.clear()

func command(id:String):
	if id.begins_with("do:"): # things to do in the newer places, see world/place.gd
		if screen=="game" and room.has_method("do"): room.do(id.trim_prefix("do:"))
		return
	if games.command(id) or play.command(id): return
	match id:
		"play": _play()
		"map": _map()
		"city","home": _ride("home" if id=="home" else "downtown")
		"menu","wardrobe":
			if id=="wardrobe" and net.connected:
				command("online")
				social.show_tab("Shop")
				return
			_pause(id)
			action=""
			turn=0
			portrait=false
			var base:=Vector3(0,0,2 if home else 4)
			avatar.global_position=base+Vector3(0.65,0,0)
			stage.position=base+Vector3(0,1.42,2.85)
			stage.fov=43
			stage.look_at(base+Vector3(0,1,0))
			stage.make_current()
			if id=="menu":
				hud.show_screen("menu")
			else:
				_wardrobe()
		"wave","dance": _emote(id)
		"emotes": _pick_emote()
		"settings":
			var back:=screen
			_pause("settings")
			_settings(back)
		"photo": _photo()
		"quests":
			_pause(id)
			_journal()
		"online":
			_pause(id)
			if not social:
				social=load("res://ui/social.gd").new()
			social.open(self)
		_:
			if Emotes.ITEMS.has(id): _emote(id)

func _emote(id:String):
	_close_picker()
	if id not in Emotes.available(avatar.get_model()): return
	var item:Dictionary=Emotes.ITEMS[id]
	action="" if action==id else id
	wave_time=INF if item.loop else item.length-0.05
	profile.emotes.erase(id)
	profile.emotes=Emotes.sanitize([id]+profile.emotes)

func _pick_emote():
	if picker:
		_close_picker()
		return
	picker=load("res://ui/emotes.gd").new()
	picker.styles=avatar.styles
	picker.styled.connect(games.set_style)
	add_child(picker)
	picker.configure(avatar.get_model(),profile.emotes,action)
	picker.picked.connect(_emote)
	picker.closed.connect(_close_picker)

func _close_picker():
	if picker:
		picker.queue_free()
		picker=null

func _settings(back:String):
	settings_back="menu" if back=="menu" else "play"
	load("res://ui/settings.gd").open(sheet,profile,audio,quality,_leave_settings)

func _leave_settings():
	_save()
	if district=="downtown" and room.snowy!=City.Season.winter(): _change_season()
	command(settings_back)

## The city again, with or without its snow; the player stays where they are.
func _change_season():
	if net.connected: return # next time they arrive
	var spot:Vector3=player.position
	var way:float=player.facing
	var back:=screen
	_travel("downtown")
	player.position=spot
	player.facing=way
	if back=="menu": command("menu")

func _track():
	nearby=""
	var hint:="Tap things to use them" if home and room.has_meta("visited") else "Tap here to decorate"
	if not home:
		var best:=INF
		for place in stops:
			var dist:float=player.position.distance_to(stops[place])
			if dist<2.1:
				nearby=place
				if place not in profile.stamps and not net.connected:
					profile.stamps.append(place)
					_save()
					sheet.flash("Passport stamped   /   "+place)
			if place not in profile.stamps and dist<best:
				best=dist
				hint="%s   ·   %d m"%[place,ceili(dist)]
		if best==INF: hint="City passport   ·   %d / %d"%[stops.size(),stops.size()]
		if nearby: hint=nearby+"   ·   Discovered"
	var area:String=room.HOMES[room.home_id].title+"  /  Home" if home else ("Downtown   ·   Online" if net.connected else "Downtown   ·   Solo")
	if district=="coast": area="Coastline   ·   Solo"
	if district=="roof": area="Halcyon Roof   ·   Solo"
	if Places.has(district): area=Places.LIST[district].title+"   ·   Solo"
	if net.connected and net.room: area=link.title()
	if previous_hint!=area+hint:
		hud.status(area,hint)
		previous_hint=area+hint

func _journal():
	sheet.open(room.HOMES[room.home_id].title if home else "City passport")
	if play.journal(): return
	if home:
		sheet.label("You are visiting" if room.has_meta("visited") else "Your home")
		if room.has_seat(): sheet.button(sheet.column,"Take a seat",_sit)
		if not room.has_meta("visited"):
			sheet.button(sheet.column,"Decorate",_edit,true)
			sheet.button(sheet.column,"My homes",_homes)
			sheet.button(sheet.column,"My pets",_pets)
			sheet.button(sheet.column,"Guests and guest book",party.page)
	else:
		sheet.label("Visit each stop to collect its stamp.")
		for place in stops:
			var v:Vector3=stops[place]-player.position
			var direction:=("East" if v.x>0 else "West") if abs(v.x)>abs(v.z) else ("South" if v.z>0 else "North")
			sheet.label(place+"     /     "+("Collected" if place in profile.stamps else "%s · %d m"%[direction,ceili(v.length())]))
		sheet.label("Title   /   "+("City guide" if profile.stamps.size()>=SPOTS.size()+BEACH.size()+ROOF.size()+Places.badges().size() else ("Local" if profile.stamps.size()>=3 else "New arrival")),20,sheet.LIME)
	if not home:
		sheet.button(sheet.column,"Dance challenge   /   Best %d"%profile.best_score,_dance_game,true)
	shots=PackedStringArray()
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("Afterhours-") and f.ends_with(".png"):
			shots.append(f)
	if not shots.is_empty():
		shots.sort()
		sheet.button(sheet.column,"Photo album   /   %d"%shots.size(),_album.bind(shots.size()-1))
	sheet.button(sheet.column,"Settings",command.bind("settings"))
	sheet.button(sheet.column,"Back",_play)

func _album(index:int):
	photo_index=posmod(index,shots.size())
	screen="album"
	sheet.open("",true)
	var image:=Image.load_from_file("user://"+shots[photo_index])
	if image:
		var photo:=TextureRect.new()
		photo.texture=ImageTexture.create_from_image(image)
		photo.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		photo.custom_minimum_size=Vector2(1000,550)
		sheet.column.add_child(photo)
	else:
		sheet.label("Image unavailable")
	var r=sheet.row()
	if shots.size()>1:
		sheet.button(r,"Previous",_album.bind(photo_index-1))
		sheet.button(r,"Next",_album.bind(photo_index+1))
	sheet.button(r,"Delete photo",_confirm_photo_delete.bind(shots[photo_index]))
	sheet.button(r,"Close",_play,true)

func _confirm_photo_delete(filename:String):
	sheet.open("Delete this photo?")
	sheet.label("This permanently removes the local image.")
	sheet.button(sheet.column,"Delete permanently",_delete_photo.bind(filename))
	sheet.button(sheet.column,"Cancel",_album.bind(photo_index),true)

func _delete_photo(filename:String):
	if filename not in shots or filename.get_file()!=filename or not filename.begins_with("Afterhours-") or not filename.ends_with(".png"):
		_album(photo_index)
		return
	var err:=DirAccess.remove_absolute(ProjectSettings.globalize_path("user://"+filename))
	if err!=OK:
		_album(photo_index)
		sheet.flash("Photo could not be deleted")
		return
	shots.remove_at(shots.find(filename))
	if shots.is_empty():
		screen="quests"
		_journal()
	else:
		_album(mini(photo_index,shots.size()-1))
	sheet.flash("Photo deleted")

func _tap_seat(piece:int,seat:int):
	if screen=="game" and not _on_stick(): _sit(piece,seat)

func _on_stick()->bool:
	# A tap on the walking stick is not a tap on the furniture behind it.
	var stick=player._stick
	return stick.offset(room.last_tap).length()<=stick.RADIUS*1.48

func _use_piece(piece:int):
	if screen=="game" and not _on_stick() and room.use_at(piece)=="plant" and not room.has_meta("visited"):
		load("res://ui/garden.gd").open(self,piece)
		return
	if screen=="sit" or screen=="game" and not _on_stick():
		sheet.flash(room.use_piece(piece))
		var use:String=room.use_at(piece)
		audio.play("piano" if use=="piano" else ("purr" if room.save_layout()[piece][0]=="cat_sleeping" else ("cloth" if use=="pet" else room.Furniture.ITEMS[room.save_layout()[piece][0]].get("sound","tap"))))

func _sit(piece:=-1,seat:=0):
	if link.seat_taken(room.global_transform*room.seat_transform(piece,seat).origin): return
	_pause("sit")
	avatar.global_transform=room.global_transform*room.seat_transform(piece,seat)
	action="sit"
	stage.fov=49
	stage.global_transform=room.global_transform*room.seat_camera(piece,seat)
	stage.make_current()
	sheet.open("",true)
	sheet.button(sheet.row(),"Stand up",_play,true)

func _dance_game():
	_pause("rhythm")
	action="dance"
	rhythm=load("res://ui/rhythm.gd").new()
	rhythm.finished.connect(_score)
	rhythm.pay=play.dance_round
	add_child(rhythm)

func _score(points:int):
	if points>profile.best_score and not net.connected:
		profile.best_score=points
		audio.play("cheer")
		_save()
		sheet.flash("Personal best   /   %d"%points)
	_play()

func _focus_face(value:bool):
	portrait=value
	turn=0
	_wardrobe()

func _sync_avatar_model():
	if net.connected:
		return   # online/session.gd shows the appearance the server accepted
	var desired: String = profile.model_id
	if avatar.person!=profile.person:
		avatar.person=profile.person.duplicate(true)
		if avatar.get_model()==desired: avatar.set_model(desired)
	if avatar.get_model()!=desired:
		if not avatar.set_model(desired):
			avatar.set_model("")
	if screen=="wardrobe":
		_wardrobe()

## The person of one's own, see ui/creator.gd. On the very first start it comes
## before the menu; later the wardrobe opens it.
var creator
func _create(first:=false):
	if not first:
		_close_closet()
		sheet.clear()
	screen="wardrobe"
	player.active=false
	hud.show_screen("hidden")
	turn=0
	creator=load("res://ui/creator.gd").new()
	creator.setup(profile,avatar,stage,first)
	creator.closed.connect(func():
		_close_creator()
		if first:
			_save()
			command("menu")
		else: _wardrobe())
	creator.done.connect(func(model,person,title):
		profile.me={"model":model,"person":person}
		profile.name=title
		var first_clothes:Dictionary=creator.first_clothes()
		for slot in first_clothes:
			if not Garments.wearable(profile.clothes[slot],model,true) if profile.clothes[slot] else true:
				if slot!="bottom" or not Garments.ITEMS.get(profile.clothes.top,{}).has("whole"):
					profile.clothes[slot]=first_clothes[slot]
		creator.queue_free()
		creator=null
		_select_model("me",first)
		if first: command("menu"))
	creator.turned.connect(func(amount):turn+=amount)
	add_child(creator)

func _close_creator():
	if creator:
		creator.queue_free()
		creator=null
		avatar.person=profile.person
		avatar.clothes=profile.clothes.duplicate()
		avatar.set_model(profile.model_id)

## The very first start: choose who you want to be. Done leads into the city.
func _welcome():
	_be("w_bella")
	sheet.flash("Who do you want to be?")

## A complete look (actor/looks.gd): the player is this person from now on.
func _be(id:String):
	var Looks=load("res://actor/looks.gd")
	profile.me={"model":Looks.ITEMS[id].model,"person":Looks.person(id)}
	_select_model("me")

func _select_model(id:String,quiet:=false):
	var wanted:={}
	if id=="me":
		if profile.me.is_empty():
			_create()
			return
		id=profile.me.model
		wanted=profile.me.person.duplicate(true)
	avatar.person=wanted
	if id!="" and not avatar.model_available(id):
		sheet.flash("This character is unavailable")
		return
	if not avatar.set_model(id):
		sheet.flash("Character could not be loaded")
		return
	profile.model_id=id
	profile.person=wanted
	portrait=false
	turn=0
	if not quiet:
		avatar.dress_studio(profile.clothes,profile.dyes)
	_save()
	if not quiet: _wardrobe()

## The picture wardrobe. For the editable avatar it holds the accessories only.
func _open_closet():
	sheet.clear()
	if closet:
		closet.refresh()
		return
	closet=load("res://ui/wardrobe.gd").new()
	closet.setup(profile,avatar,stage)
	closet.closed.connect(_play)
	closet.model_wanted.connect(_select_model)
	closet.create_wanted.connect(func():
		# From a complete look one starts afresh, with parts of one's own.
		if avatar.Person.is_whole(profile.person,profile.model_id):
			profile.me={"model":profile.model_id,"person":avatar.Person.random(profile.model_id)}
		_create())
	closet.look_wanted.connect(_be)
	closet.turned.connect(func(amount):turn+=amount)
	closet.saved.connect(_save)
	closet.notice.connect(sheet.flash)
	add_child(closet)

func _close_closet():
	if closet:
		closet.revert()
		closet.queue_free()
		closet=null

## Every combination tried on leaves meshes that were cut to fit each other. What is
## worn stays in use by the people who wear it; the rest is made again when needed.
func _tidy():
	if Garments._bodies.size()>40:
		Garments._bodies.clear()
	if avatar.Person._meshes.size()>40:
		avatar.Person._meshes.clear()
	var shaped:Dictionary=preload("res://actor/shape.gd")._meshes
	if shaped.size()>40:
		shaped.clear()

func _wardrobe():
	if avatar.get_model()!="":
		_open_closet()
		return
	_close_closet()
	sheet.open("Personal style")
	var model_row=sheet.row()
	for choice in [["me","Me" if profile.me else "Create me"],["female","Woman"],["male","Man"],["street","Street 01"],["","Custom"]]:
		if choice[0]=="me" or avatar.model_available(choice[0]):
			sheet.button(model_row,choice[1],_select_model.bind(choice[0]),choice[0]=="")
	sheet.button(sheet.column,"Glasses, hats, bags and more",_open_closet)
	var tabs=sheet.row()
	sheet.button(tabs,"Outfit",_focus_face.bind(false),not portrait)
	sheet.button(tabs,"Face & hair",_focus_face.bind(true),portrait)
	var base:=Vector3(0,0,2 if home else 4)
	if portrait:
		stage.position=base+Vector3(.51,1.66,1.15)
		stage.fov=32
		stage.look_at(base+Vector3(.39,1.59,0))
	else:
		stage.position=base+Vector3(0,1.42,2.85)
		stage.fov=43
		stage.look_at(base+Vector3(0,1,0))
	for key in (["skin","face","eyes","style","hair"] if portrait else ["top","bottom"]):
		var r=sheet.row()
		sheet.button(r,"−",_change.bind(key,-1))
		sheet.button(r,key.capitalize()+"   /   "+OPTIONS[key][int(profile.look[key])],_change.bind(key,1))
		sheet.button(r,"+",_change.bind(key,1))
	var rack=sheet.row()
	for i in profile.outfits.size():
		sheet.button(rack,"Look %d"%(i+1),_wear.bind(i))
	sheet.button(rack,"Save look",_store)
	var row=sheet.row()
	sheet.button(row,"Turn",func():turn+=PI/2)
	sheet.button(row,"Done",_play,true)

func _change(key:String,step:int):
	profile.look[key]=posmod(int(profile.look[key])+step,4)
	avatar.dress(profile.look)
	_wardrobe()

func _store():
	if profile.outfits.size()==3:
		profile.outfits.pop_front()
		sheet.flash("Replaced oldest look")
	profile.outfits.append(profile.look.duplicate())
	_save()
	_wardrobe()

func _wear(index:int):
	profile.look=profile.outfits[index].duplicate()
	avatar.dress(profile.look)
	_wardrobe()

func _edit():
	_pause("edit")
	avatar.hide()
	room.begin_edit()
	decorator=load("res://ui/decorate.gd").new()
	add_child(decorator)
	decorator.open(room,profile,sheet)
	decorator.finished.connect(_play)
	decorator.shop_wanted.connect(play.open_shop.bind("Furniture"))

func _pets():
	load("res://ui/pets.gd").list(self)

func _homes():
	load("res://ui/homes.gd").list(self,sheet,profile)

func _move_home(id:String):
	_save()
	profile.homes["now"]=id
	home=false # already saved; do not write the old room over the new choice
	_travel("home")

func _photo():
	if together.holds():
		together._capture()
		return
	_pause("photo")
	audio.play("camera")
	sheet.toast.hide()
	await RenderingServer.frame_post_draw
	var pic=get_viewport().get_texture().get_image()
	var path="user://Afterhours-%d.png"%int(Time.get_unix_time_from_system()*1000)
	var ok=pic!=null and pic.save_png(path)==OK
	if ok: play.did("photo")
	_play()
	sheet.flash("Photo saved   /   Tap the location to view" if ok else "Photo could not be saved")
	if ok: games.snapped() # the photo of the day

func _process(delta):
	if screen=="game":
		_track()
	var speed:float=player.velocity.length()
	wave_time-=delta
	if speed>0.15 or (wave_time<0 and action!="" and not Emotes.ITEMS.get(action,{"loop":true}).loop):
		action=""
	var led:bool=together.holds() or games.holds()
	if screen not in ["sit","ride"] and not led:
		avatar.rotation.y=PI+turn-0.18 if screen in ["wardrobe","menu","fitting"] else player.facing
	if not led: avatar.animate(room.pace(speed) if room.has_method("pace") else speed,action,delta)
	audio.follow(self,delta)
	link.step()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and room:
		_save()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and phone.first_back():
		if screen=="menu" and not cover.busy:
			_save()
			phone.leave()
			return
		_back()

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		_back()

func _back():
	if cover.busy: return
	if creator: # Back leaves the creator the way Skip and Cancel do
		creator.closed.emit()
		return
	if picker:
		_close_picker()
		return
	if screen=="settings":
		_leave_settings()
		return
	if games.back() or play.back(): return
	if screen=="rhythm":
		rhythm._exit()
		return
	if screen!="photo":
		command("menu" if screen=="game" else "play")
