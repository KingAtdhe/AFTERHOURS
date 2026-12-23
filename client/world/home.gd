extends Node3D
## A furnished home: shell, view, furniture placement and seats.
##
## A layout is a list of [id, x, z, turn]. X and Z are half-metre cells, turn is
## quarter turns. Wall pieces use the turn of the wall they hang on (1 left,
## 2 entrance, 3 right) and slide along it. Builds up to 0.4 stored six
## [x, z, turn] rows in catalogue order; load_layout still accepts them.

signal edited                       ## selection, layout or inventory changed
signal refused(reason: String)      ## a placement was turned down
signal seat_tapped(piece: int, seat: int)
signal piece_tapped(piece: int)     ## anything else: a lamp, a screen, a record player...

const Furniture := preload("res://world/furniture.gd")
const City := preload("res://world/city.gd")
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
	"foundry": {"title":"Foundry Loft","x":[-8.0,8.0],"z":[-6.0,9.0],"height":5.0,"safe":Rect2(-7.9,-5.9,15.8,14.8),"kitchen":Rect2(-8,-.7,1.05,5.4),"kitchen_z":2.0,"walls":[1,2,3],"wall":"wall_brick","floor":"floor_concrete","beams":["2c2d33",6,.34],"view":"_canal"}}
const MAX_PIECES := 60
const TALL := 1.05                  ## furniture above this hides a picture behind it
const IVORY := "f9e1c4"
const DARK := "2a2831"

var home_id := "atelier"
var life: RefCounted                ## profile.life; null gives the starter set
var elsewhere := {}                 ## id -> pieces standing in other homes
var wall_finish := ""
var floor_finish := ""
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
var _camera := Camera3D.new()
var _marker := MeshInstance3D.new()
var _sides := {}                    ## wall turn -> Node3D (0 is the glass front)
var _ceiling := Node3D.new()
var _outside := Node3D.new()        ## the view; not drawn while decorating
var _solid := StaticBody3D.new()
var _batches := {}
var _walls: Array[MeshInstance3D] = []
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
				if row is Array and row.size() == 4 and row[0] is String:
					elsewhere[row[0]] = int(elsewhere.get(row[0],0))+1
	var mine: Variant = saved.get(home_id)
	if mine is Dictionary:
		restore_layout(mine.get("items",[]))
		if _owns_finish(mine.get("wall"),"wall"):
			wall_finish = mine.wall
		if _owns_finish(mine.get("floor"),"floor"):
			floor_finish = mine.floor
		_restore_states(mine)
	elif home_id == "atelier" and (profile.layout.is_empty() or not load_layout(profile.layout)):
		restore_layout(starter_layout())
	elif home_id != "atelier":
		_layout = []

func store(profile: RefCounted) -> void:
	profile.homes[home_id] = {"items":save_layout(),"wall":wall_finish if _owns_finish(wall_finish,"wall") else _spec.wall,"floor":floor_finish if _owns_finish(floor_finish,"floor") else _spec.floor,"tune":tune,"switched":_states()}
	profile.homes["now"] = home_id

# Lamps, screens and fires keep their state as long as the piece stays where it is.
func _place_of(row: Array) -> String:
	return "%s %d %d"%[row[0],row[1],row[2]]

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
	elif use == "pet":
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
	call(_spec.get("view","_shore" if home_id == "beach" else "_skyline"))
	_flush()
	_fixtures()
	set_finish(wall_finish)
	set_finish(floor_finish)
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
	# Light reaches the room through the glass front only; keep it slanting in.
	_sun.light_color = Color("ffcba4").lerp(Color("fff3e4"),daylight).lerp(Color("8fa6ff"),night)
	_sun.light_energy = (.74+.02*daylight)*(1.0-night)+.22*night
	if editing:
		_sun.light_energy *= .55
	_sun.rotation_degrees = Vector3(-24-22*daylight-14*night,180+24*cos(angle)*signf(sin(angle)+.001),0)
	for light in _downlights:
		light.light_energy = .30-.18*daylight+.55*night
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
					if _problem(kept+[row]) == "":
						kept.append(row)
					else:
						dropped += 1
	_layout = kept
	_sync()
	return dropped

