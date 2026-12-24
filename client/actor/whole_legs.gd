extends RefCounted
## The trousers (or skirt), legs and shoes of one whole person under the upper clothes of
## another. The legs are brought to the hips of the other body and stand on their own soles;
## what lies under the hem is pressed inside the upper clothes. Where the trousers end lower
## than the hem hangs, a short piece in their colour goes on up under it. Which ones go
## together is measured by tools/whole_legs.py and listed in whole_legs_data.gd.
const Mix := preload("res://actor/whole_mix.gd")
const Data := preload("res://actor/whole_legs_data.gd")
const Outfits := preload("res://actor/outfits.gd")
const KEEP := 8
static var _made := {}
static var _order := []

## Do these trousers ("o_x") go under what this person ("w_x", outfit "" or "o_y") wears?
static func fits(legs: Variant, face: String, outfit: String) -> bool:
	return legs is String and Outfits.ITEMS.has(legs) and legs.substr(2) in Data.UNDER.get((outfit if outfit else face).substr(2),[])

## All that can be had for these upper clothes, empty if nothing goes under them.
static func choices(face: String, outfit: String) -> Array:
	return Data.UNDER.get((outfit if outfit else face).substr(2),[]).map(func(id: String) -> String: return "o_"+id).filter(func(id: String) -> bool: return Outfits.ITEMS.has(id))

## Upper clothes to show trousers with.
const SHOWN := {"female":"o_lena","male":"o_theo"}

## The joints of the mixed body: trunk, arms and hips of the upper one, the legs as long as
## they have to be between its hips and the ankles of the lower one.
static func joints(upper: Mesh, lower: Mesh) -> Dictionary:
	var one: Dictionary = upper.get_meta("joints")
	var two: Dictionary = lower.get_meta("joints")
	var result := one.duplicate()
	for side: String in ["Left","Right"]:
		var hip: Vector3 = two[side+"UpLeg"]
		var foot: float = two[side+"Foot"].y
		var long: float = (one[side+"UpLeg"].y-foot)/(hip.y-foot)
		for part: String in ["Leg","Foot","ToeBase","Toe_End"]:
			if two.has(side+part):
				var at: Vector3 = two[side+part]
				var moved: Vector3 = at+Vector3(one[side+"UpLeg"].x-hip.x,0,one[side+"UpLeg"].z-hip.z)*(1.0 if part == "Leg" else .5)
				moved.y = one[side+"UpLeg"].y+(at.y-hip.y)*long if part == "Leg" else at.y
				result[side+part] = moved
	return result

static func mesh(upper: String, lower: String, over: ArrayMesh, under: ArrayMesh) -> ArrayMesh:
	var key := upper+"+"+lower
	if not _made.has(key):
		_made[key] = _make(over,under)
		_order.append(key)
		if _order.size() > KEEP:
			_made.erase(_order.pop_front())
	return _made[key]

## Somebody in their own clothes without their own legs: the mesh says which points those are.
static func upper(id: String, whole: ArrayMesh) -> ArrayMesh:
	var key := id+"+"
	if not _made.has(key):
		var arrays := whole.surface_get_arrays(0)
		var hips: float = whole.get_meta("joints").Hips.y
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var marks := PackedByteArray()
		marks.resize(v.size()*4)
		for i in v.size():
			marks[i*4+3] = 255 if v[i].y < hips else 0
		arrays[Mesh.ARRAY_CUSTOM0] = marks
		_made[key] = Mix._built(arrays,Mix._levels(whole),whole.get_meta("face"),0)
		_order.append(key)
		if _order.size() > KEEP:
			_made.erase(_order.pop_front())
	return _made[key]

static func _at(row: Variant, turn: float) -> Variant:
	var a: float = fposmod(turn,1.0)*row.size()-.5
	var i := floori(a)
	return lerp(row[posmod(i,row.size())],row[posmod(i+1,row.size())],a-i)

static func _inside(waist: Dictionary, turn: float, y: float) -> float:
	var k: float = clampf((y-waist.low)/waist.step-.5,0.0,waist.count-1.001)
	var row := int(k)
	var a: float = fposmod(turn,1.0)*waist.turns-.5
	var i := floori(a)
	var x: int = posmod(i,waist.turns)
	var z: int = posmod(i+1,waist.turns)
	var wide: PackedFloat32Array = waist.inside
	return lerpf(lerpf(wide[row*waist.turns+x],wide[row*waist.turns+z],a-i),lerpf(wide[(row+1)*waist.turns+x],wide[(row+1)*waist.turns+z],a-i),k-row)

