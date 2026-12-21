extends RefCounted
## Only local creative preferences. Never inventory, account privileges or funds.
const FILE := "user://life.json"
const DEFAULT := {"skin":0,"style":0,"hair":0,"top":0,"bottom":0,"eyes":0,"face":0}
var look := DEFAULT.duplicate()
var outfits := []
var layout := []
var stamps := []
var street := true
var low := false
var best_score:=0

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
		if not data is Dictionary or data.get("schema")!=1 or not valid(migrate(data.get("look"))):
			continue
		for k in DEFAULT:
			look[k]=int(data.look[k])
		if data.get("outfits") is Array:
			outfits=data.outfits.map(migrate).filter(valid).slice(0,3)
		if data.get("layout") is Array:
			layout=data.layout
		if data.get("stamps") is Array:
			for id in ["Café Sol","Luma","West Pier","After Dark","Tide Club","Coral Beach","Sun Deck"]:
				if id in data.stamps:
					stamps.append(id)
		if typeof(data.get("best")) in [TYPE_FLOAT,TYPE_INT]:
			best_score=clampi(int(data.best),0,3200)
		street=data.get("street",true)==true
		low=data.get("low")==true
		return

func save() -> bool:
	var file:=FileAccess.open(FILE+".new",FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify({"schema":1,"street":street,"best":best_score,"look":look,"outfits":outfits,"layout":layout,"stamps":stamps,"low":low}))
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	if not ok:
		return false
	var dir:=DirAccess.open("user://")
	if dir.file_exists(FILE) and dir.rename(FILE,FILE+".old")!=OK:
		return false
	return dir.rename(FILE+".new",FILE)==OK
