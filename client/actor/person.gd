extends RefCounted
## Everybody is a whole person: face, hair and clothes made in one piece from a picture
## (whole.gd). One flat dictionary says who it is and what was changed on them (looks.gd
## PLAIN); it is saved, sent to others and always goes through sanitize().

const Looks := preload("res://actor/looks.gd")
const Whole := preload("res://actor/whole.gd")
const Shape := preload("res://actor/shape.gd")
const DEFAULT := {
	"female":{"face":"w_bella","outfit":"","legs":"","build":"average","height":0,"skin":"","eyes":"","hair":"","lips":"","lids":"","cheeks":"","top":"","under":"","bottom":"","shoes":""},
	"male":{"face":"w_dante","outfit":"","legs":"","build":"average","height":0,"skin":"","eyes":"","hair":"","lips":"","lids":"","cheeks":"","top":"","under":"","bottom":"","shoes":""}}
## w_: people a player can be; r_: the residents, whose faces are their own.
const FACES := {
	"female":{
		"w_bella":{"title":"Bella","whole":"bella"}, "w_amara":{"title":"Amara","whole":"amara"}, "w_yuna":{"title":"Yuna","whole":"yuna"}, "w_nadia":{"title":"Nadia","whole":"nadia"},
		"w_scarlet":{"title":"Scarlet","whole":"scarlet"}, "w_selene":{"title":"Selene","whole":"selene"}, "w_ada":{"title":"Ada","whole":"ada"}, "w_freya":{"title":"Freya","whole":"freya"},
		"w_mei":{"title":"Mei","whole":"mei"}, "w_lucia":{"title":"Lucia","whole":"lucia"}, "w_zuri":{"title":"Zuri","whole":"zuri"}, "w_hana":{"title":"Hana","whole":"hana"},
		"w_ingrid":{"title":"Ingrid","whole":"ingrid"}, "w_carmen":{"title":"Carmen","whole":"carmen"}, "w_aisha":{"title":"Aisha","whole":"aisha"}, "w_tess":{"title":"Tess","whole":"tess"},
		"r_mara":{"title":"Mara","whole":"mara"}, "r_ines":{"title":"Ines","whole":"ines"}, "r_lena":{"title":"Lena","whole":"lena"}, "r_noor":{"title":"Noor","whole":"noor"},
		"r_yuki":{"title":"Yuki","whole":"yuki"}, "r_bea":{"title":"Bea","whole":"bea"}, "r_salome":{"title":"Salome","whole":"salome"}, "r_juno":{"title":"Juno","whole":"juno"},
		"r_priya":{"title":"Priya","whole":"priya"}, "r_celeste":{"title":"Celeste","whole":"celeste"}},
	"male":{
		"w_dante":{"title":"Dante","whole":"dante"}, "w_malik":{"title":"Malik","whole":"malik"}, "w_kai":{"title":"Kai","whole":"kai"}, "w_leon":{"title":"Leon","whole":"leon"},
		"w_rio":{"title":"Rio","whole":"rio"}, "w_finn":{"title":"Finn","whole":"finn"}, "w_ravi":{"title":"Ravi","whole":"ravi"}, "w_lars":{"title":"Lars","whole":"lars"},
		"w_jamal":{"title":"Jamal","whole":"jamal"}, "w_hiro":{"title":"Hiro","whole":"hiro"}, "w_diego":{"title":"Diego","whole":"diego"}, "w_george":{"title":"George","whole":"george"},
		"w_noah":{"title":"Noah","whole":"noah"}, "w_milo":{"title":"Milo","whole":"milo"}, "w_samir":{"title":"Samir","whole":"samir"}, "w_tane":{"title":"Tane","whole":"tane"},
		"r_theo":{"title":"Theo","whole":"theo"}, "r_kofi":{"title":"Kofi","whole":"kofi"}, "r_rafael":{"title":"Rafael","whole":"rafael"},
		"r_tomas":{"title":"Tomas","whole":"tomas"}, "r_andre":{"title":"Andre","whole":"andre"}, "r_elio":{"title":"Elio","whole":"elio"}, "r_marcus":{"title":"Marcus","whole":"marcus"},
		"r_dario":{"title":"Dario","whole":"dario"}, "r_owen":{"title":"Owen","whole":"owen"}}}
