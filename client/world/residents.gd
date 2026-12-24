extends Node3D
## Everybody who lives in one district. Add it to a room (city, coast, roof) and
## call open(); it finds the walkable ground itself and keeps the group moving.
signal arrived(id: String, spot: Dictionary)
signal ready_to_walk
signal _breath

const Cast := preload("res://world/resident_cast.gd")
const Resident := preload("res://world/resident.gd")
const Talk := preload("res://world/talk.gd")
const Mind := preload("res://world/mind.gd")
const CELL := .35
## Clear radius around a walking path; the body itself is .27 m.
const CLEAR := .41
## People keep this far apart; hangouts further, so that they look at ease.
const APART := .5
const APART_PLAYER := .62
const ROOM := .9
const MAX_VISIBLE := 5
## The game lowers this in its battery mode.
var limit := MAX_VISIBLE
const BOUNDS := {"downtown":Rect2(-14,-22,28,34), "coast":Rect2(-20,-35,40,50), "roof":Rect2(-14,-12,28,25)}
static var _grids := {}

var people: Array[Resident] = []
var room: Node3D
var place := ""
var player: Node3D
var grid: AStarGrid2D
## Online: only the seats work, nobody from the solo game is about.
var alone := false
## Seats in use: index -> resident id, or "player".
var taken := {}
var _spots: Array = []
## A fixed course of events for tests; 0 is different every time.
var chance := 0
var _rng := RandomNumberGenerator.new()
var _rank := 0.0
## Name tags; off outside normal play (photos, menus).
var tags := true
## What the player is doing (an action of main.gd), so that people can remark on it.
var doing := ""
## game/bonds.gd in the solo game: love, rivals and favours.
var bonds: Node
## Two residents in conversation: {"who": [a, b], "lines": [[0, words], ...], "left": seconds}.
var _chats: Array = []
var _look := 0.0
## Seconds until somebody may walk up to the player again.
var _visit_left := 25.0
var _dressing := false


## guests: residents of any district, by id, instead of those who live here.
func open(where: String, in_room: Node3D, who: Node3D = null, guests := []) -> void:
	place = where
	room = in_room
	player = who
	if chance:
		_rng.seed = chance
	else:
		_rng.randomize()
	set_physics_process(false)
	set_process(false)
	if alone:
		return
	# Colliders are in the space after a physics frame.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	# A home looks different every day: its ground is measured afresh.
	if not _grids.has(place) or in_room.has_method("ground"):
		var built := await _survey()
		if not built:
			return
		_grids[place] = built
	grid = _grids[place]
	_spots = []
	for s: Dictionary in room.hangouts():
		var cell := _open_cell(s.at)
		if cell != Vector2i.MAX:
			# Paths end on the grid, so distances are measured from there.
			var stand := grid.get_point_position(cell)
			s.stand = Vector3(stand.x,0,stand.y)
			_spots.append(s)
	for data: Dictionary in (guests.map(Cast.find).filter(func(one: Dictionary) -> bool: return not one.is_empty()) if guests else Cast.of(place)):
		var one := Resident.new()
		add_child(one)
		one.setup(data)
		one.mind.setup(data,chance)
		people.append(one)
		var start := _choose(one)
		one.spot = start
		one.global_position = start.stand
		one.facing = start.yaw
		one.left = _rng.randf_range(1.0,9.0)
		_settle(one)
		one.set_shadow(false)
		# Dressing is the slow part: one resident per frame.
		# Waiting for a signal of their own ends quietly when the place is left meanwhile.
		_dressing = true
		set_process(true)
		await _breath
		_dressing = false
	set_physics_process(true)
	set_process(true)
	ready_to_walk.emit()