func _clean(value: Variant) -> Variant:
	if not value is Array or value.size() != 4 or not value[0] is String or not Furniture.item(value[0]).has("stack"):
		return null
	for number: Variant in value.slice(1):
		if typeof(number) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(number) or absf(number) > 40 or int(number) != number:
			return null
	if value[3] < 0 or value[3] > 3:
		return null
	var row := [value[0],int(value[1]),int(value[2]),int(value[3])]
	return _hang(row) if Furniture.ITEMS[row[0]].kind == "wallart" else row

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

static func _turned(offset: Vector2, turn: int) -> Vector2:
	return offset.rotated(-turn*PI*.5)

static func _rect(row: Array) -> Rect2:
	var size: Vector2 = Furniture.ITEMS[row[0]].footprint
	if row[3] % 2:
		size = Vector2(size.y,size.x)
	return Rect2(_spot(row)-size*.5,size)

func _feet(row: Array, seat: int) -> Rect2:
	var spot: Array = Furniture.ITEMS[row[0]].seats[seat]
	var ahead := Vector2(0,.568).rotated(-deg_to_rad(spot[3])) if spot.size() > 3 else Vector2(0,.568)
	return Rect2(_spot(row)+_turned(Vector2(spot[0],spot[2])+ahead,row[3])-Vector2(.23,.23),Vector2(.46,.46))

static func _loose(kind: String) -> bool:
	return kind in ["rug","wallart","small"]

## The table a small thing stands on, or -1.
func _table_under(rows: Array, row: Array) -> int:
	var mine := _rect(row)
	for i in rows.size():
		var under: Dictionary = Furniture.ITEMS[rows[i][0]]
		if under.has("top"):
			var size := Vector2(under.top[1],under.top[2])
			if rows[i][3] % 2:
				size = Vector2(size.y,size.x)
			if Rect2(_spot(rows[i])-size*.5,size).grow(.03).encloses(mine):
				return i
	return -1

## Why a layout is not allowed, or an empty string.
func _problem(rows: Array) -> String:
	var spec: Dictionary = HOMES[home_id]
	var safe: Rect2 = spec.safe
	var kitchen: Rect2 = spec.kitchen
	var solid := []
	var counts := {}
	if rows.size() > MAX_PIECES:
		return "This home is full"
	for row: Array in rows:
		counts[row[0]] = int(counts.get(row[0],0))+1
		if counts[row[0]] > Furniture.stock(life,row[0])-int(elsewhere.get(row[0],0)):
			return "You do not own another one"
	for row: Array in rows:
		var entry: Dictionary = Furniture.ITEMS[row[0]]
		if _loose(entry.kind):
			continue
		var rect := _rect(row)
		if not safe.encloses(rect):
			return "Too close to the wall"
		if rect.intersects(SPAWN):
			return "Keep the entrance free"
		if rect.intersects(kitchen):
			return "Keep the kitchen free"
		if entry.kind == "seat" and not entry.has("tuck"):
			var feet := _feet(row,0)
			if not safe.encloses(feet) or feet.intersects(kitchen) or feet.intersects(SPAWN):
				return "Leave legroom in front"
			for other: Rect2 in solid:
				if feet.intersects(other):
					return "Leave legroom in front"
			solid.append(feet)
			for other: Rect2 in solid.slice(0,-1):
				if rect.intersects(other):
					return "Overlaps another piece"
		else:
			for other: Rect2 in solid:
				if rect.intersects(other):
					return "Overlaps another piece"
		solid.append(rect)
	for i in rows.size():
		var row: Array = rows[i]
		var entry: Dictionary = Furniture.ITEMS[row[0]]
		if entry.kind == "rug":
			if not safe.encloses(_rect(row)) or _rect(row).intersects(kitchen):
				return "The rug does not fit here"
			for j in i:
				if Furniture.ITEMS[rows[j][0]].kind == "rug" and _rect(rows[j]).intersects(_rect(row)):
					return "Rugs cannot overlap"
		elif entry.kind == "small":
			var under := _table_under(rows,row)
			if under < 0:
				return "Stand it on a table"
			for j in i:
				if Furniture.ITEMS[rows[j][0]].kind == "small" and _rect(rows[j]).intersects(_rect(row)):
					return "That spot is taken"
		elif entry.kind == "wallart":
			var problem := _wall_problem(rows,i)
			if problem:
				return problem
	return ""