const KEYS := ["face","outfit","legs","build","height","skin","eyes","hair","lips","lids","cheeks","top","under","bottom","shoes"]
## Height of a figure in the units of the models, and how much one step of "height" is.
const TALL := {"female":.97869873, "male":.92938232}
const STEP := .0085
## Builds: per bone how much deeper and wider, and how far it moves (depth, width). Worked
## into the binding, so that skin and clothes follow in every clip and nothing costs more.
## arms: degrees the hanging arms are held away from a wider trunk.
const FIGURE := {
	"lean":{"Hips":[.95,.95], "Spine":[.94,.93], "Spine1":[.94,.94], "Spine2":[.955,.955], "UpLeg":[.93,.93,.0,-.002], "Leg":[.945,.945], "Arm":[.92,.92], "ForeArm":[.94,.94], "Neck":[.97,.97]},
	"strong":{"Hips":[.99,.98], "Spine":[.98,.97], "Spine1":[1.02,1.025], "Spine2":[1.05,1.055], "Shoulder":[1.03,1.03], "UpLeg":[1.04,1.04], "Leg":[1.05,1.05], "Arm":[1.10,1.10], "ForeArm":[1.06,1.06], "Neck":[1.04,1.04], "arms":2.0},
	"soft":{"Hips":[1.055,1.06], "Spine":[1.09,1.075], "Spine1":[1.07,1.055], "Spine2":[1.04,1.03], "UpLeg":[1.06,1.06,.0,.003], "Leg":[1.045,1.045], "Arm":[1.06,1.06], "ForeArm":[1.04,1.04], "Neck":[1.02,1.02], "arms":3.0}}

## Any value from a save or another player; the result is always safe to use. People of
## before 0.10, put together from parts, become the whole person nearest to them.
static func sanitize(value: Variant, model: String) -> Dictionary:
	if not value is Dictionary or not DEFAULT.has(model):
		return {}
	if value.get("face") is String and FACES[model].has(value.face):
		return Looks.clean(value,model)
	return preload("res://actor/old_people.gd").whole(value,model)

## The name of the model somebody is made of ("bella" for w_bella).
static func model_of(person: Dictionary, model: String) -> String:
	return FACES[model].get(person.get("face",""),FACES[model][DEFAULT[model].face]).whole

## Letters, digits, spaces and simple marks, at most 16; "" when nothing is left.
static func clean_name(value: Variant) -> String:
	if not value is String:
		return ""
	var result := ""
	for letter in String(value).strip_edges().left(64):
		if letter.to_lower() != letter.to_upper() or letter.is_valid_int() or letter in " '-.":
			result += letter
	while result.contains("  "):
		result = result.replace("  "," ")
	return result.strip_edges().left(16).strip_edges()

## What a build does to the points of one bone, in the space of the meshes.
static func figure(shape: String, rig: Skeleton3D, bone: int) -> Transform3D:
	var part := part_of(rig,bone)
	var side := 1.0 if part[1] == "Right" else -1.0
	if not FIGURE.has(shape) or not FIGURE[shape].has(part[0]):
		return Transform3D.IDENTITY
	var row: Array = FIGURE[shape][part[0]]
	var from := Shape.rest(rig,bone).origin
	var centre := Vector3(-.012,from.y,0.0) # the trunk grows round its own middle
	var grow := Vector3(row[0],1.0,row[1])
	if part[0] in ["UpLeg","Leg","Arm","ForeArm"]:
		for child in rig.get_bone_children(bone):
			centre = (from+Shape.rest(rig,child).origin)/2.0
			break
		if part[0] in ["Arm","ForeArm"]:
			grow = Vector3(row[0],row[1],1.0)
	var move := Vector3(row[2],0.0,row[3]*side) if row.size() > 2 else Vector3.ZERO
	return Transform3D(Basis.from_scale(grow),centre-centre*grow+move)

## ["UpLeg","Left"] for mixamorig_LeftUpLeg.
static func part_of(rig: Skeleton3D, bone: int) -> Array:
	var name := String(rig.get_bone_name(bone)).replace(":","_").get_slice("_",1)
	return [name.trim_prefix("Right").trim_prefix("Left"),"Right" if name.begins_with("Right") else ("Left" if name.begins_with("Left") else "")]

## Dresses an instance of assets/people/<model>.glb as this person.
static func apply(root: Node3D, model: String, person: Dictionary) -> void:
	var body: MeshInstance3D
	for item: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if item.skin and not item.has_meta("part"):
			body = item
	if not body.has_meta("plain"):
		body.set_meta("plain",body.skin)
	root.scale = Vector3.ONE*(1.0+person.height*STEP)
	Whole.wear(root,body.get_node(body.skeleton),body,model_of(person,model),person)
