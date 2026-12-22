extends RefCounted
## Wearable models. Each item is fitted per character in standing character space
## (metres, facing -Z) and then follows one bone, so it stays put in every pose.

const ITEMS := {
	"sunglasses": {"slot":"eyes", "title":"Tortoise sunglasses", "price":60, "bone":"head"},
	"cap": {"slot":"head", "title":"Washed cap", "price":50, "bone":"head"},
	"headphones": {"slot":"head", "title":"Studio headphones", "price":180, "bone":"head"},
	"backpack": {"slot":"back", "title":"Canvas backpack", "price":130, "bone":"chest"}}
const SLOTS := {"eyes":["","sunglasses"], "head":["","cap","headphones"], "back":["","backpack"]}
const EMPTY := {"eyes":"", "head":"", "back":""}
const BONES := {"head":["mixamorigHead","Head"], "chest":["mixamorigSpine2","Chest","Spine"]}
## item -> character -> [position, scale, pitch in degrees]
const FIT := {
	"sunglasses": {
		"female":[Vector3(0,1.622,-.004),1.0,0.0], "male":[Vector3(0,1.617,-.026),1.02,0.0],
		"street":[Vector3(0,1.567,-.017),1.0,0.0], "":[Vector3(0,1.608,-.036),1.12,0.0]},
	"cap": {
		"female":[Vector3(0,1.662,-.018),1.25,0.0], "male":[Vector3(0,1.655,-.036),1.36,0.0],
		"street":[Vector3(0,1.585,-.012),1.42,0.0], "":[Vector3(0,1.655,-.012),1.56,0.0]},
	"headphones": {
		"female":[Vector3(0,1.555,.004),1.22,0.0], "male":[Vector3(0,1.55,.0),1.2,0.0],
		"street":[Vector3(0,1.47,.0),1.38,0.0], "":[Vector3(0,1.5,.0),1.46,0.0]},
	"backpack": {
		"female":[Vector3(0,1.075,.075),.95,0.0], "male":[Vector3(0,1.065,.095),1.08,0.0],
		"street":[Vector3(0,1.04,.075),.95,0.0], "":[Vector3(0,1.08,.07),1.0,0.0]}}

## Accept only known items in their own slot; anything else becomes empty.
static func sanitize(value: Variant) -> Dictionary:
	var result := EMPTY.duplicate()
	if value is Dictionary:
		for slot: String in SLOTS:
			if value.get(slot,"") is String and value.get(slot,"") in SLOTS[slot]:
				result[slot] = value.get(slot,"")
	return result

static func _find(rig: Skeleton3D, wanted: Array) -> int:
	for name: String in wanted:
		for i in rig.get_bone_count():
			if String(rig.get_bone_name(i)).replace(":","").replace("_","") == name:
				return i
	return -1

static func clear(rig: Skeleton3D) -> void:
	for old in rig.find_children("Worn_*","BoneAttachment3D",false,false):
		rig.remove_child(old)
		old.free()

## Replace everything worn on this rig. character is the space the fit is in.
static func apply(character: Node3D, rig: Skeleton3D, model: String, worn: Dictionary) -> void:
	clear(rig)
	var to_rig := Transform3D.IDENTITY
	var node: Node = rig
	while node and node != character:
		if node is Node3D:
			to_rig = (node as Node3D).transform*to_rig
		node = node.get_parent()
	for slot: String in SLOTS:
		var item: String = worn.get(slot,"")
		if item.is_empty():
			continue
		var bone := _find(rig,BONES[ITEMS[item].bone])
		if bone < 0:
			continue
		var fit: Array = FIT[item][model]
		var facing := 0.0 if slot == "back" else PI
		var place := Transform3D(Basis(Vector3.RIGHT,deg_to_rad(fit[2]))*Basis(Vector3.UP,facing).scaled(Vector3.ONE*float(fit[1])),fit[0])
		var holder := BoneAttachment3D.new()
		holder.name = "Worn_"+item
		rig.add_child(holder)
		holder.bone_idx = bone
		var visual := (load("res://assets/props/%s.glb"%item) as PackedScene).instantiate() as Node3D
		holder.add_child(visual)
		visual.transform = (to_rig*rig.get_bone_global_rest(bone)).affine_inverse()*place*visual.transform
