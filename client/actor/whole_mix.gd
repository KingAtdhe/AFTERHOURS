extends RefCounted
## The head of one whole person on the clothes of another (same body model). Both keep
## their picture; whole.gdshader leaves out what the other one brings. Here the neck of
## the head is laid on the neck or into the collar of the clothes, both sides of the line
## come to one colour, and long hair is laid over the new shoulders. The tables come
## from tools/whole_parts.py. A pair is made once and kept for a while.
const Shape := preload("res://actor/shape.gd")
const Palette := preload("res://actor/palette.gd")
const Data := preload("res://actor/whole_data.gd")
const LINE := .010          ## where the line lies above the neck joint, if both have skin there
const KEEP := 8
static var _pairs := {}
static var _order := []

static func pair(head: String, clothes: String, head_mesh: ArrayMesh, body_mesh: ArrayMesh) -> Dictionary:
	var key := head+"+"+clothes
	if _work.has(key):
		_finish(key)
	if not _pairs.has(key):
		_keep(key,_make(head,clothes,head_mesh,body_mesh))
	return _pairs[key]

static func _keep(key: String, made: Variant) -> void:
	_pairs[key] = made
	_order.append(key)
	if _order.size() > KEEP:
		_pairs.erase(_order.pop_front())

## Made beside the game while others come nearer: ask again until it is true.
static var _work := {}
static func soon(head: String, clothes: String, head_mesh: ArrayMesh, body_mesh: ArrayMesh) -> bool:
	var key := head+"+"+clothes
	if _pairs.has(key):
		return true
	if not _work.has(key):
		var made := []
		_work[key] = [WorkerThreadPool.add_task(func(): made.append(_make(head,clothes,head_mesh,body_mesh))),made]
	if not WorkerThreadPool.is_task_completed(_work[key][0]):
		return false
	_finish(key)
	return true

static func _finish(key: String) -> void:
	WorkerThreadPool.wait_for_task_completion(_work[key][0])
	_keep(key,_work[key][1][0])
	_work.erase(key)

