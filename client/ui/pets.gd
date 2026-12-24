extends RefCounted
## Pages about pets in the side sheet: who lives here, adopting, and looks and name.
const Kit := preload("res://ui/kit.gd")

static func list(game: Node) -> void:
	var pets = game.pets
	var sheet = game.sheet
	sheet.open("My pets")
	for i in pets.mine().size():
		var one: Dictionary = pets.mine()[i]
		var about: bool = i == int(game.profile.pet.now)
		sheet.button(sheet.column,"%s   ·   %s   ·   %s"%[one.name,pets.KINDS[one.kind].title,"with you" if about else "asleep in the back room"],care.bind(game,i),about)
	if pets.mine().size() < pets.MAX_PETS:
		sheet.button(sheet.column,"Adopt a pet" if not pets.has_pet() else "Adopt another pet",shelter.bind(game,0),not pets.has_pet())
	sheet.button(sheet.column,"Back",game._journal)

## One animal at a time, alive, in front of the camera.
static func shelter(game: Node, index: int) -> void:
	var pets = game.pets
	var kinds: Array = pets.KINDS.keys()
	index = posmod(index,kinds.size())
	var kind: String = kinds[index]
	var data: Dictionary = pets.KINDS[kind]
	var sheet = game.sheet
	sheet.open("Adopt")
	_show(sheet,{"kind":kind,"coat":"","collar":""})
	sheet.label(data.title,22)
	var line: Label = sheet.label(data.line,17,Kit.MUTED)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 410
	var row: HBoxContainer = sheet.row()
	sheet.button(row,"Previous",shelter.bind(game,index-1))
	sheet.button(row,"Next",shelter.bind(game,index+1))
	var name: LineEdit = sheet.field(sheet.column,pets.NAMES[kind].pick_random(),"Name",14)
	var cost: int = pets.price(kind)
	var closed: bool = game.profile.life.level() < int(data.get("level",1))
	sheet.button(sheet.column,"Opens at level %d"%data.level if closed else "Take home   ·   %s"%("free, the first one" if cost == 0 else "%d Credits"%cost),func() -> void:
		var problem: String = pets.adopt(kind,name.text)
		if problem:
			sheet.flash(problem)
			return
		game.audio.play("purchase")
		care(game,game.profile.pet.now),not closed)
	sheet.button(sheet.column,"Back",list.bind(game))

static func care(game: Node, index: int) -> void:
	var pets = game.pets
	var one: Dictionary = pets.mine()[index]
	var data: Dictionary = pets.KINDS[one.kind]
	var sheet = game.sheet
	if game.screen == "game":
		game._pause("pets")
	sheet.open(one.name)
	_show(sheet,one)
	var next := 0
	for step: Array in pets.BONDS:
		if step[0] > int(one.trust) and next == 0:
			next = step[0]
	sheet.label("%s   ·   %s"%[data.title,pets.bond(one)[1]],18)
	if next:
		var bar := Kit.Bar.new(8)
		bar.ratio = clampf(float(one.trust)/next,.02,1.0)
		sheet.column.add_child(bar)
	_dots(sheet,"Coat",data.coats,one.coat,func(id: String) -> void:
		one.coat = id
		_changed(game,index))
	if pets.Body.COLLARS.has(one.kind):
		_dots(sheet,"Collar",pets.COLLARS,one.collar,func(id: String) -> void:
			one.collar = id
			_changed(game,index))
	var row: HBoxContainer = sheet.row()
	var name: LineEdit = sheet.field(row,one.name,"Name",14)
	sheet.button(row,"Rename",func() -> void:
		one.name = pets.clean_name(name.text,one.name)
		_changed(game,index)
		sheet.flash("Hello, "+one.name))
	sheet.button(sheet.column,"Comes along outdoors" if one.with else "Stays at home when you go out",func() -> void:
		one.with = not one.with
		if game.district != "home":
			pets.enter(game.district,game.room)
		_changed(game,index),one.with)
	if index != int(game.profile.pet.now):
		sheet.button(sheet.column,"Let %s out to play"%one.name,func() -> void:
			pets.choose(index)
			care(game,index),true)
	row = sheet.row()
	sheet.button(row,"All pets",list.bind(game))
	sheet.button(row,"Done",game._play,true)

static func _changed(game: Node, index: int) -> void:
	game.pets.show_look()
	game.pets.changed.emit()
	game._save()
	care(game,index)

static func _dots(sheet: Node, title: String, list_: Dictionary, now: String, picked: Callable) -> void:
	sheet.label(title,17,Kit.MUTED)
	var row: HBoxContainer = sheet.row()
	row.add_theme_constant_override("separation",5)
	for id: String in list_:
		var dot := Button.new()
		dot.custom_minimum_size = Vector2(48,56)
		dot.focus_mode = Control.FOCUS_NONE
		var shade: String = list_[id][1]
		var face := Kit.box(Color(shade) if shade else Color("272c3d"),24,0,Kit.LIME if id == now else Color("fff9eb44"))
		for state in ["normal","hover","pressed"]:
			dot.add_theme_stylebox_override(state,face)
		if shade == "":
			dot.text = "—"
		dot.pressed.connect(func() -> void:
			sheet.flash(list_[id][0])
			picked.call(id))
		row.add_child(dot)

## The animal itself in a small window of its own.
static func _show(sheet: Node, one: Dictionary) -> void:
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.custom_minimum_size = Vector2(414,150)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.column.add_child(frame)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	frame.add_child(view)
	var world := WorldEnvironment.new()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("272c3d")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color("f3efff")
	air.ambient_light_energy = .5
	world.environment = air
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-35,0)
	sun.light_energy = .55
	sun.light_color = Color("fff0dd")
	view.add_child(sun)
	var pet = load("res://world/pet_body.gd").new()
	view.add_child(pet)
	pet.setup(one.kind)
	var pets := load("res://world/pets.gd") as GDScript
	var known: Dictionary = pets.get_script_constant_map()
	var coat: String = known.KINDS[one.kind].coats[one.coat][1]
	if coat:
		pet.dye(Color(coat))
	var band: String = known.COLLARS[one.collar][1]
	if band:
		pet.collar(Color(band))
	pet.rotation.y = .7
	pet.plant()
	var size: float = {"cat":.82,"dog":1.30,"rabbit":.66,"ferret":.72,"tortoise":.50}[one.kind]
	var camera := Camera3D.new()
	camera.fov = 24
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0,.42,1.55)*size,Vector3(0,.19,0)*size)
	var life := Timer.new()
	life.wait_time = 3.2
	life.autostart = true
	view.add_child(life)
	life.timeout.connect(func() -> void: pet.pose = ["stand","sit","stand","happy","lie","play"].pick_random())
	var tick := Tick.new()
	tick.pet = pet
	view.add_child(tick)

class Tick extends Node:
	var pet: Node3D
	func _process(delta: float) -> void:
		pet.wag = .5
		pet.look = Vector3(0,.4,2)
		pet.animate(delta)
