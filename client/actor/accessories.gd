extends RefCounted
## Wearable models. Each item is fitted per character in standing character space
## (metres, facing -Z) and then follows one bone, so it stays put in every pose.

const Garments = preload("res://actor/garments.gd")

const ITEMS := {
	"round_glasses": {"slot":"eyes", "title":"Round glasses", "price":45, "bone":"head"},
	"sunglasses": {"slot":"eyes", "title":"Tortoise sunglasses", "price":60, "bone":"head"},
	"shield_sunglasses": {"slot":"eyes", "title":"Shield sunglasses", "price":120, "bone":"head"},
	"square_glasses": {"slot":"eyes", "title":"Square glasses", "price":55, "bone":"head"},
	"cat_eye": {"slot":"eyes", "title":"Cat-eye glasses", "price":75, "bone":"head"},
	"aviators": {"slot":"eyes", "title":"Pilot sunglasses", "price":95, "bone":"head"},
	"pearl_studs": {"slot":"ears", "title":"Pearl studs", "price":60, "bone":"head"},
	"hoops": {"slot":"ears", "title":"Gold hoops", "price":45, "bone":"head"},
	"drop_earrings": {"slot":"ears", "title":"Turquoise drops", "price":85, "bone":"head"},
	"bucket_hat": {"slot":"head", "title":"Bucket hat", "price":55, "bone":"head", "covers":.048},
	"beanie": {"slot":"head", "title":"Ribbed beanie", "price":40, "bone":"head", "covers":.074},
	"cap": {"slot":"head", "title":"Washed cap", "price":50, "bone":"head", "covers":.046, "opening":[.064,.056]},
	"sun_hat": {"slot":"head", "title":"Straw sun hat", "price":65, "bone":"head", "covers":.020, "older":.046},
	"beret": {"slot":"head", "title":"Wool beret", "price":45, "bone":"head", "covers":.030},
	"fedora": {"slot":"head", "title":"Felt fedora", "price":120, "bone":"head", "covers":.022},
	"headphones": {"slot":"head", "title":"Studio headphones", "price":180, "level":2, "bone":"head"},
	"necklace": {"slot":"neck", "title":"Pearl pendant", "price":90, "bone":"chest"},
	"bead_necklace": {"slot":"neck", "title":"Bead necklace", "price":40, "bone":"chest"},
	"bold_chain": {"slot":"neck", "title":"Bold chain", "price":170, "bone":"chest"},
	"braided_band": {"slot":"wrist", "title":"Braided band", "price":35, "bone":"wrist"},
	"bangles": {"slot":"wrist", "title":"Bangles", "price":70, "bone":"wrist"},
	"sport_watch": {"slot":"wrist", "title":"Sport watch", "price":150, "bone":"wrist"},
	"watch": {"slot":"wrist", "title":"Dress watch", "price":240, "level":2, "bone":"wrist"},
	"backpack": {"slot":"back", "title":"Canvas backpack", "price":130, "bone":"chest", "deep":1.17},
	"moon_bag": {"slot":"back", "title":"Half-moon bag", "price":160, "bone":"waist", "strap":true},
	"crossbody_bag": {"slot":"back", "title":"Crossbody bag", "price":210, "level":2, "bone":"waist", "strap":true}}
