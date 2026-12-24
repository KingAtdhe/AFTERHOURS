extends Node3D
## A furnished home: shell, view, furniture placement and seats.
##
## A layout is a list of [id, x, z, turn] or [id, x, z, turn, more]. X and Z are
## half-metre cells in steps of a tenth (5 cm), turn is quarter turns. Wall pieces
## use the turn of the wall they hang on (1 left, 2 entrance, 3 right) and slide
## along it. `more` holds only what differs from usual:
##   a  degrees on top of the quarter turn (5 to 85)     s  size in percent
##   h  a wall piece higher or lower, in cm              l  shelf a small thing stands on
##   f w m  colour of fabric, wood, metal (paint.gd)     k  cloth of the fabric
##   photo  file of one of the player's own pictures in the frame
## Builds up to 0.4 stored six [x, z, turn] rows in catalogue order; load_layout
## still accepts them.

signal edited                       ## selection, layout or inventory changed
signal refused(reason: String)      ## a placement was turned down
signal seat_tapped(piece: int, seat: int)
signal piece_tapped(piece: int)     ## anything else: a lamp, a screen, a record player...

const Furniture := preload("res://world/furniture.gd")
const City := preload("res://world/city.gd")
const Paint := preload("res://world/paint.gd")
const Style := preload("res://world/style.gd")
const Garden := preload("res://world/garden.gd")
const SAFE_AREA = Rect2(-5.9,-4.9,11.8,13.3)
const SPAWN = Rect2(-.8,3.2,1.6,1.6)
const KITCHEN = Rect2(-6,-1.2,1.05,5.4)
const SOFA_ASSET = Furniture.SOFA_ASSET
const DEFAULT = [["sofa_cloud",-2,-5,0],["table_coffee",-2,-1,0],["bed_platform",8,-4,0],["plant_paradise",-9,-6,0],["lamp_reading",-6,-4,0],["console_record",11,5,3]]
## Fixed decoration of the old apartment that is now ordinary furniture.
const EXTRAS = [["rug_loom",-2,-2,0],["art_cafe",12,-7,3],["art_luma",12,-4,3],["art_club",12,-1,3],["books_stack",-2,-1,0]]
const HOMES := {
	"atelier": {"title":"Atelier 06","x":[-6.0,6.0],"z":[-5.0,8.5],"height":4.0,"safe":SAFE_AREA,"kitchen":KITCHEN,"kitchen_z":1.5,"walls":[1,2,3],"wall":"wall_sand","floor":"floor_oak"},
	"beach": {"title":"Tide House","x":[-7.0,7.0],"z":[-5.0,7.0],"height":3.5,"safe":Rect2(-6.9,-4.9,13.8,11.8),"kitchen":Rect2(-7,-1.7,1.05,5.4),"kitchen_z":1.0,"walls":[1,2],"wall":"wall_chalk","floor":"floor_stone"},
	"lodge": {"title":"Pine Lodge","x":[-6.5,6.5],"z":[-5.0,7.5],"height":3.7,"safe":Rect2(-6.4,-4.9,12.8,12.3),"kitchen":Rect2(-6.5,-1.2,1.05,5.4),"kitchen_z":1.5,"walls":[1,2,3],"wall":"wall_log","floor":"floor_walnut","ceiling":"wall_log","beams":["6b4a30",5,.26],"view":"_mountains"},
	"foundry": {"title":"Foundry Loft","x":[-8.0,8.0],"z":[-6.0,9.0],"height":5.0,"safe":Rect2(-7.9,-5.9,15.8,14.8),"kitchen":Rect2(-8,-.7,1.05,5.4),"kitchen_z":2.0,"walls":[1,2,3],"wall":"wall_brick","floor":"floor_concrete","beams":["2c2d33",6,.34],"view":"_canal"},
	# yard: the garden begins at z[0] and ends here; safe covers both. fixed: walls in between.
	"garden": {"title":"Orchard House","x":[-6.0,6.0],"z":[-3.0,7.5],"height":3.2,"safe":Rect2(-5.9,-11.9,11.8,19.3),"kitchen":Rect2(-6,-.7,1.05,5.4),"kitchen_z":2.0,"walls":[1,2,3],"wall":"wall_chalk","floor":"floor_terracotta","beams":["7a5434",5,.2],"view":"_orchard",
		"yard":-12.0,"door":1.55,"with":[["raised_bed",-7,-11,0],["raised_bed",-7,-15,0]],"fixed":[Rect2(-6,-3.25,4.45,.5),Rect2(1.55,-3.25,4.45,.5),Rect2(-1.1,-3.9,2.2,1.8)]}}
const MAX_PIECES := 140
const MAX_PLANS := 5
const STEP := .1                    ## finest place, in half-metre cells
const REACH := 3.6                  ## how far, in cells, a dropped piece looks for room
const TALL := 1.05                  ## furniture above this hides a picture behind it
const IVORY := "f9e1c4"
const DARK := "2a2831"

var home_id := "atelier"
var life: RefCounted                ## profile.life; null gives the starter set
var elsewhere := {}                 ## id -> pieces standing in other homes
var wall_finish := ""
var floor_finish := ""
var style := {}                     ## see world/style.gd
var plans: Array = []               ## saved layouts of this home: {"name", "items", "wall", "floor", "style"}
var grid := true                    ## pieces snap to quarter metres and quarter turns
var tune := "home"                 ## the record that is on; "" is silence
var switched := {}                 ## place of a piece -> state, see Furniture.show_state
var hour := 17.5
var cycling := true
var low := false
var editing := false
var _spec: Dictionary
var _layout: Array = []
var _pieces: Array[Node3D] = []
var _index := -1
var _undo: Array = []
var _drag: Array = []
var _drag_offset := Vector3.ZERO
var _view := 0
var _zoom := 1.0
var _pan := Vector3.ZERO
var _tick := 0.0
var _evening := 17.5
var _press := Vector2.INF
var _press_time := 0
var last_tap := Vector2.ZERO
## Something in front of the furniture that takes the tap: func(point) -> bool.
var guard := Callable()
var _camera := Camera3D.new()
var garden := Garden.new()          ## what grows in the raised beds
var _marker := MeshInstance3D.new()
var _contacts := MultiMeshInstance3D.new()
var _sides := {}                    ## wall turn -> Node3D (0 is the glass front)
var _ceiling := Node3D.new()
var _outside := Node3D.new()        ## the view; not drawn while decorating
var _solid := StaticBody3D.new()
var _batches := {}
var _wall_of := {}                  ## side -> MeshInstance3D
var _shown := {}                    ## what of the style is built, part -> how
var _parts := {}                    ## part of the style -> the node that shows it
var _lid: MeshInstance3D
var _door: MeshInstance3D
var _kitchen: MeshInstance3D
var _floors: Array[MeshInstance3D] = []
var _env := Environment.new()
var _studio: Environment
var _sky := ShaderMaterial.new()
var _sea: ShaderMaterial
var _towers: ShaderMaterial
var _sun := DirectionalLight3D.new()
var _downlights: Array[OmniLight3D] = []
var _shade: PlaneMesh

# ---- set-up and saving ------------------------------------------------------

## Call before add_child. Reads the home the player lives in.
func open(profile: RefCounted) -> void:
	life = profile.life
	low = profile.low
	var saved: Dictionary = profile.homes
	var wanted: Variant = saved.get("now","atelier")
	home_id = wanted if wanted is String and HOMES.has(wanted) and Furniture.stock(life,"home_"+wanted) > 0 else "atelier"
	elsewhere = {}
	for other: String in HOMES:
		if other != home_id and saved.get(other) is Dictionary and saved[other].get("items") is Array:
			for row: Variant in saved[other].items:
				if row is Array and row.size() in [4,5] and row[0] is String:
					elsewhere[row[0]] = int(elsewhere.get(row[0],0))+1
	var mine: Variant = saved.get(home_id)
	if mine is Dictionary:
		restore_layout(mine.get("items",[]))
		if _owns_finish(mine.get("wall"),"wall"):
			wall_finish = mine.wall
		if _owns_finish(mine.get("floor"),"floor"):
			floor_finish = mine.floor
		style = Style.sanitize(mine.get("style"),func(id: String) -> bool: return Furniture.stock(life,id) > 0,Furniture.ITEMS)
		plans = []
		if mine.get("plans") is Array:
			for plan: Variant in mine.plans.slice(0,MAX_PLANS):
				if plan is Dictionary and plan.get("items") is Array and plan.get("name") is String:
					plans.append(plan)
		garden.beds = Garden.sanitize(mine.get("beds"))
		book = []
		if mine.get("book") is Array:
			for line: Variant in mine.book.slice(0,40):
				if line is Dictionary and line.get("who") is String and line.get("words") is String and line.get("day") is String:
					book.append({"who":line.who.left(24),"words":line.words.left(160),"day":line.day.left(10),"score":clampi(int(line.get("score",0)),0,100) if typeof(line.get("score")) in [TYPE_INT,TYPE_FLOAT] and is_finite(line.score) else 0})
		_restore_states(mine)
	elif home_id == "atelier" and (profile.layout.is_empty() or not load_layout(profile.layout)):
		restore_layout(starter_layout())
	elif home_id != "atelier":
		_layout = []
		_spec = HOMES[home_id]
		if _spec.has("with") and life: # what comes with the house, once
			for row: Array in _spec.with:
				life.stats["have_"+row[0]] = int(life.stats.get("have_"+row[0],0))+1
			restore_layout(_spec.with.duplicate(true))
			wall_finish = _spec.wall
			floor_finish = _spec.floor
			store(profile)

func store(profile: RefCounted) -> void:
	profile.homes[home_id] = {"items":save_layout(),"wall":wall_finish if _owns_finish(wall_finish,"wall") else _spec.wall,"floor":floor_finish if _owns_finish(floor_finish,"floor") else _spec.floor,"tune":tune,"switched":_states()}
	var kept := Style.sanitize(style,func(id: String) -> bool: return Furniture.stock(life,id) > 0,Furniture.ITEMS)
	if kept:
		profile.homes[home_id].style = kept
	if plans:
		profile.homes[home_id].plans = plans
	if book:
		profile.homes[home_id].book = book
	if garden.beds.any(func(bed: Array) -> bool: return bed.any(func(one: Dictionary) -> bool: return not one.is_empty())):
		profile.homes[home_id].beds = garden.beds.duplicate(true)
	profile.homes["now"] = home_id

# Lamps, screens and fires keep their state as long as the piece stays where it is.
func _place_of(row: Array) -> String:
	return "%s %s %s"%[row[0],row[1],row[2]]

func _states() -> Dictionary:
	var result := {}
	for row: Array in _layout:
		if int(switched.get(_place_of(row),0)) > 0:
			result[_place_of(row)] = int(switched[_place_of(row)])
	return result

func _restore_states(saved: Dictionary) -> void:
	if saved.get("tune") is String and Furniture.TUNES.any(func(entry: Array) -> bool: return entry[0] == saved.tune):
		tune = saved.tune
	switched = {}
	if saved.get("switched") is Dictionary:
		for row: Array in _layout:
			var state: Variant = saved.switched.get(_place_of(row))
			if state is float or state is int:
				switched[_place_of(row)] = clampi(int(state),0,Furniture.states(Furniture.use_of(row[0]))-1)

func use_at(index: int) -> String:
	return Furniture.use_of(_layout[index][0])

## The next state of a lamp, screen, fire or record player. Returns the words for the player.
func use_piece(index: int) -> String:
	var id: String = _layout[index][0]
	var use := Furniture.use_of(id)
	if use == "":
		return ""
	var message := ""
	if use == "tune":
		var at := 0
		for i in Furniture.TUNES.size():
			if Furniture.TUNES[i][0] == tune:
				at = (i+1)%Furniture.TUNES.size()
		tune = Furniture.TUNES[at][0]
		message = "Now playing: "+Furniture.TUNES[at][1] if tune else "Music off"
	elif use in ["pet","act"]:
		message = (Furniture.ITEMS[id].words as Array).pick_random()
	elif use == "piano":
		message = "You play a few bars"
	else:
		var place := _place_of(_layout[index])
		var state := (int(switched.get(place,0))+1)%Furniture.states(use)
		switched[place] = state
		Furniture.show_state(_pieces[index],use,state)
		match use:
			"screen": message = Furniture.CHANNELS[state]
			"water": message = "Warm water in the bath" if state == 1 else "The bath is empty again"
			"fire": message = "The fire is out" if state == 1 else "The fire is burning"
			_: message = "Light off" if state == 1 else "Light on"
	return message

func _owns_finish(id: Variant, kind: String) -> bool:
	return id is String and Furniture.item(id).get("kind","") == kind and Furniture.stock(life,id) > 0

static func starter_layout() -> Array:
	return DEFAULT.duplicate(true)+EXTRAS.duplicate(true)

func _init() -> void:
	_layout = starter_layout()

func _ready() -> void:
	_spec = HOMES[home_id]
	if wall_finish.is_empty():
		wall_finish = _spec.wall
	if floor_finish.is_empty():
		floor_finish = _spec.floor
	_shade = _soft_shadow()
	add_child(_solid)
	for side in 4:
		_sides[side] = Node3D.new()
		add_child(_sides[side])
	add_child(_ceiling)
	add_child(_outside)
	_lighting()
	_envelope()
	_flush()
	_fixtures()
	if _spec.has("yard"):
		_garden()
	apply_style()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mark := ShaderMaterial.new()
	mark.shader = preload("res://world/outline.gdshader")
	mark.render_priority = 5
	quad.material = mark
	_marker.mesh = quad
	_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marker.hide()
	add_child(_marker)
	add_child(_contacts)
	garden.room = self
	add_child(garden)
	add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_studio = _env.duplicate()
	_studio.background_mode = Environment.BG_COLOR
	_studio.background_color = Color("10131d")
	_camera.environment = _studio
	_camera.current = false
	_aim()
	_sync()
	set_hour(hour)

