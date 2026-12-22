extends Node3D
const City=preload("res://world/city.gd")
const Home=preload("res://world/home.gd")
const Avatar=preload("res://actor/avatar.gd")
const Wearables=preload("res://actor/accessories.gd")
const Garments:=preload("res://actor/garments.gd")
const Emotes:=preload("res://actor/emotes.gd")
const SPOTS={"Café Sol":Vector3(-9,0,-8),"Luma":Vector3(10,0,-8),"West Pier":Vector3(-11,0,6),"After Dark":Vector3(0,0,-14)}
const BEACH={"Tide Club":Vector3(-10,0,-4),"Coral Beach":Vector3(10,0,-5),"Sun Deck":Vector3(0,0,-11)}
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
var stage:=Camera3D.new()
var room
var home:=false
var screen:=""
var action:=""
var wave_time:=0.0
var peers:={}
var models:={}
var turn:=0.0
var nearby:=""
var previous_hint:=""
var rhythm
var decorator
var shots:=PackedStringArray()
var photo_index:=0

func _ready():
	profile.restore()
	_quality()
	add_child(audio)
	audio.apply(profile.audio)
	add_child(player)
	player.add_child(avatar)
	avatar.dress(profile.look)
	add_child(stage)
	add_child(hud)
	add_child(sheet)
	add_child(net)
	net.link_changed.connect(_sync_avatar_model)
	avatar.wear(profile.worn)
	avatar.dress_studio(profile.clothes)
	_sync_avatar_model()
	hud.command.connect(command)
	net.notice.connect(sheet.flash)
	net.snapshot.connect(_snapshot)
	net.chat_line.connect(func(line):
		audio.play("message")
		if screen=="game": sheet.flash(line))
	_travel("downtown")
	command("menu")

func _quality():
	Engine.max_fps=30 if profile.low else 60
	get_viewport().scaling_3d_scale=0.7 if profile.low else 1.0
	get_viewport().msaa_3d=Viewport.MSAA_DISABLED if profile.low else Viewport.MSAA_2X

func _save():
	if home:
		room.store(profile)
	if not profile.save():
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
	atlas.travel.connect(_travel)
	atlas.closed.connect(_play)

func _travel(destination:String):
	if room: audio.play("door")
	sheet.toast.hide()
	if room:
		_save()
		net.leave()
		if district!="coast":
			hour=room.hour
		room.free()
	district=destination
	home=district=="home"
	stops=BEACH if district=="coast" else SPOTS
	match district:
		"home":
			room=Home.new()
			room.open(profile)
			room.seat_tapped.connect(_tap_seat)
			room.refused.connect(sheet.flash)
		"coast": room=load("res://world/coast.gd").new()
		_: room=City.new()
	add_child(room)
	if district!="coast": room.set_hour(hour)
	_spawn()
	previous_hint=""
	_play()

func _play():
	_close_picker()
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
	match id:
		"play": _play()
		"map": _map()
		"city","home": _travel("home" if id=="home" else "downtown")
		"menu","wardrobe":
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
		_:
			if Emotes.ITEMS.has(id): _emote(id)
		"photo": _photo()
		"quests":
			_pause(id)
			_journal()
		"online":
			if home:
				_pause("quests")
				_journal()
				return
			_pause(id)
			if not social:
				social=load("res://ui/social.gd").new()
			social.open(sheet,net,peers,_play,_spawn)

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
	load("res://ui/settings.gd").open(sheet,profile,audio,_quality,_leave_settings)

func _leave_settings():
	_save()
	command(settings_back)

func _track():
	nearby=""
	var hint:="Tap a seat to sit   ·   Tap here to decorate"
	if not home:
		var best:=INF
		for place in stops:
			var dist:float=player.position.distance_to(stops[place])
			if dist<2.1:
				nearby=place
				if place not in profile.stamps:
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
	if previous_hint!=area+hint:
		hud.status(area,hint)
		previous_hint=area+hint

func _journal():
	sheet.open(room.HOMES[room.home_id].title if home else "City passport")
	if home:
		if room.has_seat(): sheet.button(sheet.column,"Take a seat",_sit)
		sheet.button(sheet.column,"Decorate",_edit,true)
		sheet.button(sheet.column,"My homes",_homes)
	else:
		sheet.label("Visit each stop to collect its stamp.")
		for place in stops:
			var v:Vector3=stops[place]-player.position
			var direction:=("East" if v.x>0 else "West") if abs(v.x)>abs(v.z) else ("South" if v.z>0 else "North")
			sheet.label(place+"     /     "+("Collected" if place in profile.stamps else "%s · %d m"%[direction,ceili(v.length())]))
		sheet.label("Title   /   "+("City guide" if profile.stamps.size()>=SPOTS.size()+BEACH.size() else ("Local" if profile.stamps.size()>=3 else "New arrival")),20,sheet.LIME)
	if not home:
		if district=="downtown" and player.position.distance_to(SPOTS["After Dark"])<3.0:
			sheet.button(sheet.column,"After Dark / Dance floor",_club_dance,true)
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
	# A tap on the walking stick is not a tap on the furniture behind it.
	var stick=player._stick
	if screen=="game" and stick.offset(room.last_tap).length()>stick.RADIUS*1.48:
		_sit(piece,seat)

func _sit(piece:=-1,seat:=0):
	_pause("sit")
	avatar.global_transform=room.global_transform*room.seat_transform(piece,seat)
	action="sit"
	stage.fov=49
	stage.global_transform=room.global_transform*room.seat_camera(piece,seat)
	stage.make_current()
	sheet.open("",true)
	sheet.button(sheet.row(),"Stand up",_play,true)

func _club_dance():
	_play()
	action="dance"