const SLOTS := {"eyes":["","round_glasses","square_glasses","cat_eye","sunglasses","aviators","shield_sunglasses"], "ears":["","hoops","pearl_studs","drop_earrings"], "head":["","beanie","beret","cap","bucket_hat","sun_hat","fedora","headphones"], "neck":["","bead_necklace","necklace","bold_chain"], "wrist":["","braided_band","bangles","sport_watch","watch"], "back":["","backpack","moon_bag","crossbody_bag"]}
const EMPTY := {"eyes":"", "ears":"", "head":"", "neck":"", "wrist":"", "back":""}
const BONES := {"head":["mixamorigHead","Head"], "chest":["mixamorigSpine2","Chest","Spine"], "waist":["mixamorigSpine","Spine"], "wrist":["mixamorigLeftForeArm","Forearm.L","Elbow-1"]}
## Half the width and depth of the hair under a brim, and how far back its middle lies.
const PRESSED := Vector3(.082,.102,.0)
const HANDS := ["mixamorigLeftHand","Hand.L"]
## deep stretches front to back, so shoulder straps clear the chest.
## item -> character -> [position, scale, pitch in degrees]. A bag on a strap is
## turned outwards by that angle instead, along the hip. Items on the wrist:
## [distance up the arm from the hand joint, scale, distance towards the dial].
const FIT := {
	"square_glasses": {
		"female":[Vector3(0,1.647,-.080),1.0,0.0], "male":[Vector3(0,1.642,-.103),1.02,0.0],
		"street":[Vector3(0,1.590,-.091),1.0,0.0], "":[Vector3(0,1.632,-.118),1.14,0.0]},
	"cat_eye": {
		"female":[Vector3(0,1.647,-.080),1.0,0.0], "male":[Vector3(0,1.642,-.103),1.02,0.0],
		"street":[Vector3(0,1.590,-.091),1.0,0.0], "":[Vector3(0,1.632,-.118),1.14,0.0]},
	"aviators": {
		"female":[Vector3(0,1.647,-.080),1.0,0.0], "male":[Vector3(0,1.642,-.103),1.02,0.0],
		"street":[Vector3(0,1.590,-.091),1.0,0.0], "":[Vector3(0,1.632,-.118),1.14,0.0]},
	"hoops": {
		"female":[Vector3(0,1.622,.036),1.0,0.0], "male":[Vector3(0,1.615,.040),1.09,0.0],
		"street":[Vector3(0,1.555,.016),1.0,0.0], "":[Vector3(0,1.600,.0),1.35,0.0]},
	"pearl_studs": {
		"female":[Vector3(0,1.622,.036),1.0,0.0], "male":[Vector3(0,1.615,.040),1.17,0.0],
		"street":[Vector3(0,1.555,.016),1.0,0.0], "":[Vector3(0,1.600,.0),1.35,0.0]},
	"drop_earrings": {
		"female":[Vector3(0,1.622,.036),1.0,0.0], "male":[Vector3(0,1.615,.040),1.09,0.0],
		"street":[Vector3(0,1.555,.016),1.0,0.0], "":[Vector3(0,1.600,.0),1.35,0.0]},
	"bead_necklace": {
		"female":[Vector3(0,1.50,.03),1.0,0.0], "male":[Vector3(0,1.505,.022),1.25,0.0],
		"street":[Vector3(0,1.43,-.012),1.1,0.0], "":[Vector3(0,1.512,-.050),1.15,0.0]},
	"bold_chain": {
		"female":[Vector3(0,1.50,.03),1.0,0.0], "male":[Vector3(0,1.505,.022),1.25,0.0],
		"street":[Vector3(0,1.43,-.012),1.1,0.0], "":[Vector3(0,1.512,-.050),1.15,0.0]},
	"braided_band": {
		"female":[.035,1.0,0.0], "male":[.035,1.15,0.0],
		"street":[.002,1.0,0.0], "":[-.012,1.2,0.0]},
	"bangles": {
		"female":[.035,1.0,0.0], "male":[.035,1.15,0.0],
		"street":[.002,1.0,0.0], "":[-.012,1.2,0.0]},
	"sport_watch": {
		"female":[.035,1.0,0.0], "male":[.035,1.15,0.0],
		"street":[.002,1.0,0.0], "":[-.012,1.2,0.0]},
	"round_glasses": {
		"female":[Vector3(0,1.647,-.080),1.0,0.0], "male":[Vector3(0,1.642,-.103),1.02,0.0],
		"street":[Vector3(0,1.590,-.091),1.0,0.0], "":[Vector3(0,1.632,-.118),1.14,0.0]},
	"sunglasses": {
		"female":[Vector3(0,1.622,-.004),1.0,0.0], "male":[Vector3(0,1.617,-.026),1.02,0.0],
		"street":[Vector3(0,1.567,-.017),1.0,0.0], "":[Vector3(0,1.608,-.036),1.12,0.0]},
	"shield_sunglasses": {
		"female":[Vector3(0,1.622,-.012),1.0,0.0], "male":[Vector3(0,1.617,-.034),1.02,0.0],
		"street":[Vector3(0,1.567,-.024),1.0,0.0], "":[Vector3(0,1.608,-.044),1.12,0.0]},
	"bucket_hat": {
		"female":[Vector3(0,1.660,.012),1.02,4.0], "male":[Vector3(0,1.655,-.006),1.04,4.0],
		"street":[Vector3(0,1.585,.008),1.0,4.0], "":[Vector3(0,1.655,.0),1.16,4.0]},
	"sun_hat": {
		"female":[Vector3(0,1.690,.030),1.20,7.0], "male":[Vector3(0,1.690,.028),1.28,8.0],
		"street":[Vector3(0,1.578,.020),1.17,6.0], "":[Vector3(0,1.645,.0),1.38,6.0]},
	"beret": {
		"female":[Vector3(0,1.690,.030),1.0,12.0], "male":[Vector3(0,1.690,.014),1.03,12.0],
		"street":[Vector3(0,1.606,.018),1.04,12.0], "":[Vector3(0,1.690,.0),1.16,12.0]},
	"moon_bag": {
		"female":[Vector3(-.115,1.045,0),.86,16.0], "male":[Vector3(-.135,1.03,0),.92,20.0],
		"street":[Vector3(-.105,1.02,0),.86,0.0], "":[Vector3(-.10,1.05,0),.86,0.0]},
	"fedora": {
		"female":[Vector3(0,1.672,.028),1.13,7.0], "male":[Vector3(0,1.668,.012),1.15,7.0],
		"street":[Vector3(0,1.600,.018),1.1,5.0], "":[Vector3(0,1.685,.0),1.30,5.0]},
	"beanie": {
		"female":[Vector3(0,1.612,.012),1.03,14.0], "male":[Vector3(0,1.612,-.008),1.05,14.0],
		"street":[Vector3(0,1.545,.012),1.0,14.0], "":[Vector3(0,1.600,-.010),1.17,12.0]},
	"cap": {
		"female":[Vector3(0,1.662,-.018),1.25,0.0], "male":[Vector3(0,1.655,-.036),1.36,0.0],
		"street":[Vector3(0,1.585,-.012),1.42,0.0], "":[Vector3(0,1.655,-.012),1.56,0.0]},
	"headphones": {
		"female":[Vector3(0,1.555,.004),1.22,0.0], "male":[Vector3(0,1.55,.0),1.2,0.0],
		"street":[Vector3(0,1.47,.0),1.38,0.0], "":[Vector3(0,1.5,.0),1.46,0.0]},
	"necklace": {
		"female":[Vector3(0,1.50,.03),1.0,0.0], "male":[Vector3(0,1.505,.022),1.25,0.0],
		"street":[Vector3(0,1.43,-.012),1.1,0.0], "":[Vector3(0,1.512,-.050),1.15,0.0]},
	"watch": {
		"female":[.035,1.0,0.0], "male":[.035,1.15,0.0],
		"street":[.002,1.0,0.0], "":[-.012,1.2,0.0]},
	"backpack": {
		"female":[Vector3(0,1.075,.060),.95,0.0], "male":[Vector3(0,1.065,.092),1.08,0.0],
		"street":[Vector3(0,1.04,.075),.95,0.0], "":[Vector3(0,1.08,.07),1.0,0.0]},
	"crossbody_bag": {
		"female":[Vector3(-.105,1.045,0),.86,16.0], "male":[Vector3(-.125,1.03,0),.95,20.0],
		"street":[Vector3(-.095,1.02,0),.86,0.0], "":[Vector3(-.09,1.05,0),.86,0.0]}}