func _process(delta: float) -> void:
	for tiles in get_tree().get_nodes_in_group("dance_floor"):
		((tiles as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("beat",preload("res://actor/emotes.gd").beat)
	if not cycling or editing:
		return
	_tick += delta
	if _tick >= .25:
		set_hour(hour+_tick*24.0/City.DAY_SECONDS)
		_tick = 0.0

## Same clock and sun path as Downtown. The windows face the sunset.
func set_hour(value: float) -> void:
	hour = fposmod(value,24.0)
	if not is_node_ready() and _spec.is_empty():
		return
	var angle := (hour-12.0)*TAU/24.0
	var altitude := cos(angle)
	var daylight := smoothstep(.16,.62,altitude)
	var night := 1.0-smoothstep(-.32,.08,altitude)
	var mood: Dictionary = Style.LIGHTS.get(style.get("light",""),{})
	var level: float = style.get("level",100)*.01
	var direction := Vector3(-.2*altitude,.98*altitude,-sin(angle)).normalized()
	for shader: ShaderMaterial in [_sky,_sea]:
		if shader:
			shader.set_shader_parameter("daylight",daylight)
			shader.set_shader_parameter("night",night)
			shader.set_shader_parameter("solar",direction)
	if _peaks:
		_peaks.set_shader_parameter("light",Color("e9b49c").lerp(Color("ffffff"),daylight).lerp(Color("39487a"),night))
		_peaks.set_shader_parameter("haze",Color("d8988c").lerp(Color("bcd3e6"),daylight).lerp(Color("1c2446"),night))
		_peaks.set_shader_parameter("solar",direction)
		_peaks.set_shader_parameter("night",night)
	if _towers:
		_towers.set_shader_parameter("light",Color("d99a80").lerp(Color("e8ecf0"),daylight).lerp(Color("232a48"),night))
		_towers.set_shader_parameter("haze",Color("d98c86").lerp(Color("b9d2e4"),daylight).lerp(Color("1c2140"),night))
		_towers.set_shader_parameter("night",clampf(night+.55*(1.0-daylight)*(1.0-night),0.0,1.0))
	for env: Environment in [_env,_studio]:
		env.ambient_light_color = Color("ffe6da").lerp(Color("f3f4ff"),daylight).lerp(Color("b9b4d8"),night)
		env.ambient_light_energy = .54+.15*daylight-.20*night+(.02 if env == _studio else 0.0)
		if mood.has("air"):
			env.ambient_light_color = env.ambient_light_color.lerp(Color(mood.air),.65)
			env.ambient_light_energy = maxf(env.ambient_light_energy*mood.sky,.26)
		env.ambient_light_energy *= .55+.45*level
	# Light reaches the room through the glass front only; keep it slanting in.
	_sun.light_color = Color("ffcba4").lerp(Color("fff3e4"),daylight).lerp(Color("8fa6ff"),night)
	_sun.light_energy = (.74+.02*daylight)*(1.0-night)+.22*night
	_sun.light_energy *= mood.get("sun",1.0)
	if editing:
		_sun.light_energy *= .55
	_sun.rotation_degrees = Vector3(-24-22*daylight-14*night,180+24*cos(angle)*signf(sin(angle)+.001),0)
	var spots: Array = mood.get("spots",[])
	for i in _downlights.size():
		_downlights[i].light_energy = maxf((.30-.18*daylight+.55*night)*mood.get("lamps",1.0),mood.get("least",0.0))*level
		_downlights[i].light_color = Color(Style.TONES[style.tone][1]) if style.get("tone","") else Color(spots[i%spots.size()]) if spots else Color(mood.get("own","ffe0c0"))
		if spots:
			_downlights[i].light_energy = 1.0*level
	for piece in _pieces:
		var bulb := piece.find_child("Bulb",true,false) as OmniLight3D
		if bulb:
			bulb.light_energy = (.75-.45*daylight+.55*night)*(.45 if bulb.omni_range < 3.0 else 1.0)

# ---- rules ------------------------------------------------------------------

func save_layout() -> Array:
	return _layout.duplicate(true)

## Strict: the whole layout is accepted or nothing changes.
func load_layout(data: Variant) -> bool:
	if not data is Array or data.size() > MAX_PIECES:
		return false
	var rows := []
	if data.size() == Furniture.LEGACY.size() and data.all(func(row: Variant) -> bool: return row is Array and row.size() == 3):
		for i in data.size():
			rows.append(_clean([Furniture.LEGACY[i]]+data[i]))
		if rows.has(null) or _problem(rows) != "":
			return false
		for extra: Array in EXTRAS:
			var row := extra.duplicate()
			if row[0] == "books_stack":
				row[1] = rows[1][1]
				row[2] = rows[1][2]
			if _problem(rows+[row]) == "":
				rows.append(row)
	else:
		for row: Variant in data:
			rows.append(_clean(row))
		if rows.has(null) or _problem(rows) != "":
			return false
	_layout = rows
	_index = -1 if rows.is_empty() else clampi(_index,0,rows.size()-1) if editing else -1
	_sync()
	return true

## Forgiving: pieces that no longer fit go back to the tray. Returns how many.
func restore_layout(data: Variant) -> int:
	var kept := []
	var dropped := 0
	if data is Array:
		for small in [false,true]:
			for value: Variant in data.slice(0,MAX_PIECES):
				var row: Variant = _clean(value)
				if row == null:
					dropped += 0 if small else 1
				elif (Furniture.ITEMS[row[0]].kind == "small") == small:
					if _fits(kept,row):
						kept.append(row)
					else:
						dropped += 1
	_layout = kept
	_sync()
	return dropped

## One more piece in a layout that is already allowed.
func _fits(rows: Array, row: Array) -> bool:
	if rows.size() >= MAX_PIECES or rows.count(row) > 0:
		return false
	var copies := 1
	for other: Array in rows:
		copies += int(other[0] == row[0])
	if copies > Furniture.stock(life,row[0])-int(elsewhere.get(row[0],0)):
		return false
	var all := rows+[row]
	return _misfit(all,rows.size(),all.map(_ground)) == "" and (Furniture.ITEMS[row[0]].kind == "wallart" or _clears_wall(rows,row))

## Tall furniture may not be pushed in front of a picture.
func _clears_wall(rows: Array, row: Array) -> bool:
	if _loose(Furniture.ITEMS[row[0]].kind) or Furniture.ITEMS[row[0]].height*_size(row) <= TALL:
		return true
	var all := rows+[row]
	for i in rows.size():
		if Furniture.ITEMS[rows[i][0]].kind == "wallart" and _wall_problem(all,i,0) == "Tall furniture is in the way":
			return false
	return true

func _clean(value: Variant) -> Variant:
	if not value is Array or value.size() not in [4,5] or not value[0] is String or not Furniture.item(value[0]).has("stack"):
		return null
	for number: Variant in value.slice(1,4):
		if typeof(number) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(number) or absf(number) > 40:
			return null
	if value[3] < 0 or value[3] > 3 or int(value[3]) != value[3]:
		return null
	var row := [value[0],_cell(value[1]),_cell(value[2]),int(value[3])]
	var more := clean_more(value[0],value[4]) if value.size() == 5 else {}
	if more:
		row.append(more)
	return _hang(row) if Furniture.ITEMS[row[0]].kind == "wallart" else row

## A place in the fine grid; whole cells stay whole numbers.
static func _cell(value: float) -> Variant:
	var fine := snappedf(value,STEP)
	return roundi(fine) if absf(fine-roundf(fine)) < .01 else fine

## What a row may say besides its place; anything else is left out.
static func clean_more(id: String, value: Variant) -> Dictionary:
	var result := {}
	if not value is Dictionary:
		return result
	var entry := Furniture.item(id)
	var whole := func(key: String, low: int, high: int, usual: int) -> void:
		var number: Variant = value.get(key)
		if typeof(number) in [TYPE_FLOAT,TYPE_INT] and is_finite(number) and clampi(int(number),low,high) != usual:
			result[key] = clampi(int(number),low,high)
	if entry.kind == "wallart":
		whole.call("h",-90,130,0)
	else:
		whole.call("a",0,89,0)
	var sizes := Furniture.sizes(id)
	whole.call("s",sizes.x,sizes.y,100)
	if entry.kind == "small":
		whole.call("l",0,7,0)
	var parts := Paint.parts(id)
	for part: String in ["f","w","m"]:
		if part in parts and value.get(part) is String and Paint.colours(part).has(value[part]):
			result[part] = value[part]
	if "f" in parts and value.get("k") is String and Paint.CLOTHS.has(value.k):
		result.k = value.k
	if entry.has("picture") and value.get("photo") is String and own_photo(value.photo):
		result.photo = value.photo
	return result

static func own_photo(file: String) -> bool:
	return file.begins_with("Afterhours-") and file.ends_with(".png") and file.get_file() == file and file.length() < 60

static func more(row: Array) -> Dictionary:
	return row[4] if row.size() > 4 else {}

## The row with one more thing said about it; `usual` takes the entry out again.
static func _with(row: Array, key: String, value: Variant, usual: Variant) -> Array:
	var said := more(row).duplicate()
	if value == usual:
		said.erase(key)
	else:
		said[key] = value
	var result := row.slice(0,4)
	if said:
		result.append(said)
	return result

static func _size(row: Array) -> float:
	return more(row).get("s",100)*.01

static func _angle(row: Array) -> float:
	return row[3]*PI*.5+deg_to_rad(more(row).get("a",0))

## Put a wall piece onto its wall.
func _hang(row: Array) -> Variant:
	var spec: Dictionary = HOMES[home_id]
	if row[3] not in spec.walls:
		return null
	match row[3]:
		1: row[1] = roundi(spec.x[0]*2)
		3: row[1] = roundi(spec.x[1]*2)
		2: row[2] = roundi(spec.z[1]*2)
	return row

static func _spot(row: Array) -> Vector2:
	return Vector2(row[1],row[2])*.5

static func _turned(offset: Vector2, angle: float) -> Vector2:
	return offset.rotated(-angle)

## The ground a piece takes: [middle, half its size, angle, reach from the middle].
static func _ground(row: Array) -> Array:
	var half: Vector2 = Furniture.ITEMS[row[0]].footprint*_size(row)*.5
	return [_spot(row),half,_angle(row),half.length()]

static func _plot(rect: Rect2) -> Array:
	return [rect.get_center(),rect.size*.5,0.0,rect.size.length()*.5]

## Do two pieces of ground overlap? Touching does not count.
static func _meet(a: Array, b: Array) -> bool:
	var gap: Vector2 = b[0]-a[0]
	if gap.length() >= a[3]+b[3]:
		return false
	for angle: float in ([a[2],b[2]] if a[2] != b[2] else [a[2]]):
		for axis: Vector2 in [Vector2.RIGHT.rotated(-angle),Vector2.DOWN.rotated(-angle)]:
			if absf(gap.dot(axis)) > _along(a,axis)+_along(b,axis)-.002:
				return false
	return true

static func _along(plot: Array, axis: Vector2) -> float:
	return plot[1].x*absf(Vector2.RIGHT.rotated(-plot[2]).dot(axis))+plot[1].y*absf(Vector2.DOWN.rotated(-plot[2]).dot(axis))

## Ground that belongs to the building: the kitchen, and the walls of a garden house.
static func _built(home: String) -> Array:
	var result := [_plot(HOMES[home].kitchen)]
	for fixed: Rect2 in HOMES[home].get("fixed",[]):
		if fixed.size.y < 1.0:
			result.append(_plot(fixed))
	return result

static func _inside(rect: Rect2, plot: Array) -> bool:
	var half := Vector2(_along(plot,Vector2.RIGHT),_along(plot,Vector2.DOWN))
	return rect.grow(.002).encloses(Rect2(plot[0]-half,half*2.0))

func _feet(row: Array, seat: int) -> Array:
	var spot: Array = Furniture.ITEMS[row[0]].seats[seat]
	var ahead := Vector2(0,.568).rotated(-deg_to_rad(spot[3])) if spot.size() > 3 else Vector2(0,.568)
	var at := _spot(row)+_turned(Vector2(spot[0],spot[2])*_size(row)+ahead,_angle(row))
	return [at,Vector2(.23,.23),_angle(row),.325]

static func _loose(kind: String) -> bool:
	return kind in ["rug","wallart","small"]

## Flat places of a piece where small things can stand: [height, width, depth, middle].
static func _boards(id: String) -> Array:
	var entry: Dictionary = Furniture.ITEMS[id]
	if entry.has("boards"):
		return entry.boards
	return [[entry.top[0],entry.top[1],entry.top[2],0.0]] if entry.has("top") else []

## The row in the layout a small thing stands on, or -1 for the floor.
func _table_under(rows: Array, row: Array) -> int:
	var mine := _ground(row)
	var level: int = more(row).get("l",0)
	for i in rows.size():
		if rows[i] == row or Furniture.ITEMS[rows[i][0]].kind == "small":
			continue
		var boards := _boards(rows[i][0])
		if level < boards.size() and _on_board(rows[i],boards[level],mine):
			return i
	return -1

func _on_board(row: Array, board: Array, mine: Array) -> bool:
	var size := _size(row)
	var angle := _angle(row)
	var at := _board_middle(row,board)
	var off: Vector2 = (mine[0]-at).rotated(angle)
	var turned := [Vector2.ZERO,mine[1],mine[2]-angle]
	var half := Vector2(_along(turned,Vector2.RIGHT),_along(turned,Vector2.DOWN))
	# A pot may stand up to the very edge, and a little over it.
	return absf(off.x)+half.x <= board[1]*size*.5+maxf(.03,half.x*.5) and absf(off.y)+half.y <= board[2]*size*.5+maxf(.03,half.y*.5)

func _board_middle(row: Array, board: Array) -> Vector2:
	var out: Vector2 = _turned(Vector2(board[4] if board.size() > 4 else 0.0,board[3])*_size(row),_angle(row))
	if Furniture.ITEMS[row[0]].kind == "wallart":
		return Vector2(_placed_wall(row).x,_placed_wall(row).z)+out
	return _spot(row)+out

## Why a layout is not allowed, or an empty string.
func _problem(rows: Array) -> String:
	var counts := {}
	if rows.size() > MAX_PIECES:
		return "This home is full"
	for row: Array in rows:
		counts[row[0]] = int(counts.get(row[0],0))+1
		if counts[row[0]] > Furniture.stock(life,row[0])-int(elsewhere.get(row[0],0)):
			return "You do not own another one"
	var plots := rows.map(_ground)
	for i in rows.size():
		var problem := _misfit(rows,i,plots,i)
		if problem:
			return problem
	return ""

## Why piece i cannot stand where it is, looking at the first `count` others (all: -1).
func _misfit(rows: Array, i: int, plots: Array, count := -1) -> String:
	var spec: Dictionary = HOMES[home_id]
	var row: Array = rows[i]
	var entry: Dictionary = Furniture.ITEMS[row[0]]
	if entry.kind == "wallart":
		return _wall_problem(rows,i,rows.size() if count < 0 else count)
	var plot: Array = plots[i]
	if entry.kind == "small":
		var under := _table_under(rows,row)
		if under < 0 and more(row).get("l",0) > 0:
			return "The shelf it stood on is gone"
		for j in rows.size() if count < 0 else count:
			if j != i and Furniture.ITEMS[rows[j][0]].kind == "small" and more(rows[j]).get("l",0) == more(row).get("l",0) and _meet(plots[j],plot) and _table_under(rows,rows[j]) == under:
				return "That spot is taken"
		if under >= 0:
			return ""
	if not _inside(spec.safe,plot):
		return "That is outside the room"
	if entry.kind == "rug":
		for fixed: Rect2 in spec.get("fixed",[]):
			if fixed.size.y < 1.0 and _meet(plot,_plot(fixed)):
				return "The garden wall is in the way"
		return "The kitchen is in the way" if _meet(plot,_plot(spec.kitchen)) else ""
	for fixed: Rect2 in spec.get("fixed",[]):
		if _meet(plot,_plot(fixed)):
			return "Keep the garden door free" if fixed.size.y > 1.0 else "The garden wall is in the way"
	if entry.kind != "small" and _meet(plot,_plot(SPAWN)):
		return "Keep the entrance free"
	if _meet(plot,_plot(spec.kitchen)):
		return "The kitchen is in the way"
	# Small things on the floor are checked against every piece that stands there.
	for j in rows.size() if count < 0 or entry.kind == "small" else count:
		if j != i and not _loose(Furniture.ITEMS[rows[j][0]].kind) and _meet(plots[j],plot):
			return "Another piece stands there"
	return ""

func _span(row: Array) -> Vector2:
	var along: float = (row[1] if row[3] == 2 else row[2])*.5
	var half: float = Furniture.ITEMS[row[0]].footprint.x*_size(row)*.5
	return Vector2(along-half,along+half)

## Lower and upper edge of a wall piece.
func _rise(row: Array) -> Vector2:
	var entry: Dictionary = Furniture.ITEMS[row[0]]
	var middle: float = entry.mount+more(row).get("h",0)*.01
	return Vector2(middle-entry.height*_size(row)*.5,middle+entry.height*_size(row)*.5)

func _wall_problem(rows: Array, i: int, count: int) -> String:
	var spec: Dictionary = HOMES[home_id]
	var row: Array = rows[i]
	var span := _span(row)
	var rise := _rise(row)
	var ends: Array = spec.x if row[3] == 2 else spec.z
	if span.x < ends[0]+.1 or span.y > ends[1]-.1:
		return "The wall ends here"
	if rise.x < .1 or rise.y > spec.height-.05:
		return "Too high or too low for this wall"
	if row[3] == 2 and span.x < .72 and span.y > -.72 and rise.x < 2.35:
		return "The door is in the way"
	if row[3] == 1 and span.x < spec.kitchen_z+2.72 and span.y > spec.kitchen_z-2.72:
		return "The kitchen is in the way"
	for j in rows.size():
		var other: Dictionary = Furniture.ITEMS[rows[j][0]]
		if other.kind == "wallart":
			if j < count and j != i and rows[j][3] == row[3]:
				var there := _rise(rows[j])
				if _span(rows[j]).x < span.y and _span(rows[j]).y > span.x and there.x < rise.y and there.y > rise.x:
					return "Another picture hangs there"
		elif not _loose(other.kind) and other.height*_size(rows[j]) > maxf(TALL,rise.x):
			var strip: Rect2
			match row[3]:
				1: strip = Rect2(spec.x[0],span.x,.45,span.y-span.x)
				3: strip = Rect2(spec.x[1]-.45,span.x,.45,span.y-span.x)
				_: strip = Rect2(span.x,spec.z[1]-.45,span.y-span.x,.45)
			if _meet(_ground(rows[j]),_plot(strip)):
				return "Tall furniture is in the way"
	return ""

## Can the player still walk from the arrival point to the door?
func _door_open(rows: Array) -> bool:
	var spec: Dictionary = HOMES[home_id]
	var area: Rect2 = (spec.safe as Rect2).grow(-.2)
	var wide := int(area.size.x*4)+1
	var deep := int(area.size.y*4)+1
	var shut := PackedByteArray()
	shut.resize(wide*deep)
	var blocked := _built(home_id)
	for row: Array in rows:
		if not _loose(Furniture.ITEMS[row[0]].kind):
			blocked.append(_ground(row))
	for plot: Array in blocked:
		var half: Vector2 = plot[1]+Vector2(.3,.3)
		var reach: float = half.length()
		var from: Vector2 = ((plot[0]-area.position-Vector2.ONE*reach)*4).floor()
		var to: Vector2 = ((plot[0]-area.position+Vector2.ONE*reach)*4).ceil()
		for x in range(maxi(int(from.x),0),mini(int(to.x)+1,wide)):
			for y in range(maxi(int(from.y),0),mini(int(to.y)+1,deep)):
				var off: Vector2 = (area.position+Vector2(x,y)*.25-plot[0]).rotated(plot[2])
				if absf(off.x) < half.x and absf(off.y) < half.y:
					shut[y*wide+x] = 1
	var cell := func(at: Vector2) -> Vector2i: return Vector2i(((at-area.position)*4).round())
	var goal: Vector2i = cell.call(Vector2(0,spec.z[1]-.65)).clamp(Vector2i.ZERO,Vector2i(wide-1,deep-1))
	var queue: Array[Vector2i] = [cell.call(Vector2(0,4))]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_back()
		if at.x < 0 or at.y < 0 or at.x >= wide or at.y >= deep or shut[at.y*wide+at.x]:
			continue
		if maxi(absi(at.x-goal.x),absi(at.y-goal.y)) <= 1:
			return true
		shut[at.y*wide+at.x] = 1
		queue.append_array([at+Vector2i.LEFT,at+Vector2i.RIGHT,at+Vector2i.UP,at+Vector2i.DOWN])
	return false

## index: the piece that changed, so that the rest need not be looked at again.
func _edit_problem(rows: Array, index := -1) -> String:
	var problem := ""
	if index < 0:
		problem = _problem(rows)
	else:
		var plots := rows.map(_ground)
		var loose := _loose(Furniture.ITEMS[rows[index][0]].kind)
		problem = _misfit(rows,index,plots)
		for i in rows.size():
			if problem == "" and i != index:
				var kind: String = Furniture.ITEMS[rows[i][0]].kind
				if kind == "small" and not (loose and Furniture.ITEMS[rows[index][0]].kind != "wallart"):
					problem = _misfit(rows,i,plots)
				elif kind == "wallart" and not loose:
					problem = _wall_problem(rows,i,0)
	if problem == "" and not _door_open(rows) and _door_open(_layout):
		return "Keep a way to the door"
	return problem

# ---- decorating -------------------------------------------------------------

func begin_edit() -> void:
	editing = true
	_evening = hour
	set_hour(12.8) # decorate in daylight, whatever the time
	_undo.clear()
	_index = 0 if _layout else -1
	_pan = Vector3.ZERO
	_zoom = 1.0
	_show_sides()
	_aim()
	_camera.make_current()
	_sync()

func end_edit() -> void:
	cancel_drag()
	if editing:
		editing = false
		set_hour(_evening)
	_camera.clear_current()
	_marker.hide()
	_show_sides()

func selected() -> int:
	return _index

func select(index: int) -> void:
	_index = index if index >= 0 and index < _layout.size() else -1
	_sync()
	edited.emit()

func item_id() -> String:
	return _layout[_index][0] if _index >= 0 and _index < _layout.size() else ""

func item_row() -> Array:
	return _layout[_index] if _index >= 0 and _index < _layout.size() else []

func item_on_screen() -> Vector2:
	return _camera.unproject_position(_placed(item_row()).origin) if item_row() else Vector2.ZERO

func item_name() -> String:
	return Furniture.item(item_id()).get("title","")

func next_item() -> String:
	if _layout:
		select((_index+1)%_layout.size())
	return item_name()

## Pieces of this kind that are still in the tray.
func spare(id: String) -> int:
	var placed := 0
	for row: Array in _layout:
		placed += int(row[0] == id)
	return maxi(Furniture.stock(life,id)-int(elsewhere.get(id,0))-placed,0)

func _snapshot() -> Dictionary:
	return {"rows":_layout.duplicate(true),"wall":wall_finish,"floor":floor_finish,"style":style.duplicate(true)}

func remember() -> void:
	_undo.append(_snapshot())
	if _undo.size() > 60:
		_undo.pop_front()

func _commit(rows: Array, index: int) -> bool:
	var problem := _edit_problem(rows,index)
	if problem:
		_sync()
		refused.emit(problem)
		return false
	remember()
	_layout = rows
	_index = index
	_sync()
	edited.emit()
	return true

## Places the changed piece where it was dropped, or on the nearest free spot. Only
## when there is no room anywhere near does it go back.
func _settle(row: Array) -> bool:
	var rows := _changed(_index,row)
	var first := _edit_problem(rows,_index)
	if first == "":
		return _commit(rows,_index)
	for near: Array in _nearby(row):
		rows = _changed(_index,near)
		if _misfit(rows,_index,rows.map(_ground)) == "" and _edit_problem(rows,_index) == "":
			return _commit(rows,_index)
	_sync()
	refused.emit(first)
	return false

## The same piece on other places, nearest first.
func _nearby(row: Array) -> Array:
	var kind: String = Furniture.ITEMS[row[0]].kind
	var result := []
	if kind == "wallart":
		for k in range(1,33):
			var along := .5*(int((k+1)/2.0))*(1 if k%2 else -1)
			var other := row.duplicate()
			other[2 if row[3] != 2 else 1] = _cell(other[2 if row[3] != 2 else 1]+along)
			result.append(other)
		return result
	var step := .2 if kind == "small" else .5
	var count := 5 if kind == "small" else int(REACH/step)
	for x in range(-count,count+1):
		for z in range(-count,count+1):
			if x or z:
				var other := row.duplicate()
				other[1] = _cell(row[1]+x*step)
				other[2] = _cell(row[2]+z*step)
				result.append([x*x+z*z,other])
	result.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return result.map(func(entry: Array) -> Array: return entry[1])

func can_undo() -> bool:
	return not _undo.is_empty()

func undo() -> bool:
	if _undo.is_empty():
		return false
	_restore(_undo.pop_back())
	return true

func _restore(step: Dictionary) -> void:
	_layout = step.rows
	_index = clampi(_index,-1,_layout.size()-1)
	style = step.style
	set_finish(step.wall)
	set_finish(step.floor)
	apply_style()
	_sync()
	edited.emit()

## Rows with one piece changed; things standing on it travel along.
func _changed(index: int, row: Array) -> Array:
	var rows := save_layout()
	var before: Array = rows[index]
	if Furniture.ITEMS[before[0]].kind != "small":
		var turn := _angle(row)-_angle(before)
		var grown := _size(row)/_size(before)
		var from := _anchor(before)
		var to := _anchor(row)
		for i in rows.size():
			if i != index and Furniture.ITEMS[rows[i][0]].kind == "small" and _table_under(_layout,rows[i]) == index:
				var offset := _turned(Vector2(rows[i][1],rows[i][2])-from,turn)*grown+to
				var degrees := posmod(roundi(rad_to_deg(_angle(rows[i])+turn)),360)
				var moved := [rows[i][0],_cell(offset.x),_cell(offset.y),degrees/90]
				var said := more(rows[i]).duplicate()
				said.erase("a")
				if degrees%90:
					said.a = degrees%90
				if said:
					moved.append(said)
				rows[i] = moved
	rows[index] = row
	return rows

## The point a piece turns around, in cells.
func _anchor(row: Array) -> Vector2:
	if Furniture.ITEMS[row[0]].kind == "wallart":
		var at := _placed_wall(row)
		return Vector2(at.x,at.z)*2.0
	return Vector2(row[1],row[2])

func move_item(dx: float, dz: float) -> bool:
	if _index < 0 or (dx == 0 and dz == 0):
		return false
	var row: Array = _layout[_index].duplicate(true)
	row[1] = _cell(row[1]+dx)
	row[2] = _cell(row[2]+dz)
	if Furniture.ITEMS[row[0]].kind == "wallart":
		_hang(row)
		if row == _layout[_index]:
			return false
	return _commit(_changed(_index,row),_index)

func rotate_item() -> bool:
	if _index < 0:
		return false
	var row: Array = _layout[_index].duplicate(true)
	if Furniture.ITEMS[row[0]].kind == "wallart":
		# A picture has no other side: move it to the next wall instead.
		var walls: Array = HOMES[home_id].walls
		for step in range(1,walls.size()+1):
			var spot: Variant = _free_wall(row[0],[walls[(walls.find(row[3])+step)%walls.size()]],_index,more(row))
			if spot != null and spot != row:
				return _commit(_changed(_index,spot),_index)
		refused.emit("No free wall")
		return false
	row[3] = (row[3]+1)%4
	return _settle(row)

## Any direction, in whole degrees.
func turn_item(degrees: int) -> bool:
	if _index < 0 or Furniture.ITEMS[_layout[_index][0]].kind == "wallart":
		return false
	var row := _with(_layout[_index],"a",posmod(degrees,90),0)
	row[3] = posmod(degrees,360)/90
	return true if row == _layout[_index] else _settle(row)

func item_degrees() -> int:
	return posmod(roundi(rad_to_deg(_angle(item_row()))),360) if item_row() else 0

func size_item(percent: int) -> bool:
	if _index < 0:
		return false
	var sizes := Furniture.sizes(_layout[_index][0])
	var row := _with(_layout[_index],"s",clampi(percent,sizes.x,sizes.y),100)
	return true if row == _layout[_index] else _settle(row)

## A picture higher or lower on its wall, in centimetres from the usual height.
func lift_item(cm: int) -> bool:
	if _index < 0 or Furniture.ITEMS[_layout[_index][0]].kind != "wallart":
		return false
	var row := _with(_layout[_index],"h",clampi(cm,-90,130),0)
	return true if row == _layout[_index] else _settle(row)

## Colour of a part ("f" fabric, "w" wood, "m" metal), the cloth ("k") or the photo;
## "" is as it came. Every copy of the piece in this home with all = true.
func paint_item(key: String, value: String, all := false) -> void:
	if _index < 0:
		return
	remember()
	var id: String = _layout[_index][0]
	for i in _layout.size():
		if i == _index or (all and _layout[i][0] == id):
			_layout[i] = _clean(_with(_layout[i],key,value,""))
	_sync()
	edited.emit()

## The same piece once more, with its colours and size, beside the first.
func double_item() -> bool:
	if _index < 0:
		return false
	var row: Array = _layout[_index].duplicate(true)
	if spare(row[0]) < 1:
		refused.emit("You do not own another one yet")
		return false
	return add_item(row[0],more(row),row[3])

## Back to the tray, together with whatever stands on it.
func store_item() -> bool:
	if _index < 0:
		return false
	var rows := []
	for i in _layout.size():
		if i != _index and not (Furniture.ITEMS[_layout[i][0]].kind == "small" and _table_under(_layout,_layout[i]) == _index):
			rows.append(_layout[i].duplicate(true))
	remember()
	_layout = rows
	_index = -1
	_sync()
	edited.emit()
	return true

func _free_wall(id: String, walls: Array, skip := -1, said := {}) -> Variant:
	var rows := save_layout()
	if skip >= 0:
		rows.remove_at(skip)
	for turn: int in walls:
		for k in range(0,40):
			var cell := int(k/2.0+.5)*(1 if k%2 else -1)
			var row: Variant = _hang([id,cell,cell+2,turn]+([said] if said else []))
			if row != null and _wall_problem(rows+[row],rows.size(),rows.size()) == "":
				return row
	return null

## Take a piece out of the tray and stand it on the nearest free place.
func add_item(id: String, said := {}, facing := 0) -> bool:
	if spare(id) < 1:
		refused.emit("None left in the tray")
		return false
	if _layout.size() >= MAX_PIECES:
		refused.emit("This home is full: %d pieces"%MAX_PIECES)
		return false
	var entry := Furniture.item(id)
	var rows := save_layout()
	var at := rows.size()
	var extra := [said.duplicate()] if said else []
	if entry.kind == "wallart":
		var seen: Array = HOMES[home_id].walls.filter(func(turn: int) -> bool: return _sides[turn].visible)
		var spot: Variant = _free_wall(id,seen+HOMES[home_id].walls,-1,said)
		if spot != null and _commit(rows+[spot],at):
			return true
		refused.emit("No free wall")
		return false
	if entry.kind == "small":
		# On a table or shelf first, the one that is selected before all others.
		var order := range(rows.size())
		if _index >= 0:
			order.push_front(_index)
		for i: int in order:
			var boards := _boards(rows[i][0])
			for level in boards.size():
				var middle := _board_middle(rows[i],boards[level])*2.0
				var turn := _angle(rows[i])
				for step: Vector2 in [Vector2.ZERO,Vector2(1,0),Vector2(-1,0),Vector2(0,1),Vector2(0,-1),Vector2(2,0),Vector2(-2,0),Vector2(1,1),Vector2(-1,1),Vector2(.6,0),Vector2(-.6,0)]:
					var spot := middle+_turned(step,turn)
					var row := _with([id,_cell(spot.x),_cell(spot.y),rows[i][3]]+extra,"l",level,0)
					if _table_under(rows,row) == i and _misfit(rows+[row],at,(rows+[row]).map(_ground)) == "":
						return _commit(rows+[row],at)
	var from := Vector2i(roundi(_pan.x*2),roundi(_pan.z*2+2))
	var cells := []
	for x in range(-16,17):
		for z in range(-34,20):
			cells.append(Vector2i(x,z))
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a-from).length_squared() < (b-from).length_squared())
	var plots := rows.map(_ground)
	plots.append(null)
	for step in 4:
		for cell: Vector2i in cells:
			var row := [id,cell.x,cell.y,(facing+step)%4]+extra
			var plot := _ground(row)
			if not _inside(HOMES[home_id].safe,plot):
				continue
			plots[at] = plot
			var all := rows+[row]
			if _misfit(all,at,plots) == "" and _edit_problem(all,at) == "":
				return _commit(all,at)
	refused.emit("No free space for this piece")
	return false

