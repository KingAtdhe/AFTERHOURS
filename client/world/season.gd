extends RefCounted
## Winter in the city. By itself it follows the calendar of the device: snow from
## 1 December to 28 February, New Year's lights from 27 December to 6 January. The
## settings can keep it always on or always off ("winter" in the save, profile.gd).
const MODES := ["auto","on","off"]
const TITLES := {"auto":"By the calendar","on":"Always snow","off":"Never"}
const FIR := "2f5a3c"
const SNOW := "f1f6ff"
static var mode := "auto"
static var forced_date := {}     # for tests and pictures: {"month", "day", "year"}


static func today() -> Dictionary:
	return forced_date if forced_date else Time.get_datetime_dict_from_system()


static func winter() -> bool:
	return mode == "on" or mode == "auto" and today().month in [12,1,2]


static func new_year() -> bool:
	var now := today()
	return winter() and (now.month == 12 and now.day >= 27 or now.month == 1 and now.day <= 6)


static func next_mode() -> void:
	mode = MODES[(MODES.find(mode)+1)%MODES.size()]


## Everything that is added to Downtown; city.gd calls it before its batches are made.
static func dress(city: Node3D) -> void:
	_caps(city)
	_plaza(city)
	_fronts(city)
	city._snowfall(150)
	if new_year():
		_party(city)


