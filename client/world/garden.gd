extends Node3D
## What grows in the raised beds of a home. One node per home, made by world/home.gd.
## The n-th bed of the layout holds beds[n]: three places, each {} or
## {"crop", "sown": unix seconds, "water": days with water, "last": the last such day}.
## Growing takes real days, also while the game is closed. Water makes it quicker;
## nothing ever wilts, and ripe things wait for whoever comes.
signal changed

const Furniture := preload("res://world/furniture.gd")
## days until ripe; price of the seed; Credits and experience for the harvest.
const CROPS := {
	"lavender":{"title":"Lavender","days":1.0,"price":6,"credits":16,"xp":4,"model":"","line":"Ripe in one day. The bees approve."},
	"strawberry":{"title":"Strawberries","days":2.0,"price":10,"credits":30,"xp":7,"model":"props/strawberry","line":"Two days, and never enough of them."},
	"tomato":{"title":"Tomatoes","days":3.0,"price":14,"credits":46,"xp":10,"model":"props/tomato","line":"Three days. Guests who cook love them."},
	"sunflower":{"title":"Sunflowers","days":4.0,"price":16,"credits":60,"xp":13,"model":"props/sunflower","line":"Four days, and taller than the bed is wide."},
	"pumpkin":{"title":"Pumpkin","days":6.0,"price":24,"credits":104,"xp":20,"model":"props/pumpkin","line":"Six days of patience, then a big one."}}
const PLACES := 3
const DAY := 86400.0
const WATER := .2                 ## share of a day that one watering saves

var room: Node3D
var beds: Array = []
## Set by tests; 0 is the real time.
var clock := 0.0
var _plants := {}                 ## "bed place" -> Node3D
var _tick := 0.0

static func sanitize(value: Variant) -> Array:
	var result := []
	if not value is Array:
		return result
	for bed: Variant in value.slice(0,24):
		var kept := [{},{},{}]
		if bed is Array:
			for i in mini(bed.size(),PLACES):
				var one: Variant = bed[i]
				if one is Dictionary and one.get("crop") is String and CROPS.has(one.crop) and typeof(one.get("sown")) in [TYPE_INT,TYPE_FLOAT] and is_finite(one.sown) and one.sown > 0:
					kept[i] = {"crop":one.crop,"sown":int(one.sown),"water":clampi(int(one.get("water",0)),0,60) if typeof(one.get("water",0)) in [TYPE_INT,TYPE_FLOAT] else 0,"last":one.last if one.get("last") is String and one.last.length() == 10 else ""}
		result.append(kept)
	return result

func now() -> float:
	return clock if clock > 0.0 else Time.get_unix_time_from_system()

func _today() -> String:
	return Time.get_date_string_from_unix_time(int(now()))

## The row numbers of all beds that stand here.
func rows() -> Array:
	var result := []
	var layout: Array = room.save_layout()
	for i in layout.size():
		if layout[i][0] == "raised_bed":
			result.append(i)
	return result

func at(bed: int, place: int) -> Dictionary:
	return beds[bed][place] if bed < beds.size() else {}

## 0 just sown, 1 ripe.
func grown(one: Dictionary) -> float:
	if one.is_empty():
		return 0.0
	# A clock that was set back does not harm: it simply has not grown yet.
	return clampf((maxf(now()-float(one.sown),0.0)/DAY+int(one.water)*WATER)/CROPS[one.crop].days,0.0,1.0)

func words(one: Dictionary) -> String:
	if one.is_empty():
		return "Free"
	var share := grown(one)
	if share >= 1.0:
		return "Ripe"
	var left: float = (1.0-share)*CROPS[one.crop].days*24.0
	return "%d %% grown, ripe in %s"%[int(share*100),"%d days"%ceili(left/24.0) if left > 30.0 else "%d hours"%maxi(ceili(left),1)]

## Crops that are ripe somewhere here, for party.gd.
func ripe() -> Array:
	var result := []
	for bed in mini(beds.size(),rows().size()):
		for one: Dictionary in beds[bed]:
			if one and grown(one) >= 1.0 and one.crop not in result:
				result.append(one.crop)
	return result

func sow(bed: int, place: int, crop: String, life: RefCounted) -> String:
	if not CROPS.has(crop) or place < 0 or place >= PLACES or bed < 0 or bed >= rows().size() or at(bed,place):
		return "There is something growing here"
	if life.paused:
		return "Solo Credits rest while you are online"
	if life.credits < CROPS[crop].price:
		return "You need %d more Credits"%(CROPS[crop].price-life.credits)
	life.credits -= CROPS[crop].price
	while beds.size() <= bed:
		beds.append([{},{},{}])
	beds[bed][place] = {"crop":crop,"sown":int(now()),"water":0,"last":""}
	life.count("sown")
	sync()
	changed.emit()
	return ""

## Once a day and bed: everything in it grows a little faster.
func water(bed: int) -> bool:
	var helped := false
	if bed < beds.size():
		for one: Dictionary in beds[bed]:
			if one and one.last != _today() and grown(one) < 1.0:
				one.last = _today()
				one.water = int(one.water)+1
				helped = true
	if helped:
		sync()
		changed.emit()
	return helped

func thirsty(bed: int) -> bool:
	return bed < beds.size() and beds[bed].any(func(one: Dictionary) -> bool: return not one.is_empty() and one.last != _today() and grown(one) < 1.0)

## Credits for it, or 0 when nothing is ripe.
func harvest(bed: int, place: int, life: RefCounted) -> int:
	var one := at(bed,place)
	if one.is_empty() or grown(one) < 1.0 or life.paused:
		return 0
	var data: Dictionary = CROPS[one.crop]
	beds[bed][place] = {}
	life.reward(data.credits,data.xp)
	life.count("crop_"+one.crop)
	life.count("harvests")
	sync()
	changed.emit()
	return data.credits