# ---------------------------------------------------------------- the ground
func _survey() -> AStarGrid2D:
	var area: Rect2 = room.ground() if room.has_method("ground") else BOUNDS.get(place,Rect2())
	if not BOUNDS.has(place) and not room.has_method("ground"):
		var edge: Array = preload("res://world/places.gd").LIST[place].bounds
		area = Rect2(edge[0],edge[1],edge[2]-edge[0],edge[3]-edge[1])
	var made := AStarGrid2D.new()
	made.region = Rect2i(0,0,int(area.size.x/CELL),int(area.size.y/CELL))
	made.cell_size = Vector2.ONE*CELL
	made.offset = area.position+Vector2.ONE*CELL*.5
	made.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	made.update()
	var space := get_world_3d().direct_space_state
	var hull := CapsuleShape3D.new()
	hull.radius = CLEAR
	hull.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = hull
	query.collision_mask = 1
	if player is CollisionObject3D:
		query.exclude = [player.get_rid()]
	var done := 0
	for y in made.region.size.y:
		for x in made.region.size.x:
			var at := made.get_point_position(Vector2i(x,y))
			query.transform.origin = Vector3(at.x,.95,at.y)
			var blocked := not space.intersect_shape(query,1).is_empty()
			if not blocked:
				var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x,.5,at.y),Vector3(at.x,-.3,at.y),1)
				ray.exclude = query.exclude
				blocked = space.intersect_ray(ray).is_empty()
			made.set_point_solid(Vector2i(x,y),blocked)
			done += 1
			if done%1500 == 0:
				await get_tree().physics_frame
				if not is_inside_tree():
					return null
				space = get_world_3d().direct_space_state
	return made


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(((Vector2(at.x,at.z)-grid.offset)/CELL).round())


## The nearest free cell to a point, or MAX when there is none close by.
func _open_cell(at: Vector3) -> Vector2i:
	var middle := _cell(at)
	var best := Vector2i.MAX
	var least := INF
	for dx in range(-2,3):
		for dy in range(-2,3):
			var cell := middle+Vector2i(dx,dy)
			if grid.is_in_boundsv(cell) and not grid.is_point_solid(cell):
				var gap := grid.get_point_position(cell).distance_squared_to(Vector2(at.x,at.z))
				if gap < least:
					least = gap
					best = cell
	return best


func _sees(a: Vector2, b: Vector2) -> bool:
	var count := ceili(a.distance_to(b)/(CELL*.35))
	for i in range(1,count):
		var p := (a.lerp(b,float(i)/count)-grid.offset)/CELL
		# Every cell around the point must be free, not only the nearest.
		for x in [floori(p.x+.02),ceili(p.x-.02)]:
			for y in [floori(p.y+.02),ceili(p.y-.02)]:
				if grid.is_point_solid(Vector2i(x,y)):
					return false
	return true


func _route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	var a := _open_cell(from)
	var b := _open_cell(to)
	if a == Vector2i.MAX or b == Vector2i.MAX:
		return result
	var line := grid.get_point_path(a,b)
	if line.is_empty():
		return result
	# Pull the string straight wherever the ground between is free.
	var here := line[0]
	result.append(Vector3(here.x,0,here.y))
	var i := 0
	while i < line.size()-1:
		var j := line.size()-1
		while j > i+1 and not _sees(line[i],line[j]):
			j -= 1
		result.append(Vector3(line[j].x,0,line[j].y))
		i = j
	return result


## Somebody is there at once, standing: for a date, wherever they were before.
func bring(id: String, at: Vector3) -> Resident:
	if grid == null:
		return null
	var cell := _open_cell(at)
	if cell == Vector2i.MAX:
		return null
	var one: Resident
	for other in people:
		if other.person.id == id:
			one = other
	if one == null:
		one = Resident.new()
		add_child(one)
		one.setup(Cast.find(id))
		one.mind.setup(Cast.find(id),chance)
		people.append(one)
	for index: int in taken.keys():
		if taken[index] == id:
			taken.erase(index)
	for i in range(_chats.size()-1,-1,-1):
		if one in _chats[i].who:
			for other: Resident in _chats[i].who:
				other.look_to = Vector3.INF
			_chats.remove_at(i)
	var stand := grid.get_point_position(cell)
	# Whoever stands there makes room.
	for other in people:
		if other != one and other.state != "sitting" and other.global_position.distance_to(Vector3(stand.x,0,stand.y)) < 2.6:
			other.left = 0.0
	one.body.process_mode = Node.PROCESS_MODE_INHERIT
	one.state = "stay"
	one.action = ""
	one.seat = -1
	one.path = PackedVector3Array()
	one.speed = 0.0
	one.hush()
	one.global_transform = Transform3D(Basis.IDENTITY,Vector3(stand.x,0,stand.y))
	one.spot = {"stand":one.global_position,"at":one.global_position,"yaw":0.0,"act":"idle","tag":"with you"}
	one.left = 120.0
	one.shown = true
	return one