## Distance of a watch from the hand joint when a long sleeve ends there.
const CUFF := {"female":-.006, "male":-.006}
## Where the bag's strap crosses the right shoulder, beside the neck.
const SHOULDER := {"female":Vector2(.085,1.485), "male":Vector2(.10,1.475), "street":Vector2(.09,1.425), "":Vector2(.09,1.45)}
## How far the bag settles while sitting.
const LAP := Vector3(0,-.015,.03)
static var _straps := {} # finished straps and heads under hats, by what they were made for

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

## Everything skinned to this rig. The characters not shown are kept beside it, so
## looking through the parent's children would find their bodies as well.
static func _dressed(rig: Skeleton3D) -> Array:
	return rig.get_parent().find_children("*","MeshInstance3D",true,false).filter(func(item): return item.skin and item.get_node_or_null(item.skeleton) == rig)

static func clear(rig: Skeleton3D) -> void:
	for item: MeshInstance3D in _dressed(rig):
		if item.has_meta("bare_headed"):
			item.mesh = item.get_meta("bare_headed")
			item.remove_meta("bare_headed")
	for old in rig.find_children("Strap*","MeshInstance3D",false,false):
		rig.remove_child(old)
		old.free()
	for old in rig.find_children("Worn_*","BoneAttachment3D",false,false):
		rig.remove_child(old)
		old.free()