## Wall and floor finishes for the whole room; apply_style() shows single walls.
func set_finish(id: String, record := false) -> void:
	var entry := Furniture.item(id)
	if not entry.has("finish") or entry.kind not in ["wall","floor"]:
		return
	if record:
		remember()
	if entry.kind == "wall":
		wall_finish = id
	else:
		floor_finish = id
	if is_inside_tree():
		apply_style()
	if record:
		edited.emit()

## A change of the style. side: "1" to "3" for one wall, "" for all of them.
## An empty value is how the home came. record: undo can take it back.
func set_style(key: String, value: Variant, side := "", record := true) -> void:
	if record:
		remember()
	if key == "floor":
		floor_finish = value if value else _spec.floor
	elif key in ["walls","wall_paint","panel","panel_paint"]:
		var sides: Dictionary = style.get(key,{}).duplicate()
		if side == "":
			sides = {}
			if key == "walls":
				wall_finish = value if value else _spec.wall
			elif value:
				for wall: int in _spec.walls:
					sides[str(wall)] = value
		elif value:
			sides[side] = value
		else:
			sides.erase(side)
		style[key] = sides
		if sides.is_empty():
			style.erase(key)
	elif value is String and value == "" or value is int and value == 100:
		style.erase(key)
	else:
		style[key] = value
	apply_style()
	if record:
		edited.emit()