static func _make(over: ArrayMesh, under: ArrayMesh) -> ArrayMesh:
	var top: Dictionary = over.get_meta("parts").waist
	var own: Dictionary = under.get_meta("parts").waist
	var to := joints(over,under)
	var from: Dictionary = under.get_meta("joints")
	var shift := PackedVector3Array()
	for bone: String in under.get_meta("bones"):
		shift.append(to[bone]-from[bone] if to.has(bone) and from.has(bone) else Vector3.ZERO)
	var hips: Vector3 = to.Hips
	var lods := Mix._levels(under)
	var arrays := under.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colour: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var needed := PackedByteArray()
	needed.resize(v.size())
	var high := 0.0
	for one: float in own.rim:
		high = maxf(high,one)
	for i in v.size():
		needed[i] = 1 if v[i].y < high+.004 and int(colour[i].a*255.0/16.0+.5) & 14 else 0
	Mix._compact(arrays,lods,needed)
	v = arrays[Mesh.ARRAY_VERTEX]
	colour = arrays[Mesh.ARRAY_COLOR]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var plain := PackedByteArray()
	plain.resize(v.size()*4)
	var share: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	for i in v.size():
		var p := v[i]
		for k in 4:
			p += shift[bones[i*4+k]]*weights[i*4+k]
		var flat := Vector2(p.x-hips.x,p.z)
		var turn := flat.angle()/TAU
		var hem: float = _at(top.hem,turn)
		if p.y > hem-.075:
			var most := _inside(top,turn,maxf(p.y,hem+.006))-.0045-clampf((p.y-hem)*.6,0.0,.03)
			var held := smoothstep(hem-.075,hem-.004,p.y)
			var far := flat.length()
			flat = flat.normalized()*lerpf(far,minf(far,most),held)
			p.x = hips.x+flat.x
			p.z = flat.y
		v[i] = p
		colour[i].r = 1.0 if v[i].y < hips.y else 0.0
		colour[i].g = 0.0
		colour[i].b = 0.0
		plain[i*4] = 128
		plain[i*4+1] = 128
		plain[i*4+2] = 128
		share[i] = Vector2.ZERO
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = colour
	arrays[Mesh.ARRAY_TEX_UV2] = share
	arrays[Mesh.ARRAY_CUSTOM0] = plain
	var none := PackedByteArray()
	none.resize(v.size()*4)
	arrays[Mesh.ARRAY_CUSTOM1] = none
	_band(arrays,lods,top,own,hips,to.Hips.y-from.Hips.y)
	return Mix._built(arrays,lods,null,0)

## From the rim of the trousers up under the hem.
static func _band(arrays: Array, lods: Array, top: Dictionary, own: Dictionary, hips: Vector3, up: float) -> void:
	var first: int = arrays[Mesh.ARRAY_VERTEX].size()
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colour: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var near := PackedInt32Array()
	for i in v.size():
		if int(colour[i].a*255.0/16.0+.5) & 4 and v[i].y > hips.y-.12:
			near.append(i)
	const ROWS := 4
	var sides: int = own.turns
	var points := PackedVector3Array()
	for row in ROWS:
		for side in sides:
			var turn := (side+.5)/sides
			var rim: float = own.rim[side]+up-.010
			var hem: float = _at(top.hem,turn)
			var y := lerpf(rim,maxf(hem+.022,rim+.004),row/float(ROWS-1))
			var most := _inside(top,turn,maxf(y,hem+.006))-.0050-clampf((y-hem)*.6,0.0,.03)
			var r := lerpf(own.wide[side],minf(own.wide[side],most),smoothstep(hem-.075,hem-.004,y))-.0012
			var way := Vector3(cos(turn*TAU),0,sin(turn*TAU))
			points.append(Vector3(hips.x,y,0)+way*r)
			arrays[Mesh.ARRAY_NORMAL].append(way)
			arrays[Mesh.ARRAY_TANGENT].append_array(PackedFloat32Array([-way.z,0,way.x,1]))
			arrays[Mesh.ARRAY_TEX_UV].append(Vector2.ZERO)
			arrays[Mesh.ARRAY_TEX_UV2].append(Vector2.ZERO)
			arrays[Mesh.ARRAY_CUSTOM0].append_array(PackedByteArray([128,128,128,0]))
			var tone: Vector3 = own.tone[side]
			arrays[Mesh.ARRAY_CUSTOM1].append_array(PackedByteArray([int(tone.x*255.0),int(tone.y*255.0),int(tone.z*255.0),255]))
			colour.append(Color(0,0,0,64.0/255.0))
			var best := near[0]
			var least := INF
			var foot := Vector3(hips.x,rim,0)+way*r
			for i: int in near:
				var far := v[i].distance_squared_to(foot)
				if far < least:
					least = far
					best = i
			var held := Mix._names(arrays,best)
			arrays[Mesh.ARRAY_BONES].append_array(held[0])
			arrays[Mesh.ARRAY_WEIGHTS].append_array(held[1])
	v.append_array(points)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = colour
	var faces := PackedInt32Array()
	for row in ROWS-1:
		for side in sides:
			var one := first+row*sides+side
			var two := first+row*sides+(side+1)%sides
			faces.append_array([one,two,one+sides,two,two+sides,one+sides])
	for level: Array in lods:
		level[1].append_array(faces)