## One table of a person, read between its cells.
class Table:
	var sides: int
	var steps: int
	var low: float
	var high: float
	var far: PackedFloat32Array
	var kind: PackedByteArray
	var colour: PackedByteArray
	var around: int
	var up: int
	var trunk: PackedFloat32Array
	var slim: PackedFloat32Array   # the bare neck, whatever stands round it
	var bare: Vector3              # its colour, zero if there is none
	var under: PackedByteArray     # what lies under their own long hair (whole_parts.py), or empty
	var scarf := false             # a headscarf counts as hair, but lies round the neck
	var centre: Vector3
	var neck: Vector3
	var head: Vector3
	func _init(mesh: Mesh) -> void:
		var own: Dictionary = mesh.get_meta("parts")
		for key: String in ["sides","steps","low","high","far","kind","colour","up","trunk","centre"]:
			set(key,own[key])
		around = own.round
		under = own.get("under",under)
		slim = own.neck
		bare = own.tone
		var joints: Dictionary = mesh.get_meta("joints")
		neck = joints.Neck
		head = joints.Head
	func middle(y: float) -> float:
		return neck.x+clampf((y-neck.y)/(head.y-neck.y),-1.0,1.4)*(head.x-neck.x)
	func radius(turn: float, y: float) -> float:
		var a := fposmod(turn,1.0)*sides-.5
		var b := clampf((y-low)/(high-low)*steps-.5,0.0,steps-1.001)
		var i := floori(a)
		var k := int(b)
		var s := a-i
		var t := b-k
		var x := posmod(i,sides)
		var z := posmod(i+1,sides)
		return lerpf(lerpf(far[k*sides+x],far[k*sides+z],s),lerpf(far[(k+1)*sides+x],far[(k+1)*sides+z],s),t)
	func tone(turn: float, y: float) -> Vector3:
		var a := fposmod(turn,1.0)*sides-.5
		var i := floori(a)
		var k := clampi(int((y-low)/(high-low)*steps),0,steps-1)
		var one := (k*sides+posmod(i,sides))*3
		var two := (k*sides+posmod(i+1,sides))*3
		return Vector3(colour[one],colour[one+1],colour[one+2]).lerp(Vector3(colour[two],colour[two+1],colour[two+2]),a-i)/255.0
	func what(side: int, step: int) -> int:
		return kind[step*sides+posmod(side,sides)]
	func height(step: float) -> float:
		return low+(step+.5)/steps*(high-low)
	## How far out the clothes are from the middle of the chest in a direction.
	func surface(way: Vector3) -> float:
		var a := fposmod(atan2(way.z,way.x)/TAU,1.0)*around-.5
		var b := clampf((asin(clampf(way.y,-1.0,1.0))/PI+.5)*up-.5,0.0,up-1.001)
		var i := floori(a)
		var k := int(b)
		var x := posmod(i,around)
		var z := posmod(i+1,around)
		return lerpf(lerpf(trunk[k*around+x],trunk[k*around+z],a-i),lerpf(trunk[(k+1)*around+x],trunk[(k+1)*around+z],a-i),b-k)

	## under holds for each cell: colour, skin, top, whether something is missing, bones, weights.
	const CELL := 14
	## Colour under the hair in a direction, how much of it is skin, and how much top.
	func below(way: Vector3) -> PackedFloat32Array:
		var a := fposmod(atan2(way.z,way.x)/TAU,1.0)*around-.5
		var b := clampf((asin(clampf(way.y,-1.0,1.0))/PI+.5)*up-.5,0.0,up-1.001)
		var i := floori(a)
		var k := int(b)
		var result := PackedFloat32Array()
		for n in 5:
			var one := lerpf(under[(k*around+posmod(i,around))*CELL+n],under[(k*around+posmod(i+1,around))*CELL+n],a-i)
			var two := lerpf(under[((k+1)*around+posmod(i,around))*CELL+n],under[((k+1)*around+posmod(i+1,around))*CELL+n],a-i)
			result.append(lerpf(one,two,b-k)/255.0)
		return result
	func facing(way: Vector3) -> Vector3:
		var one := (way+Vector3(-way.z,0,way.x)*.08).normalized()
		var two := (way-Vector3(-way.z,0,way.x)*.08).normalized()
		var three := (way+Vector3(0,.08,0)).normalized()
		var four := (way-Vector3(0,.08,0)).normalized()
		var out := (one*surface(one)-two*surface(two)).cross(three*surface(three)-four*surface(four)).normalized()
		return out if out.dot(way) > 0.0 else -out

static func _make(head: String, clothes: String, a_mesh: ArrayMesh, b_mesh: ArrayMesh) -> Dictionary:
	var a := Table.new(a_mesh)
	var b := Table.new(b_mesh)
	a.scarf = head in Palette.SCARF
	var line := _line(a,b)
	# What the skin of the clothes' body becomes by its material; the rest is done at the line.
	var rows := Palette.skin(skin_of(clothes,b_mesh),wanted(head,a_mesh))
	return {"head":_head(a_mesh,b_mesh,a,b,line,rows), "body":_body(b_mesh,a,b,line,rows)}

## The usual colour of the skin below the face: hands and arms, and the neck.
static func skin_of(id: String, mesh: Mesh) -> Vector3:
	var own: Dictionary = Data.COLOURS[id]
	var limbs := Palette.vec(own.get("skin",own.face))
	var bare: Vector3 = mesh.get_meta("parts").tone
	return limbs if bare == Vector3.ZERO else limbs.lerp(bare,.3)

## What the skin of another body has to become under this head: hands in a picture are
## often darker than the face, so all that is known of somebody's skin counts.
static func wanted(id: String, mesh: Mesh) -> Vector3:
	return skin_of(id,mesh).lerp(Palette.vec(Data.COLOURS[id].face)*.92,.5)