## Replace everything worn on this rig. character is the space the fit is in.
static func apply(character: Node3D, rig: Skeleton3D, model: String, worn: Dictionary) -> void:
	# Keys name objects that are unloaded and come back under new numbers.
	if _straps.size() > 60:
		_straps.clear()
	clear(rig)
	var to_rig := Transform3D.IDENTITY
	var node: Node = rig
	while node and node != character:
		if node is Node3D:
			# A person's height scales everything below, accessories included.
			to_rig = (node as Node3D).transform*to_rig if node.name != &"ImportedAvatar" else Transform3D((node as Node3D).basis.orthonormalized(),(node as Node3D).position)*to_rig
		node = node.get_parent()
	var top := _top(rig)
	for slot: String in SLOTS:
		var item: String = worn.get(slot,"")
		if item.is_empty() or (slot == "neck" and hides_neck(top)):
			continue
		var bone := _find(rig,BONES[ITEMS[item].bone])
		if bone < 0:
			continue
		var fit: Array = FIT[item][model].duplicate()
		if slot == "eyes" and model == "male" and rig.has_meta("shape"): # the men one makes oneself have flatter faces
			fit[0] += Vector3(0,.005,.014)
		if slot == "wrist" and not top.is_empty():
			fit = [CUFF[model],fit[1],fit[2]] # just outside the sleeve
		var place := _on_wrist(rig,bone,to_rig,fit) if slot == "wrist" else Transform3D(Basis(Vector3.RIGHT,deg_to_rad(fit[2]))*Basis(Vector3.UP,0.0 if item == "backpack" else PI).scaled(Vector3(1,1,ITEMS[item].get("deep",1.0))*float(fit[1])),fit[0])
		if ITEMS[item].has("covers"):
			_tuck_hair(rig,to_rig,item,place,(ITEMS[item].get("older",ITEMS[item].covers) if model in ["street",""] else ITEMS[item].covers)-(.024 if model == "street" else 0.0),ITEMS[item].get("opening",[0.0,0.0]))
		if item == "backpack" and not top.is_empty():
			place = _roomier(rig,to_rig,place)
		if item == "backpack":
			_under_bag(rig,to_rig,place)
		var strap: Dictionary = {}
		if ITEMS[item].has("strap"):
			strap = _strap(rig,to_rig,model,fit)
			place.origin.z = strap.front
			place.basis = Basis(Vector3.UP,deg_to_rad(fit[2]))*Basis(Vector3.UP,PI).scaled(Vector3.ONE*float(fit[1]))
		if rig.has_meta("shape") and slot != "eyes" and slot != "head": # follows a fuller or slimmer figure
			var figure := preload("res://actor/person.gd").figure(rig.get_meta("shape"),rig,bone)
			if not strap.is_empty():
				figure.basis = Basis.IDENTITY
				figure.origin.z = 0.0
			place = to_rig*figure*to_rig.affine_inverse()*place
		var holder := BoneAttachment3D.new()
		holder.name = "Worn_"+item
		rig.add_child(holder)
		holder.bone_idx = bone
		var visual := (load("res://assets/props/%s.glb"%item) as PackedScene).instantiate() as Node3D
		holder.add_child(visual)
		visual.transform = (to_rig*rig.get_bone_global_rest(bone)).affine_inverse()*place*visual.transform
		if ITEMS[item].has("strap"):
			# Lifted by lift_bag() while sitting, when the lap comes up to it.
			holder.set_meta("rest",visual.transform)
			holder.set_meta("lift",(to_rig*rig.get_bone_global_rest(bone)).affine_inverse().basis*LAP)
		if not strap.is_empty():
			var band := MeshInstance3D.new()
			band.name = "Strap"
			band.mesh = strap.mesh
			# Skinned like the body, so it bends with the back.
			band.set_meta("strap",item)
			band.skin = strap.skin
			rig.add_child(band)
			band.skeleton = NodePath("..")