func wall_of(side: int) -> String:
	return style.get("walls",{}).get(str(side),wall_finish)

## The whole look of this home, to keep or to give to another home.
func look() -> Dictionary:
	return {"wall":wall_finish,"floor":floor_finish,"style":style.duplicate(true)}

func use_look(value: Dictionary) -> void:
	remember()
	if _owns_finish(value.get("wall"),"wall"):
		wall_finish = value.wall
	if _owns_finish(value.get("floor"),"floor"):
		floor_finish = value.floor
	style = Style.sanitize(value.get("style"),func(id: String) -> bool: return Furniture.stock(life,id) > 0,Furniture.ITEMS)
	apply_style()
	_sync()
	edited.emit()

## Everything as it stands now, to come back to.
func save_plan(title: String, at := -1) -> bool:
	var plan := look()
	plan.name = title.strip_edges().left(24)
	plan["items"] = save_layout()
	if at >= 0 and at < plans.size():
		plans[at] = plan
	elif plans.size() < MAX_PLANS:
		plans.append(plan)
	else:
		return false
	edited.emit()
	return true

## Returns how many pieces found no place (sold, or standing in another home).
func use_plan(at: int) -> int:
	var before := _snapshot()
	var plan: Dictionary = plans[at]
	use_look(plan)
	_undo.pop_back()
	var dropped := restore_layout(plan["items"])
	_undo.append(before)
	_index = -1
	_sync()
	edited.emit()
	return dropped

func _changed_part(part: String, how: Variant) -> bool:
	if _shown.has(part) and str(_shown[part]) == str(how):
		return false
	_shown[part] = how
	if _parts.has(part):
		_parts[part].free()
		_parts.erase(part)
	return true

func _part(part: String, parent: Node3D) -> Node3D:
	_parts[part] = Node3D.new()
	parent.add_child(_parts[part])
	return _parts[part]

## Build whatever of the style is not shown yet.
func apply_style() -> void:
	if not is_inside_tree() or _wall_of.is_empty():
		return
	var tall: float = _spec.height
	for side: int in _wall_of:
		var id := wall_of(side)
		var paint: String = style.get("wall_paint",{}).get(str(side),"")
		if _changed_part("wall%d"%side,[id,paint]):
			(_wall_of[side] as MeshInstance3D).material_override = Style.finish(Furniture.ITEMS[id].finish,paint,tall)
		var panel: String = style.get("panel",{}).get(str(side),"")
		var tint: String = style.get("panel_paint",{}).get(str(side),"")
		if _changed_part("panel%d"%side,[panel,tint]) and panel and panel != "panel_none":
			_build_panel(side,panel,tint)
	if _changed_part("floor",[floor_finish,style.get("floor_paint","")]):
		for node in _floors:
			node.material_override = Style.finish(Furniture.ITEMS[floor_finish].finish,style.get("floor_paint",""))
	if _changed_part("ceiling",[style.get("ceiling",""),style.get("ceiling_paint","")]):
		var id: String = style.get("ceiling","ceiling_plain")
		var usual: String = _spec.get("ceiling","wall_chalk") if id in ["ceiling_plain","ceiling_beams","ceiling_coffer"] else ""
		var mat := Style.finish(Furniture.ITEMS[usual].finish if usual else Furniture.ITEMS[id].finish,style.get("ceiling_paint",""))
		mat.set_shader_parameter("depth",.15 if usual else .5)
		_lid.material_override = mat
		_build_ceiling(id)
	if _changed_part("curtain",[style.get("curtain",""),style.get("curtain_paint","")]):
		_build_curtains(style.get("curtain","curtain_linen"),style.get("curtain_paint",""))
	if _changed_part("frame",style.get("frame","")):
		var tone: Variant = Style.colour(style.get("frame",""))
		_build_frames((tone as Color).to_html(false) if tone is Color else DARK)
	if _changed_part("door",style.get("door","")):
		var key: String = style.get("door","")
		var tone: Variant = Style.colour(key)
		_door.material_override = Furniture.atlas()
		if tone is Color:
			var mat := Paint.fixture({"w":"oak"},"home/front_door",Furniture.atlas()).duplicate() as ShaderMaterial
			mat.set_shader_parameter("wood",tone)
			_door.material_override = mat
	if _changed_part("kitchen",style.get("kitchen","")):
		var tone: Variant = Style.colour(style.get("kitchen",""))
		_kitchen.material_override = Furniture.atlas()
		if tone is Color:
			var mat := Paint.fixture({"w":"oak"},"home/kitchen",Furniture.atlas()).duplicate() as ShaderMaterial
			mat.set_shader_parameter("wood",tone)
			_kitchen.material_override = mat
	if _changed_part("view",[style.get("view",""),style.get("season","")]):
		_build_view()
	set_hour(hour)

func _build_panel(side: int, id: String, tint: String) -> void:
	var node := _part("panel%d"%side,_sides[side])
	var along: float = _spec.x[1]-_spec.x[0] if side == 2 else _spec.z[1]-_spec.z[0]
	var mid := Vector3((_spec.x[0]+_spec.x[1])*.5,0,_spec.z[1]) if side == 2 else Vector3(_spec.x[0] if side == 1 else _spec.x[1],0,(_spec.z[0]+_spec.z[1])*.5)
	var inward := Vector3.FORWARD if side == 2 else Vector3.RIGHT if side == 1 else Vector3.LEFT
	var run := Vector3.RIGHT if side == 2 else Vector3.BACK
	var tone := Color(Style.WALLS[tint][1]) if tint else Color(Style.PANEL_COLOURS[id])
	var boxes := []
	for bar: Array in Style.panel(id,along,_spec.height,side == 2):
		var size := Vector3(bar[3],bar[4],bar[5]) if side == 2 else Vector3(bar[5],bar[4],bar[3])
		boxes.append([Transform3D(Basis.from_scale(size),mid+run*bar[0]+Vector3.UP*bar[1]+inward*bar[2]),tone.darkened(bar[6]) if bar.size() > 6 else tone])
	var mesh := BoxMesh.new()
	var mat := Style.finish(["wood",Vector2(1.6,2.4),.55,"ffffff"]) if id in ["panel_oak","panel_slat"] else null
	if mat:
		mat.set_shader_parameter("cover",1.0)
		mat.set_shader_parameter("paint",tone)
		mesh.material = mat
	else:
		var plain := StandardMaterial3D.new()
		plain.vertex_color_use_as_albedo = true
		plain.vertex_color_is_srgb = true
		plain.roughness = .6
		mesh.material = plain
	node.add_child(_instances(mesh,boxes))