func clear(bed: int, place: int) -> void:
	if at(bed,place):
		beds[bed][place] = {}
		sync()
		changed.emit()

# ---- what one sees --------------------------------------------------------------

func _process(delta: float) -> void:
	_tick += delta
	if _tick > 20.0:
		_tick = 0.0
		sync()

func sync() -> void:
	var here := rows()
	var layout: Array = room._drag if room._drag else room.save_layout()
	var used := {}
	for bed in mini(here.size(),beds.size()):
		if here[bed] >= layout.size():
			continue
		var row: Array = layout[here[bed]]
		var soil: Array = Furniture.ITEMS.raised_bed.soil
		var stand: Transform3D = room._placed(row)
		var size: float = room._size(row)
		for place in PLACES:
			var one: Dictionary = beds[bed][place]
			if one.is_empty():
				continue
			var key := "%d %d"%[bed,place]
			used[key] = true
			var share := grown(one)
			var stage: String = one.crop+(" sprout" if share < .22 else " plant")
			if not _plants.has(key) or _plants[key].get_meta("stage") != stage:
				if _plants.has(key):
					_plants[key].free()
				_plants[key] = _sprout() if share < .22 else _plant(one.crop)
				_plants[key].set_meta("stage",stage)
				add_child(_plants[key])
			var big: float = lerpf(.55,1.0,smoothstep(0.0,.22,share)) if share < .22 else lerpf(.34,1.0,pow((share-.22)/.78,.8))
			var spot: Vector3 = soil[1+place]
			_plants[key].transform = stand*Transform3D(Basis(Vector3.UP,bed*1.7+place*2.1 if one.crop != "sunflower" else 0.0).scaled(Vector3.ONE*big*size),Vector3(spot.x,soil[0],spot.z)*size)
	for key: String in _plants.keys():
		if not used.has(key):
			_plants[key].free()
			_plants.erase(key)

func _plant(crop: String) -> Node3D:
	return Furniture._mesh_of(CROPS[crop].model) if CROPS[crop].model else _lavender()

## A round clump: grey-green leaves below, a violet spike on every stalk.
func _lavender() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for i in 46:
		var turn := i*2.39996
		var wide := sqrt((i+.5)/46.0)
		var out := Vector3(cos(turn),0,sin(turn))
		var foot := out*wide*.055
		var tip := out*wide*.19+Vector3.UP*(.40-wide*.11+dice.randf_range(-.03,.03))
		var up := (tip-foot).normalized()
		var side := up.cross(out if wide > .1 else Vector3.RIGHT).normalized()
		var back := side.cross(up)
		var leaf := Color("8ba07a").lerp(Color("5f7a58"),dice.randf())
		var bloom := Color("8b6cc4").lerp(Color("5f449c"),dice.randf())
		for turned: Vector3 in [side,back]: # the stalk, and narrow leaves around its lower half
			_blade(tool,foot,foot+up*tip.length()*.72,turned*.0035,leaf)
		for k in 4:
			var way := (side*cos(k*1.7+i)+back*sin(k*1.7+i)).normalized()
			_blade(tool,foot+up*.02*k,foot+up*(.13+.02*k)+way*.055,up.cross(way)*.007,leaf.darkened(.12*(k%2)))
		var from := foot.lerp(tip,.62)
		var length := (tip-from).length()
		for ring in 3: # three whorls of flowers, each a little smaller
			var low := from+up*length*ring*.31
			var high := low+up*length*.42
			var radius := .0145-.0034*ring
			for k in 5:
				var a := (side*cos(k*TAU/5.0)+back*sin(k*TAU/5.0))*radius
				var b := (side*cos((k+1)*TAU/5.0)+back*sin((k+1)*TAU/5.0))*radius
				var middle := low+up*length*.13
				for v: Array in [[low,.35],[middle+a,1.0],[middle+b,1.0],[middle+a,1.0],[high,1.35],[middle+b,1.0]]:
					tool.set_color((bloom*float(v[1])).clamp())
					tool.add_vertex(v[0])
	tool.generate_normals()
	return _leafy(tool)

func _blade(tool: SurfaceTool, foot: Vector3, tip: Vector3, wide: Vector3, color: Color) -> void:
	for v: Vector3 in [foot+wide,tip,foot-wide]:
		tool.set_color(color.darkened(.35) if v != tip else color)
		tool.add_vertex(v)

func _leafy(tool: SurfaceTool) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = .8
	tool.set_material(paint)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	return node

## Two small leaves on a stem, five times.
func _sprout() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var foot := Vector3(cos(i*2.4)*.03*i,0,sin(i*2.4)*.022*i)
		for side: float in [-1.0,1.0]:
			var out: Vector3 = Vector3(cos(i*1.3),0,sin(i*1.3))*side
			var wide: Vector3 = out.cross(Vector3.UP)*.012
			var a := foot+Vector3.UP*.035
			var b: Vector3 = a+out*.022+Vector3.UP*.012
			var c: Vector3 = a+out*.045+Vector3.UP*.008
			for v: Vector3 in [a,b+wide,c,a,c,b-wide,a,c,b+wide,a,b-wide,c]:
				tool.add_vertex(v)
			for v: Vector3 in [foot+wide*.12,foot-wide*.12,a,foot-wide*.12,foot+wide*.12,a]:
				tool.add_vertex(v)
	tool.generate_normals()
	var green := StandardMaterial3D.new()
	green.albedo_color = Color("7fb04a")
	green.roughness = .7
	tool.set_material(green)
	var node := MeshInstance3D.new()
	node.mesh = tool.commit()
	return node