func _span(row: Array) -> Vector2:
	var along: float = (row[1] if row[3] == 2 else row[2])*.5
	var half: float = Furniture.ITEMS[row[0]].footprint.x*.5
	return Vector2(along-half,along+half)

func _wall_problem(rows: Array, i: int) -> String:
	var spec: Dictionary = HOMES[home_id]
	var row: Array = rows[i]
	var entry: Dictionary = Furniture.ITEMS[row[0]]
	var span := _span(row)
	var ends: Array = spec.x if row[3] == 2 else spec.z
	if span.x < ends[0]+.1 or span.y > ends[1]-.1:
		return "Too close to the corner"
	if row[3] == 2 and span.x < .72 and span.y > -.72:
		return "Keep the door free"
	if row[3] == 1 and span.x < spec.kitchen_z+2.72 and span.y > spec.kitchen_z-2.72:
		return "The kitchen is in the way"
	for j in rows.size():
		var other: Dictionary = Furniture.ITEMS[rows[j][0]]
		if other.kind == "wallart":
			if j < i and rows[j][3] == row[3] and _span(rows[j]).x < span.y and _span(rows[j]).y > span.x:
				return "Overlaps another picture"
		elif not _loose(other.kind) and other.height > maxf(TALL,entry.mount-entry.height*.5):
			var strip: Rect2
			match row[3]:
				1: strip = Rect2(spec.x[0],span.x,.45,span.y-span.x)
				3: strip = Rect2(spec.x[1]-.45,span.x,.45,span.y-span.x)
				_: strip = Rect2(span.x,spec.z[1]-.45,span.y-span.x,.45)
			if _rect(rows[j]).intersects(strip):
				return "Tall furniture is in the way"
	return ""

## Can the player still walk from the arrival point to the door?
func _door_open(rows: Array) -> bool:
	var spec: Dictionary = HOMES[home_id]
	var safe: Rect2 = spec.safe
	var blocked := [spec.kitchen]
	for row: Array in rows:
		if not _loose(Furniture.ITEMS[row[0]].kind):
			blocked.append(_rect(row))
	var goal := Vector2(0,spec.z[1]-.65)
	var seen := {}
	var queue := [Vector2i(0,16)]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		if seen.has(cell):
			continue
		seen[cell] = true
		var at := Vector2(cell)*.25
		if not safe.grow(-.2).has_point(at):
			continue
		if blocked.any(func(rect: Rect2) -> bool: return rect.grow(.3).has_point(at)):
			continue
		if at.distance_to(goal) < .3:
			return true
		for step: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			queue.append(cell+step)
	return false

func _edit_problem(rows: Array) -> String:
	var problem := _problem(rows)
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

func _commit(rows: Array, index: int) -> bool:
	var problem := _edit_problem(rows)
	if problem:
		_sync()
		refused.emit(problem)
		return false
	_undo.append([_layout.duplicate(true),wall_finish,floor_finish])
	if _undo.size() > 40:
		_undo.pop_front()
	_layout = rows
	_index = index
	_sync()
	edited.emit()
	return true

func can_undo() -> bool:
	return not _undo.is_empty()

func undo() -> bool:
	if _undo.is_empty():
		return false
	var step: Array = _undo.pop_back()
	_layout = step[0]
	_index = clampi(_index,-1,_layout.size()-1)
	_sync()
	set_finish(step[1])
	set_finish(step[2])
	edited.emit()
	return true

## Rows with one piece changed; things standing on it travel along.
func _changed(index: int, row: Array) -> Array:
	var rows := save_layout()
	var before: Array = rows[index]
	for i in rows.size():
		if i != index and Furniture.ITEMS[rows[i][0]].kind == "small" and _table_under(rows,rows[i]) == index:
			var offset := Vector2(rows[i][1]-before[1],rows[i][2]-before[2])
			offset = _turned(offset,row[3]-before[3]).round()
			rows[i] = [rows[i][0],int(row[1]+offset.x),int(row[2]+offset.y),posmod(rows[i][3]+row[3]-before[3],4)]
	rows[index] = row
	return rows

func move_item(dx: int, dz: int) -> bool:
	if _index < 0 or absi(dx)+absi(dz) != 1:
		return false
	var row: Array = _layout[_index].duplicate()
	row[1] += dx
	row[2] += dz
	if Furniture.ITEMS[row[0]].kind == "wallart":
		_hang(row)
		if row == _layout[_index]:
			return false
	return _commit(_changed(_index,row),_index)