func _build_ceiling(id: String) -> void:
	var node := _part("ceiling",_ceiling)
	if id not in ["ceiling_beams","ceiling_coffer"]:
		return
	var tone := "6b4a30" if id == "ceiling_beams" else "f3eee4"
	var x0: float = _spec.x[0]
	var z0: float = _spec.z[0]
	var span := Vector2(_spec.x[1]-x0,_spec.z[1]-z0)
	var across := 6 if id == "ceiling_beams" else 5
	for i in across+(1 if id == "ceiling_coffer" else 0):
		var x := x0+span.x*((i+.5)/across if id == "ceiling_beams" else float(i)/across)
		_box(node,Vector3(x,_spec.height-.10,z0+span.y*.5),Vector3(.18,.20,span.y),tone)
	if id == "ceiling_coffer":
		for i in 6:
			_box(node,Vector3(x0+span.x*.5,_spec.height-.09,z0+span.y*i/5.0),Vector3(span.x,.18,.18),tone)
	_flush()

## Curtains stand at both ends of every glass wall; blinds hang from the top bar.
func _build_curtains(id: String, paint: String) -> void:
	var node := _part("curtain",_sides[0])
	if id == "curtain_none":
		return
	if id == "blind_wood":
		var tone := Color(Paint.FABRICS[paint][1]).to_html(false) if paint else "a8784a"
		var wide: float = _spec.x[1]-_spec.x[0]
		var bays := roundi(wide/1.5)
		var drop := .95
		for i in int(drop/.052):
			_box(node,Vector3((_spec.x[0]+_spec.x[1])*.5,_spec.height-.13-i*.052,_spec.z[0]+.10),Vector3(wide-.12,.006,.044),tone)
		for i in bays:
			for x in [.28,.72]:
				_box(node,Vector3(_spec.x[0]+wide*(i+x)/bays,_spec.height-.10-drop*.5,_spec.z[0]+.124),Vector3(.022,drop,.004),"e9dfcc")
		_flush()
		return
	var mat := Style.cloth(id,paint)
	var ends := [Vector3(_spec.x[0]+.62,0,_spec.z[0]+.22),Vector3(_spec.x[1]-.62,0,_spec.z[0]+.22)]
	if id == "curtain_sheer": # all the way across, light comes through
		var wide: float = _spec.x[1]-_spec.x[0]
		var count := int(wide/1.12)
		ends = range(count).map(func(i: int) -> Vector3: return Vector3(_spec.x[0]+wide*(i+.5)/count,0,_spec.z[0]+.20))
	if _spec.has("door"): # nothing hangs in the open garden door
		ends = ends.filter(func(at: Vector3) -> bool: return absf(at.x) > _spec.door+.5)
	var source := Furniture._mesh_of("home/curtain")
	var spots := []
	for i in ends.size():
		var flip := -1.0 if i%2 == 0 else 1.0
		spots.append([Transform3D(Basis.from_scale(Vector3(flip*(1.18 if id == "curtain_velvet" else 1.0),(_spec.height-.03)/4.0,1.25 if id == "curtain_velvet" else 1.0)),ends[i]),Color.WHITE])
	var drops := _instances(source.mesh,spots)
	drops.material_override = mat
	if id == "curtain_sheer":
		drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(drops)
	source.free()

func _build_frames(color: String) -> void:
	var h: float = _spec.height
	for side: int in 4:
		if side in _spec.walls:
			continue
		var along: float = _spec.x[1]-_spec.x[0] if side in [0,2] else _spec.z[1]-_spec.z[0]
		var mid := Vector3((_spec.x[0]+_spec.x[1])*.5,0,(_spec.z[0]+_spec.z[1])*.5)
		var at := Vector3(mid.x,0,_spec.z[0]) if side == 0 else Vector3(_spec.x[1],0,mid.z)
		var run := Vector3.RIGHT if side == 0 else Vector3.BACK
		var flat := func(length: float, tall: float, deep: float) -> Vector3: return Vector3(length,tall,deep) if side == 0 else Vector3(deep,tall,length)
		if not _parts.has("frame"):
			_part("frame",_sides[0])
		var node: Node3D = _parts.frame
		if side != 0:
			node = Node3D.new()
			_sides[side].add_child(node)
			if _parts.has("frame%d"%side):
				_parts["frame%d"%side].free()
			_parts["frame%d"%side] = node
		var bars := roundi(along/1.5)
		var door: float = _spec.get("door",0.0) if side == 0 else 0.0
		for i in bars+1:
			var x: float = i*along/bars-along*.5
			if absf(x) > door-.05:
				_box(node,at+run*x+Vector3.UP*h*.5,flat.call(.06,h,.12),color)
			else:
				_box(node,at+run*x+Vector3.UP*(h-.31),flat.call(.06,.62,.12),color)
		for y in [.05,h-.62,h-.05]:
			if y < 1 and door:
				for s in [-1,1]:
					_box(node,at+run*s*(door+along*.5)*.5+Vector3.UP*y,flat.call(along*.5-door,.10,.13),color)
			else:
				_box(node,at+Vector3.UP*y,flat.call(along,.10 if y < 1 else .07,.13),color)
		if door: # both leaves folded outwards
			for s in [-1,1]:
				for x: float in [0.0,1.0]:
					_box(node,at+Vector3(s*door,(h-.62)*.5,-.10-x*1.42),Vector3(.05,h-.62,.07),color)
				for y in [.10,1.0,h-.67]:
					_box(node,at+Vector3(s*door,y,-.81),Vector3(.045,.08 if y < .5 or y > 2.0 else .04,1.42),color)
	_flush()

func view_id() -> String:
	return "view_own" if _spec.has("yard") else style.get("view","view_own")

## The own view of the home, or a bought one, in the chosen season.
func _build_view() -> void:
	for child in _outside.get_children():
		child.free()
	_sea = null
	_peaks = null
	_towers = null
	_season = style.get("season","")
	if _lawn: # grass, or snow on it
		var tones := {"spring":"5c8038","autumn":"6d6a3c","winter":"eef2fa"}
		_lawn.material_override = Style.finish(["plaster" if _season == "winter" else "lawn",Vector2(2.2,2.2),1.0,"ffffff"],"")
		(_lawn.material_override as ShaderMaterial).set_shader_parameter("paint",Color(tones.get(_season,"4c6c30")))
		(_lawn.material_override as ShaderMaterial).set_shader_parameter("cover",1.0)
	call(Style.VIEWS.get(view_id(),_spec.get("view","_shore" if home_id == "beach" else "_skyline")))
	_flush()
	var air := Style.weather(_season,low)
	if air:
		air.position = Vector3(0,7,_spec.z[0]-7.5)
		_outside.add_child(air)
		if _spec.get("walls",[]).size() < 3:
			var beside := air.duplicate() as CPUParticles3D
			beside.position = Vector3(_spec.x[1]+7,7,0)
			beside.emission_box_extents = Vector3(6,.6,10)
			_outside.add_child(beside)

# ---- pointer ----------------------------------------------------------------

## Where the middle of a wall piece hangs.
func _placed_wall(row: Array) -> Vector3:
	var spec: Dictionary = HOMES[home_id]
	var out: float = .003+Style.depth(style,row[3])
	var at := Vector3(row[1]*.5,Furniture.ITEMS[row[0]].mount+more(row).get("h",0)*.01,row[2]*.5)
	match row[3]:
		1: at.x = spec.x[0]+out
		3: at.x = spec.x[1]-out
		2: at.z = spec.z[1]-out
	return at

func _placed(row: Array) -> Transform3D:
	var entry: Dictionary = Furniture.ITEMS[row[0]]
	var at := Vector3(row[1]*.5,0,row[2]*.5)
	if entry.kind == "wallart":
		at = _placed_wall(row)
	elif entry.kind == "small":
		var rows := _drag if _drag else _layout
		var under := _table_under(rows,row)
		if under >= 0:
			at.y = _boards(rows[under][0])[more(row).get("l",0)][0]*_size(rows[under])
			if Furniture.ITEMS[rows[under][0]].kind == "wallart":
				at.y += _placed_wall(rows[under]).y
	elif entry.kind == "rug":
		# A rug on a rug lies a little higher, in the order they were put down.
		var rows := _drag if _drag else _layout
		for other: Array in rows:
			if other == row:
				break
			if Furniture.ITEMS[other[0]].kind == "rug" and _meet(_ground(other),_ground(row)):
				at.y += .007
	return Transform3D(Basis(Vector3.UP,_angle(row)),at)

## Nearest piece under a screen point; rugs only when nothing else is hit.
func pick(point: Vector2, camera: Camera3D = null) -> int:
	camera = camera if camera else _camera
	var from := camera.project_ray_origin(point)
	var ray := camera.project_ray_normal(point)
	var best := -1
	var distance := INF
	for i in _layout.size():
		var entry: Dictionary = Furniture.ITEMS[_layout[i][0]]
		if not _pieces[i].visible:
			continue
		var inverse := (global_transform*_placed(_layout[i])).affine_inverse()
		var size := Vector3(entry.footprint.x,maxf(entry.height,.05),maxf(entry.footprint.y,.12))*_size(_layout[i])
		var box := AABB(Vector3(-size.x*.5,-size.y*.5 if entry.kind == "wallart" else 0.0,0.0 if entry.kind == "wallart" else -size.z*.5),size)
		if entry.kind == "small":
			box = box.grow(.06)
		var hit: Variant = box.intersects_ray(inverse*from,inverse.basis*ray)
		if hit != null:
			var reach := (inverse*from).distance_to(hit)+(100.0 if entry.kind == "rug" else 0.0)
			if reach < distance:
				distance = reach
				best = i
	return best

func _floor_point(point: Vector2, height := 0.0) -> Vector3:
	var hit: Variant = Plane(Vector3.UP,height).intersects_ray(_camera.project_ray_origin(point),_camera.project_ray_normal(point))
	return hit if hit != null else Vector3.ZERO

func begin_drag(point: Vector2) -> bool:
	var hit := pick(point)
	if hit < 0:
		return false
	select(hit)
	_drag = save_layout()
	_drag_offset = _placed(_layout[hit]).origin
	_drag_offset -= _floor_point(point,_drag_offset.y)
	return true

func drag_to(point: Vector2) -> void:
	if _drag.is_empty() or _index < 0:
		return
	var row: Array = _layout[_index].duplicate(true)
	var spec: Dictionary = HOMES[home_id]
	var kind: String = Furniture.ITEMS[row[0]].kind
	if kind == "wallart":
		var from := _camera.project_ray_origin(point)
		var ray := _camera.project_ray_normal(point)
		var nearest := INF
		for turn: int in spec.walls:
			if not _sides[turn].visible:
				continue
			var plane := Plane(Vector3.BACK,spec.z[1]) if turn == 2 else Plane(Vector3.RIGHT,spec.x[0] if turn == 1 else spec.x[1])
			var hit: Variant = plane.intersects_ray(from,ray)
			if hit == null:
				continue
			var along: float = hit.x if turn == 2 else hit.z
			var ends: Array = spec.x if turn == 2 else spec.z
			var miss := maxf(maxf(ends[0]-along,along-ends[1]),0.0)+absf(hit.y-1.9)*.2
			if miss < nearest:
				nearest = miss
				var half: float = Furniture.ITEMS[row[0]].footprint.x*_size(row)*.5+.1
				var step := .5 if grid else STEP
				var cell: Variant = _cell(snappedf(clampf(along,ends[0]+half,ends[1]-half)*2,step))
				var other := row.duplicate(true)
				other[1] = cell
				other[2] = cell
				other[3] = turn
				if not grid: # free placing also goes up and down
					var tall: float = Furniture.ITEMS[row[0]].height*_size(row)*.5
					var up: float = clampf(hit.y,.12+tall,spec.height-.07-tall)-Furniture.ITEMS[row[0]].mount
					other = _with(other,"h",clampi(roundi(up*20)*5,-90,130),0)
				row = _hang(other)
	else:
		var best := INF
		if kind == "small":
			# Whichever board lies under the finger, the nearest to the eye first.
			var from := _camera.project_ray_origin(point)
			var ray := _camera.project_ray_normal(point)
			for i in _layout.size():
				var boards := _boards(_layout[i][0]) if i != _index and _pieces[i].visible else []
				for level in boards.size():
					var there := _placed(_layout[i])
					var hit: Variant = Plane(Vector3.UP,there.origin.y+boards[level][0]*_size(_layout[i])).intersects_ray(from,ray)
					if hit == null or from.distance_to(hit) >= best:
						continue
					var aside: float = boards[level][4]*_size(_layout[i]) if boards[level].size() > 4 else 0.0
					var on: Vector3 = there.affine_inverse()*(hit as Vector3)-Vector3.RIGHT*aside
					var half := Vector2(boards[level][1],boards[level][2])*_size(_layout[i])*.5
					if absf(on.x) < half.x+.04 and absf(on.z-boards[level][3]*_size(_layout[i])) < half.y+.04:
						best = from.distance_to(hit)
						var small: Vector2 = Furniture.ITEMS[row[0]].footprint*_size(row)*.5
						var room := (half-Vector2.ONE*maxf(small.x,small.y)).max(Vector2.ZERO)
						on.x = clampf(on.x,-room.x,room.x)
						on.z = clampf(on.z-boards[level][3]*_size(_layout[i]),-room.y,room.y)+boards[level][3]*_size(_layout[i])
						var spot := there*(on+Vector3.RIGHT*aside)
						row = _with(row,"l",level,0)
						row[1] = _cell(spot.x*2)
						row[2] = _cell(spot.z*2)
		if best == INF:
			var at := _floor_point(point)+Vector3(_drag_offset.x,0,_drag_offset.z)*(0.0 if kind == "small" else 1.0)
			var step := STEP if kind == "small" or not grid else .5
			row = _with(row,"l",0,0)
			# Pieces glide along the walls instead of stopping in front of them.
			var plot := _ground(row)
			var half := Vector2(_along(plot,Vector2.RIGHT),_along(plot,Vector2.DOWN))
			var safe: Rect2 = spec.safe
			row[1] = _cell(clampf(snappedf(at.x*2,step),ceilf((safe.position.x+half.x-.002)*10)*.2,floorf((safe.end.x-half.x+.002)*10)*.2))
			row[2] = _cell(clampf(snappedf(at.z*2,step),ceilf((safe.position.y+half.y-.002)*10)*.2,floorf((safe.end.y-half.y+.002)*10)*.2))
	var rows := _changed(_index,row)
	if rows != _drag:
		_drag = rows
		_sync()

