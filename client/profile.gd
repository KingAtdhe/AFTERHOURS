extends RefCounted
## Only local creative preferences. Never inventory, account privileges or funds.
const FILE := "user://life.json"
const DEFAULT := {"skin":0,"style":0,"hair":0,"top":0,"bottom":0,"eyes":0,"face":0}
var look := DEFAULT.duplicate()
## The authored character is a standalone local presentation, not an equipped outfit.
## Old saves retain their existing editable avatar.
var model_id := "female"
var outfits := []
var layout := []        # furniture of builds up to 0.4, read once
## Pets: "now" and the list "mine", see world/pets.gd.
var pet := {"now":0,"mine":[]}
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
const Garments := preload("res://actor/garments.gd")
var clothes := Garments.EMPTY.duplicate()
## Colour chosen per garment id, and "hair". Up to six complete outfits.
var dyes := {}
var looks := []
## A person of one's own (actor/person.gd): the one worn now, {} for the Studio
## characters, and the one last made, {"model","person"}, to go back to.
const Person := preload("res://actor/person.gd")
var person := {}
var me := {}
var name := ""
var fresh := true # nothing was ever saved on this device
## Solo Credits, level and owned items.
var life := preload("res://game/life.gd").new()
var best_score:=0
## Volumes and mute, and the emotes used last.
const Audio := preload("res://game/audio.gd")
var audio := Audio.DEFAULTS.duplicate()
const Emotes := preload("res://actor/emotes.gd")
var emotes := []

func migrate(value:Variant):
	if value is Dictionary:
		value.merge({"eyes":0,"face":0})
	return value

func valid(value:Variant) -> bool:
	if not value is Dictionary or value.size()!=DEFAULT.size():
		return false
	for key in DEFAULT:
		if typeof(value.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not int(value[key]) in range(4):
			return false
	return true

func restore() -> void:
	for path in [FILE,FILE+".old"]:
		if not FileAccess.file_exists(path):
			continue
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		# Comparing two kinds of values stops the script, and with it the rest of the save.
		if not data is Dictionary or typeof(data.get("schema")) not in [TYPE_FLOAT,TYPE_INT] or data.schema!=1 or not valid(migrate(data.get("look"))):
			continue
		for k in DEFAULT:
			look[k]=int(data.look[k])
		# Builds before the merge stored Street 01 as a flag and showed it by default.
		# Those saves move to the main character; older ones keep the editable avatar.
		var saved_model:Variant=data.get("model_id", "female" if data.get("street") is bool and data.street else "")
		model_id=saved_model if saved_model is String and saved_model in ["", "female", "male", "street"] else ""
		if data.get("outfits") is Array:
			outfits=data.outfits.map(migrate).filter(valid).slice(0,3)
		if data.get("layout") is Array:
			layout=data.layout
		if data.get("homes") is Dictionary:
			homes=data.homes
		pet=load("res://world/pets.gd").sanitize(data.get("pet"))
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
		clothes=Garments.sanitize(data.get("clothes"))
		dyes=Garments.sanitize_dyes(data.get("dyes"))
		fresh=false
		name=Person.clean_name(data.get("name"))
		person=Person.sanitize(data.get("person"),model_id)
		var made:Variant=data.get("me")
		if made is Dictionary and made.get("model") is String and not Person.sanitize(made.get("person"),made.model).is_empty():
			me={"model":made.model,"person":Person.sanitize(made.person,made.model)}
		if data.get("looks") is Array:
			looks=data.looks.map(clean_look).filter(func(entry): return not entry.is_empty()).slice(0,6)
		life.unpack(data.get("life"))
		# Saves from before the shop keep what they were already wearing.
		if not data.has("life"):
			for id:String in worn.values()+clothes.values():
				if id:
					life.owned[id]=true
		return

static func clean_look(value:Variant) -> Dictionary:
	if not value is Dictionary or not value.get("model") is String or value.model not in ["female","male","street"]:
		return {}
	return {"model":value.model,"clothes":Garments.sanitize(value.get("clothes")),"worn":Accessories.sanitize(value.get("worn")),"dyes":Garments.sanitize_dyes(value.get("dyes"))}

func save() -> bool:
	var file:=FileAccess.open(FILE+".new",FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify({"schema":1,"best":best_score,"look":look,"outfits":outfits,"layout":layout,"homes":homes,"pet":pet,"audio":audio,"emotes":emotes,"stamps":stamps,"low":low,"quality":quality,"auto_level":auto_level,"fps":fps,"winter":Season.mode,"model_id":model_id,"worn":worn,"clothes":clothes,"dyes":dyes,"looks":looks,"person":person,"me":me,"name":name,"life":life.pack()}))
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	if not ok:
		return false
	var dir:=DirAccess.open("user://")
	if dir.file_exists(FILE) and dir.rename(FILE,FILE+".old")!=OK:
		return false
	return dir.rename(FILE+".new",FILE)==OK