static func _through(rows: Array, v: Vector3) -> Vector3:
	return Vector3(v.x*rows[0].x+rows[0].w,v.y*rows[1].y+rows[1].w,v.z*rows[2].z+rows[2].w)

## Height of the line round the neck, one for each side of the table; and whether the
## neck goes into a collar there.
static func _line(a: Table, b: Table) -> Array:
	var line := PackedFloat32Array()
	var collar := PackedByteArray()
	var middle := int((LINE-a.low)/(a.high-a.low)*a.steps)
	for side in a.sides:
		# How far down the head has skin of its own.
		var from := -1
		for step in range(middle,a.steps):
			if a.what(side,step) == 1:
				from = step
				break
		var least := a.high*.55
		if from >= 0:
			while from > 0 and a.what(side,from-1) == 1:
				from -= 1
			least = a.height(from)
		# How far up the clothes, or the skin above them, go.
		var cloth := -1
		var top := -1
		for step in b.steps:
			if b.what(side,step) == 2:
				cloth = step
			elif b.what(side,step) == 1:
				top = step
		var strap := top > cloth+1 and cloth >= 0 and b.height(cloth) < .022 # skin shows above it
		if cloth > top or cloth >= 0 and b.height(cloth) > LINE-.006 and not strap:
			line.append(b.height(cloth)-.012)
			collar.append(1)
			continue
		var wanted := minf(maxf(LINE,least+.006),.030)
		if top >= 0:
			wanted = minf(maxf(wanted,b.height(cloth)+.008) if strap else wanted,b.height(top)-.004)
		else:
			wanted = minf(wanted,-.01)
		line.append(wanted)
		collar.append(0)
	for turn in 2:
		var soft := line.duplicate()
		for side in line.size():
			var one := posmod(side-1,line.size())
			var two := (side+1)%line.size()
			if collar[side] == collar[one] and collar[side] == collar[two]:
				soft[side] = line[side]*.5+(line[one]+line[two])*.25
		line = soft
	for side in line.size(): # never above the skin the clothes bring
		if collar[side] == 0:
			for step in range(b.steps-1,-1,-1):
				if b.what(side,step) == 1:
					line[side] = minf(line[side],b.height(step)-.003)
					break
	return [line,collar]

static func _at(line: PackedFloat32Array, turn: float) -> float:
	var a := fposmod(turn,1.0)*line.size()-.5
	var i := floori(a)
	return lerpf(line[posmod(i,line.size())],line[posmod(i+1,line.size())],a-i)

static func _code(mend: Vector3, above: float) -> Array:
	return [clampi(int(mend.x*127.5+.5),0,255),clampi(int(mend.y*127.5+.5),0,255),clampi(int(mend.z*127.5+.5),0,255),clampi(int((above*8.0+.5)*255.0),0,255)]

static func _normal(t: Table, turn: float, y: float) -> Vector3:
	var out := Vector3(cos(turn*TAU),0,sin(turn*TAU))
	var beside := Vector3(-out.z,0,out.x)
	var r := t.radius(turn,y)
	var around := (t.radius(turn+.03,y)-t.radius(turn-.03,y))/(.06*TAU)
	var up := (t.radius(turn,y+.006)-t.radius(turn,y-.006))/.012
	return (out-beside*(around/maxf(r,.01))-Vector3.UP*up).normalized()

static func _divide(a: Vector3, b: Vector3) -> Vector3:
	return Vector3(clampf(a.x/maxf(b.x,.02),.55,1.7),clampf(a.y/maxf(b.y,.02),.55,1.7),clampf(a.z/maxf(b.z,.02),.55,1.7))

