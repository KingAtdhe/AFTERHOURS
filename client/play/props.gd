extends RefCounted
## Things the games and the emotes for two need: held in a hand or standing about. Most
## are small meshes made here, in one piece with one material; the larger ones are models.

const MODELS := "res://assets/props/%s.glb"
static var _made := {}
static var _plain: StandardMaterial3D
static var _glass: StandardMaterial3D


## Many simple parts [mesh, Transform3D, Color] as one mesh with colours in its corners.
static func join(parts: Array, material: Material = null) -> ArrayMesh:
	var places := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	for part: Array in parts:
		var arrays: Array = part[0].surface_get_arrays(0) if part[0] is ArrayMesh else part[0].get_mesh_arrays()
		var turn: Transform3D = part[1]
		var straight := turn.basis.inverse().transposed()
		var first := places.size()
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			places.append(turn*arrays[Mesh.ARRAY_VERTEX][i])
			normals.append((straight*arrays[Mesh.ARRAY_NORMAL][i]).normalized())
			colors.append(part[2])
		for i: int in arrays[Mesh.ARRAY_INDEX]:
			order.append(first+i)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = places
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,all)
	mesh.surface_set_material(0,material if material else plain())
	return mesh


static func plain() -> StandardMaterial3D:
	if not _plain:
		_plain = StandardMaterial3D.new()
		_plain.vertex_color_use_as_albedo = true
		_plain.vertex_color_is_srgb = true
		_plain.roughness = .62
	return _plain


static func ball(detail := 14) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = .5
	mesh.height = 1.0
	mesh.radial_segments = detail
	mesh.rings = detail/2

	return mesh


static func rod(low: float, high: float, tall: float, detail := 10) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = low
	mesh.top_radius = high
	mesh.height = tall
	mesh.radial_segments = detail
	mesh.rings = 0
	return mesh


