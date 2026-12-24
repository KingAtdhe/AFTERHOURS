extends "res://play/round.gd"
## A treasure hunt through the places: each clue names a stop, the rest is warm and cold.
## Three finds and then the chest. It goes on after travelling, behind other screens and
## on another day: where one is lives in the save ("hunt_seed", "hunt_step").
const STEPS := 4
const REACH := 1.25
const NEAR := 6.5                # the hidden thing is this close to the stop, at most
const PLACES := {"downtown":["Downtown",{"Café Sol":Vector3(-9,0,-8),"Luma":Vector3(10,0,-8),"West Pier":Vector3(-11,0,6),"After Dark":Vector3(0,0,-14)}],
	"coast":["the Coastline",{"Tide Club":Vector3(-10,0,-4),"Coral Beach":Vector3(10,0,-5),"Sun Deck":Vector3(0,0,-11)}],
	"roof":["Halcyon Roof",{"Glass Pool":Vector3(0,0,-5.1),"Fire Lounge":Vector3(-6.4,0,1.2),"Lantern Garden":Vector3(9.4,0,3.4)}]}
const CLUES := ["Somebody dropped a brass button near %s.","The next piece was seen close to %s.","A torn map points to %s.","The chest itself. It must be around %s."]
const HEAT := [[2.4,"Burning hot",Color("ff5a4d")],[4.2,"Hot",Color("ff8a4d")],[7.0,"Warm",Color("ffc04d")],[11.0,"Cool",Color("9fd0e8")],[18.0,"Cold",Color("6fa8e8")],[9999.0,"Ice cold",Color("8f9cff")]]
var travels := true
var quits_on_back := false
var holding := false
var step_ := 0
var seed_ := 0
var district := ""               # where the thing is
var stop := ""
var spot := Vector3.INF
var stage := "search"            # search, dig, found
var time := 0.0
var _clue: Label
var _word_: Label
var _bar_: Kit.Bar
var _go: Button
var _dig: Button
var _beep := 1.0
var _thing: Node3D
var _last := INF
var _trend := 0.0
var _glint: Node3D


func _init() -> void:
	roaming = true


func begin() -> void:
	var life = game.profile.life
	seed_ = int(life.stats.get("hunt_seed",0))
	if seed_ == 0:
		seed_ = dice.randi_range(1,9_000_000)
		life.stats["hunt_seed"] = seed_
		life.stats["hunt_step"] = 0
		life.stats["hunt_from"] = maxi(0,PLACES.keys().find(game.district))
	step_ = clampi(int(life.stats.get("hunt_step",0)),0,STEPS-1)
	var column := card("Treasure hunt",400.0)
	_clue = Kit.text(column,"",18,Kit.IVORY)
	_clue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clue.custom_minimum_size = Vector2(368,46)
	_word_ = Kit.text(column,"",20,Kit.IVORY,true)
	_bar_ = Kit.Bar.new(12)
	column.add_child(_bar_)
	_go = Kit.button(column,"",func() -> void: game._ride(district),true,18)
	_dig = Kit.button(ui,"Look here",func() -> void: _look_here(),true,21)
	_dig.custom_minimum_size = Vector2(210,68)
	Kit.place(_dig,Rect2(-105,-268,210,68),Vector2(.5,1))
	_dig.hide()
	_glint = MeshInstance3D.new()
	_glint.mesh = QuadMesh.new()
	_glint.mesh.size = Vector2(.30,.30)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var glow := GradientTexture2D.new()
	glow.gradient = Gradient.new()
	glow.gradient.colors = PackedColorArray([Color(1,.95,.6,.95),Color(1,.8,.3,0)])
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(.5,.5)
	glow.fill_to = Vector2(1,.5)
	glow.width = 48
	glow.height = 48
	mat.albedo_texture = glow
	_glint.mesh.material = mat
	_glint.hide()
	set_.add_child(_glint)
	_next_place()


## Where the present step leads: always the same for one hunt, whatever happens between.
func _next_place() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = seed_*31+step_*7919
	var ids := PLACES.keys()
	var from := int(game.profile.life.stats.get("hunt_from",0))
	district = ids[(from+[0,1,2,0][step_])%ids.size()]
	var stops: Dictionary = PLACES[district][1]
	stop = stops.keys()[luck.randi()%stops.size()]
	_clue.text = "%d / %d   "%[step_+1,STEPS]+CLUES[step_]%stop
	spot = Vector3.INF
	stage = "search"
	_last = INF


## The hiding place is chosen on ground where one can walk, once that is known.
func _hide() -> void:
	var crowd = game.locals.residents
	if not is_instance_valid(crowd) or not crowd.grid: return
	var luck := RandomNumberGenerator.new()
	luck.seed = seed_*17+step_*104729
	var middle: Vector3 = PLACES[district][1][stop]
	for k in 60:
		var at := middle+Vector3(luck.randf_range(-NEAR,NEAR),0,luck.randf_range(-NEAR,NEAR))
		if at.distance_to(middle) < 1.8 or at.distance_to(middle) > NEAR or not crowd.walkable(at) or not games.free_at(at): continue
		spot = at
		return
	var cell: Vector2i = crowd._open_cell(middle)
	if cell != Vector2i.MAX:
		var flat: Vector2 = crowd.grid.get_point_position(cell)
		spot = Vector3(flat.x,0,flat.y)