## Free ground close to somebody, for whoever wants to stand in front of them.
func beside(one: Resident, gap: float) -> Vector3:
	var best := one.global_position+Vector3.BACK*gap
	var least := INF
	for i in 16:
		var at := one.global_position+Vector3(sin(i*TAU/16.0),0,cos(i*TAU/16.0))*gap
		var cell := _cell(at)
		if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
			continue
		var worth := 0.0
		for dx in range(-2,3):
			for dy in range(-2,3):
				var near := cell+Vector2i(dx,dy)
				worth += float(not grid.is_in_boundsv(near) or grid.is_point_solid(near))
		if worth < least:
			least = worth
			best = at
	return best

func walkable(at: Vector3) -> bool:
	var cell := _cell(at)
	return grid != null and grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)


# ----------------------------------------------------------------- behaviour
func _hour() -> float:
	return room.hour


func _choose(one: Resident) -> Dictionary:
	var dark := Cast.part_of_day(_hour()) in ["evening","night"]
	# Not where somebody stands, is getting up, or is on the way to.
	var used := _standing(one)
	for other in people:
		if other != one and other.spot.has("stand"):
			used.append(other.spot.stand)
	var free: Array = []
	var weights: Array[float] = []
	var total := 0.0
	for s: Dictionary in _spots:
		if s == one.spot or (s.has("seat") and taken.has(s.seat)):
			continue
		if s.act == "sit" and absf(room.seats[s.seat].at.y-.48) > .12:
			continue
		var crowded := false
		for at: Vector3 in used:
			crowded = crowded or at.distance_to(s.stand) < ROOM
		if crowded:
			continue
		var friends := []
		for other in people:
			if other != one and other.state != "walk" and other.global_position.distance_to(s.stand) < 4.4:
				friends.append(other.person.id)
		var weight: float = one.mind.weigh(s,dark,friends)
		free.append(s)
		weights.append(weight)
		total += weight
	var pick := _rng.randf()*total
	for i in free.size():
		pick -= weights[i]
		if pick <= 0.0:
			return free[i]
	return free.back() if free else {}


## Who would like company walks over to somebody and starts talking: {} for not now.
func _visit(one: Resident) -> Dictionary:
	if one.follows > 0.0 or _rng.randf() > .25+one.mind.needs.company*.9:
		return {}
	var best: Resident
	var most := 0.0
	for other in people:
		if other == one or other.busy or other.held or other.follows > 0.0 or other.action == "dance" or not other.state in ["stay","sitting"] or _talks(other):
			continue
		var gap := other.global_position.distance_to(one.global_position)
		var value: float = (1.0+one.mind.regard.get(other.person.id,0.0))*_rng.randf_range(.6,1.4)/(1.0+gap*.06)
		if gap > 1.6 and value > most:
			most = value
			best = other
	if not best:
		return {}
	var middle := best.standing_place() if best.state == "sitting" else best.global_position
	var used := _standing(one)
	for i in 8:
		var way := (-best.global_basis.z).rotated(Vector3.UP,[0.0,.6,-.6,1.2,-1.2,1.9,-1.9,PI][i])
		var cell := _open_cell(middle+way*1.25)
		if cell == Vector2i.MAX:
			continue
		var at := grid.get_point_position(cell)
		var stand := Vector3(at.x,0,at.y)
		if stand.distance_to(middle) < ROOM or stand.distance_to(middle) > 2.2 or used.any(func(foot): return foot.distance_to(stand) < ROOM):
			continue
		var to := best.global_position-stand
		best.left = maxf(best.left,14.0) # they wait for each other
		best.mind.chat = 0.0
		one.mind.chat = 0.0
		return {"at":stand,"stand":stand,"yaw":atan2(-to.x,-to.z),"act":"idle","tag":best.spot.get("tag","plaza"),"visit":true}
	return {}

func _settle(one: Resident) -> void:
	one.state = "stay"
	one.path = PackedVector3Array()
	one.left = _rng.randf_range(9.0,24.0)
	one.action = "dance" if one.spot.act == "dance" else ""
	if one.spot.act == "sit":
		var index: int = one.spot.seat
		if taken.has(index):
			one.left = .5
			return
		taken[index] = one.person.id
		one.left = _rng.randf_range(20.0,45.0)
		one.rotation.y = one.facing
		one.seat = index
		one.sit(room.seat_pose(index))