func rotate_item() -> bool:
	if _index < 0:
		return false
	var row: Array = _layout[_index].duplicate()
	if Furniture.ITEMS[row[0]].kind == "wallart":
		# A picture has no other side: move it to the next wall instead.
		var walls: Array = HOMES[home_id].walls
		for step in range(1,walls.size()+1):
			var spot: Variant = _free_wall(row[0],[walls[(walls.find(row[3])+step)%walls.size()]],_index)
			if spot != null and spot != row:
				return _commit(_changed(_index,spot),_index)
		refused.emit("No free wall")
		return false
	row[3] = (row[3]+1)%4
	return _commit(_changed(_index,row),_index)

## Back to the tray, together with whatever stands on it.
func store_item() -> bool:
	if _index < 0:
		return false
	var rows := []
	for i in _layout.size():
		if i != _index and not (Furniture.ITEMS[_layout[i][0]].kind == "small" and _table_under(_layout,_layout[i]) == _index):
			rows.append(_layout[i].duplicate())
	return _commit(rows,-1)

func _free_wall(id: String, walls: Array, skip := -1) -> Variant:
	var rows := save_layout()
	if skip >= 0:
		rows.remove_at(skip)
	for turn: int in walls:
		for k in range(0,40):
			var cell := int(k/2.0+.5)*(1 if k%2 else -1)
			var row: Variant = _hang([id,cell,cell+2,turn])
			if row != null and _problem(rows+[row]) == "":
				return row
	return null

## Take a piece out of the tray and stand it on the nearest free place.
func add_item(id: String) -> bool:
	if spare(id) < 1:
		refused.emit("None left in the tray")
		return false
	var entry := Furniture.item(id)
	var rows := save_layout()
	if entry.kind == "wallart":
		var seen: Array = HOMES[home_id].walls.filter(func(turn: int) -> bool: return _sides[turn].visible)
		var spot: Variant = _free_wall(id,seen+HOMES[home_id].walls)
		if spot != null and _commit(rows+[spot],rows.size()):
			return true
	elif entry.kind == "small":
		for i in rows.size():
			if Furniture.ITEMS[rows[i][0]].has("top"):
				for dx in [0,1,-1]:
					for dz in [0,1,-1]:
						var row := [id,rows[i][1]+dx,rows[i][2]+dz,rows[i][3]]
						if _table_under(rows,row) == i and _problem(rows+[row]) == "":
							return _commit(rows+[row],rows.size())
		refused.emit("Needs a table with free space")
		return false
	else:
		var from := Vector2i(roundi(_pan.x*2),roundi(_pan.z*2+2))
		var cells := []
		for x in range(-14,15):
			for z in range(-10,18):
				cells.append(Vector2i(x,z))
		cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a-from).length_squared() < (b-from).length_squared())
		for turn in [0,1,2,3]:
			for cell: Vector2i in cells:
				var row := [id,cell.x,cell.y,turn]
				if HOMES[home_id].safe.encloses(_rect(row)) and _problem(rows+[row]) == "" and _edit_problem(rows+[row]) == "":
					return _commit(rows+[row],rows.size())
	refused.emit("No free space for this piece")
	return false

func set_finish(id: String, record := false) -> void:
	var entry := Furniture.item(id)
	if not entry.has("finish"):
		return
	if record:
		_undo.append([_layout.duplicate(true),wall_finish,floor_finish])
	if entry.kind == "wall":
		wall_finish = id
	else:
		floor_finish = id
	var mat := Furniture.finish(id)
	for node in (_walls if entry.kind == "wall" else _floors):
		node.material_override = mat
	if record:
		edited.emit()

# ---- pointer ----------------------------------------------------------------