static func _head(mesh: ArrayMesh, body: ArrayMesh, a: Table, b: Table, made: Array, rows: Array) -> ArrayMesh:
	var line: PackedFloat32Array = made[0]
	var lods := _levels(mesh)
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colour: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var shift := _shifts(mesh,body)
	var lowest := a.neck.y-.06
	var needed := PackedByteArray()
	needed.resize(v.size())
	for i in v.size():
		var flag := int(colour[i].a*255.0/16.0+.5)
		needed[i] = 1 if flag & 1 or (flag & 10 and v[i].y > lowest and absf(v[i].z) < .11) else 0
	var kept := _compact(arrays,lods,needed)
	v = arrays[Mesh.ARRAY_VERTEX]
	n = arrays[Mesh.ARRAY_NORMAL]
	colour = arrays[Mesh.ARRAY_COLOR]
	bones = arrays[Mesh.ARRAY_BONES]
	weights = arrays[Mesh.ARRAY_WEIGHTS]
	var extra := PackedByteArray()
	extra.resize(v.size()*4)
	var centre := b.centre
	for i in v.size():
		var p := v[i]
		var move := Vector3.ZERO
		for k in 4:
			move += shift[bones[i*4+k]]*weights[i*4+k]
		var q := p+move
		var hair := int(colour[i].a*255.0/16.0+.5) & 1 == 1
		var y := q.y-b.neck.y
		var mend := Vector3.ONE
		var above := .06
		var under := .009 # a little further than the line, under the other skin
		if y < .085:
			var flat := Vector2(q.x-b.middle(q.y),q.z)
			var turn := flat.angle()/TAU
			var seam := _at(line,turn)
			above = y-seam
			if hair and a.scarf:
				pass # laid over the clothes below
			elif not hair and flat.length() >= .075 and y < .058 and absf(flat.angle()) > 1.1:
				above = -.06
			elif flat.length() < .075:
				var before := Vector2(p.x-a.middle(p.y),p.z)
				var here := before.angle()/TAU
				var ya := p.y-a.neck.y
				var share := 1.0-smoothstep(.002,.036,above)
				var collar: bool = made[1][int(fposmod(turn,1.0)*line.size())%line.size()] == 1
				if collar:
					under = .003
				if share > 0.0 and ya < a.high:
					var skin := a.radius(here,ya)
					var goal := b.radius(turn,maxf(y,-.03))
					if collar:
						goal = goal-.0035-.35*maxf(-above,0.0) if goal-skin < .018 else skin
					elif above < 0.0: # just under the skin of the clothes
						goal -= .0010
					var side := int(fposmod(turn,1.0)*b.sides)%b.sides
					var met := b.what(side,clampi(int((seam-.004-b.low)/(b.high-b.low)*b.steps),0,b.steps-1)) == 1
					goal = minf(goal,skin+(.024 if met else .006))
					# Chin and jaw stand out from the neck: they stay where they are.
					share *= 1.0-smoothstep(.006,.020,before.length()-a.slim[int(fposmod(here,1.0)*a.sides)%a.sides])
					var out := flat.length()+(goal-skin)*share
					if hair:
						out = maxf(out,goal+.001)
					flat = flat.normalized()*maxf(out,.012)
					q.x = b.middle(q.y)+flat.x
					q.z = flat.y
					if not hair:
						n[i] = n[i].lerp(_normal(b,turn,y) if not collar else Vector3(cos(turn*TAU),0,sin(turn*TAU)),1.0-smoothstep(.004,.022,above)).normalized()
				# Rests of the old collar beside the neck.
				if not hair and absf(flat.angle()) > 1.1 and before.length() > a.slim[int(fposmod(here,1.0)*a.sides)%a.sides]+.016 and ya < .055:
					above = -.06
				# The slope to the shoulders, where the new clothes lie lower or closer.
				if not hair and y < (.034 if absf(flat.angle()) > 1.0 else .006) and flat.length() > b.radius(turn,maxf(y,-.03))+.004:
					above = -.06
				if not hair and collar and above < .022 and absf(flat.angle()) > .9 and before.length() > a.slim[int(fposmod(here,1.0)*a.sides)%a.sides]+.018:
					above = -.06
				var near := 1.0-smoothstep(0.0,.045,above)
				if near > 0.0 and not hair and not collar:
					var mine := a.tone(here,clampf(seam+ya-y,a.low,a.high))
					var theirs := _through(rows,b.tone(turn,seam))
					mend = Vector3.ONE.lerp(_divide(mine.lerp(theirs,.3),mine),near)
		var beard := not a.scarf and p.x > a.middle(p.y)+.012 and absf(p.z) < .045 and p.y > a.neck.y-.01
		if hair and not beard and q.y < b.head.y+.012:
			# As far over the new clothes as it lay over the old ones.
			var way := p-a.centre
			var long := way.length()
			way /= maxf(long,.001)
			var over := maxf(long-a.surface(way),.0015)
			var laid := centre+way*(b.surface(way)+over)
			q = q.lerp(laid,1.0-smoothstep(b.neck.y+.018,b.head.y+.012,q.y) if not a.scarf else 1.0-smoothstep(b.neck.y-.006,b.neck.y+.016,q.y))
			if a.scarf and q.y < b.neck.y+b.high: # round a collar, never inside it
				var round := Vector2(q.x-b.middle(q.y),q.z)
				var least := b.radius(round.angle()/TAU,maxf(q.y-b.neck.y,b.low))+.004
				if round.length() < least:
					round = round.normalized()*least
					q.x = b.middle(q.y)+round.x
					q.z = round.y
		v[i] = q
		var code := _code(mend,above+under)
		for k in 4:
			extra[i*4+k] = code[k]
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_CUSTOM0] = extra
	_sleeve(arrays,lods,a,b,made,mesh.get_meta("parts"))
	return _built(arrays,lods,mesh.get_meta("face") if mesh.has_meta("face") else null,kept)