func _leave(one: Resident) -> void:
	if one.state == "sitting":
		# Wait until there is room to stand up.
		for at: Vector3 in _standing(one):
			if at.distance_to(one.standing_place()) < ROOM:
				one.left = 1.2
				return
		for index: int in taken.keys():
			if taken[index] == one.person.id:
				taken.erase(index)
		one.rise()
		one.left = .3
		one.spot = {}
		return
	var next := _visit(one)
	if next.is_empty():
		next = _choose(one)
	if next.is_empty():
		one.left = 3.0
		return
	var line := _route(one.global_position,next.stand)
	if line.size() < 2:
		one.left = 2.0
		return
	one.walk(line,next)


## Everybody else who needs the ground: residents on their feet or getting up, and the player.
func _standing(one: Resident) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for other in people:
		if other != one and other.footing().is_finite():
			result.append(other.footing())
	if player and player.is_inside_tree() and "player" not in taken.values():
		result.append(Vector3(player.global_position.x,0,player.global_position.z))
	return result


## Something solid that moves (a person) directly ahead of a walker.
func _ahead(one: Resident) -> Vector3:
	if one.state != "walk" or one.path.is_empty():
		return Vector3.INF
	# Follow the route for the next steps: a person beside it is no obstacle, or
	# two people who meet would wait for each other for ever.
	var from := one.global_position
	var left := .5
	var others := _standing(one)
	for next: Vector3 in one.path:
		var way := next-from
		way.y = 0
		var to := from+way.limit_length(left)
		for at: Vector3 in others:
			if at.distance_to(one.global_position) > 1.6:
				continue
			var close := Geometry3D.get_closest_point_to_segment(at,from,to)
			if close.distance_to(at) < APART_PLAYER and _closes_in(close,one.global_position,at,APART_PLAYER):
				return at
		left -= way.length()
		from = to
		if left <= 0.0:
			break
	return Vector3.INF


func _wait(one: Resident, delta: float) -> void:
	one.stuck += delta
	if one.stuck > one.patience:
		_detour(one)


func _detour(one: Resident) -> void:
	var closed: Array[Vector2i] = []
	var others := _standing(one)
	var here := _cell(one.global_position)
	for at: Vector3 in others:
		var middle := _cell(at)
		for dx in range(-3,4):
			for dy in range(-3,4):
				var cell := middle+Vector2i(dx,dy)
				if cell != here and grid.is_in_boundsv(cell) and not grid.is_point_solid(cell) and grid.get_point_position(cell).distance_to(Vector2(at.x,at.z)) < .74:
					closed.append(cell)
	for cell in closed:
		grid.set_point_solid(cell,true)
	var line := _route(one.global_position,one.spot.stand)
	for cell in closed:
		grid.set_point_solid(cell,false)
	one.tries += 1
	if line.size() >= 2 and one.tries < 5:
		# Skip the step back to the middle of the present cell where possible.
		if _sees((Vector2(one.global_position.x,one.global_position.z)),Vector2(line[1].x,line[1].z)):
			line.remove_at(0)
		one.path = line
	else:
		# No way past: do something else instead.
		one.tries = 0
		one.spot = {}
		one.state = "stay"
		one.path = PackedVector3Array()
		one.left = 1.0
	one.stuck = 0.0
	one.patience = _rng.randf_range(.3,1.1)


func _physics_process(delta: float) -> void:
	advance(delta)
	_live(delta)

# --------------------------------------------------------------------- minds
## What there is to know at this moment, for talk.gd.
func world(one: Resident) -> Dictionary:
	var where := {}
	for other in people:
		if other.spot.has("tag"):
			where[other.person.id] = other.spot.tag
	var friend := ""
	for other in people:
		if other != one and other.global_position.distance_to(one.global_position) < 3.5 and one.mind.regard.get(other.person.id,0.0) > .45:
			friend = other.person.id
	var near := player and player.is_inside_tree() and player.global_position.distance_to(one.global_position) < 5.0
	var tie: Dictionary = bonds.world(one.person.id) if bonds else {}
	return tie.merged({"hour":_hour(), "place":place, "where":where, "friend":friend, "near":near, "doing":doing, "minute":int(_hour()*4.0)})

