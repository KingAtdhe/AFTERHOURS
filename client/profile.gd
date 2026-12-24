extends RefCounted
## Only local creative preferences. Never inventory, account privileges or funds.
const FILE := "user://life.json"
## The body model of the player, "female" or "male", and who they are (actor/person.gd).
var model_id := "female"
var layout := []        # furniture of builds up to 0.4, read once
## Pets: "now" and the list "mine", see world/pets.gd.
var pet := {"now":0,"mine":[]}
## Love, rivals, favours, see game/bonds.gd.
var bonds := {"partner":"","since":0,"with":{}}
var homes := {}         # "now" and one {items, wall, floor} per home, see world/home.gd
var stamps := []
## True while the lowest picture quality is in use; game/quality.gd sets it.
var low := false
var quality := "auto"
var auto_level := ""
var fps := 60
## Snow in the city: "auto" follows the calendar, "on", "off". See world/season.gd.
const Season := preload("res://world/season.gd")
const Accessories := preload("res://actor/accessories.gd")
var worn := Accessories.EMPTY.duplicate()
## Up to six complete looks: {"model","person","worn"}. favourites: ids of anything one buys.
var looks := []
var favourites := []
const Person := preload("res://actor/person.gd")
const Old := preload("res://actor/old_people.gd")
var person := {}
## Credits that came back for garments no longer sold; the game says so once.
var refunded := 0
var name := ""
var fresh := true # nothing was ever saved on this device
## Solo Credits, level and owned items.
const Life := preload("res://game/life.gd")
var life := Life.new()
var best_score:=0
## Volumes and mute, and the emotes used last.
const Audio := preload("res://game/audio.gd")
var audio := Audio.DEFAULTS.duplicate()
const Emotes := preload("res://actor/emotes.gd")
var emotes := []

func restore() -> void:
	for path in [FILE,FILE+".old"]:
		if not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		# Comparing two kinds of values stops the script, and with it the rest of the save.
		if not data is Dictionary or typeof(data.get("schema")) not in [TYPE_FLOAT,TYPE_INT] or data.schema!=1 or not (data.get("look") is Dictionary or data.get("person") is Dictionary):
			continue
		_who(data)
		if data.get("layout") is Array:
			layout=data.layout
		if data.get("homes") is Dictionary:
			homes=data.homes
		pet=load("res://world/pets.gd").sanitize(data.get("pet"))
		bonds=load("res://game/bonds.gd").clean(data.get("bonds"))
		if data.get("stamps") is Array:
			for id in ["Café Sol","Luma","West Pier","After Dark","Tide Club","Coral Beach","Sun Deck","Glass Pool","Fire Lounge","Lantern Garden"]+preload("res://world/places.gd").badges():
				if id in data.stamps:
					stamps.append(id)
		if typeof(data.get("best")) in [TYPE_FLOAT,TYPE_INT]:
			best_score=clampi(int(data.best),0,3200)
		low=data.get("low") is bool and data.low
		# Up to 0.5.1 there was one switch: battery mode, which also meant 30 frames.
		var mode:Variant=data.get("quality","low" if low else "auto")
		quality=mode if mode is String and mode in ["auto","low","medium","high"] else "auto"
		var found:Variant=data.get("auto_level","")
		auto_level=found if found is String and found in ["low","medium","high"] else ""
		var rate:Variant=data.get("fps",30 if low else 60)
		fps=30 if typeof(rate) in [TYPE_INT,TYPE_FLOAT] and int(rate)==30 else 60
		var snow:Variant=data.get("winter","auto")
		Season.mode=snow if snow is String and snow in Season.MODES else "auto"
		audio=Audio.sanitize(data.get("audio"))
		emotes=Emotes.sanitize(data.get("emotes"))
		worn=Accessories.sanitize(data.get("worn"))
		fresh=false
		name=Person.clean_name(data.get("name"))
		favourites=data.favourites.filter(func(id): return id is String and not Life.item(id).is_empty()).slice(0,200) if data.get("favourites") is Array else []
		if data.get("looks") is Array:
			looks=data.looks.map(clean_look).filter(func(entry): return not entry.is_empty()).slice(0,6)
		life.unpack(data.get("life"))
		if data.get("life") is Dictionary and not life.done.has("whole_people"):
			refunded=Old.refund(life.owned)
			life.credits=mini(life.credits+refunded,life.MAX_CREDITS)
		life.done["whole_people"]=true
		# Saves from before the shop keep what they were already wearing.
		if not data.has("life"):
			for id:String in worn.values():
				if id:
					life.owned[id]=true
		# What is worn has to be one's own.
		if not Person.Looks.ITEMS.has(person.face) or not life.owns(person.face):
			person=Person.DEFAULT[model_id].duplicate()
		if not owns_outfit(person.outfit):
			person.outfit=""
		if not owns_outfit(person.legs) or not Person.Whole.Legs.fits(person.legs,person.face,person.outfit):
			person.legs=""
		return
	life.done["whole_people"]=true
	person=Person.DEFAULT[model_id].duplicate()

## Who the player is. Until 0.9 it could also be somebody put together from parts, one of
## two ready-made characters, a third one ("street") or the simple avatar of the first
## builds (""); all of them become a whole person near to them.
func _who(data:Dictionary) -> void:
	var model:Variant=data.get("model_id","female" if data.get("street") is bool and data.street else "")
	var found:={}
	if model is String and model in ["female","male"]:
		found=Person.sanitize(data.get("person"),model)
	var made:Variant=data.get("me") # the person last made, when a ready-made one is worn
	if found.is_empty() and made is Dictionary and made.get("model") is String and made.model in ["female","male"]:
		model=made.model
		found=Person.sanitize(made.get("person"),model)
	if found.is_empty():
		var first:Array=Old.first(model,data.get("look"))
		model=first[0]
		found=first[1]
	model_id=model
	person=found
	# The colours of the clothes they wore, where such a colour exists.
	if data.get("clothes") is Dictionary and data.get("dyes") is Dictionary:
		for slot:String in ["top","bottom","shoes"]:
			var colour:Variant=data.dyes.get(data.clothes.get(slot,""),"")
			if colour is String and Person.Looks.Palette.CLOTH.has(colour) and person[slot]=="":
				person[slot]=colour

## Somebody's outfit is one's own when it was bought, or with the complete look it is from.
func owns_outfit(id:String) -> bool:
	return id=="" or life.owns(id) or life.owned.has("w_"+id.trim_prefix("o_")) or (Person.Looks.ITEMS.has("w_"+id.trim_prefix("o_")) and life.owns("w_"+id.trim_prefix("o_")))

static func clean_look(value:Variant) -> Dictionary:
	if not value is Dictionary or not value.get("model") is String or value.model not in ["female","male"]:
		return {}
	var who:=Person.sanitize(value.get("person"),value.model)
	return {} if who.is_empty() else {"model":value.model,"person":who,"worn":Accessories.sanitize(value.get("worn"))}

func save() -> bool:
	var file:=FileAccess.open(FILE+".new",FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify({"schema":1,"best":best_score,"layout":layout,"homes":homes,"pet":pet,"bonds":bonds,"audio":audio,"emotes":emotes,"stamps":stamps,"low":low,"quality":quality,"auto_level":auto_level,"fps":fps,"winter":Season.mode,"model_id":model_id,"worn":worn,"looks":looks,"favourites":favourites,"person":person,"name":name,"life":life.pack()}))
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	if not ok:
		return false
	var dir:=DirAccess.open("user://")
	if dir.file_exists(FILE) and dir.rename(FILE,FILE+".old")!=OK:
		return false
	return dir.rename(FILE+".new",FILE)==OK
