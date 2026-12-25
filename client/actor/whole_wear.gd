extends RefCounted
## Glasses, earrings, hats and bags on whole people. Every head has its own measures
## (the marks of its face, its ears), so things are placed by those; the lists say on
## whom a thing looks right. Under a hat the hair is pressed flat (whole_mix.gd pressed()).
const Accessories := preload("res://actor/accessories.gd")
const Shape := preload("res://actor/shape.gd")
const Mix := preload("res://actor/whole_mix.gd")
const UNIT := .5498          ## model units in a metre
## Glasses, or a hat, are part of these people.
const NOT := {"eyes":["nadia","priya","rafael","dario"], "head":["finn","tomas","selene","aisha","tane"], "ears":["aisha","finn"]}
## Rim above the brows, size, how far back, pitch in degrees; then the room inside for the
## hair: half as wide, as deep, how high, and how far above the rim it begins (metres).
const LOWER := .0095 ## all hats sit on the forehead, not on top of the hair
const HATS := {"beanie":[.004,1.0,.002,5.0,.098,.112,.175,.012], "beret":[.020,1.0,.004,-4.0,.100,.105,.075,.010], "cap":[.010,1.42,-.012,2.0,.098,.112,.120,.008],
	"bucket_hat":[.004,1.02,-.002,2.0,.098,.108,.150,.030], "fedora":[.012,1.14,-.002,2.0,.092,.108,.115,.018], "sun_hat":[.012,1.18,-.002,2.0,.090,.105,.085,.012]}

static func fits(item: String, head: String) -> bool:
	if item == "":
		return true
	var slot: String = Accessories.ITEMS[item].slot
	if not Accessories.SLOTS.has(slot) or not item in Accessories.SLOTS[slot] or head in NOT.get(slot,[]):
		return false
	return slot != "ears" or not (load("res://assets/people/whole/%s.res"%head) as Mesh).get_meta("parts").ears.is_empty()

## All worn things that suit this person, the others left out.
static func clean(worn: Dictionary, head: String) -> Dictionary:
	var result := Accessories.EMPTY.duplicate()
	for slot: String in Accessories.SLOTS:
		var item: String = worn.get(slot,"")
		if item and fits(item,head):
			result[slot] = item
	return result

static func put(rig: Skeleton3D, head: String, clothes: String, worn: Dictionary) -> void:
	var mesh := load("res://assets/people/whole/%s.res"%head) as Mesh
	var body := load("res://assets/people/whole/%s.res"%clothes) as Mesh
	if not mesh.has_meta("face"):
		return
	var marks: PackedVector3Array = mesh.get_meta("face").marks
	var shift: Vector3 = body.get_meta("joints").Head-mesh.get_meta("joints").Head+Vector3(0,Mix.lift(mesh,body),0)
	for slot: String in Accessories.SLOTS:
		var item: String = worn.get(slot,"")
		if item == "" or not fits(item,head):
			continue
		var place := Transform3D.IDENTITY
		var bone := "Head"
		match slot:
			"eyes":
				var wide: float = (mesh.get_meta("face").shape[4].x-mesh.get_meta("face").shape[0].x)*mesh.get_meta("face").across
				var size := wide/.0365
				place = _stand(size,2.0,marks[3]+Vector3(.0045,-.0050,0))
				if item == "sunglasses": # its middle lies between the arms
					place.origin += Vector3(-.0425,-.0135,0)*size
			"ears":
				var ears: Array = mesh.get_meta("parts").ears
				var right: Array = ears[0]
				var left: Array = ears[1]
				var half: float = (right[2]+left[2])*.5
				place = _stand(1.0,0.0,Vector3((right[0]+left[0])*.5,(right[1]+left[1])*.5+.0015,(right[2]-left[2])*.5))
				place.basis = place.basis*Basis.from_scale(Vector3((half+.0008)/(.0865*UNIT),1.0,1.0))
			"head":
				var fit: Array = HATS[item]
				place = _stand(fit[1],fit[3],Vector3(marks[4].x-.0535-fit[2],marks[4].y+fit[0]-LOWER,marks[4].z))
				for one: MeshInstance3D in rig.get_parent().find_children("Whole","MeshInstance3D",true,false):
					var middle := place.origin+shift+Vector3(0,fit[7]*UNIT,0)
					one.mesh = Mix.pressed(one.mesh,item,middle,Vector3(fit[5],fit[6],fit[4])*UNIT*fit[1])
			"back":
				bone = "Spine2"
				shift = Vector3.ZERO
				place = _bag(body)
		place.origin += shift
		var index := Accessories.find(rig,Accessories.BONES.head if bone == "Head" else Accessories.BONES.chest)
		var holder := BoneAttachment3D.new()
		holder.name = "Worn_"+item
		rig.add_child(holder)
		holder.bone_idx = index
		var visual := (load("res://assets/props/%s.glb"%item) as PackedScene).instantiate() as Node3D
		holder.add_child(visual)
		visual.transform = Shape.rest(rig,index).affine_inverse()*place*visual.transform

## Things are modelled in metres, looking to +Z; people here look to +X.
static func _stand(size: float, pitch: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3(0,0,-1),Vector3.UP,Vector3(1,0,0))*Basis(Vector3.RIGHT,deg_to_rad(pitch))*Basis.from_scale(Vector3.ONE*size*UNIT),at)

## The backpack: its pad lies on the back, its straps reach round the chest of these clothes.
static func _bag(body: Mesh) -> Transform3D:
	var table := Mix.Table.new(body)
	var ahead := 0.0
	var behind := 0.0
	for up: float in [-.12,-.02,.08]: # the widest place where the straps go
		ahead = maxf(ahead,table.surface(Vector3(1,up,0).normalized()))
		behind = maxf(behind,table.surface(Vector3(-1,up,0).normalized()))
	var deep := clampf((ahead+behind+.032)/(.222*UNIT),.95,1.75)
	var wide: float = clampf(absf(body.get_meta("joints").LeftArm.z)*2.0/.185,.92,1.16)
	var at := Vector3(table.centre.x-behind+.036*deep*UNIT-.002,table.centre.y+.085-.40*UNIT,0)
	return Transform3D(Basis(Vector3(0,0,1),Vector3.UP,Vector3(-1,0,0))*Basis.from_scale(Vector3(wide,1.0,deep)*UNIT),at)