func _placed(row: Array) -> Transform3D:
	var spec: Dictionary = HOMES[home_id]
	var entry: Dictionary = Furniture.ITEMS[row[0]]
	var basis := Basis(Vector3.UP,row[3]*PI*.5)
	var at := Vector3(row[1]*.5,0,row[2]*.5)
	if entry.kind == "wallart":
		at.y = entry.mount
		match row[3]:
			1: at.x = spec.x[0]+.003
			3: at.x = spec.x[1]-.003
			2: at.z = spec.z[1]-.003
	elif entry.kind == "small":
		var under := _table_under(_drag if _drag else _layout,row)
		at.y = Furniture.ITEMS[(_drag if _drag else _layout)[under][0]].top[0] if under >= 0 else .9
	return Transform3D(basis,at)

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
		var size := Vector3(entry.footprint.x,maxf(entry.height,.05),maxf(entry.footprint.y,.12))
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
	var row: Array = _layout[_index].duplicate()
	var spec: Dictionary = HOMES[home_id]
	if Furniture.ITEMS[row[0]].kind == "wallart":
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
				var cell := roundi(clampf(along,ends[0],ends[1])*2)
				row = _hang([row[0],cell,cell,turn])
	else:
		var at := _floor_point(point,_placed(_layout[_index]).origin.y)+_drag_offset
		row[1] = clampi(roundi(at.x*2),-16,16)
		row[2] = clampi(roundi(at.z*2),-12,20)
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
		_commit(rows,_index)

func cancel_drag() -> void:
	if _drag:
		_drag = []
		_sync()

func turn_view() -> void:
	_view = (_view+1)%4
	_show_sides()
	_aim()

func zoom(factor: float) -> void:
	_zoom = clampf(_zoom*factor,.45,1.15)
	_aim()

func pan(from: Vector2, to: Vector2) -> void:
	_pan += _floor_point(from)-_floor_point(to)
	_pan = _pan.clamp(Vector3(-6,0,-6),Vector3(6,0,6))
	_aim()

func _aim() -> void:
	if _spec.is_empty():
		return
	var center := Vector3((_spec.x[0]+_spec.x[1])*.5,0,(_spec.z[0]+_spec.z[1])*.5)+_pan
	var yaw := PI*.25+_view*PI*.5
	var eye := Vector3(sin(yaw)*.72,.80,cos(yaw)*.72).normalized()
	_camera.size = 20.0*_zoom
	_camera.near = .1
	_camera.far = 80
	_camera.position = center+eye*30
	_camera.look_at_from_position(center+eye*30,center,Vector3.UP)
	# The tray covers the lower part of the screen: keep the room above it.
	_camera.v_offset = -.9*_zoom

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
	if not spec.safe.encloses(feet) or feet.intersects(spec.kitchen):
		return false
	for i in _layout.size():
		var other: Dictionary = Furniture.ITEMS[_layout[i][0]]
		if i == piece or _loose(other.kind) or (other.has("knees") and Furniture.ITEMS[row[0]].has("tuck")):
			continue
		if feet.intersects(_rect(_layout[i])):
			return false
	return true