func _live(delta: float) -> void:
	_look -= delta
	for i in range(_chats.size()-1,-1,-1):
		_go_on(_chats[i],delta)
	if _look > 0.0:
		return
	_look = .5
	for one in people:
		var around := 0
		for other in people:
			around += int(other != one and other.global_position.distance_to(one.global_position) < 2.4)
		one.mind.live(.5,one.action if one.state != "walk" else "walk",around)
		if one.busy or one.held:
			continue
		_keep_up(one)
		_come_over(one)
		var gap := one.global_position.distance_to(player.global_position) if player and player.is_inside_tree() else INF
		one.mind._think -= .5
		if one.mind._think <= 0.0:
			one.mind._think = _rng.randf_range(7.0,12.0)
			one.mind.thought = Talk.think(one.mind,world(one))
		if one.speaking() or _talks(one) or one.state in ["rising","walk"]:
			continue
		# Something to say to the player, by themselves.
		if gap < 3.2 and one.mind.spoke <= 0.0 and tags and one.shown:
			one.mind.spoke = _rng.randf_range(35.0,90.0)*(1.4-one.mind.nature.chatty)
			if one.comes or _rng.randf() < .35+one.mind.nature.chatty*.6:
				one.say(Talk.remark(one.mind,world(one)))
				one.avatar.look_at_point(player.global_position+Vector3.UP*1.6,4.0)
				one.comes = false
				one.greeted = maxf(one.greeted,20.0)
			continue
		if one.mind.chat <= 0.0 and one.action != "dance":
			for other in people:
				if other != one and other.mind.chat <= 0.0 and other.state in ["stay","sitting"] and not other.busy and not other.held and not _talks(other) and other.action != "dance" and other.follows <= 0.0 and other.global_position.distance_to(one.global_position) < 4.6:
					var who: Array = [one,other]
					for third in people:
						if third not in who and third.state in ["stay","sitting"] and third.action != "dance" and not third.busy and not third.held and not third.speaking() and not _talks(third) and third.follows <= 0.0 and third.global_position.distance_to(other.global_position) < 4.0 and _rng.randf() < .6:
							who.append(third)
							break
					_chats.append({"who":who, "lines":Talk.exchange(one.mind,other.mind,world(one),who[2].mind if who.size() > 2 else null), "left":.2})
					break

func _talks(one: Resident) -> bool:
	return _chats.any(func(chat): return one in chat.who)

func _go_on(chat: Dictionary, delta: float) -> void:
	var a: Resident = chat.who[0]
	var b: Resident = chat.who[1]
	var over: bool = false
	for one: Resident in chat.who:
		over = over or one.busy or one.held or one.state in ["walk","rising"]
	if not over:
		for one: Resident in chat.who:
			one.left = maxf(one.left,1.5)
			if one != a:
				one.look_to = a.global_position
		a.look_to = b.global_position
		chat.left -= delta
		if chat.left <= 0.0:
			if chat.lines.is_empty():
				over = true
			else:
				var next: Array = chat.lines.pop_front()
				var one: Resident = chat.who[next[0]]
				chat.left = 1.7+next[1].length()*.055
				for other: Resident in chat.who:
					if other != one:
						other.hush()
						if other.shown:
							other.avatar.listen(chat.left)
							other.avatar.look_at_point(one.global_position+Vector3.UP*1.55,chat.left)
							if _rng.randf() < .45:
								other.avatar.react(["nod","nod","tilt","smile","laugh","think"][_rng.randi()%6])
				one.say(next[1])
	if over:
		for one: Resident in chat.who:
			one.look_to = Vector3.INF
		_chats.erase(chat)

