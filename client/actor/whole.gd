extends RefCounted
## Whole people: face, hair and clothes in one piece, made from a picture. They are
## chosen like a face (person.gd FACES, key "whole") and stand on the same skeleton and
## clips as everybody. tools/whole_people.py lays the model out, tools/pack_whole.gd
## packs it; build.gd brings the joints to the places of this body.
const Shape := preload("res://actor/shape.gd")

const SKIRTS := ["amara","selene","priya","celeste","ada","carmen","tess"]

## Whose long hair is so unlike the clothes that stray strands can be told by their colour.
const STRANDS := ["yuna"]

static func file(id: String) -> String:
	return "res://assets/people/whole/%s.res"%id

static func has(id: String) -> bool:
	return id != "" and ResourceLoader.exists(file(id))

## True as soon as putting on this person will not hold up the game; its files are loaded.
static func soon(model: String, person: Dictionary) -> bool:
	var clothes := String(person.get("outfit","")).trim_prefix("o_")
	var id: String = preload("res://actor/person.gd").model_of(person,model)
	return clothes == "" or clothes == id or not has(clothes) or Mix.soon(id,clothes,load(file(id)),load(file(clothes)))

static func wear(root: Node3D, rig: Skeleton3D, body: MeshInstance3D, id: String, person := {}) -> void:
	var clothes := String(person.get("outfit","")).trim_prefix("o_")
	if clothes == "" or clothes == id or not has(clothes):
		clothes = id
	var mesh := load(file(id)) as ArrayMesh
	var other := load(file(clothes)) as ArrayMesh
	var legs := String(person.get("legs","")).trim_prefix("o_")
	if legs == "" or legs == clothes or not has(legs) or not legs in Legs.Data.UNDER.get(clothes,[]):
		legs = ""
	var key := "whole:"+clothes+("+"+legs if legs else "")
	var below: ArrayMesh = load(file(legs)) if legs else null
	Shape.know(key,Legs.joints(other,below) if legs else other.get_meta("joints"))
	take_off(root)
	var parts := [["Whole",mesh]]
	if clothes == id and legs:
		parts = [["Whole",Legs.upper(id,mesh)]]
	if clothes != id:
		var pair := Mix.pair(id,clothes,mesh,other)
		parts = [["Whole",pair.head],["Clothes",pair.body]]
	if legs:
		parts.append(["Legs",Legs.mesh(clothes,legs,other,below)])
	var binding := Shape._bound(rig,key,body.get_meta("plain"),person.get("build","average"))
	var worn: MeshInstance3D
	for part: Array in parts:
		var item := MeshInstance3D.new()
		item.name = part[0]
		item.set_meta("part","whole")
		body.get_parent().add_child(item)
		item.transform = body.transform
		item.skeleton = body.skeleton
		item.mesh = part[1]
		item.skin = binding
		var of: String = {"Whole":id,"Clothes":clothes,"Legs":legs}[part[0]]
		item.set_meta("whole",of)
		var look := material(of,load(file(of)))
		paint(look,of,person,id if of != id else "")
		if parts.size() > 1:
			var alone: bool = clothes == id and part[0] == "Whole"
			look.set_shader_parameter("piece",0 if alone else {"Whole":1,"Clothes":2,"Legs":3}[part[0]])
			look.set_shader_parameter("legless",1.0 if legs and (alone or part[0] == "Clothes") else 0.0)
			look.set_shader_parameter("mended",0.0 if alone else 1.0)
			var tables: Dictionary = other.get_meta("parts")
			if part[0] == "Legs":
				look.set_shader_parameter("lent",1.0)
				look.set_shader_parameter("rest",3)
			elif part[0] == "Clothes" and tables.get("under"):
				look.set_shader_parameter("lent",1.0)
				look.set_shader_parameter("rest",tables.rest)
				if clothes in STRANDS:
					var hair := Palette.vec(Data.COLOURS[clothes].hair)
					look.set_shader_parameter("strands",Vector4(hair.x,hair.y,hair.z,1))
			look.set_shader_parameter("regions",load("res://assets/people/whole/%s_m.png"%of))
		item.material_override = look
		if part[0] != "Legs":
			worn = item # what the hands and the breath go by
	preload("res://actor/build.gd").fit(rig,key,id if clothes != id else "")
	for build in rig.find_children("Build*","SkeletonModifier3D",false,false):
		build.knees = (legs if legs else clothes) in SKIRTS
	rig.set_meta("joints",key)
	rig.set_meta("shape",person.get("build","average"))
	body.set_meta("plain_shape",Shape._bound(rig,key,body.get_meta("plain"),""))
	worn.set_meta("plain_shape",body.get_meta("plain_shape"))
	preload("res://actor/arm_room.gd").fit(rig,worn,[other] if legs == "" else [other,Legs.mesh(clothes,legs,other,below)]) # hands stay outside the coat and the dress
	for room in rig.find_children("ArmRoom*","SkeletonModifier3D",false,false):
		room.thighs = not (legs if legs else clothes) in SKIRTS
	for item: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if item.skin and item.visible and item.get_meta("part","") != "whole":
			item.visible = false
			item.set_meta("under_whole",true)

const Mix := preload("res://actor/whole_mix.gd")
const Legs := preload("res://actor/whole_legs.gd")