func end_drag() -> void:
	if _drag.is_empty():
		return
	var rows := _drag
	_drag = []
	if rows == _layout:
		_sync()
	else:
		_settle(rows[_index])

func cancel_drag() -> void:
	if _drag:
		_drag = []
		_sync()

## One small step on the screen's own axes, whichever way the view is turned.
func nudge(way: Vector2) -> bool:
	if _index < 0:
		return false
	var step := .5 if grid else STEP
	var along := _camera.global_basis*Vector3(way.x,0,0)+Vector3(-_camera.global_basis.z.x,0,-_camera.global_basis.z.z).normalized()*-way.y
	var move := Vector2(signf(along.x),0) if absf(along.x) > absf(along.z) else Vector2(0,signf(along.z))
	if Furniture.ITEMS[item_id()].kind == "wallart":
		if way.y:
			return lift_item(int(more(item_row()).get("h",0))+int(-way.y)*(10 if grid else 5))
		var other := item_row().duplicate(true)
		move = Vector2(signf(along.x),0) if other[3] == 2 else Vector2(0,signf(along.z))
	if absf(absf(along.x)-absf(along.z)) < .2 and way.x == 0: # seen from the corner
		move = Vector2(0,signf(along.z))
	elif absf(absf(along.x)-absf(along.z)) < .2:
		move = Vector2(signf(along.x),0)
	return move_item(move.x*step,move.y*step)

## Turn the view so that this wall can be seen.
func face_wall(side: int) -> void:
	for step in 4:
		if side not in [[2,3],[0,3],[0,1],[1,2]][_view]:
			return
		turn_view()

func turn_view() -> void:
	_view = (_view+1)%4
	_show_sides()
	_aim()

func zoom(factor: float) -> void:
	_zoom = clampf(_zoom*factor,.45,1.15)
	_aim()

func pan(from: Vector2, to: Vector2) -> void:
	_pan += _floor_point(from)-_floor_point(to)
	_pan = _pan.clamp(Vector3(-6,0,-9),Vector3(6,0,9))
	_aim()

func _aim() -> void:
	if _spec.is_empty():
		return
	var center := Vector3((_spec.x[0]+_spec.x[1])*.5,0,(_spec.get("yard",_spec.z[0])+_spec.z[1])*.5)+_pan
	var yaw := PI*.25+_view*PI*.5
	var eye := Vector3(sin(yaw)*.72,.80,cos(yaw)*.72).normalized()
	_camera.size = (23.5 if not _spec.has("yard") else 30.0)*_zoom
	_camera.near = .1
	_camera.far = 80
	_camera.position = center+eye*30
	_camera.look_at_from_position(center+eye*30,center,Vector3.UP)
	# The tray covers the lower part of the screen: keep the room above it.
	_camera.v_offset = -3.1*_zoom

func _show_sides() -> void:
	# Sides towards the camera are cut away while decorating, light stays the same.
	var away: Array = [[2,3],[0,3],[0,1],[1,2]][_view] if editing else []
	for side: int in _sides:
		_sides[side].visible = side not in away
	_ceiling.visible = not editing
	_outside.visible = not editing
	_sync()

# Taps on seats while walking around. The press itself is left to the player.
func _unhandled_input(event: InputEvent) -> void:
	if editing:
		return
	if (event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION)) and event.pressed:
		_press = event.position
		_press_time = Time.get_ticks_msec()

func _input(event: InputEvent) -> void:
	if editing or _press == Vector2.INF:
		return
	if (event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION)) and not event.pressed:
		if _press.distance_to(event.position) < 18 and Time.get_ticks_msec()-_press_time < 450:
			tap(event.position)
		_press = Vector2.INF

func tap(point: Vector2) -> void:
	last_tap = point
	if guard.is_valid() and guard.call(point):
		return
	var camera := get_viewport().get_camera_3d()
	if not camera or camera == _camera:
		return
	var index := pick(point,camera)
	if index < 0:
		return
	if not Furniture.ITEMS[_layout[index][0]].has("seats"):
		if Furniture.use_of(_layout[index][0]):
			piece_tapped.emit(index)
		return
	# The cushion nearest to the finger that has room for the legs.
	var best := -1
	var distance := INF
	for seat in Furniture.ITEMS[_layout[index][0]].seats.size():
		var at := global_transform*seat_transform(index,seat).origin+Vector3.UP*.45
		var gap := camera.unproject_position(at).distance_to(point)
		if seat_open(index,seat) and gap < distance:
			distance = gap
			best = seat
	if best >= 0:
		seat_tapped.emit(index,best)
	else:
		refused.emit("No room for your legs here")

# ---- seats ------------------------------------------------------------------

func _first_seat() -> int:
	for wanted in [["seat"],["bed"]]:
		for i in _layout.size():
			if Furniture.ITEMS[_layout[i][0]].kind in wanted and seat_open(i,0):
				return i
	return -1

func has_seat() -> bool:
	return _first_seat() >= 0

func seat_count(piece: int) -> int:
	return Furniture.ITEMS[_layout[piece][0]].get("seats",[]).size()

func seat_open(piece: int, seat: int) -> bool:
	var spec: Dictionary = HOMES[home_id]
	var row: Array = _layout[piece]
	var feet := _feet(row,seat)
	if not _inside(spec.safe,feet) or _meet(feet,_plot(spec.kitchen)):
		return false
	for i in _layout.size():
		var other: Dictionary = Furniture.ITEMS[_layout[i][0]]
		if i == piece or _loose(other.kind) or (other.has("knees") and Furniture.ITEMS[row[0]].has("tuck")):
			continue
		if _meet(feet,_ground(_layout[i])):
			return false
	return true

## Where the avatar stands so that the sitting clip rests on the cushion. The
## avatar faces -Z, furniture faces +Z.
func seat_transform(piece := -1, seat := 0) -> Transform3D:
	if piece < 0:
		piece = maxi(_first_seat(),0)
	var spot: Array = Furniture.ITEMS[_layout[piece][0]].seats[seat]
	var grown := _size(_layout[piece])
	return _placed(_layout[piece])*Transform3D(Basis(Vector3.UP,PI+(deg_to_rad(spot[3]) if spot.size() > 3 else 0.0)),Vector3(spot[0]*grown,spot[1]*grown-.409,spot[2]*grown))

func seat_camera(piece := -1, seat := 0) -> Transform3D:
	if piece < 0:
		piece = maxi(_first_seat(),0)
	var spec: Dictionary = HOMES[home_id]
	var from := seat_transform(piece,seat)
	var focus := from.origin+Vector3.UP*.83
	var ground := Vector3(from.origin.x,0,from.origin.z)
	var best := -INF
	var eye := focus
	for i in range(-8,9):
		var direction := (-from.basis.z).rotated(Vector3.UP,i*.185)
		var reach := 2.6
		while reach > .45:
			var spot := from.origin+direction*reach
			if spec.safe.has_point(Vector2(spot.x,spot.z)):
				break
			reach -= .1
		var score := reach-absf(i)*.07
		for k in _layout.size():
			var entry: Dictionary = Furniture.ITEMS[_layout[k][0]]
			if k == piece or _loose(entry.kind) or entry.height < 1.0:
				continue
			var center := Vector3(_layout[k][1]*.5,0,_layout[k][2]*.5)
			var near := Geometry3D.get_closest_point_to_segment(center,ground,ground+direction*reach)
			if center.distance_to(near) < maxf(entry.footprint.x,entry.footprint.y)*.5+.2:
				score -= 3.0
		if score > best:
			best = score
			eye = from.origin+direction*reach+Vector3.UP*1.41
	return Transform3D(Basis.IDENTITY,eye).looking_at(focus)

# ---- for guests: the same words as city.gd ------------------------------------

## Metres from here to the nearest piece of this kind, INF without one; for game/audio.gd.
func nearest(id: String, from: Vector3) -> float:
	var best := INF
	for row: Array in _layout:
		if row[0] == id:
			best = minf(best,_placed(row).origin.distance_to(Vector3(from.x,0,from.z)))
	return best

## Beat of the record while it is the club track; people dance to it.
var club_beat := -1.0
var book: Array = []                ## guest book: {"who", "day", "words", "score"}
var _seats: Array[Dictionary] = []
var _seats_for := ""

## Every free cushion: {"at", "yaw", "title", "exit", "piece", "seat"}.
var seats: Array[Dictionary]:
	get:
		if str(_layout) != _seats_for:
			_seats_for = str(_layout)
			_seats.clear()
			for i in _layout.size():
				var entry: Dictionary = Furniture.ITEMS[_layout[i][0]]
				if entry.kind != "seat":
					continue
				for seat in entry.seats.size():
					if not seat_open(i,seat):
						continue
					var pose := seat_transform(i,seat)
					var out := pose.origin-pose.basis.z*.78
					_seats.append({"at":pose.origin+Vector3.UP*.409,"yaw":pose.basis.get_euler().y,"title":entry.title,"exit":Vector3(out.x,0,out.z),"piece":i,"seat":seat})
		return _seats

func seat_pose(index: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,seats[index].yaw),seats[index].at-Vector3.UP*.409)

## Crops that are ripe here, for party.gd.
func ripe() -> Array:
	return garden.ripe()

func seat_exit(index: int) -> Vector3:
	return seats[index].exit

## The walkable ground, for the grid in residents.gd.
func ground() -> Rect2:
	return HOMES[home_id].safe

## Where guests come in.
func threshold() -> Vector3:
	return Vector3(0,0,HOMES[home_id].z[1]-.75)

## Places where guests like to spend the evening, from what really stands here:
## every free seat, the dance floor, food and drinks, the window, music and games.
func hangouts() -> Array:
	var spec: Dictionary = HOMES[home_id]
	var result := []
	var plots := _layout.map(_ground)
	var add := func(at: Vector3, look: Vector3, act: String, tag: String) -> void:
		var plot := [Vector2(at.x,at.z),Vector2(.25,.25),0.0,.36]
		if not _inside(spec.safe,plot) or _meet(plot,_plot(spec.kitchen)):
			return
		for i in _layout.size():
			if not _loose(Furniture.ITEMS[_layout[i][0]].kind) and _meet(plot,plots[i]):
				return
		if result.any(func(other: Dictionary) -> bool: return other.act != "sit" and other.at.distance_to(at) < .8):
			return
		var to := look-at
		result.append({"at":at,"yaw":atan2(-to.x,-to.z),"act":act,"tag":tag})
	var floor_found := false
	for row: Array in _layout:
		var entry: Dictionary = Furniture.ITEMS[row[0]]
		var there := _placed(row)
		if entry.has("dance"):
			floor_found = true
			for spot: Vector2 in [Vector2(-.75,-.6),Vector2(.7,-.7),Vector2(0,.1),Vector2(-.8,.75),Vector2(.8,.7)]:
				add.call(there*Vector3(spot.x,0,spot.y)*Vector3(1,0,1),there.origin,"dance","dance")
			continue
		var tag: String = "food" if entry.has("food") else "music" if entry.get("use","") in ["tune","piano"] else "games" if entry.has("play") else "art" if row[0] == "easel" else ""
		if tag == "" or entry.kind in ["small","wallart"]:
			continue
		var half: Vector2 = entry.footprint*_size(row)*.5
		for side: Vector3 in [Vector3(0,0,half.y+.48),Vector3(half.x*.6,0,half.y+.48),Vector3(-half.x*.6,0,half.y+.48),Vector3(half.x+.48,0,0),Vector3(-half.x-.48,0,0),Vector3(0,0,-half.y-.48)]:
			add.call(there*side,there.origin,"idle",tag)
	# By the window, and in the free middle of the room.
	for x: float in [spec.x[0]+2.2,(spec.x[0]+spec.x[1])*.5,spec.x[1]-1.6]:
		add.call(Vector3(x,0,spec.z[0]+.75),Vector3(x,0,spec.z[0]-9),"idle","view")
	for x in [-3.0,-1.4,.4,1.9,3.4]:
		for z in [-1.6,.2,1.9,3.0,5.2]:
			if Vector2(x,z-4.0).length() > 1.2 and (floor_found or result.filter(func(s: Dictionary) -> bool: return s.act == "dance").size() >= 3 or absf(x) > 2.5):
				if result.filter(func(s: Dictionary) -> bool: return s.tag == "room").size() < 6:
					add.call(Vector3(x,0,z),Vector3(0,0,1.5),"idle","room")
			elif Vector2(x,z-4.0).length() > 1.2:
				add.call(Vector3(x,0,z),Vector3(.4,0,.6),"dance","dance")
	for i in seats.size():
		result.append({"at":seat_exit(i),"yaw":seats[i].yaw,"act":"sit","tag":"sofa","seat":i})
	return result

# ---- building ---------------------------------------------------------------