func _dance_game():
	_pause("rhythm")
	action="dance"
	rhythm=load("res://ui/rhythm.gd").new()
	rhythm.finished.connect(_score)
	add_child(rhythm)

func _score(points:int):
	if points>profile.best_score:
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
	# The existing server protocol only supports the modular look dictionary.
	# Authored characters are limited to solo play until model IDs are synchronized.
	var desired: String = "" if net.connected else profile.model_id
	if avatar.get_model()!=desired:
		if not avatar.set_model(desired):
			avatar.set_model("")
	if screen=="wardrobe":
		_wardrobe()

func _select_model(id:String):
	if id!="" and (net.connected or not avatar.model_available(id)):
		sheet.flash("This character is unavailable")
		return
	if not avatar.set_model(id):
		sheet.flash("Character could not be loaded")
		return
	profile.model_id=id
	portrait=false
	turn=0
	_save()
	_wardrobe()

## Each tap moves the slot to its next item; the last tap takes it off.
func _next_wearable(slot:String):
	var choices:Array=Wearables.SLOTS[slot]
	profile.worn[slot]=choices[(choices.find(profile.worn[slot])+1)%choices.size()]
	avatar.wear(profile.worn)
	_save()
	_wardrobe()

func _next_garment(slot:String):
	var choices:Array=Garments.choices(slot,avatar.get_model())
	profile.clothes[slot]=choices[(choices.find(profile.clothes[slot])+1)%choices.size()]
	avatar.dress_studio(profile.clothes)
	_save()
	_wardrobe()

func _wardrobe():
	sheet.open("Personal style")
	var imported: String=avatar.get_model()
	if not net.connected:
		var model_row=sheet.row()
		for choice in [["female","Woman"],["male","Man"],["street","Street 01"],["","Custom"]]:
			if avatar.model_available(choice[0]):
				sheet.button(model_row,choice[1],_select_model.bind(choice[0]),imported==choice[0])
	var extras=sheet.row()
	for slot in Wearables.SLOTS:
		var item:String=profile.worn[slot]
		sheet.button(extras,Wearables.ITEMS[item].title if item else "+ "+slot.capitalize(),_next_wearable.bind(slot),item!="")
	if not imported.is_empty():
		var base:=Vector3(0,0,2 if home else 4)
		stage.position=base+Vector3(0,1.42,2.85)
		stage.fov=43
		stage.look_at(base+Vector3(0,1,0))
		if Garments.choices("top",imported).size()>1:
			var closet=sheet.row()
			for slot in Garments.EMPTY:
				var id:String=profile.clothes[slot]
				sheet.button(closet,slot.capitalize()+"   /   "+(Garments.ITEMS[id].title if id else "Original"),_next_garment.bind(slot),id!="")
		else:
			sheet.label("Studio character · fixed outfit")
		sheet.label("Custom mode unlocks the editable face and hair.",16)
		sheet.label("Studio characters are local-only for now.",16)
		var imported_row=sheet.row()
		sheet.button(imported_row,"Turn",func():turn+=PI/2)
		sheet.button(imported_row,"Done",_play,true)
		return
	if net.connected and profile.model_id!="":
		sheet.label("Online mode uses the customizable avatar.",16)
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

func _homes():
	load("res://ui/homes.gd").list(self,sheet,profile)

func _move_home(id:String):
	_save()
	profile.homes["now"]=id
	home=false # already saved; do not write the old room over the new choice
	_travel("home")

func _photo():
	_pause("photo")
	audio.play("camera")
	sheet.toast.hide()
	await RenderingServer.frame_post_draw
	var pic=get_viewport().get_texture().get_image()
	var path="user://Afterhours-%d.png"%int(Time.get_unix_time_from_system()*1000)
	var ok=pic!=null and pic.save_png(path)==OK
	_play()
	sheet.flash("Photo saved   /   Tap the location to view" if ok else "Photo could not be saved")

func _snapshot(data:Dictionary):
	peers=data
	for id in models.keys():
		if not peers.has(id):
			models[id].queue_free()
			models.erase(id)
	for id in peers:
		var p=peers[id]
		if not models.has(id):
			var model=Avatar.new()
			add_child(model)
			model.position=Vector3(p.x,0,p.z)
			var tag:=Label3D.new()
			tag.text=p.name+" · "+id.left(4)
			tag.position.y=2.12
			tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			model.add_child(tag)
			models[id]=model
		models[id].dress(p.look)

func _process(delta):
	if screen=="game":
		_track()
	var speed:float=player.velocity.length()
	wave_time-=delta
	if speed>0.15 or (wave_time<0 and action!="" and not Emotes.ITEMS.get(action,{"loop":true}).loop):
		action=""
	if screen!="sit":
		avatar.rotation.y=PI+turn-0.18 if screen in ["wardrobe","menu"] else player.facing
	avatar.animate(speed,action,delta)
	audio.follow(self,delta)
	if net.connected:
		net.send_pose(player.position,player.facing,profile.look,action)
	for id in models:
		var m=models[id]
		var p=peers[id]
		var dest:=Vector3(p.x,0,p.z)
		var gap:float=m.position.distance_to(dest)
		m.position=m.position.lerp(dest,1.0-exp(-14*delta))
		m.rotation.y=lerp_angle(m.rotation.y,p.yaw,1.0-exp(-15*delta))
		m.animate(minf(gap*10,4.6),p.action,delta)

func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED and room:
		_save()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		_back()

func _back():
	if picker:
		_close_picker()
		return
	if screen=="settings":
		_leave_settings()
		return
	if screen=="rhythm":
		rhythm._exit()
		return
	if screen!="photo":
		command("menu" if screen=="game" else "play")