## The player goes somewhere else; the hunt comes along.
func left() -> void:
	if holding: _stand_up()
	stage = "search"
	spot = Vector3.INF
	if is_instance_valid(_thing): _thing.queue_free()
	_glint.hide()


func _process(delta: float) -> void:
	ui.visible = game.screen == "game"
	if game.screen == "game": super(delta)


func step(delta: float) -> void:
	time += delta
	match stage:
		"dig":
			if time > .55 and time-delta <= .55: sound("snow_pack",null,-4)
			if time > 1.25: _found()
			return
		"found":
			if is_instance_valid(_thing):
				_thing.position.y = lerpf(_thing.position.y,spot.y+(.0 if step_ == STEPS-1 else 1.05),1.0-exp(-5.0*delta))
				if step_ < STEPS-1: _thing.rotation.y += delta*2.4
			if time > (3.2 if step_ == STEPS-1 else 1.9): _on()
			return
	var here: bool = game.district == district
	_go.visible = not here
	_go.text = "Go to %s"%PLACES[district][0]
	_bar_.visible = here
	_word_.visible = here
	_dig.hide()
	if not here: return
	if not spot.is_finite():
		_hide()
		_word_.text = "Looking around..."
		return
	var at: Vector3 = game.player.global_position
	var gap := Vector2(at.x-spot.x,at.z-spot.z).length()
	for row: Array in HEAT:
		if gap <= row[0]:
			_trend = lerpf(_trend,(_last-gap)/maxf(delta,.001) if is_finite(_last) else 0.0,.08)
			_word_.text = row[1]+("   ·   warmer" if _trend > .25 else "   ·   colder" if _trend < -.25 else "")
			_word_.add_theme_color_override("font_color",row[2])
			_bar_.tint = row[2]
			break
	_last = gap
	_bar_.ratio = clampf(1.0-gap/18.0,.03,1.0)
	_beep -= delta
	if _beep <= 0.0:
		_beep = clampf(gap*.16,.22,1.8)
		if gap < 11.0: sound("tap",null,-10.0)
	_glint.visible = gap < 3.4
	_glint.global_position = spot+Vector3.UP*(.12+.03*sin(clock*3.0))
	_glint.scale = Vector3.ONE*(.7+.45*absf(sin(clock*4.0)))
	_dig.visible = gap < REACH


func _look_here() -> void:
	if stage != "search" or not spot.is_finite(): return
	stage = "dig"
	time = 0.0
	_dig.hide()
	_glint.hide()
	holding = true
	var one := Figure.new()
	one.setup(game,game.player,true)
	var to: Vector3 = spot-game.player.global_position
	one.stand(game.player.global_position,atan2(-to.x,-to.z) if Vector2(to.x,to.z).length() > .15 else game.player.facing)
	people = [one]
	one.play("snow_scoop",1.0,.2)
	game.player.active = false
	# A still picture from a free side: the player's own camera may be behind a hedge.
	var focus: Vector3 = one.place+Vector3.UP*1.0
	var eye := clear_view(focus,one.forward(),[.6,-.6,1.2,-1.2,0.0,2.0,-2.0,PI],2.7,.55)
	game.stage.fov = 46
	game.stage.look_at_from_position(eye,focus)
	game.stage.make_current()


func _found() -> void:
	stage = "found"
	time = 0.0
	var life = game.profile.life
	if step_ < STEPS-1:
		_thing = Props.make(["find_key","find_gem","find_bottle"][step_])
		set_.add_child(_thing)
		_thing.position = spot+Vector3.UP*.1
		_thing.scale = Vector3.ONE*2.2
		sound("confirm")
		word("Found! %d of %d"%[step_+1,STEPS],Kit.LIME,1.6)
		life.stats["hunt_step"] = step_+1
		game._save()
	else:
		_thing = Props.model("treasure_chest")
		if not _thing: _thing = Props.make("chest")
		set_.add_child(_thing)
		_thing.position = spot+people[0].forward()*.55+Vector3.DOWN*.5
		_thing.rotation.y = people[0].yaw
		sound("chest")
		word("The chest!",Kit.GOLD,2.6)
	people[0].act("celebrate")


func _stand_up() -> void:
	holding = false
	for one: Figure in people: one.release(false)
	people.clear()
	if game.screen == "game":
		game.player.active = true
		game.player.camera.make_current()


func _on() -> void:
	_stand_up()
	if is_instance_valid(_thing): _thing.queue_free()
	if step_ < STEPS-1:
		step_ += 1
		_next_place()
		return
	var life = game.profile.life
	for key in ["hunt_seed","hunt_step","hunt_from"]: life.stats.erase(key)
	end({"won":true,"score":0,"title":"The treasure is yours","stars":3,"lines":["Four finds in three places."],"back":false})


func close(back := true) -> void:
	holding = false
	super(back)
	if game.screen == "game": game.player.active = true


func demo(_delta: float, skill: float) -> void:
	if stage == "search" and skill > .5:
		if game.district != district: game._travel(district)
		elif spot.is_finite():
			var at: Vector3 = game.player.global_position
			var to := spot-at
			to.y = 0
			game.player.global_position += to.limit_length(4.0)      # over hedges too
			if _dig.visible: _look_here()