static func block(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func at(place: Vector3, size := Vector3.ONE, angles := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(angles)*Basis.from_scale(size),place)


static func _shape(mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	return node


## A model of assets/props, or null when it is not packed.
static func model(id: String) -> Node3D:
	return (load(MODELS%id) as PackedScene).instantiate() if ResourceLoader.exists(MODELS%id) else null


static func make(id: String) -> Node3D:
	if not _made.has(id):
		_made[id] = _build(id)
	return _shape(_made[id])


static var _leather := {}

static var _left := {}

## The same thing for the other hand: turned over along Z, with its faces outside.
static func _mirrored(mesh: Mesh) -> Mesh:
	if not _left.has(mesh):
		var arrays := mesh.surface_get_arrays(0)
		var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in places.size():
			places[i].z = -places[i].z
			normals[i].z = -normals[i].z
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0,order.size(),3):
			var keep := order[i+1]
			order[i+1] = order[i+2]
			order[i+2] = keep
		arrays[Mesh.ARRAY_VERTEX] = places
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = order
		if arrays[Mesh.ARRAY_TANGENT] != null:
			var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			for i in range(0,tangents.size(),4):
				tangents[i+2] = -tangents[i+2]
				tangents[i+3] = -tangents[i+3]
			arrays[Mesh.ARRAY_TANGENT] = tangents
		var made := ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		made.surface_set_material(0,mesh.surface_get_material(0))
		_left[mesh] = made
	return _left[mesh]


## A training glove around a hand: hold it with along 0 and out 0 (figure.gd hold()).
static func glove(side: String, tint: Color) -> Node3D:
	var made := model("training_glove")
	if not made:
		return make("glove_red" if tint.r > tint.b else "glove_blue")
	for mesh: MeshInstance3D in made.find_children("*","MeshInstance3D",true,false):
		if not _leather.has(tint):
			_leather[tint] = mesh.mesh.surface_get_material(0).duplicate()
			_leather[tint].albedo_color = tint
		mesh.material_override = _leather[tint]
		if side == "Left":
			mesh.mesh = _mirrored(mesh.mesh)
	made.transform = Transform3D(Basis.from_scale(Vector3.ONE*.86),Vector3(0,-.075,0))
	return made


## Fingers point along +Y, the thumb along +X. The palm looks to +Z on the right hand and
## to -Z on the left.
static func _build(id: String) -> ArrayMesh:
	var parts := []
	match id:
		"flower":
			var stem := Color("4f7d3c")
			parts.append([rod(.0035,.003,.30,6),at(Vector3(.09,0,0),Vector3.ONE,Vector3(0,0,-PI/2)),stem])
			for k in 2:
				parts.append([ball(8),at(Vector3(.05+.06*k,.016*(1-2*k),0),Vector3(.075,.028,.006),Vector3(0,0,(1-2*k)*.6)),stem.lightened(.1)])
			for ring in 3:
				for k in 5:
					var way := (k+ring*.5)*TAU/5.0
					var open: float = [.34,.62,.95][ring]
					var out := Vector3(cos(open),sin(open)*cos(way),sin(open)*sin(way))
					var base := Basis(out,out.cross(Vector3.RIGHT).normalized(),out.cross(out.cross(Vector3.RIGHT)).normalized())
					parts.append([ball(8),Transform3D(base*Basis.from_scale(Vector3(.052,.011,.040)),Vector3(.243,0,0)+out*.020),Color("ff7d73").lerp(Color("ffd0b3"),ring*.33)])
			parts.append([ball(8),at(Vector3(.262,0,0),Vector3(.016,.02,.02)),Color("ffe08a")])
		"glass":
			if not _glass:
				_glass = StandardMaterial3D.new()
				_glass.vertex_color_use_as_albedo = true
				_glass.vertex_color_is_srgb = true
				_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				_glass.roughness = .08
				_glass.metallic_specular = .9
				_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
			var clear := Color(.92,.96,1.0,.34)
			var turn := Vector3(0,0,-PI/2)     # upright along the thumb
			parts.append([rod(.031,.031,.004,16),at(Vector3(-.075,0,0),Vector3.ONE,turn),clear])
			parts.append([rod(.0035,.0035,.075,8),at(Vector3(-.036,0,0),Vector3.ONE,turn),clear])
			parts.append([rod(.012,.027,.105,16),at(Vector3(.055,0,0),Vector3.ONE,turn),clear])
			parts.append([rod(.011,.0235,.075,16),at(Vector3(.043,0,0),Vector3.ONE,turn),Color(1.0,.80,.42,.86)])
			return join(parts,_glass)
		"glove_red","glove_blue":
			var leather := Color("d8483f") if id == "glove_red" else Color("3567c9")
			parts.append([ball(16),at(Vector3(0,.035,.006),Vector3(.128,.142,.118)),leather])
			parts.append([ball(12),at(Vector3(.052,-.005,.030),Vector3(.050,.105,.052),Vector3(.25,0,.42)),leather.lightened(.08)])
			parts.append([rod(.046,.054,.085,16),at(Vector3(0,-.065,0)),leather.darkened(.12)])
			parts.append([rod(.0495,.0535,.034,16),at(Vector3(0,-.066,0)),Color("fff4dc")])
		"rod":
			parts.append([rod(.017,.015,.26,10),at(Vector3(-.03,0,0),Vector3.ONE,Vector3(0,0,-PI/2)),Color("c79a63")])
			parts.append([rod(.011,.0042,1.75,8),at(Vector3(.96,0,0),Vector3.ONE,Vector3(0,0,-PI/2)),Color("e8a03c")])
			for k in 5:
				var ring := TorusMesh.new()
				ring.inner_radius = .006
				ring.outer_radius = .009
				ring.rings = 8
				ring.ring_segments = 5
				parts.append([ring,at(Vector3(.45+k*.33,-.010,0),Vector3.ONE*(1.15-.12*k),Vector3(0,0,PI/2)),Color("d9dfe8")])
			parts.append([rod(.026,.026,.036,14),at(Vector3(.12,-.040,0),Vector3.ONE,Vector3(PI/2,0,0)),Color("ffcf66")])
			parts.append([block(Vector3(.012,.035,.010)),at(Vector3(.12,-.016,0)),Color("4a5670")])
			parts.append([block(Vector3(.055,.007,.007)),at(Vector3(.12,-.040,-.026),Vector3.ONE,Vector3(0,0,.5)),Color("d9dfe8")])
		"float":
			parts.append([ball(12),at(Vector3.ZERO,Vector3(.055,.055,.055)),Color("ff5a4d")])
			parts.append([ball(12),at(Vector3(0,-.012,0),Vector3(.0555,.040,.0555)),Color("fff6e6")])
			parts.append([rod(.004,.003,.07,6),at(Vector3(0,.05,0)),Color("ffe08a")])
		"snowball":
			parts.append([ball(10),at(Vector3.ZERO,Vector3(.085,.08,.083)),Color("f6fbff")])
		"card":
			parts.append([block(Vector3(.004,.30,.004)),at(Vector3(0,.10,0)),Color("c79a63")])
			var disc := rod(.105,.105,.008,28)
			parts.append([disc,at(Vector3(0,.31,0),Vector3.ONE,Vector3(PI/2,0,0)),Color("fff9eb")])
			parts.append([rod(.113,.113,.006,28),at(Vector3(0,.31,-.001),Vector3.ONE,Vector3(PI/2,0,0)),Color("242239")])
		"mat":
			for x in 3:
				for z in 3:
					parts.append([block(Vector3(1.0,.035,1.0)),at(Vector3(x-1.0,.0175,z-1.0),Vector3(.994,1,.994)),Color("e9614f") if (x == 1) and (z == 1) else (Color("2d4a7c") if (x+z)%2 == 0 else Color("3a5c96"))])
			parts.append([block(Vector3(.9,.002,.05)),at(Vector3(0,.0362,.42)),Color("fff4dc")])
			parts.append([block(Vector3(.9,.002,.05)),at(Vector3(0,.0362,-.42)),Color("fff4dc")])
		"table":
			parts.append([rod(.36,.36,.045,36),at(Vector3(0,1.0175,0)),Color("8a5a3a")])
			parts.append([rod(.365,.365,.012,36),at(Vector3(0,.99,0)),Color("c08158")])
			parts.append([rod(.045,.040,.96,14),at(Vector3(0,.50,0)),Color("2c3040")])
			parts.append([rod(.25,.20,.035,30),at(Vector3(0,.0175,0)),Color("2c3040")])
			for side in [-1,1]:
				parts.append([block(Vector3(.12,.012,.12)),at(Vector3(side*.13,1.045,-side*.12)),Color("3567c9") if side < 0 else Color("d8483f")])
		"gate":
			for side in [-1,1]:
				parts.append([rod(.04,.035,2.3,10),at(Vector3(side*.95,1.15,0)),Color("fff4dc")])
				parts.append([rod(.16,.14,.05,16),at(Vector3(side*.95,.025,0)),Color("242239")])
				parts.append([ball(10),at(Vector3(side*.95,2.33,0),Vector3.ONE*.10),Color("d5ff61")])
			for k in 10:
				for row in 2:
					parts.append([block(Vector3(.186,.15,.015)),at(Vector3(-.84+k*.187,2.10-row*.15,0)),Color("242239") if (k+row)%2 else Color("fff4dc")])
		"chest":
			parts.append([block(Vector3(.52,.26,.34)),at(Vector3(0,.13,0)),Color("9a5f38")])
			for x in [-.21,0.0,.21]:
				parts.append([block(Vector3(.045,.27,.352)),at(Vector3(x,.134,0)),Color("ffcf66")])
			parts.append([block(Vector3(.10,.10,.02)),at(Vector3(0,.22,.178)),Color("ffe08a")])
		"lid":
			parts.append([rod(.17,.17,.52,20),at(Vector3(0,0,.17),Vector3(1,1,.62),Vector3(0,0,PI/2)),Color("a86a40")])
			for x in [-.21,0.0,.21]:
				parts.append([rod(.1745,.1745,.045,20),at(Vector3(x,0,.17),Vector3(1,1,.62),Vector3(0,0,PI/2)),Color("ffcf66")])
		"find_boot":
			parts.append([rod(.045,.05,.20,14),at(Vector3(-.05,.10,0)),Color("8a5a3a")])
			parts.append([ball(14),at(Vector3(.035,.005,0),Vector3(.23,.09,.09)),Color("8a5a3a")])
			parts.append([block(Vector3(.25,.022,.085)),at(Vector3(.02,-.042,0)),Color("3a2c22")])
		"find_bottle":
			parts.append([rod(.035,.035,.16,14),at(Vector3(0,0,0),Vector3.ONE,Vector3(0,0,PI/2)),Color("6fb8a0")])
			parts.append([rod(.013,.013,.08,10),at(Vector3(.11,0,0),Vector3.ONE,Vector3(0,0,PI/2)),Color("6fb8a0")])
			parts.append([rod(.016,.016,.022,10),at(Vector3(.155,0,0),Vector3.ONE,Vector3(0,0,PI/2)),Color("c79a63")])
		"find_key":
			var bow := TorusMesh.new()
			bow.inner_radius = .012
			bow.outer_radius = .022
			parts.append([bow,at(Vector3(-.04,0,0)),Color("ffcf66")])
			parts.append([block(Vector3(.075,.007,.007)),at(Vector3(.015,0,0)),Color("ffcf66")])
			parts.append([block(Vector3(.008,.007,.022)),at(Vector3(.045,0,.011)),Color("ffcf66")])
		"find_umbrella":
			parts.append([rod(.008,.008,.70,8),at(Vector3.ZERO,Vector3.ONE,Vector3(0,0,PI/2)),Color("d9dfe8")])
			parts.append([rod(.06,.012,.46,8),at(Vector3(.10,0,0),Vector3.ONE,Vector3(0,0,-PI/2)),Color("5a4fcf")])
		"find_gem": parts.append([ball(6),at(Vector3.ZERO,Vector3(.055,.03,.04)),Color("7fd6c0")])
		"find_globe":
			parts.append([ball(16),at(Vector3(0,.03,0),Vector3.ONE*.09),Color("cfe8ff")])
			parts.append([rod(.045,.036,.035,16),at(Vector3(0,-.02,0)),Color("a0432e")])
		"find_pearl": parts.append([ball(14),at(Vector3.ZERO,Vector3.ONE*.022),Color("dfe2ec")])
		"find_box":
			parts.append([block(Vector3(.11,.05,.08)),at(Vector3.ZERO),Color("a0432e")])
			parts.append([block(Vector3(.11,.008,.08)),at(Vector3(0,.045,-.034),Vector3.ONE,Vector3(-.9,0,0)),Color("ffcf66")])
		_:
			push_error("Unknown thing: "+id)
	return join(parts)


## Fixes a thing to a hand. along: from the wrist to the knuckles; out: metres out of the palm.
static func hand(avatar: Node3D, side: String, thing: Node3D, along := .85, out := .03) -> BoneAttachment3D:
	if not is_instance_valid(avatar) or not avatar._imported or avatar.get_model() not in ["female","male"]:
		thing.free()
		return null
	var rig: Skeleton3D = avatar._imported.find_children("*","Skeleton3D",true,false)[0]
	var bone := rig.find_bone("mixamorig_"+side+"Hand")
	var knuckle := rig.find_bone("mixamorig_"+side+"HandMiddle1")
	if bone < 0 or knuckle < 0:
		thing.free()
		return null
	var hold := BoneAttachment3D.new()
	hold.name = "Held"
	rig.add_child(hold)
	hold.bone_name = "mixamorig_"+side+"Hand"
	hold.add_child(thing)
	# In the bind pose the palm faces down and the fingers point along the arm.
	var rest := rig.get_bone_global_rest(bone)
	var reach := rig.get_bone_global_rest(knuckle).origin-rest.origin
	var up := reach.normalized()
	var palm := (Vector3.DOWN-up*Vector3.DOWN.dot(up)).normalized()
	var front := palm if side == "Right" else -palm
	var size: float = avatar._imported._factor
	thing.transform = rest.affine_inverse()*Transform3D(Basis(up.cross(front),up,front).scaled(Vector3.ONE/size),rest.origin+reach*along+palm*out/size)*thing.transform
	return hold


# ---------------------------------------------------------------- for two people

## What an emote for two puts into this person's hand at this moment (duets.gd "props").
static func duet(avatar: Node3D, item: Dictionary, role: int, now: float) -> void:
	for row: Array in item.get("props",[]):
		if row[1] != role:
			continue
		var there: Node = avatar.get_meta("duet_prop",null) if avatar.has_meta("duet_prop") else null
		var wanted: bool = now >= row[2] and now < row[3]
		if wanted and not is_instance_valid(there):
			avatar.set_meta("duet_prop",hand(avatar,"Right",make(row[0]),.95 if row[0] == "flower" else .80,.018 if row[0] == "flower" else .035))
		elif not wanted and is_instance_valid(there):
			drop(avatar)


static func drop(avatar: Node3D) -> void:
	if is_instance_valid(avatar) and avatar.has_meta("duet_prop"):
		var there: Variant = avatar.get_meta("duet_prop")
		avatar.remove_meta("duet_prop")
		if is_instance_valid(there):
			there.get_parent().remove_child(there)
			there.queue_free()


# ------------------------------------------------------------------------- fish

## A fish from its numbers: body length, height and width in metres, colours of back, belly
## and marks, "stripes", "spots" or "", and the shape of the tail.
static func fish(look: Dictionary) -> MeshInstance3D:
	var long: float = look.long
	var places := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var order := PackedInt32Array()
	const RINGS := 17
	const SIDES := 12
	var back := Color(look.back)
	var belly := Color(look.belly)
	var mark := Color(look.get("mark",look.back))
	for i in RINGS:
		var u := i/float(RINGS-1)
		# Nose at +X: round in front, thickest at a third, thin before the tail.
		var fat := pow(sin(PI*pow(clampf(u*.96+.02,0,1),.62)),.85)*(1.0-.12*u)+.05
		for k in SIDES+1:
			var angle := TAU*k/SIDES
			var up := cos(angle)
			var side := sin(angle)
			places.append(Vector3(long*(.5-u*.86),look.tall*.5*fat*up*(1.0 if up > 0 else .92),look.wide*.5*fat*side))
			normals.append(Vector3((u-.33)*-.5,up/maxf(look.tall,.01),side/maxf(look.wide,.01)).normalized())
			var tone := belly.lerp(back,smoothstep(-.35,.45,up))
			match look.get("pattern",""):
				"stripes":
					if i%4 >= 2 and up > -.55: tone = tone.lerp(mark,.8)
				"spots":
					if (i*7+k*5)%9 < 2 and up > -.2: tone = tone.lerp(mark,.85)
				"line":
					if absf(up-.12) < .32 and i > 2: tone = tone.lerp(mark,.8)
			if i <= 1: tone = tone.darkened(.12)
			colors.append(tone)
	for i in RINGS-1:
		for k in SIDES:
			var a := i*(SIDES+1)+k
			order.append_array([a,a+1,a+SIDES+1,a+1,a+SIDES+2,a+SIDES+1])
	var fin := Color(look.get("fin",look.back))
	var flat := func(points: Array) -> void:
		for face in [1,-1]:
			var first := places.size()
			for point: Vector3 in points:
				places.append(point+Vector3(0,0,.0004*face))
				normals.append(Vector3(0,0,face))
				colors.append(fin.lightened(.10) if points.find(point)%2 else fin)
			for i in points.size()-2:
				order.append_array([first,first+i+1,first+i+2] if face < 0 else [first,first+i+2,first+i+1])
	var end := -long*.34
	var tail: float = look.tall*look.get("tail",.55)
	flat.call([Vector3(end,0,0),Vector3(-long*.5,tail,0),Vector3(-long*(.5-.10*look.get("fork",1.0)),0,0),Vector3(-long*.5,-tail,0)])
	flat.call([Vector3(long*.18,look.tall*.44,0),Vector3(long*.02,look.tall*(.5+look.get("sail",.22)),0),Vector3(-long*.17,look.tall*(.42+look.get("sail",.22)*.6),0),Vector3(-long*.20,look.tall*.26,0)])
	flat.call([Vector3(-long*.02,-look.tall*.42,0),Vector3(-long*.10,-look.tall*.66,0),Vector3(-long*.20,-look.tall*.26,0)])
	for side in [-1,1]:
		var first := places.size()
		for point: Vector3 in [Vector3(long*.17,-look.tall*.08,side*look.wide*.46),Vector3(long*.02,-look.tall*.02,side*look.wide*.95),Vector3(long*.03,-look.tall*.26,side*look.wide*.80)]:
			places.append(point)
			normals.append(Vector3(0,.3,side).normalized())
			colors.append(fin)
		order.append_array([first,first+1,first+2,first,first+2,first+1])
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = places
	all[Mesh.ARRAY_NORMAL] = normals
	all[Mesh.ARRAY_COLOR] = colors
	all[Mesh.ARRAY_INDEX] = order
	var body := ArrayMesh.new()
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,all)
	var eyes := []
	for side in [-1,1]:
		var spot := Vector3(long*.375,look.tall*.10,side*look.wide*.33)
		eyes.append([ball(10),at(spot,Vector3.ONE*maxf(.010,look.tall*.17)),Color("fff6e6")])
		eyes.append([ball(8),at(spot+Vector3(long*.004,0,side*look.tall*.045),Vector3.ONE*maxf(.007,look.tall*.11)),Color("11131a")])
	var shine := StandardMaterial3D.new()
	shine.vertex_color_use_as_albedo = true
	shine.vertex_color_is_srgb = true
	shine.roughness = .28
	shine.metallic = .15
	shine.metallic_specular = .8
	shine.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _shape(_with_colors(body,eyes,shine))


static func _with_colors(body: ArrayMesh, extra: Array, material: Material) -> ArrayMesh:
	body.surface_set_material(0,material)
	body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,join(extra).surface_get_arrays(0))
	body.surface_set_material(1,plain())
	return body