## Hair has small gaps, and collars taken from their body are open below: there one
## sees a dark inside and not the street behind.
static var _open: Shader
static func both_sides() -> Shader:
	if not _open:
		_open = Shader.new()
		_open.code = preload("res://actor/whole.gdshader").code.replace("shader_type spatial;","shader_type spatial;\nrender_mode cull_disabled;\n#define OPEN")
	return _open

static func material(id: String, mesh: Mesh) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = both_sides()
	look.set_shader_parameter("albedo",load("res://assets/people/whole/%s.jpg"%id))
	look.set_shader_parameter("relief",load("res://assets/people/whole/%s_n.jpg"%id))
	if mesh.has_meta("face"):
		look.set_shader_parameter("shape",mesh.get_meta("face").shape)
		look.set_shader_parameter("front",front(id))
	return look

const Palette := preload("res://actor/palette.gd")
const Data := preload("res://actor/whole_data.gd")
## Regions in the order of the shader.
const ORDER := ["skin","hair","top","bottom","shoes","under"]
## Clothes whose print keeps its pattern when it gets another colour.
const PRINTS := {"zuri":["top"],"diego":["top"],"carmen":["bottom"],"andre":["top"],"kofi":["top"],"mei":["top"],"lars":["under"],"tane":["top"]}

## The colours somebody chose, on the material of this picture. Nothing chosen costs
## nothing. skin_like: whose skin the body has when head and clothes are of two people.
static func paint(look: ShaderMaterial, id: String, person: Dictionary, skin_like := "") -> void:
	var own: Dictionary = Data.COLOURS.get(id,{})
	var rows := []
	var any := false
	for region: String in ORDER:
		var row := Palette.same()
		var name: String = person.get(region,"")
		if region == "skin":
			var face_: Dictionary = own if skin_like == "" else Data.COLOURS[skin_like]
			if name:
				row = Palette.skin(Palette.vec(face_.face),Palette.root(Palette.SKIN[name]))
				any = true
			if skin_like: # the body takes the colour which the head's own arms would have
				var arms := Mix.wanted(skin_like,load(file(skin_like)))
				if name:
					arms = Mix._through(row,arms)
				row = Palette.skin(Mix.skin_of(id,load(file(id))),arms)
				any = true
		elif name and own.has(region) and (region != "hair" or skin_like == ""):
			var mean := Palette.vec(own[region])
			var to := Palette.root((Palette.hair_of(id) if region == "hair" else Palette.CLOTH)[name])
			row = Palette.turned(mean,to) if region in PRINTS.get(id,[]) else Palette.tint(mean,to,.22 if region == "hair" and not id in Palette.SCARF else .35)
			any = true
		rows.append_array(row)
	var face := {}
	for part: Array in [["lips","lipstick",Palette.LIPS,.82],["eyes","iris",Palette.EYES,.92],["lids","shadow",Palette.LIDS,.62],["cheeks","blush",Palette.CHEEKS,.42]]:
		if person.get(part[0],""):
			var c := Palette.root(part[2][person[part[0]]])
			face[part[1]] = Vector4(c.x,c.y,c.z,part[3])
	if person.get("hair","") and skin_like == "" and not id in Palette.SCARF: # brows go along with natural hair, under a bright one they stay dark
		var c := Palette.root(Palette.HAIR[person.hair])
		c = c*.66+Vector3(.03,.02,.015) if person.hair in Palette.NATURAL else Vector3(.24,.19,.17)
		face.brow = Vector4(c.x,c.y,c.z,.75 if person.hair in Palette.NATURAL else .5)
	var tone: Vector3 = load(file(skin_like if skin_like else id)).get_meta("parts").throat
	if person.get("skin",""):
		tone = Mix._through(Palette.skin(Palette.vec(Data.COLOURS[skin_like if skin_like else id].face),Palette.root(Palette.SKIN[person.skin])),tone)
	look.set_shader_parameter("throat",tone)
	any = any or not face.is_empty()
	look.set_shader_parameter("coloured",1.0 if any else 0.0)
	look.set_shader_parameter("turn",rows)
	if not any:
		return
	look.set_shader_parameter("regions",load("res://assets/people/whole/%s_m.png"%id))
	var mesh := load(file(id)) as Mesh
	if mesh.has_meta("face") and skin_like == "":
		look.set_shader_parameter("painted",1.0)
		look.set_shader_parameter("paints",_picture(id,"paint"))
		var light: Array = own.get("face_light",[.5,.3])
		look.set_shader_parameter("usual",Vector2(light[0],light[1]))
		for key: String in ["lipstick","iris","brow","shadow","blush"]:
			look.set_shader_parameter(key,face.get(key,Vector4.ZERO))

## The front picture of the face; everybody who wears it shares one.
static var _fronts := {}
static func front(id: String) -> Texture2D:
	return _picture(id,"picture")

static func _picture(id: String, kind: String) -> Texture2D:
	var key := id+":"+kind
	if not _fronts.has(key):
		var picture := Image.new()
		picture.load_webp_from_buffer((load(file(id)) as Mesh).get_meta("face")[kind])
		picture.generate_mipmaps()
		_fronts[key] = ImageTexture.create_from_image(picture)
	return _fronts[key]

static func take_off(root: Node3D) -> void:
	for item: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if item.get_meta("part","") == "whole":
			item.get_parent().remove_child(item)
			item.free()
		elif item.has_meta("under_whole"):
			item.visible = true
			item.remove_meta("under_whole")