## Under the line lies a short piece of neck, so that nothing gapes when the head turns
## and heads that came with a high collar have a throat.
static func _sleeve(arrays: Array, lods: Array, a: Table, b: Table, made: Array, own: Dictionary) -> void:
	var line: PackedFloat32Array = made[0]
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colour: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	# A place in the picture that is plain skin, and any point that hangs on the neck.
	var swatch: Array = own.swatch
	var base := Vector3(swatch[2],swatch[3],swatch[4])
	var tone: Vector3 = own.throat
	var best := -1
	var least := INF
	for i in v.size():
		if int(colour[i].a*255.0/16.0+.5) & 2:
			var far := absf(v[i].y-b.neck.y-.02)+absf(v[i].z)*.7
			if far < least:
				least = far
				best = i
	if best < 0:
		return
	var first := v.size()
	var tops := [.022,.008,-.006,-.016]
	var bone := _names(arrays,best)
	for k in tops.size():
		for side in b.sides:
			var turn := (side+.5)/b.sides
			var seam: float = line[side]
			var bare := a.what(side,clampi(int((seam-a.low)/(a.high-a.low)*a.steps),0,a.steps-1)) != 1
			var y: float = seam+tops[k]+(.026 if bare and k == 0 else 0.0)
			var wide := b.radius(turn,maxf(y,-.03))
			var r := clampf(wide,minf(a.slim[side],b.slim[side]*1.12),a.slim[side]+(.010 if wide < a.slim[side]+.016 else 0.0))*(1.0 if k > 0 else .94)
			if a.what(side,clampi(int((y-a.low)/(a.high-a.low)*a.steps),0,a.steps-1)) == 1:
				r = minf(r,a.radius(turn,clampf(y,a.low,a.high))-.003) if made[1][side] == 0 or k == 0 else r-.003
			if not bare and k > 0:
				r *= .84 # only there in case the head turns far
			r -= .0035 if made[1][side] == 0 else .0060
			var way := Vector3(cos(turn*TAU),0,sin(turn*TAU))
			v.append(Vector3(b.middle(b.neck.y+y),b.neck.y+y,0)+way*r)
			arrays[Mesh.ARRAY_NORMAL].append(way)
			arrays[Mesh.ARRAY_TANGENT].append_array(PackedFloat32Array([-way.z,0,way.x,1]))
			arrays[Mesh.ARRAY_TEX_UV].append(Vector2(swatch[0],swatch[1]))
			arrays[Mesh.ARRAY_TEX_UV2].append(Vector2.ZERO)
			colour.append(Color(0,0,0,32.0/255.0))
			arrays[Mesh.ARRAY_BONES].append_array(bone[0])
			arrays[Mesh.ARRAY_WEIGHTS].append_array(bone[1])
			var code := _code(_divide(tone,base),.002)
			arrays[Mesh.ARRAY_CUSTOM0].append_array(PackedByteArray(code))
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = colour
	var faces := PackedInt32Array()
	for k in tops.size()-1:
		for side in b.sides:
			var one := first+k*b.sides+side
			var two := first+k*b.sides+(side+1)%b.sides
			faces.append_array([one,one+b.sides,two,two,one+b.sides,two+b.sides])
	# The clothes are seen from outside only: which way round they go is the same everywhere.
	for i in lods.size():
		lods[i][1].append_array(faces)