## Somebody who knows the player and longs for company walks up to them by themselves.
func _come_over(one: Resident) -> void:
	if one == people[0]:
		_visit_left -= .5
	if one.comes and (one.state != "walk" or one.follows > 0.0):
		one.comes = one.follows <= 0.0 and one.global_position.distance_to(player.global_position) < 3.2
	if _visit_left > 0.0 or not tags or one.state != "stay" or one.follows > 0.0 or _talks(one) or one.speaking() or one.action == "dance":
		return
	if not player or not player.is_inside_tree() or one.mind.needs.company < .45 or one.mind.know().talks < 1:
		return
	var to := player.global_position-one.global_position
	to.y = 0.0
	if to.length() < 3.2 or to.length() > 13.0 or _rng.randf() > .12:
		return
	var cell := _open_cell(player.global_position-to.normalized()*1.7)
	if cell == Vector2i.MAX:
		return
	var at := grid.get_point_position(cell)
	var goal := Vector3(at.x,0,at.y)
	var line := _route(one.global_position,goal)
	if line.size() > 1:
		_visit_left = _rng.randf_range(70.0,130.0)
		one.mind.spoke = 0.0
		one.comes = true
		one.walk(line,{"stand":goal, "at":goal, "yaw":atan2(-to.x,-to.z), "act":"idle", "tag":"with you"})

## Somebody who was asked along stays close to the player for a while.
func _keep_up(one: Resident) -> void:
	if one.follows <= 0.0:
		one.pace = Resident.PACE
		one.look_at_player = false
		return
	one.follows -= .5
	if not player or not player.is_inside_tree() or one.state in ["sitting","rising"]:
		return
	var to := player.global_position-one.global_position
	to.y = 0.0
	one.look_at_player = one.state == "stay"
	one.left = maxf(one.left,2.0)
	one.pace = clampf(Resident.PACE+(to.length()-2.0)*.55,Resident.PACE,3.6)
	if to.length() < 2.1 or (one.state == "walk" and one.path.size() > 0 and one.path[-1].distance_to(Vector3(player.global_position.x,0,player.global_position.z)) < 2.2):
		return
	var cell := _open_cell(player.global_position-to.normalized()*1.4)
	if cell == Vector2i.MAX:
		return
	var at := grid.get_point_position(cell)
	var goal := Vector3(at.x,0,at.y)
	var line := _route(one.global_position,goal)
	if line.size() > 1:
		one.walk(line,{"stand":goal, "at":goal, "yaw":one.facing, "act":"idle", "tag":"with you"})

## What a resident agreed to do: "follow", "stay", "sit" or "dance".
func wish(one: Resident, what: String) -> void:
	match what:
		"follow":
			one.follows = 150.0
			if one.state == "sitting":
				one.left = 0.0
				_leave(one)
		"stay":
			one.follows = 0.0
		"dance":
			if one.state == "stay":
				one.action = "dance"
				one.left = 14.0
		"sit":
			one.follows = 0.0
			var best := {}
			for s: Dictionary in _spots:
				if s.act == "sit" and not taken.has(s.seat) and absf(room.seats[s.seat].at.y-.48) <= .12 and (best.is_empty() or s.stand.distance_to(one.global_position) < best.stand.distance_to(one.global_position)):
					best = s
			if best and one.state == "stay":
				var line := _route(one.global_position,best.stand)
				if line.size() > 1:
					one.walk(line,best)


## One step of everyday life. Tests call it directly.
func advance(delta: float) -> void:
	var seen := player.global_position if player and player.is_inside_tree() else Vector3.INF
	for one in people:
		var near := one.global_position.distance_to(seen) if seen.is_finite() else INF
		if near < 3.0 and one.greeted <= 0.0 and one.follows <= 0.0 and not one.busy and one.grounded() and one.action != "dance":
			one.greet = 2.2
			one.greeted = 50.0
		var ahead := _ahead(one)
		var blocked := ahead.is_finite()
		if blocked and one.greet <= 0.0 and not one.busy:
			_wait(one,delta)
		elif one.speed > .4:
			one.stuck = 0.0
			one.tries = 0
		var before := one.global_position
		var there: bool = one.step(delta,blocked,seen if seen.is_finite() else one.global_position)
		if one.grounded() and _bumps(one,before):
			# Two routes met faster than either saw the other: wait, then go around.
			one.global_position = before
			one.speed = 0.0
			_wait(one,delta)
			continue
		if there:
			arrived.emit(one.person.id,one.spot)
			_settle(one)
		if near < APART and one.state == "stay" and not one.busy:
			one.greet = 0.0
			one.left = 0.0      # the player is standing in the same place
		elif one.state == "rising" and near < 3.0 and "player" not in taken.values() and one.standing_place().distance_to(Vector3(seen.x,0,seen.z)) < APART_PLAYER and not taken.has(one.seat):
			one.settle_back()   # the player has just stepped in front of the seat
			taken[one.seat] = one.person.id
			one.left = 1.5
		if not one.busy and one.greet <= 0.0 and one.state in ["stay","sitting"]:
			one.left -= delta
			if one.left <= 0.0:
				_leave(one)