func _sync() -> void:
	if not _marker.is_inside_tree():
		return
	var rows := _drag if _drag else _layout
	var ids := rows.map(func(row: Array) -> String: return row[0])
	if ids != _pieces.map(func(piece: Node3D) -> String: return piece.get_meta("id")):
		var pool := {}
		for piece in _pieces:
			var id: String = piece.get_meta("id")
			if not pool.has(id):
				pool[id] = []
			pool[id].append(piece)
		_pieces.clear()
		for id: String in ids:
			_pieces.append(pool[id].pop_front() if pool.has(id) and pool[id] else _make(id))
		for left: Array in pool.values():
			for piece: Node3D in left:
				piece.free()
		set_hour(hour)
	for i in rows.size():
		_pieces[i].transform = _placed(rows[i])
		_wear(_pieces[i],rows[i])
		Furniture.show_state(_pieces[i],Furniture.use_of(ids[i]),int(switched.get(_place_of(rows[i]),0)))
		_pieces[i].visible = Furniture.ITEMS[ids[i]].kind != "wallart" or _sides[rows[i][3]].visible
	_marker.visible = editing and _index >= 0 and _index < rows.size()
	if _marker.visible:
		var row: Array = rows[_index]
		var entry: Dictionary = Furniture.ITEMS[row[0]]
		var at := _placed(row)
		var hung: bool = entry.kind == "wallart"
		var size: Vector2 = (Vector2(entry.footprint.x,entry.height) if hung else entry.footprint)*_size(row)
		size += Vector2.ONE*.16
		_marker.transform = at*Transform3D(Basis.IDENTITY if hung else Basis(Vector3.RIGHT,-PI*.5),Vector3(0,0,.05) if hung else Vector3(0,.03,0))*Transform3D(Basis.from_scale(Vector3(size.x,size.y,1)),Vector3.ZERO)
		var mark := (_marker.mesh as QuadMesh).material as ShaderMaterial
		mark.set_shader_parameter("size",size)
		mark.set_shader_parameter("tint",Color("d5ff61") if _drag.is_empty() or _misfit(rows,_index,rows.map(_ground)) == "" else Color("ffb347"))
	_shadows(rows)
	garden.sync()

func _make(id: String) -> Node3D:
	var entry: Dictionary = Furniture.ITEMS[id]
	var body := StaticBody3D.new()
	body.name = entry.title
	body.set_meta("id",id)
	add_child(body)
	body.add_child(Furniture.build(id))
	if entry.kind in ["wallart","rug"]:
		return body
	if entry.kind != "small":
		_collision(body,Vector3(0,entry.height*.5,0),Vector3(entry.footprint.x,entry.height,entry.footprint.y))
	return body

## Size, colours and photo of one piece, only when they changed.
func _wear(piece: Node3D, row: Array) -> void:
	var said := more(row)
	if piece.get_meta("said",{}) == said:
		return
	piece.set_meta("said",said.duplicate())
	var item := piece.find_child("Item*",false,false) as Node3D
	var grown := _size(row)
	item.scale = Vector3.ONE*grown
	var entry: Dictionary = Furniture.ITEMS[row[0]]
	for node: Node in piece.get_children():
		if node is CollisionShape3D:
			node.position.y = entry.height*grown*.5
			(node.shape as BoxShape3D).size = Vector3(entry.footprint.x,entry.height,entry.footprint.y)*grown
	Paint.dress(item,row[0],said)
	Furniture.show_photo(item,row[0],said.get("photo",""))

## The soft contact shadows of all pieces, in one batch.
func _shadows(rows: Array) -> void:
	if not _contacts.multimesh:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = _shade
		_contacts.multimesh = batch
		_contacts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spots: Array[Transform3D] = []
	for i in rows.size():
		var entry: Dictionary = Furniture.ITEMS[rows[i][0]]
		if entry.kind in ["wallart","rug"] or not _pieces[i].visible:
			continue
		var soft := .12 if entry.kind == "small" else .5
		var size: Vector2 = entry.footprint*_size(rows[i])
		var at := _pieces[i].transform
		at.origin.y += .003 if at.origin.y > .1 else .019
		spots.append(at*Transform3D(Basis.from_scale(Vector3(size.x+soft,1,size.y+soft)),Vector3.ZERO))
	_contacts.multimesh.instance_count = spots.size()
	for i in spots.size():
		_contacts.multimesh.set_instance_transform(i,spots[i])

func _collision(p: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	node.shape = shape
	node.position = at
	p.add_child(node)

## Plain architectural bars and strips, instanced per side of the room.
func _box(p: Node3D, at: Vector3, size: Vector3, color: String, lit := false) -> void:
	var key := [p,lit]
	if not _batches.has(key):
		_batches[key] = []
	_batches[key].append([Transform3D(Basis.from_scale(size),at),Color(color)])

func _flush() -> void:
	for key: Array in _batches:
		var mesh := BoxMesh.new()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = .5
		if key[1]:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material = mat
		key[0].add_child(_instances(mesh,_batches[key]))
	_batches.clear()

func _instances(mesh: Mesh, entries: Array) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = mesh
	batch.instance_count = entries.size()
	for i in entries.size():
		batch.set_instance_transform(i,entries[i][0])
		batch.set_instance_color(i,entries[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	return node

func _slab(p: Node3D, at: Vector3, size: Vector3, finish := "") -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var node := MeshInstance3D.new()
	node.mesh = box
	node.position = at
	if finish == "sand":
		var mat := Furniture.finish("floor_oak")
		mat.set_shader_parameter("surface",load("res://assets/surfaces/sand.jpg"))
		mat.set_shader_parameter("relief",load("res://assets/surfaces/sand_n.png"))
		mat.set_shader_parameter("metres",Vector2(3.5,3.5))
		mat.set_shader_parameter("rough",.97)
		mat.set_shader_parameter("paint",Color.WHITE)
		node.material_override = mat
	elif finish:
		node.material_override = Furniture.finish(finish)
	p.add_child(node)
	return node

func _lighting() -> void:
	var sky := Sky.new()
	_sky.shader = preload("res://world/twilight.gdshader")
	sky.sky_material = _sky
	_env.sky = sky
	_env.background_mode = Environment.BG_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var environment := WorldEnvironment.new()
	environment.name = "ApartmentEnvironment"
	environment.environment = _env
	add_child(environment)
	_studio = _env
	_sun.shadow_enabled = not low
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 24
	_sun.shadow_opacity = .9
	add_child(_sun)
	var middle: float = (_spec.x[0]+_spec.x[1])*.5
	for spot: Vector3 in [Vector3(middle-3.4,_spec.height-.75,_spec.z[1]-3.2),Vector3(middle+3.2,_spec.height-.75,_spec.z[1]-3.4),Vector3(middle-.5,_spec.height-.75,_spec.z[0]+3.4)]:
		var light := OmniLight3D.new()
		light.omni_range = 7.5
		light.omni_attenuation = .8
		light.light_color = Color("ffe0c0")
		light.position = spot
		add_child(light)
		_downlights.append(light)

func _envelope() -> void:
	var x0: float = _spec.x[0]
	var x1: float = _spec.x[1]
	var z0: float = _spec.z[0]
	var z1: float = _spec.z[1]
	var h: float = _spec.height
	var mid := Vector2((x0+x1)*.5,(z0+z1)*.5)
	var span := Vector2(x1-x0,z1-z0)
	_floors.append(_slab(self,Vector3(mid.x,-.1,mid.y),Vector3(span.x+.4,.2,span.y+.4)))
	_collision(_solid,Vector3(mid.x,-.1,mid.y),Vector3(span.x,.2,span.y))
	_lid = _slab(_ceiling,Vector3(mid.x,h+.1,mid.y),Vector3(span.x+.4,.2,span.y+.4))
	if _spec.has("beams"):
		var count: int = _spec.beams[1]
		var deep: float = _spec.beams[2]
		for i in count:
			var x := lerpf(x0,x1,(i+.5)/count)
			_box(_ceiling,Vector3(x,h-deep*.5,mid.y),Vector3(.16,deep,span.y),_spec.beams[0])
			if _spec.view == "_canal":  # steel: a flange below, cross beams
				_box(_ceiling,Vector3(x,h-deep,mid.y),Vector3(.30,.03,span.y),_spec.beams[0])
		if _spec.view == "_canal":
			for z in [lerpf(z0,z1,.33),lerpf(z0,z1,.67)]:
				_box(_ceiling,Vector3(mid.x,h-deep*.4,z),Vector3(span.x,.18,.12),_spec.beams[0])
	for side: int in 4:
		var node: Node3D = _sides[side]
		var along := span.x if side in [0,2] else span.y
		var at := Vector3(mid.x,0,z0-.1) if side == 0 else Vector3(mid.x,0,z1+.1) if side == 2 else Vector3(x0-.1 if side == 1 else x1+.1,0,mid.y)
		var inward := Vector3.BACK if side == 0 else Vector3.FORWARD if side == 2 else Vector3.RIGHT if side == 1 else Vector3.LEFT
		var flat := func(length: float, tall: float, deep: float) -> Vector3: return Vector3(length,tall,deep) if side in [0,2] else Vector3(deep,tall,length)
		if side == 0 and _spec.has("yard"): # the garden door stands open
			var wing: float = along*.5-_spec.door
			for s in [-1,1]:
				_collision(_solid,at+Vector3(s*(_spec.door+wing*.5),h*.5,0),Vector3(wing,h,.2))
		else:
			_collision(_solid,at+Vector3.UP*h*.5,flat.call(along,h,.2))
		var run := Vector3.RIGHT if side in [0,2] else Vector3.BACK
		if side in _spec.walls:
			_wall_of[side] = (_slab(node,at+Vector3.UP*h*.5,flat.call(along+(.4 if side == 2 else 0.0),h,.2)))
			for part: Array in ([[-along*.25-.33,along*.5-.66],[along*.25+.33,along*.5-.66]] if side == 2 else [[0.0,along]]):
				_box(node,at+inward*.108+run*part[0]+Vector3.UP*.05,flat.call(part[1],.10,.018),"f1ece2")
			_box(node,at+inward*.13+Vector3.UP*(h-.05),flat.call(along,.02,.05),"ffdcae",true)

func _fixtures() -> void:
	var kitchen := Furniture._mesh_of("home/kitchen")
	_kitchen = kitchen
	kitchen.transform = Transform3D(Basis(Vector3.UP,PI*.5),Vector3(_spec.x[0]+.002,0,_spec.kitchen_z))
	_sides[1].add_child(kitchen)
	_collision(_solid,Vector3(_spec.x[0]+.36,.5,_spec.kitchen_z),Vector3(.72,1,5.35))
	_door = Furniture._mesh_of("home/front_door")
	_door.transform = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,_spec.z[1]-.002))
	_sides[2].add_child(_door)

## Downtown from the eleventh floor: the same stone facades and lit windows as in
## the street, in three depths, submitted as one batch.
func _skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6060
	var blocks := []
	for row in 4:
		var z := -26.0-row*17.0
		var x := -58.0-row*16.0
		while x < 58.0+row*16.0:
			var width := rng.randf_range(8.0,14.0)
			var top: float = rng.randf_range([-9.0,-5.0,-1.0,2.0][row],[1.5,7.0,13.0,21.0][row])
			var tone := Color(["fff4ea","e9dfe0","f3d9c6","d8d8e2","e8c9b4"][rng.randi()%5])
			var deep := rng.randf_range(8.0,12.0)
			blocks.append([Transform3D(Basis.from_scale(Vector3(width,40+top,deep)),Vector3(x+width*.5,(top-40)*.5,z)),tone])
			if rng.randf() < .6:
				blocks.append([Transform3D(Basis.from_scale(Vector3(width*.45,2.6,deep*.5)),Vector3(x+width*rng.randf_range(.35,.65),top+1.3,z)),tone])
			x += width+rng.randf_range(1.2,5.0)
	blocks.append([Transform3D(Basis.from_scale(Vector3(400,.5,300)),Vector3(0,-34,-120)),Color("777788")])
	_towers = ShaderMaterial.new()
	_towers.shader = preload("res://world/facade.gdshader")
	_snow_on_roofs()
	_towers.set_shader_parameter("surface",load("res://assets/surfaces/facade.jpg"))
	var mesh := BoxMesh.new()
	mesh.material = _towers
	var node := _instances(mesh,blocks)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(node)

func _snow_on_roofs() -> void:
	if _season == "winter":
		_towers.set_shader_parameter("roof",Vector3(.86,.89,.96))

## Colour of leaves in the chosen season.
func _leaves() -> Color:
	return {"spring":Color(1.08,1.12,.86),"autumn":Color(1.25,.74,.36),"winter":Color(1.15,1.2,1.3)}.get(_season,Color.WHITE)

func _planted(path: String, spots: Array) -> MultiMeshInstance3D:
	var source := Furniture._mesh_of(path)
	var batch := _instances(source.mesh,spots)
	if _leaves() != Color.WHITE:
		var mat := (source.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat.albedo_color = _leaves()
		batch.material_override = mat
	source.free()
	return batch

## Tide House stands on the beach: deck, sand, palms and open sea.
func _shore() -> void:
	var deck := _slab(_outside,Vector3(1.6,-.14,-1.4),Vector3(20,.2,14),"floor_oak")
	deck.name = "Deck"
	var beach := _slab(_outside,Vector3(6,-.75,-10),Vector3(120,.9,34),"sand")
	var bank := _slab(_outside,Vector3(6,-1.02,-28),Vector3(120,.6,8),"sand")
	if _season in ["winter","autumn"]:
		for ground: MeshInstance3D in [beach,bank]:
			(ground.material_override as ShaderMaterial).set_shader_parameter("paint",Color("c9d2e2") if _season == "winter" else Color("e2d2c2"))
	bank.rotation.x = -.06
	var sea := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(500,420)
	_sea = ShaderMaterial.new()
	_sea.shader = preload("res://world/bay.gdshader")
	plane.material = _sea
	sea.mesh = plane
	sea.position = Vector3(0,-.72,-120)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(sea)
	for asset: Array in [["palm",[Vector3(-7.5,-.3,-13),Vector3(4.5,-.3,-18),Vector3(13,-.3,-11.5),Vector3(17,-.3,-3),Vector3(20,-.3,-14),Vector3(-16,-.3,-18),Vector3(15,-.3,5)]],["shrub",[Vector3(10.6,-.3,-9.6),Vector3(-4.2,-.3,-9.8),Vector3(12.6,-.3,3.4),Vector3(12.9,-.3,-5.6)]]]:
		var spots := []
		for i in asset[1].size():
			spots.append([Transform3D(Basis(Vector3.UP,i*1.9).scaled(Vector3.ONE*(.88+.07*(i%4))),asset[1][i]),Color.WHITE])
		_outside.add_child(_planted("props/"+asset[0],spots))

var _peaks: ShaderMaterial
var _season := ""

## Pine Lodge looks over a snowy valley: a terrace, firs and three ridges.
func _mountains() -> void:
	_peaks = ShaderMaterial.new()
	_peaks.shader = preload("res://world/peaks.gdshader")
	var snowy: bool = _season in ["","winter"]
	_peaks.set_shader_parameter("green",0.0 if snowy else 1.0)
	_peaks.set_shader_parameter("meadow",{"spring":Color("8fae5e"),"summer":Color("6f9150"),"autumn":Color("a88a4c")}.get(_season,Color.WHITE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 812
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shape := FastNoiseLite.new()
	shape.seed = 4
	shape.frequency = .021
	shape.fractal_octaves = 5
	# Ground from the terrace down into the valley and up the far side, one height field.
	var height := func(x: float, z: float) -> float:
		var far := -z
		if far < 12.0:
			return -.55
		var valley := -11.0*smoothstep(12.0,46.0,far)
		var ridge := smoothstep(52.0,150.0,far)*(17.0+19.0*absf(shape.get_noise_2d(x*.8,far*.8)*2.2)+6.0*sin(x*.021+1.0))
		return -.55+valley+ridge+shape.get_noise_2d(x*2.0,far*2.0)*(1.0+6.0*smoothstep(40.0,120.0,far))
	var rows := [6.0,0.0,-8.0,-12.0,-17.0,-24.0,-32.0,-40.0,-48.0,-56.0,-64.0,-72.0,-80.0,-88.0,-96.0,-104.0,-112.0,-120.0,-128.0,-137.0,-147.0,-160.0]
	for r in rows.size()-1:
		for c in 44:
			var spread := func(z: float, k: int) -> Vector3:
				var x := (k-22)*(2.6+maxf(-z,0)*.062)
				return Vector3(x,height.call(x,z),z)
			var q := [spread.call(rows[r],c),spread.call(rows[r],c+1),spread.call(rows[r+1],c+1),spread.call(rows[r+1],c)]
			for k in [0,2,1,0,3,2]:
				tool.add_vertex(q[k])
	tool.index()
	tool.generate_normals()
	tool.set_material(_peaks)
	var land := MeshInstance3D.new()
	land.mesh = tool.commit()
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(land)
	var deck := _slab(_outside,Vector3(0,-.14,-6.6),Vector3(13.4,.2,3.0),"floor_oak")
	deck.name = "Deck"
	var fir := Furniture._mesh_of("props/snow_fir")
	var near := []
	for spot: Vector3 in [Vector3(-9.5,0,-12),Vector3(-5.6,0,-16.5),Vector3(6.8,0,-13.2),Vector3(10.6,0,-10.4),Vector3(2.4,0,-23),Vector3(-13,0,-19),Vector3(13.8,0,-19.5),Vector3(-1.6,0,-28),Vector3(8.2,0,-26),Vector3(-8.6,0,-29)]:
		near.append([Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.8,1.35)),Vector3(spot.x,height.call(spot.x,spot.z)-.1,spot.z)),Color.WHITE])
	var firs := _instances(fir.mesh,near)
	if not snowy: # the snow on the branches turns into fresh green
		var mat := (fir.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		mat.albedo_color = Color("5f8a58")
		firs.material_override = mat
	_outside.add_child(firs)
	fir.free()
	# Far woods are plain cones: at that distance nothing more can be seen.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.5
	cone.height = 6.0
	cone.radial_segments = 6
	cone.rings = 1
	cone.material = _peaks
	var woods := []
	for i in 420:
		var z := -rng.randf_range(34,112)
		var x := rng.randf_range(-1,1)*(26.0-z*.95)
		var y: float = height.call(x,z)
		if shape.get_noise_2d(x*3.0,z*3.0) > -.12:
			woods.append([Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(1,rng.randf_range(.9,1.6),1)*rng.randf_range(.55,.95)),Vector3(x,y+1.8,z)),Color(.2,.3,.3)])
	var forest := _instances(cone,woods)
	forest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(forest)
	if not low and _season == "":
		var snow := CPUParticles3D.new()
		snow.amount = 260
		snow.lifetime = 9.0
		snow.preprocess = 9.0
		snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		snow.emission_box_extents = Vector3(14,.5,7)
		snow.position = Vector3(0,7,-13)
		snow.direction = Vector3(.2,-1,0)
		snow.spread = 14
		snow.gravity = Vector3.ZERO
		snow.initial_velocity_min = .7
		snow.initial_velocity_max = 1.2
		var flake := QuadMesh.new()
		flake.size = Vector2(.035,.035)
		var white := StandardMaterial3D.new()
		white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		white.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		white.albedo_color = Color("e8eefa")
		flake.material = white
		snow.mesh = flake
		_outside.add_child(snow)