static func _names(arrays: Array, i: int) -> Array:
	return [arrays[Mesh.ARRAY_BONES].slice(i*4,i*4+4),arrays[Mesh.ARRAY_WEIGHTS].slice(i*4,i*4+4)]

static func _body(mesh: ArrayMesh, a: Table, b: Table, made: Array, rows: Array) -> ArrayMesh:
	var line: PackedFloat32Array = made[0]
	var lods := _levels(mesh)
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colour: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var needed := PackedByteArray()
	needed.resize(v.size())
	var most := b.neck.y+.055
	var lent := not b.under.is_empty()
	var patch := PackedByteArray()
	var share: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	for i in v.size():
		var flag := int(colour[i].a*255.0/16.0+.5)
		needed[i] = 1 if flag & 4 or (flag & 10 and v[i].y < most) else 0
	_compact(arrays,lods,needed)
	v = arrays[Mesh.ARRAY_VERTEX]
	colour = arrays[Mesh.ARRAY_COLOR]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var extra := PackedByteArray()
	extra.resize(v.size()*4)
	if lent:
		# On the back, next to their own hair: which colour the clothes have round about, to tell strands.
		share = arrays[Mesh.ARRAY_TEX_UV2]
		patch.resize(v.size()*4)
		for i in v.size():
			if v[i].x > b.centre.x-.012 or v[i].y > b.neck.y+.02 or v[i].y < b.centre.y-.25 or absf(v[i].z) > .108:
				continue
			var below := b.below((v[i]-b.centre).normalized())
			for k in 3:
				patch[i*4+k] = int(below[k]*255.0)
			patch[i*4+3] = 128
			share[i] = Vector2(below[3],below[4])
		arrays[Mesh.ARRAY_TEX_UV2] = share
		arrays[Mesh.ARRAY_CUSTOM1] = patch
	for i in v.size():
		var p := v[i]
		var y := p.y-b.neck.y
		var mend := Vector3.ONE
		var above := -.06
		if y > -.12 and absf(p.z) < .16:
			var flat := Vector2(p.x-b.middle(p.y),p.z)
			var turn := flat.angle()/TAU
			var seam := _at(line,turn)
			above = y-seam-.003
			# The chin of the other one, hanging lower than the line.
			if y > 0.0 and int(b.kind[clampi(int((y-b.low)/(b.high-b.low)*b.steps),0,b.steps-1)*b.sides+int(fposmod(turn,1.0)*b.sides)%b.sides]) == 3:
				above = .06
			# Bare shoulders beside a halter or a collar are the body's, however low the line is.
			if y < .034 and absf(flat.angle()) > .8 and (absf(flat.y) > .050 or flat.x < 0.0):
				above = minf(above,(b.slim[int(fposmod(turn,1.0)*b.sides)%b.sides]+.020-flat.length())*2.0)
			var near := (1.0-smoothstep(0.0,.085,-above))*(1.0-smoothstep(.06,.13,flat.length()))
			if near > 0.0 and made[1][int(fposmod(turn,1.0)*line.size())%line.size()] == 0:
				var theirs := _through(rows,b.tone(turn,seam))
				mend = Vector3.ONE.lerp(_divide(theirs.lerp(a.tone(turn,seam),.7),theirs),near)
				if absf(above) < .030:
					n[i] = n[i].lerp(_normal(b,turn,y),1.0-smoothstep(.004,.030,absf(above))).normalized()
		var code := _code(mend,above)
		for k in 4:
			extra[i*4+k] = code[k]
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_CUSTOM0] = extra
	var hips: float = mesh.get_meta("joints").Hips.y
	for i in v.size(): # the legs may be those of somebody else (whole_legs.gd)
		colour[i].r = 1.0 if v[i].y < hips else 0.0
	arrays[Mesh.ARRAY_COLOR] = colour
	if lent:
		_plate(arrays,lods,b)
	return _built(arrays,lods,null,0)