## Where the avatar stands so that the sitting clip rests on the cushion. The
## avatar faces -Z, furniture faces +Z.
func seat_transform(piece := -1, seat := 0) -> Transform3D:
	if piece < 0:
		piece = maxi(_first_seat(),0)
	var spot: Array = Furniture.ITEMS[_layout[piece][0]].seats[seat]
	return _placed(_layout[piece])*Transform3D(Basis(Vector3.UP,PI+(deg_to_rad(spot[3]) if spot.size() > 3 else 0.0)),Vector3(spot[0],spot[1]-.409,spot[2]))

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
		Furniture.show_state(_pieces[i],Furniture.use_of(ids[i]),int(switched.get(_place_of(rows[i]),0)))
		_pieces[i].visible = Furniture.ITEMS[ids[i]].kind != "wallart" or _sides[rows[i][3]].visible
	_marker.visible = editing and _index >= 0 and _index < rows.size()
	if _marker.visible:
		var row: Array = rows[_index]
		var entry: Dictionary = Furniture.ITEMS[row[0]]
		var at := _placed(row)
		var hung: bool = entry.kind == "wallart"
		var size: Vector2 = Vector2(entry.footprint.x,entry.height) if hung else entry.footprint
		size += Vector2.ONE*.16
		_marker.transform = at*Transform3D(Basis.IDENTITY if hung else Basis(Vector3.RIGHT,-PI*.5),Vector3(0,0,.05) if hung else Vector3(0,.03,0))*Transform3D(Basis.from_scale(Vector3(size.x,size.y,1)),Vector3.ZERO)
		var mark := (_marker.mesh as QuadMesh).material as ShaderMaterial
		mark.set_shader_parameter("size",size)
		mark.set_shader_parameter("tint",Color("d5ff61") if _drag.is_empty() or _edit_problem(rows) == "" else Color("ff5c4d"))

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
	var contact := MeshInstance3D.new()
	contact.mesh = _shade
	var soft := .12 if entry.kind == "small" else .5
	contact.scale = Vector3(entry.footprint.x+soft,1,entry.footprint.y+soft)
	contact.position.y = .003 if entry.kind == "small" else .019
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(contact)
	return body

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
	var lid := _slab(_ceiling,Vector3(mid.x,h+.1,mid.y),Vector3(span.x+.4,.2,span.y+.4),_spec.get("ceiling","wall_chalk"))
	(lid.material_override as ShaderMaterial).set_shader_parameter("depth",.15)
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
		_collision(_solid,at+Vector3.UP*h*.5,flat.call(along,h,.2))
		var run := Vector3.RIGHT if side in [0,2] else Vector3.BACK
		if side in _spec.walls:
			_walls.append(_slab(node,at+Vector3.UP*h*.5,flat.call(along+(.4 if side == 2 else 0.0),h,.2)))
			for part: Array in ([[-along*.25-.33,along*.5-.66],[along*.25+.33,along*.5-.66]] if side == 2 else [[0.0,along]]):
				_box(node,at+inward*.108+run*part[0]+Vector3.UP*.05,flat.call(part[1],.10,.018),"f1ece2")
			_box(node,at+inward*.13+Vector3.UP*(h-.05),flat.call(along,.02,.05),"ffdcae",true)
		else:
			var bars := roundi(along/1.5)
			for i in bars+1:
				_box(node,at+inward*.1+run*(i*along/bars-along*.5)+Vector3.UP*h*.5,flat.call(.06,h,.12),DARK)
			for y in [.05,h-.62,h-.05]:
				_box(node,at+inward*.1+Vector3.UP*y,flat.call(along,.10 if y < 1 else .07,.13),DARK)

func _fixtures() -> void:
	var kitchen := Furniture._mesh_of("home/kitchen")
	kitchen.transform = Transform3D(Basis(Vector3.UP,PI*.5),Vector3(_spec.x[0]+.002,0,_spec.kitchen_z))
	_sides[1].add_child(kitchen)
	_collision(_solid,Vector3(_spec.x[0]+.36,.5,_spec.kitchen_z),Vector3(.72,1,5.35))
	var door := Furniture._mesh_of("home/front_door")
	door.transform = Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,_spec.z[1]-.002))
	_sides[2].add_child(door)
	# Linen curtains, drawn back to the ends of the glass.
	var ends := [Vector3(_spec.x[0]+.62,0,_spec.z[0]+.22),Vector3(_spec.x[1]-.62,0,_spec.z[0]+.22)]
	for i in 2:
		var curtain := Furniture._mesh_of("home/curtain")
		curtain.position = ends[i]
		curtain.scale = Vector3(1 if i else -1,(_spec.height-.03)/4.0,1)
		_sides[0].add_child(curtain)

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
	_towers.set_shader_parameter("surface",load("res://assets/surfaces/facade.jpg"))
	var mesh := BoxMesh.new()
	mesh.material = _towers
	var node := _instances(mesh,blocks)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(node)

## Tide House stands on the beach: deck, sand, palms and open sea.
func _shore() -> void:
	var deck := _slab(_outside,Vector3(1.6,-.14,-1.4),Vector3(20,.2,14),"floor_oak")
	deck.name = "Deck"
	_slab(_outside,Vector3(6,-.75,-10),Vector3(120,.9,34),"sand")
	var bank := _slab(_outside,Vector3(6,-1.02,-28),Vector3(120,.6,8),"sand")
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
		var source := Furniture._mesh_of("props/"+asset[0])
		var spots := []
		for i in asset[1].size():
			spots.append([Transform3D(Basis(Vector3.UP,i*1.9).scaled(Vector3.ONE*(.88+.07*(i%4))),asset[1][i]),Color.WHITE])
		_outside.add_child(_instances(source.mesh,spots))
		source.free()

var _peaks: ShaderMaterial

## Pine Lodge looks over a snowy valley: a terrace, firs and three ridges.
func _mountains() -> void:
	_peaks = ShaderMaterial.new()
	_peaks.shader = preload("res://world/peaks.gdshader")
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
	_outside.add_child(_instances(fir.mesh,near))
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
	if not low:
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