## The top garment worn on this rig, or "".
static func _top(rig: Skeleton3D) -> String:
	for item: MeshInstance3D in _dressed(rig):
		if item.has_meta("garment") and Garments.ITEMS[item.get_meta("garment")].slot == "top":
			return item.get_meta("garment")
	return ""

## A necklace would only poke through a closed top, so it is left off under one.
static func hides_neck(top: String) -> bool:
	return Garments.ITEMS.get(top,{}).has("closed")

## A backpack over a thick top: its back moves out and its straps reach further.
static func _roomier(rig: Skeleton3D, to_rig: Transform3D, place: Transform3D) -> Transform3D:
	var reach := {}
	for item: MeshInstance3D in _dressed(rig):
		if not item.skin or item.has_meta("strap"):
			continue
		var on := item.has_meta("garment")
		var key := "reach:%d"%(item.mesh.get_instance_id() if on else item.get_meta("whole",item.mesh).get_instance_id())
		if not _straps.has(key):
			var points: PackedVector3Array = to_rig*(((item.mesh if on else item.get_meta("whole",item.mesh)) as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var most := Vector2.ZERO # to the front, to the back
			for p in points:
				if p.y > 1.18 and p.y < 1.42 and absf(p.x) > .06 and absf(p.x) < .13:
					most = Vector2(maxf(most.x,-p.z),maxf(most.y,p.z))
			_straps[key] = most
		reach[on] = _straps[key].max(reach.get(on,Vector2.ZERO))
	var more: Vector2 = (reach[true]-reach[false]).max(Vector2.ZERO)
	var deep := place.basis.z.length()
	place.basis.z *= 1.0+(more.x+more.y)/(.30*deep)
	place.origin.z += (more.y-more.x)/2.0
	return place

## How far the back, clothes included, reaches at the shoulder blades.
static func _back_of(rig: Skeleton3D, to_rig: Transform3D) -> float:
	var most := .03
	for item: MeshInstance3D in _dressed(rig):
		if item.has_meta("strap") or item.get_meta("part","") in ["hair","head"]:
			continue
		for p: Vector3 in to_rig*(item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			if p.y > 1.18 and p.y < 1.42 and absf(p.x) < .13:
				most = maxf(most,p.z)
	return most

## Long hair hangs between the back and the backpack: what the bag hides is left
## out, the rest is laid flat against the bag's own back.
static func _under_bag(rig: Skeleton3D, to_rig: Transform3D, place: Transform3D) -> void:
	for hair: MeshInstance3D in _dressed(rig):
		if hair.get_meta("part","") != "hair":
			continue
		var whole: Mesh = hair.mesh
		var key := "bag:%d:%s"%[whole.get_instance_id(),place]
		if not _straps.has(key):
			var bag := (load("res://assets/props/backpack.glb") as PackedScene).instantiate()
			var solid := bag.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
			var room := place*solid.transform*solid.mesh.get_aabb()
			var near := _back_of(rig,to_rig)+.005
			bag.free()
			var top := room.end.y-.07
			var half := room.size.x*.5
			var arrays := whole.surface_get_arrays(0)
			var points: PackedVector3Array = to_rig*(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var behind := PackedByteArray()
			behind.resize(points.size())
			for i in points.size():
				var p := points[i]
				if p.z < 0.0:
					continue
				behind[i] = int(p.y < top-.015 and absf(p.x) < half-.015)
				var take := smoothstep(top+.10,top,p.y)*smoothstep(half+.05,half+.01,absf(p.x))
				p.z = lerpf(p.z,minf(p.z,near-.002),take)
				points[i] = p
			arrays[Mesh.ARRAY_VERTEX] = to_rig.affine_inverse()*points
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var kept := PackedInt32Array()
			for t in range(0,index.size(),3):
				if not (behind[index[t]] and behind[index[t+1]] and behind[index[t+2]]):
					kept.append_array([index[t],index[t+1],index[t+2]])
			arrays[Mesh.ARRAY_INDEX] = kept if not kept.is_empty() else PackedInt32Array([0,0,0])
			var made := ArrayMesh.new()
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			made.surface_set_material(0,whole.surface_get_material(0))
			_straps[key] = made
		if not hair.has_meta("bare_headed"):
			hair.set_meta("bare_headed",whole)
		hair.mesh = _straps[key]

static func lift_bag(holder: Node3D, amount: float) -> void:
	var bag := holder.get_child(0) as Node3D
	bag.transform = (holder.get_meta("rest") as Transform3D).translated(holder.get_meta("lift")*amount)
	if amount > 0.0 and holder.is_inside_tree(): # the waist leans while sitting; the bag hangs level
		var along := bag.global_basis.x.normalized()
		var level := Vector3(along.x,0,along.z).normalized()
		if along.dot(level) > .5 and along.dot(level) < .99999:
			var turn := Basis(Quaternion.IDENTITY.slerp(Quaternion(along,level),amount))
			var space := (holder as Node3D).global_basis.orthonormalized()
			bag.transform.basis = space.inverse()*turn*space*bag.transform.basis

## Hair inside a hat would show through it. Everything of the head above the
## brim is under the hat anyway, so it is left out while the hat is worn. Behind an
## opening at the back [half its width, how much higher it reaches] the hair stays.
static func _tuck_hair(rig: Skeleton3D, to_rig: Transform3D, item: String, place: Transform3D, height: float, opening: Array) -> void:
	var brim := place.orthonormalized()
	for body: MeshInstance3D in _dressed(rig):
		if not body.skin or not body.mesh or body.has_meta("garment") or body.has_meta("strap") or body.get_meta("part","hair") != "hair":
			continue
		var whole: Mesh = body.mesh
		var key := "%s:%d:%s"%[item,whole.get_instance_id(),brim.origin]
		if not _straps.has(key):
			var to_brim := brim.affine_inverse()*to_rig
			var made := ArrayMesh.new()
			for surface in whole.get_surface_count():
				var arrays := whole.surface_get_arrays(surface)
				var points: PackedVector3Array = to_brim*(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				if body.has_meta("wig"): # full hair is pressed to the head where the brim sits
					for i in points.size():
						var out := Vector2(points[i].x/PRESSED.x,(points[i].z-PRESSED.z)/PRESSED.y).length()
						if out > 1.0:
							var by := lerpf(1.0,1.0/out,smoothstep(height-.060,height-.012,points[i].y))*(1.0-.10*smoothstep(height,height+.03,points[i].y))
							points[i] = Vector3(points[i].x*by,points[i].y,PRESSED.z+(points[i].z-PRESSED.z)*by)
					arrays[Mesh.ARRAY_VERTEX] = to_brim.affine_inverse()*points
				var kept := PackedInt32Array()
				for t in range(0,index.size(),3):
					var at := (points[index[t]]+points[index[t+1]]+points[index[t+2]])/3.0
					if body.has_meta("wig"): # large pieces stay if they reach out below: they are pressed to the head
						at.y = minf(points[index[t]].y,minf(points[index[t+1]].y,points[index[t+2]].y))+.006
					if at.y < height+(opening[1] if at.z < -.03 and absf(at.x) < opening[0] else 0.0):
						kept.append_array([index[t],index[t+1],index[t+2]])
				arrays[Mesh.ARRAY_INDEX] = kept if not kept.is_empty() else PackedInt32Array([0,0,0])
				made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
				made.surface_set_material(surface,whole.surface_get_material(surface))
			_straps[key] = made
		body.set_meta("bare_headed",whole)
		body.mesh = _straps[key]

## Round the left wrist, dial on the back of the hand, whatever the rest pose is.
static func _on_wrist(rig: Skeleton3D, bone: int, to_rig: Transform3D, fit: Array) -> Transform3D:
	var elbow := (to_rig*rig.get_bone_global_rest(bone)).origin
	var hand := _find(rig,HANDS)
	var wrist := (to_rig*rig.get_bone_global_rest(hand)).origin if hand >= 0 else elbow+Vector3(0,-.245,0)
	var along := (wrist-elbow).normalized()
	# Arms out: the back of the hand is up. Arms down: it faces away from the body.
	var dial := Vector3(-1,1,0)
	dial = (dial-along*dial.dot(along)).normalized()
	return Transform3D(Basis(along.cross(dial),along,dial).scaled(Vector3.ONE*float(fit[1])),wrist-along*float(fit[0])+dial*float(fit[2]))

## A leather strap laid over whatever is worn: the outline of the body and its
## clothes, cut by the plane from the right shoulder to the bag, pulled tight.
static func _strap(rig: Skeleton3D, to_rig: Transform3D, model: String, fit: Array) -> Dictionary:
	var worn: Array[MeshInstance3D] = []
	var key := model
	for item: MeshInstance3D in _dressed(rig):
		if item.skin and item.mesh and not item.has_meta("strap"):
			worn.append(item)
			key += ":"+str(item.mesh.get_instance_id())+":"+str(item.skin.get_instance_id())
	if _straps.has(key):
		return _straps[key]
	var top: Vector2 = SHOULDER[model]
	var low := Vector2(fit[0].x-.06,fit[0].y+.01)
	var run := (low-top).normalized()
	var across := Vector2(-run.y,run.x)
	var cut := PackedVector2Array()
	for item in worn:
		# Long hair above the shoulder is not something a strap rests on.
		var reach := .05 if item.has_meta("garment") else .004
		for surface in item.mesh.get_surface_count():
			var arrays := item.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = to_rig*(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var side := PackedFloat32Array()
			side.resize(points.size())
			for i in points.size():
				side[i] = across.dot(Vector2(points[i].x,points[i].y)-top)
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for t in range(0,index.size(),3):
				for e in 3:
					var a := index[t+e]
					var b := index[t+(e+1)%3]
					if (side[a] > 0.0) != (side[b] > 0.0):
						var p := points[a].lerp(points[b],side[a]/(side[a]-side[b]))
						if absf(p.x) < .205 and p.y > low.y-.03 and p.y < top.y+reach:
							cut.append(Vector2(run.dot(Vector2(p.x,p.y)-top),p.z))
	var hull := Geometry2D.convex_hull(cut)
	var line: Array = Geometry2D.offset_polygon(hull,.007,Geometry2D.JOIN_ROUND)
	var outline: PackedVector2Array = line[0]
	# Even steps, so the band bends smoothly.
	var length := 0.0
	for i in outline.size():
		length += outline[i].distance_to(outline[(i+1)%outline.size()])
	var steps := 72
	var even := PackedVector2Array()
	var walked := 0.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		var part := a.distance_to(b)
		while even.size() < steps and even.size()*length/steps < walked+part:
			even.append(a.lerp(b,(even.size()*length/steps-walked)/maxf(part,.00001)))
		walked += part
	var skin := _follow(worn,to_rig,even,top,run)
	var to_mesh := to_rig.affine_inverse()
	var turning := 1.0 if Geometry2D.is_polygon_clockwise(even) else -1.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var normal := Vector3(across.x,across.y,0)
	const HALF := .0105
	const THICK := .0035
	var front := INF
	for i in even.size()+1:
		var p := even[i%even.size()]
		var d := (even[(i+1)%even.size()]-even[(i-1+even.size())%even.size()]).normalized()
		var o := Vector2(-d.y,d.x)*turning
		var middle := Vector3(top.x+run.x*p.x,top.y+run.y*p.x,p.y)
		var out := Vector3(run.x*o.x,run.y*o.x,o.y)
		if middle.z < 0.0 and absf(middle.x-fit[0].x) < .02:
			front = minf(front,middle.z)
		for corner in [[-HALF,0.0,-normal],[-HALF,THICK,(out-normal).normalized()],[HALF,THICK,(out+normal).normalized()],[HALF,0.0,normal]]:
			tool.set_bones(skin.bones[i%even.size()])
			tool.set_weights(skin.weights[i%even.size()])
			tool.set_normal((to_mesh.basis*(corner[2] as Vector3)).normalized())
			tool.set_uv(Vector2(i/8.0,corner[0]/HALF))
			tool.add_vertex(to_mesh*(middle+normal*corner[0]+out*corner[1]))
	for i in even.size():
		for k in 3:
			var a := i*4+k
			for v in [a,a+4,a+1,a+1,a+4,a+5]:
				tool.add_index(v)
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("7a3a20")
	leather.roughness = .55
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	tool.set_material(leather)
	# Half the bag's depth in front of the strap it hangs on.
	_straps[key] = {"mesh":tool.commit(), "skin":skin.skin, "front":(front if is_finite(front) else -.15)-.052*float(fit[1])}
	return _straps[key]

## Bones and weights for every step of the strap, taken from the body below it.
## It lies on the trunk: what an arm or a leg would do to it goes to chest and hips.
static func _follow(worn: Array[MeshInstance3D], to_rig: Transform3D, steps: PackedVector2Array, top: Vector2, run: Vector2) -> Dictionary:
	var body: MeshInstance3D
	for item in worn:
		if not item.has_meta("garment"):
			body = item
	var arrays := (body.get_meta("whole",body.mesh) as Mesh).surface_get_arrays(0)
	var points: PackedVector3Array = to_rig*(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size()/points.size()
	var rig := body.get_node(body.skeleton) as Skeleton3D
	var names: Array[String] = []
	for i in body.skin.get_bind_count():
		var bone := body.skin.get_bind_bone(i)
		names.append((rig.get_bone_name(bone) if bone >= 0 else String(body.skin.get_bind_name(i))).to_lower().replace("mixamorig",""))
	var hips := 0
	var chest := 0
	for i in names.size():
		if names[i].contains("hips") or names[i].contains("pelvis"):
			hips = i
		elif names[i].ends_with("spine2") or names[i] == "chest" or (chest == 0 and names[i].ends_with("spine")):
			chest = i
	var trunk := PackedInt32Array()
	for i in names.size():
		var part := names[i]
		var is_trunk := part.contains("hips") or part.contains("pelvis") or part.contains("spine") or part == "chest"
		trunk.append(i if is_trunk else (hips if ["leg","foot","toe","thigh","shin","knee","hip1","hip-1","skirt"].any(func(word): return part.contains(word)) else chest))
	var rows: Array[PackedFloat32Array] = []
	for step in steps:
		var at := Vector3(top.x+run.x*step.x,top.y+run.y*step.x,step.y)
		var best := 0
		var near := INF
		for i in points.size():
			var gap := at.distance_squared_to(points[i])
			if gap < near:
				near = gap
				best = i
		var row := PackedFloat32Array()
		row.resize(names.size())
		for k in each:
			row[trunk[bones[best*each+k]]] += weights[best*each+k]
		rows.append(row)
	for turn in 5:
		var soft: Array[PackedFloat32Array] = []
		for i in rows.size():
			var row := rows[i].duplicate()
			for k in row.size():
				row[k] = (row[k]*2.0+rows[i-1][k]+rows[(i+1)%rows.size()][k])/4.0
			soft.append(row)
		rows = soft
	var result := {"skin":body.skin, "bones":[], "weights":[]}
	for row in rows:
		var order := range(row.size())
		order.sort_custom(func(a,b): return row[a] > row[b])
		var most := order.slice(0,4)
		var total := 0.0
		for k: int in most:
			total += row[k]
		result.bones.append(PackedInt32Array(most))
		result.weights.append(PackedFloat32Array(most.map(func(k): return row[k]/total)))
	return result