## Nobody saw what lies under long hair, so nothing was made there: a smooth piece in the
## colours round about, just under the cloth at its edges.
static func _plate(arrays: Array, lods: Array, b: Table) -> void:
	var first: int = arrays[Mesh.ARRAY_VERTEX].size()
	var place := {}
	var faces := PackedInt32Array()
	for k in b.up-1:
		for side in b.around:
			var four := [k*b.around+side,k*b.around+(side+1)%b.around,(k+1)*b.around+side,(k+1)*b.around+(side+1)%b.around]
			if not four.all(func(cell: int) -> bool: return b.under[cell*Table.CELL+5] > 0):
				continue
			for cell: int in four:
				if place.has(cell):
					continue
				place[cell] = first+place.size()
				var turn := (cell%b.around+.5)/b.around*TAU
				var rise := ((cell/b.around+.5)/b.up-.5)*PI
				var way := Vector3(cos(rise)*cos(turn),sin(rise),cos(rise)*sin(turn))
				var from := cell*Table.CELL
				arrays[Mesh.ARRAY_VERTEX].append(b.centre+way*(b.trunk[cell]-.003))
				arrays[Mesh.ARRAY_NORMAL].append(b.facing(way))
				arrays[Mesh.ARRAY_TANGENT].append_array(PackedFloat32Array([0,1,0,1]))
				arrays[Mesh.ARRAY_COLOR].append(Color(0,0,0,64.0/255.0))
				arrays[Mesh.ARRAY_TEX_UV].append(Vector2.ZERO)
				arrays[Mesh.ARRAY_TEX_UV2].append(Vector2(b.under[from+3],b.under[from+4])/255.0)
				arrays[Mesh.ARRAY_CUSTOM0].append_array(PackedByteArray([128,128,128,0]))
				arrays[Mesh.ARRAY_CUSTOM1].append_array(PackedByteArray([b.under[from],b.under[from+1],b.under[from+2],255]))
				var all := float(b.under[from+10]+b.under[from+11]+b.under[from+12]+b.under[from+13])
				for q in 4:
					arrays[Mesh.ARRAY_BONES].append(b.under[from+6+q])
					arrays[Mesh.ARRAY_WEIGHTS].append(b.under[from+10+q]/all)
			var p: Array = four.map(func(cell: int) -> int: return place[cell])
			faces.append_array([p[0],p[1],p[2],p[1],p[3],p[2]])
	for level: Array in lods:
		level[1].append_array(faces)

## The same head with its hair pressed flat above the rim of a hat: nothing reaches further
## out than the hat is wide inside. centre and half are in the space of the mesh.
static func pressed(mesh: ArrayMesh, key: String, centre: Vector3, half: Vector3) -> ArrayMesh:
	key = "%s:%d"%[key,mesh.get_instance_id()]
	if _pairs.has(key):
		return _pairs[key]
	var lods := _levels(mesh)
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var off := v[i]-centre
		if off.y > -.004:
			var far := (off/half).length()
			if far > 1.0:
				off /= far
				# just at the rim it follows softly
				v[i] = v[i].lerp(centre+off,smoothstep(-.004,.006,v[i].y-centre.y))
	arrays[Mesh.ARRAY_VERTEX] = v
	var result := _built(arrays,lods,mesh.get_meta("face") if mesh.has_meta("face") else null,0)
	_keep(key,result)
	return result