## Foundry Loft stands on a canal: water, a quay with lamps and brick warehouses.
func _canal() -> void:
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160,20)
	_sea = ShaderMaterial.new()
	_sea.shader = preload("res://world/bay.gdshader")
	plane.material = _sea
	water.mesh = plane
	water.position = Vector3(0,-5.0,-19)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(water)
	_towers = ShaderMaterial.new()
	_towers.shader = preload("res://world/facade.gdshader")
	_towers.set_shader_parameter("surface",load("res://assets/surfaces/facade.jpg"))
	_towers.set_shader_parameter("haze_amount",.12)
	_snow_on_roofs()
	_towers.set_shader_parameter("metres",Vector2(11.0,11.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var blocks := []
	for row in 3:
		var x := -70.0-row*18.0
		while x < 70.0+row*18.0:
			var width := rng.randf_range(9.0,15.0)
			var top: float = rng.randf_range([1.5,6.0,12.0][row],[6.0,13.0,24.0][row])
			var tone := Color(["c9a595","d6b8a6","b7a198","dcc8b4","a89c98"][rng.randi()%5]) if row < 2 else Color("d8d8e2")
			var z := -36.0-row*19.0
			blocks.append([Transform3D(Basis.from_scale(Vector3(width,30+top,12)),Vector3(x+width*.5,(top-30)*.5,z)),tone])
			blocks.append([Transform3D(Basis.from_scale(Vector3(width+.4,.5,12.4)),Vector3(x+width*.5,top+.2,z)),tone.darkened(.3)])
			if rng.randf() < .45:
				blocks.append([Transform3D(Basis.from_scale(Vector3(1.3,5.0,1.3)),Vector3(x+width*rng.randf_range(.2,.8),top+2.5,z)),tone.darkened(.15)])
			x += width+(0.4 if rng.randf() < .8 else 4.5)
	var mesh := BoxMesh.new()
	mesh.material = _towers
	var node := _instances(mesh,blocks)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(node)
	_slab(_outside,Vector3(0,-4.75,-29.6),Vector3(160,1.5,1.4),"floor_concrete")
	_slab(_outside,Vector3(0,-4.75,-9.0),Vector3(160,1.5,1.6),"floor_concrete")
	for i in 9:
		var x := -36.0+i*9.0
		_box(_outside,Vector3(x,-2.3,-29.4),Vector3(.12,3.6,.12),DARK)
		_box(_outside,Vector3(x,-.4,-29.4),Vector3(.42,.42,.42),"ffdcae",true)

## The walled garden of Orchard House: lawn, a path of flags, brick walls, two trees.
func _garden() -> void:
	var x0: float = _spec.x[0]
	var x1: float = _spec.x[1]
	var z0: float = _spec.yard
	var z1: float = _spec.z[0]
	var yard := Node3D.new()
	yard.name = "Yard"
	add_child(yard)
	_lawn = _slab(yard,Vector3((x0+x1)*.5,-.1,(z0+z1)*.5-.05),Vector3(x1-x0+.4,.2,z1-z0-.1))
	_collision(_solid,Vector3((x0+x1)*.5,-.1,(z0+z1)*.5),Vector3(x1-x0+.4,.2,z1-z0))
	var flags := _slab(yard,Vector3(0,-.09,z1-1.3),Vector3(5.6,.2,2.6))
	flags.material_override = Style.finish(["slate",Vector2(2.0,2.0),.8,"d8d2c6"])
	var path := _slab(yard,Vector3(.0,-.092,(z0+z1)*.5-1.0),Vector3(1.1,.2,z1-z0-3.4))
	path.material_override = flags.material_override
	var brick := Style.finish(["brick",Vector2(1.9,1.0),.92,"e9d9cc"])
	for wall: Array in [[Vector3(x0-.1,.8,(z0+z1)*.5),Vector3(.22,1.6,z1-z0)],[Vector3(x1+.1,.8,(z0+z1)*.5),Vector3(.22,1.6,z1-z0)],[Vector3((x0+x1)*.5,.55,z0-.1),Vector3(x1-x0+.42,1.1,.22)]]:
		var node := _slab(yard,wall[0],wall[1])
		node.material_override = brick
		_collision(_solid,Vector3(wall[0].x,1.4,wall[0].z),Vector3(wall[1].x,2.8,wall[1].z))
		var size: Vector3 = wall[1]
		_box(yard,Vector3(wall[0].x,size.y+.03,wall[0].z),Vector3(size.x+.10,.06,size.z+.06),"cfc4b2")
	_flush()

var _lawn: MeshInstance3D

## An old orchard behind a low fence, with fields and wooded hills.
func _orchard() -> void:
	var tones := {"spring":["93b25f","7f9f63"],"autumn":["a99a55","a8743f"],"winter":["e4e9f2","c3cddb"]}.get(_season,["7d9c50","64864f"]) as Array
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var shape := FastNoiseLite.new()
	shape.seed = 9
	shape.frequency = .018
	_peaks = ShaderMaterial.new()
	_peaks.shader = preload("res://world/peaks.gdshader")
	_peaks.set_shader_parameter("green",0.0 if _season == "winter" else 1.0)
	_peaks.set_shader_parameter("meadow",Color(tones[0]))
	var height := func(x: float, z: float) -> float:
		var far := maxf(-z-15.0,0.0)
		return -.16-minf(far*.03,1.2)+smoothstep(20.0,120.0,far)*(9.0+11.0*(shape.get_noise_2d(x,z)+.4))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := [12.0,4.0,-4.0,-10.0,-16.0,-24.0,-34.0,-46.0,-58.0,-70.0,-84.0,-98.0,-112.0,-128.0,-146.0]
	for r in rows.size()-1:
		for c in 32:
			var corner := func(z: float, k: int) -> Vector3:
				var x := (k-16)*(3.4+maxf(-z,0)*.10)
				return Vector3(x,height.call(x,z),z)
			var q := [corner.call(rows[r],c),corner.call(rows[r],c+1),corner.call(rows[r+1],c+1),corner.call(rows[r+1],c)]
			for k in [0,2,1,0,3,2]:
				tool.add_vertex(q[k])
	tool.index()
	tool.generate_normals()
	tool.set_material(_peaks)
	var land := MeshInstance3D.new()
	land.mesh = tool.commit()
	land.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(land)
	var trees := []
	for i in 13:
		var at := Vector3(-19.0+(i%5)*9.2+rng.randf_range(-1.2,1.2),0,-15.5-int(i/5.0)*8.0+rng.randf_range(-1.2,1.2))
		at.y = height.call(at.x,at.z)-.05
		trees.append([Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*rng.randf_range(.85,1.2)),at),Color.WHITE])
	_outside.add_child(_planted("props/apple_tree",trees))
	# Woods on the hills: at that distance nothing more can be seen.
	var ball := SphereMesh.new()
	ball.radius = 1.6
	ball.height = 3.4
	ball.radial_segments = 7
	ball.rings = 4
	ball.material = _peaks
	var woods := []
	for i in 260:
		var z := -rng.randf_range(48,130)
		var x := rng.randf_range(-1,1)*(26.0-z*.85)
		if shape.get_noise_2d(x*2.2,z*2.2) > .02:
			woods.append([Transform3D(Basis.from_scale(Vector3(1.5,1.1,1.5)*rng.randf_range(.8,1.5)),Vector3(x,height.call(x,z)+1.0,z)),Color(.2,.3,.3)])
	var forest := _instances(ball,woods)
	forest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(forest)
	for i in 23:
		var x := -22.0+i*2.0
		_box(_outside,Vector3(x,.32,-13.2),Vector3(.09,1.0,.09),"8d7358" if _season != "winter" else "a89a8c")
	for y in [.28,.62]:
		_box(_outside,Vector3(0,y,-13.2),Vector3(44,.09,.035),"9b8165" if _season != "winter" else "b9ad9f")

func _soft_shadow() -> PlaneMesh:
	# Baked radial opacity avoids per-object shadow maps on low-end devices.
	var opacity := Gradient.new()
	opacity.offsets = PackedFloat32Array([0,.52,1])
	opacity.colors = PackedColorArray([Color(0,0,0,.54), Color(0,0,0,.29),Color(0,0,0,0)])
	var texture := GradientTexture2D.new()
	texture.gradient = opacity
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(1,.5)
	texture.width = 64
	texture.height = 64
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = texture
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = mat
	return plane

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(garden) and not garden.get_parent():
		garden.free()     # a home that never entered the tree