func _bumps(one: Resident, before: Vector3) -> bool:
	for other in people:
		if other != one and _closes_in(one.global_position,before,other.footing(),APART):
			return true
	return player and player.is_inside_tree() and "player" not in taken.values() and _closes_in(one.global_position,before,Vector3(player.global_position.x,0,player.global_position.z),APART_PLAYER)


func _closes_in(now: Vector3, before: Vector3, at: Vector3, least: float) -> bool:
	return at.is_finite() and now.distance_to(at) < least and now.distance_to(at) < before.distance_to(at)-.0001


func _process(delta: float) -> void:
	if _dressing:
		_breath.emit()
		return
	_rank -= delta
	if _rank <= 0.0:
		_rank = .2
		_show_nearest()
	for one in people:
		one.animate(delta)


## At most five skinned residents are drawn; those already on screen are kept.
func _show_nearest() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var eye := camera.global_position
	var ranked: Array = []
	var talker: Resident
	var closest: Resident
	for one in people:
		if one.busy:
			talker = one
		if player and one.shown and (not closest or one.global_position.distance_squared_to(player.global_position) < closest.global_position.distance_squared_to(player.global_position)):
			closest = one
	for one in people:
		var gap := one.global_position.distance_to(eye)
		var inside := false
		for up in [.1,1.0,1.8]:
			inside = inside or camera.is_position_in_frustum(one.global_position+Vector3.UP*up)
		inside = inside or gap < 2.5
		if talker and one != talker:
			# Nobody stands between the camera and a conversation.
			var middle := (talker.global_position+player.global_position)*.5+Vector3.UP if player else talker.global_position
			var feet := one.global_position+Vector3.UP
			if Geometry3D.get_closest_point_to_segment(feet,eye,middle).distance_to(feet) < 1.0 or gap < 1.6:
				inside = false
		one.every = 1 if gap < 6.0 else (2 if gap < 11.0 else 4)
		if inside:
			ranked.append([gap-(2.5 if one.shown else 0.0)-(100.0 if one.busy else 0.0),one,gap])
		else:
			one.shown = false
		if player:
			one.set_near(one == closest and not talker and tags and one.global_position.distance_to(player.global_position) < 4.5)
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in ranked.size():
		ranked[i][1].shown = i < mini(limit,MAX_VISIBLE)
		ranked[i][1].set_shadow(i < 2 and ranked[i][2] < 7.0)


# ------------------------------------------------------------------- queries
## The closest resident within reach of a point: {"id", "name", "distance", "node"} or {}.
func resident_near(at: Vector3, reach := 2.2) -> Dictionary:
	var best := {}
	for one in people:
		var gap := Vector2(one.global_position.x-at.x,one.global_position.z-at.z).length()
		if gap < reach and gap < best.get("distance",INF):
			best = {"id":one.person.id,"name":one.person.name,"distance":gap,"node":one}
	return best


## The resident under a screen position, for tapping.
func resident_at(screen: Vector2, reach := 9.0) -> Resident:
	var camera := get_viewport().get_camera_3d()
	var from := camera.project_ray_origin(screen)
	var to := from+camera.project_ray_normal(screen)*(reach+8.0)
	var best: Resident
	var least := .42
	for one in people:
		if not one.shown or (player and one.global_position.distance_to(player.global_position) > reach):
			continue
		var points := Geometry3D.get_closest_points_between_segments(from,to,one.global_position+Vector3.UP*.2,one.global_position+Vector3.UP*1.7)
		var gap := points[0].distance_to(points[1])
		if gap < least:
			least = gap
			best = one
	return best


## A free seat close to a point, as an index into room.seats, or -1.
func seat_near(at: Vector3, reach := 1.25) -> int:
	var best := -1
	if not "seats" in room:
		return best   # a home has its own seats
	for i: int in room.seats.size():
		if taken.has(i):
			continue
		var seat: Vector3 = room.seats[i].at
		var gap := Vector2(seat.x-at.x,seat.z-at.z).length()
		if gap < reach:
			reach = gap
			best = i
	return best