## Snow that stays where nobody walks or sweeps.
static func _caps(city: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for side in [-1,1]:
		for z in [-5.0,4.0]:
			var p := Vector3(side*5.7,0,z)
			for i in 9:
				city._piece("leaf",p+Vector3(rng.randf_range(-1.6,1.6),.64,rng.randf_range(-.52,.52)),Vector3(rng.randf_range(.6,1.1),.20,rng.randf_range(.4,.6)),SNOW)
			city._piece("leaf",p+Vector3(-side*1.6,3.42,0),Vector3(.30,.14,.30),SNOW)
		for z in [-1.0,6.0]:
			city._piece("leaf",Vector3(side*3.4,2.92,z),Vector3(.30,.12,.60),SNOW)
		for z in [-2.0,8.0]:
			city._piece("leaf",Vector3(side*9.5,.62,z),Vector3(.62,.26,1.7),SNOW)
	# Drifts along the railings and in the corners.
	for i in 15:
		city._piece("leaf",Vector3(-13.5,.02,-10.8+i*1.55),Vector3(rng.randf_range(.5,.9),rng.randf_range(.25,.5),1.7),SNOW)
		city._piece("leaf",Vector3(-11.4+i*1.75,.02,11.5),Vector3(1.9,rng.randf_range(.25,.5),rng.randf_range(.5,.9)),SNOW)
		city._piece("leaf",Vector3(13.35,.02,-10.6+i*1.5),Vector3(rng.randf_range(.5,.8),rng.randf_range(.25,.5),1.6),SNOW)
	for i in 13:
		city._piece("leaf",Vector3(-13.7,1.07,-11.0+i*1.9),Vector3(.13,.09,1.5),SNOW)
		city._piece("leaf",Vector3(-12.6+i*2.1,1.07,11.7),Vector3(1.6,.09,.13),SNOW)
	# Eaves of the three fronts.
	for i in 11:
		city._piece("leaf",Vector3(-14.7+i*.94,3.30,-9.6),Vector3(1.2,.16,.5),SNOW)
		city._piece("leaf",Vector3(5.2+i*.76,3.62,-10.9),Vector3(.95,.14,.4),SNOW)
		city._piece("leaf",Vector3(-4.2+i*.84,3.84,-11.95),Vector3(1.0,.16,.5),SNOW)


static func _plaza(city: Node3D) -> void:
	var tree := Vector3(-6.6,0,9.0)
	city._prop("town_tree",tree,.6,.72)
	city._pillar(tree,.95,3.0)
	city._prop("gift_pile",tree+Vector3(1.35,0,-.35),.5,.8)
	city._block(tree+Vector3(1.35,.4,-.35),Vector3(.95,.8,.8))
	city._lamp(tree+Vector3(1.0,2.0,-1.4),"ffcf8a",1.3,5.5,.15)
	city._prop("punch_cart",Vector3(9.4,0,10.0),PI-.35)
	city._block(Vector3(9.4,1.1,10.0),Vector3(1.9,2.2,1.4))
	city._lamp(Vector3(9.0,1.9,8.7),"ffb878",1.1,4.0,.1)
	city._prop("ice_foxes",Vector3(6.0,0,8.4),-2.5,.62)
	city._pillar(Vector3(6.0,0,8.4),.8,1.4)
	# The way to the terrace of Café Sol.
	city._prop("winter_arch",Vector3(-9.15,0,-5.7),0.0,1.02)
	for side in [-1,1]:
		city._pillar(Vector3(-9.15+side*1.72,0,-5.7),.42,2.6)
	city._prop("snowman",Vector3(12.0,0,-6.4),-1.0,.9)
	city._pillar(Vector3(12.0,0,-6.4),.45,1.4)


## Fir garlands with small lamps on everything that has a front.
static func _fronts(city: Node3D) -> void:
	var bulbs := []
	var swag := func(a: Vector3, b: Vector3, sag: float, count: int) -> void:
		var last := a
		for i in range(1,count+1):
			var u := float(i)/count
			var p := a.lerp(b,u)+Vector3.DOWN*sag*sin(u*PI)
			city._rod(last,p,.10,FIR)
			city._piece("leaf",p,Vector3(.24,.17,.20),"3d6f49" if i%2 else FIR)
			bulbs.append(p+Vector3(0,-.05,.11))
			last = p
	for x in [-14.6,-12.3,-10.0,-7.7]:
		swag.call(Vector3(x,4.95,-10.62),Vector3(x+2.3,4.95,-10.62),.24,9)
	for i in 3:
		swag.call(Vector3(5.2+i*2.53,4.98,-10.62),Vector3(7.73+i*2.53,4.98,-10.62),.24,10)
	for i in 3:
		swag.call(Vector3(-4.2+i*2.8,3.86,-11.6),Vector3(-1.4+i*2.8,3.86,-11.6),.16,10)
	for side in [-1,1]:
		for z in [-1.0,6.0]:
			for i in 7:
				var a := i*1.9
				var p := Vector3(side*3.4+cos(a)*.075,.9+i*.22,z+sin(a)*.075)
				city._piece("leaf",p,Vector3(.17,.15,.17),FIR)
				if i%2:
					bulbs.append(p+Vector3(cos(a),0,sin(a))*.08)
	# The east wall gets falling stars of light.
	for k in 4:
		var middle := Vector3(13.30,5.0+.7*(k%2),-8.4+k*5.6)
		for i in 5:
			var a := TAU*i/5.0+PI/2
			for r in 6:
				bulbs.append(middle+Vector3(-.05,sin(a),cos(a))*Vector3(1,r*.13+.08,r*.13+.08))
		for i in 7:
			bulbs.append(middle+Vector3(-.05,.65+i*.26,.9+i*.42))
	city._bulbs(bulbs,["ffd59a","ffe9c4","ffd59a","ff9e8a"],.075,.7)


## New Year's week: a clock that counts down over the square, lamps, fireworks.
static func _party(city: Node3D) -> void:
	# Lines of lamps from post to post, all across the square.
	for line: Array in [[Vector3(-3.4,2.95,-1),Vector3(3.4,2.95,6)],[Vector3(3.4,2.95,-1),Vector3(-3.4,2.95,6)],[Vector3(-3.4,2.95,6),Vector3(-6.6,5.2,8.8)],[Vector3(3.4,2.95,-1),Vector3(13.2,5.8,1)],[Vector3(3.4,2.95,6),Vector3(13.2,5.8,4)]]:
		var bulbs := []
		var last: Vector3 = line[0]
		var count := roundi(line[0].distance_to(line[1])*2.0)
		for i in range(1,count+1):
			var u := float(i)/count
			var p: Vector3 = line[0].lerp(line[1],u)+Vector3.DOWN*.45*sin(u*PI)
			city._rod(last,p,.016,"242239")
			bulbs.append(p-Vector3.UP*.06)
			last = p
		city._bulbs(bulbs,["ffd59a","ff8fa4","9fe3dc","ffe9c4"],.10,.6)
	city._box(Vector3(13.26,8.0,0),Vector3(.16,2.0,9.0),"242239")
	var row := []
	for i in 44:
		for y in [6.94,9.06]:
			row.append(Vector3(13.14,y,-4.5+i*.209))
	city._bulbs(row,["ffd59a","ff9e8a"],.09,3.0)
	var words: Label3D = city._sign("",Vector3(13.16,8.45,0),"ffcf66",.0062)
	var digits: Label3D = city._sign("",Vector3(13.16,7.62,0),"fff9eb",.0098)
	for label: Label3D in [words,digits]:
		label.rotation.y = -PI/2
	var tell := func() -> void:
		var left: int = load("res://world/village.gd").new_year_in()
		words.text = "HAPPY NEW YEAR" if left == 0 else "NEW YEAR IN"
		digits.text = "%d"%today().year if left == 0 else ("%d DAY%s  %02d:%02d"%[left/86400,"" if left < 172800 else "S",left%86400/3600,left%3600/60] if left >= 86400 else "%02d:%02d:%02d"%[left/3600,left%3600/60,left%60])
		if left > 0 and left <= 1:
			city.fireworks(Vector3(0,17,-34),30,24.0)
	tell.call()
	var clock := Timer.new()
	clock.wait_time = 1.0
	clock.autostart = true
	clock.timeout.connect(tell)
	city.add_child(clock)
	# After dark somebody always has rockets left.
	var rockets := Timer.new()
	rockets.wait_time = 34.0
	rockets.autostart = true
	rockets.timeout.connect(func() -> void:
		if city.hour > 19.0 or city.hour < 3.0:
			city.fireworks(Vector3(0,17,-36),4,3.0))
	city.add_child(rockets)
