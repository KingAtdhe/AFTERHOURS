extends "res://play/round.gd"
## The photo of the day: a subject with a few conditions. A list shows what the picture
## holds at this moment, and the ordinary photo button takes it. Every condition is
## measured in the scene: who is in the frame, not covered, what they are doing, the hour.
const Residents := preload("res://world/residents.gd")
const Cast := preload("res://world/resident_cast.gd")
const PLACES := {"downtown":"Downtown","coast":"the Coastline","roof":"Halcyon Roof"}
## Things worth a picture: [district, point, how close at most, name].
const SIGHTS := {"fountain":["downtown",Vector3(0,1.1,-2),15.0,"the fountain"],"club":["downtown",Vector3(0,3.35,-11.8),16.0,"the After Dark sign"],"cafe":["downtown",Vector3(-10,3.6,-11.4),15.0,"the Café Sol sign"],"cart":["downtown",Vector3(10.6,1.4,3),10.0,"the food cart"],
	"net":["coast",Vector3(12.0,1.9,7.4),14.0,"the volleyball net"],"bar":["coast",Vector3(-11.0,1.4,-4.6),14.0,"the Tide Club"],"pool":["roof",Vector3(0,.1,-9.0),14.0,"the pool"],"fire":["roof",Vector3(-9.2,.6,2.0),12.0,"the fire"]}
## [title, district or "", [conditions]]
const TASKS := [["Company at the fountain","downtown",["see:fountain","people:2"]],["The night has a name","downtown",["see:club","hour:19-5","me:dance"]],["Coffee break","downtown",["see:cafe","people:1"]],
	["A portrait","",["close:1"]],["Taking it easy","",["sitting:1","people:1"]],["Hello, sea!","coast",["towards:sea","me:hands"]],["By the net","coast",["see:net","people:1"]],["Bar with a view","coast",["see:bar","people:2"]],
	["Warm company","roof",["see:fire","people:2"]],["Blue hour, blue water","roof",["see:pool","hour:17-21"]],["Three of a kind","",["people:3"]],["Wave with me","",["people:1","me:wave"]],["Lunch on wheels","downtown",["see:cart","people:1"]]]
var travels := true
var quits_on_back := false
var task: Array = []
var _rows: Array[Label] = []
var _go: Button
var _look_in := 0.0
var _met: Array = []


func _init() -> void:
	roaming = true


static func of_day(day: int) -> Array:
	return TASKS[posmod(day*5+3,TASKS.size())]


func begin() -> void:
	task = of_day(int(game.profile.life.stats.get("day",0)))
	var column := card("Photo of the day",400.0)
	Kit.text(column,task[0],22,Kit.IVORY,true)
	for condition: String in task[2]:
		_rows.append(Kit.text(column,words(condition),17,Kit.MUTED))
	Kit.text(column,"Take it with the Photo button.",16,Kit.MUTED)
	_go = Kit.button(column,"Go to %s"%PLACES.get(task[1],""),func() -> void: game._ride(task[1]),true,18)


static func words(condition: String) -> String:
	var parts := condition.split(":")
	match parts[0]:
		"see": return "Shows "+SIGHTS[parts[1]][3]
		"people": return "%s in it"%["","At least one resident","At least two residents","At least three residents"][int(parts[1])]
		"close": return "One resident, close up, face to the camera"
		"sitting": return "Somebody sitting down"
		"hour": return "In the evening light" if parts[1] == "17-21" else "After dark"
		"towards": return "The open sea behind"
		"me": return {"dance":"You, dancing","hands":"You, with your hands up","wave":"You, waving"}[parts[1]]
	return condition


func left() -> void:
	pass


func _process(delta: float) -> void:
	ui.visible = game.screen == "game"
	if game.screen == "game": super(delta)


func step(delta: float) -> void:
	_go.visible = task[1] != "" and game.district != task[1]
	_look_in -= delta
	if _look_in > 0.0: return
	_look_in = .25
	_met = check()
	for k in mini(_rows.size(),_met.size()):
		_rows[k].text = ("✓  " if _met[k] else "·   ")+words(task[2][k])
		_rows[k].add_theme_color_override("font_color",Kit.LIME if _met[k] else Kit.IVORY)


# --------------------------------------------------- what is really in the picture

func check() -> Array:
	return task[2].map(func(condition: String) -> bool: return holds_true(condition))


## thick: how much in front of the point may belong to the thing itself.
func _in_view(point: Vector3, reach: float, thick := .7) -> bool:
	var eye: Camera3D = game.get_viewport().get_camera_3d()
	if not eye or eye.is_position_behind(point) or eye.global_position.distance_to(point) > reach: return false
	var flat := eye.unproject_position(point)
	var size: Vector2 = game.get_viewport().get_visible_rect().size
	if not Rect2(size*.04,size*.92).has_point(flat): return false
	var way := point-eye.global_position
	var ray := PhysicsRayQueryParameters3D.create(eye.global_position,point-way.normalized()*minf(thick,way.length()*.4),1,[game.player.get_rid()])
	return game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Residents whose head and hips can be seen.
func seen() -> Array:
	var crowd = game.locals.residents
	if not is_instance_valid(crowd): return []
	return crowd.people.filter(func(one) -> bool:
		if not one.shown or not one.visible: return false
		var tall := 1.15 if one.state == "sitting" else 1.6
		return _in_view(one.global_position+Vector3.UP*tall,13.0) and _in_view(one.global_position+Vector3.UP*.8,13.0))


func holds_true(condition: String) -> bool:
	var parts := condition.split(":")
	var eye: Camera3D = game.get_viewport().get_camera_3d()
	if not eye: return false
	match parts[0]:
		"see":
			var sight: Array = SIGHTS[parts[1]]
			return game.district == sight[0] and _in_view(sight[1],sight[2],2.2)
		"people": return seen().size() >= int(parts[1])
		"sitting": return seen().any(func(one): return one.state == "sitting")
		"close":
			return seen().any(func(one):
				var to: Vector3 = eye.global_position-one.global_position
				var face: Vector3 = -one.global_basis.z
				return to.length() < 5.2 and Vector2(face.x,face.z).normalized().dot(Vector2(to.x,to.z).normalized()) > .55)
		"hour":
			var span := parts[1].split("-")
			var hour: float = game.room.hour
			var from := float(span[0])
			var until := float(span[1])
			return hour >= from and hour < until if from < until else hour >= from or hour < until
		"towards": return game.district == "coast" and -eye.global_basis.z.z < -.62 and game.player.global_position.z < -4.0
		"me":
			var doing: String = game.action
			return _in_view(game.player.global_position+Vector3.UP*1.5,9.0) and {"dance":doing.begins_with("dance"),"hands":doing in ["cheer","celebrate","dance_hands_up","stretch"],"wave":doing == "wave"}[parts[1]]
	return false


## main.gd says that a picture was taken, while the camera still stands there.
func snapped() -> void:
	if check().all(func(met): return met):
		sound("levelup",null,-6)
		end({"won":true,"score":0,"title":"That is the picture","stars":3,"lines":[task[0]]+task[2].map(words)+["It is in your photo album."],"back":false})
	else:
		var missing := []
		var now := check()
		for k in now.size():
			if not now[k]: missing.append(words(task[2][k]).to_lower())
		game.sheet.flash("Still missing: "+missing[0])