## The joint of a head lies at the ears of one person and at the chin of another. How much
## higher the head has to sit than the joints say, so that the neck is as long as the
## necks of both: measured from the chin.
static func lift(head: ArrayMesh, clothes: ArrayMesh) -> float:
	if head == clothes or not head.has_meta("face") or not clothes.has_meta("face"):
		return 0.0
	var one: Dictionary = head.get_meta("joints")
	var two: Dictionary = clothes.get_meta("joints")
	var mine: float = head.get_meta("face").marks[0].y
	var theirs: float = clothes.get_meta("face").marks[0].y
	return clampf(((mine-one.Neck.y)+(theirs-two.Neck.y))*.5-(two.Head.y-two.Neck.y)-(mine-one.Head.y),-.03,.03)

## For each bone in the order of the mesh: from its place in the one body to the other.
static func _shifts(from: ArrayMesh, to: ArrayMesh) -> PackedVector3Array:
	var result := PackedVector3Array()
	var one: Dictionary = from.get_meta("joints")
	var two: Dictionary = to.get_meta("joints")
	for bone: String in from.get_meta("bones"):
		var way: Vector3 = (two[bone]-one[bone]) if one.has(bone) and two.has(bone) else Vector3.ZERO
		result.append(way+Vector3(0,lift(from,to),0) if bone.begins_with("Head") else way)
	return result

## All levels of detail: [[edge length, triangles], ...], the finest first with 0.
static func _levels(mesh: ArrayMesh) -> Array:
	var result := [[0.0,mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]]]
	var raw := RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	for level: Dictionary in raw.get("lods",[]):
		var bytes: PackedByteArray = level.index_data
		var index := PackedInt32Array()
		if mesh.surface_get_array_len(0) <= 65536:
			index.resize(bytes.size()/2)
			for i in index.size():
				index[i] = bytes.decode_u16(i*2)
		else:
			index = bytes.to_int32_array()
		result.append([level.edge_length,index])
	return result

## Only the triangles with a point that is needed, and only their points.
static func _compact(arrays: Array, lods: Array, needed: PackedByteArray) -> int:
	var place := PackedInt32Array()
	place.resize(needed.size())
	place.fill(-1)
	var order := PackedInt32Array()
	for level: Array in lods:
		var index: PackedInt32Array = level[1]
		var kept := PackedInt32Array()
		for t in range(0,index.size(),3):
			var x := index[t]
			var y := index[t+1]
			var z := index[t+2]
			if needed[x] or needed[y] or needed[z]:
				for i: int in [x,y,z]:
					if place[i] < 0:
						place[i] = order.size()
						order.append(i)
					kept.append(place[i])
		level[1] = kept
	for kind: int in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
		var old: Variant = arrays[kind]
		if old == null:
			continue
		var wide: int = old.size()/needed.size()
		var new: Variant = old.slice(0,0)
		new.resize(order.size()*wide)
		for i in order.size():
			for k in wide:
				new[i*wide+k] = old[order[i]*wide+k]
		arrays[kind] = new
	return order.size()

static func _built(arrays: Array, lods: Array, face: Variant, _count: int) -> ArrayMesh:
	arrays[Mesh.ARRAY_INDEX] = lods[0][1]
	var more := {}
	for level: Array in lods.slice(1):
		if not level[1].is_empty():
			more[level[0]] = level[1]
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],more,((Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) if arrays[Mesh.ARRAY_CUSTOM0] != null else 0)|((Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) if arrays[Mesh.ARRAY_CUSTOM1] != null else 0))
	if face != null:
		result.set_meta("face",face)
	return result
