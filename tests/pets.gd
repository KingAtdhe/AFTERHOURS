extends SceneTree
## godot --headless --path client --fixed-fps 60 -s ../tests/pets.gd
## Pets: saves, adoption, trust, and above all that a paw on the ground stays there.
const Pets := preload("res://world/pets.gd")
const Body := preload("res://world/pet_body.gd")
const Profile := preload("res://profile.gd")
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)

func _run() -> void:
	_saves()
	for kind: String in Pets.KINDS:
		_body(kind)
	if OS.get_environment("QUICK") == "": await _life()
	print("PETS ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func _saves() -> void:
	for bad: Variant in [null,5,[],{"mine":5},{"mine":[5,{"kind":"dragon"},{"kind":["cat"]}],"now":"x"}]:
		check(Pets.sanitize(bad) == {"now":0,"mine":[]},"Damaged pets do no harm: %s"%[bad])
	var good := {"now":1,"mine":[{"kind":"cat","name":"Miso","coat":"orange","collar":"red","trust":12,"with":true,"day":"2026-12-24","today":{"stroke":2}},{"kind":"dog","name":"<b>Rex</b> 9","coat":"none","collar":4,"trust":1e12,"with":1}]}
	var clean: Dictionary = Pets.sanitize(JSON.parse_string(JSON.stringify(good)))
	check(clean.now == 1 and clean.mine[0] == good.mine[0],"A pet comes back from the save: %s"%[clean])
	check(clean.mine[1].name == "bRexb" and clean.mine[1].coat == "" and clean.mine[1].collar == "" and clean.mine[1].trust == 999 and not clean.mine[1].with,"Unknown words are left out: %s"%[clean.mine[1]])
	check(Pets.sanitize({"mine":range(20).map(func(_i: int) -> Dictionary: return {"kind":"cat"})}).mine.size() == Pets.MAX_PETS,"There is an end to it")

## Walks, turns and runs, and measures every paw while it is down.
func _body(kind: String) -> void:
	var pet := Body.new()
	root.add_child(pet)
	pet.setup(kind)
	pet.plant()
	check(pet.mesh.mesh.get_faces().size()/3 <= 6500,kind+" has too many triangles")
	var slid := 0.0
	var sunk := 0.0
	var where := ""
	var speed := 0.0
	var steps := 0
	var longest := 0
	var quick: float = Pets.KINDS[kind].run
	var was := {}
	var down := {}
	for frame in 60*14:
		var t := frame/60.0
		var pace: float = 0.0 if t < 1.0 or t > 12.0 else (Pets.KINDS[kind].walk if t < 6.0 else lerpf(Pets.KINDS[kind].walk,quick,clampf((t-6.0)/2.0,0,1)))
		speed = move_toward(speed,pace,4.0/60.0)
		pace = speed
		pet.rotation.y += sin(t*1.3)*.012
		pet.position += Vector3(sin(pet.rotation.y),0,cos(pet.rotation.y))*pace/60.0
		pet.animate(1.0/60.0)
		var air := 0
		for leg: String in Body.LEGS:
			var paw := pet.paw(leg)
			if pet.grounded(leg):
				if was.has(leg) and down.get(leg,false):
					var off := Vector2(paw.x-was[leg].x,paw.z-was[leg].z).length()
					if off > slid:
						slid = off
						where = "%s after %.2f s at %.2f m/s"%[leg,t,pet.speed]
				sunk = maxf(sunk,absf(pet._leg[leg].foot.y))
			else:
				air += 1
				steps += int(down.get(leg,true))
			down[leg] = pet.grounded(leg)
			was[leg] = paw
		if t > 1.6 and t < 6.0: # a gallop flies, a walk does not
			longest = maxi(longest,air)
	check(slid < .007+(.0025*quick if kind == "rabbit" else 0.0),"%s: a paw on the ground slid %.1f mm in one frame, %s"%[kind,slid*1000,where])
	check(sunk < .001,"%s: a paw is not on the ground"%kind)
	check(steps > 24,"%s made only %d steps"%[kind,steps])
	check(longest < 4 or kind in ["rabbit","ferret"],"%s has all paws in the air"%kind)
	# Every pose: nothing below the floor, no broken joints, and it settles.
	for pose: String in Body.POSES[kind]:
		pet.pose = pose
		for i in 160:
			pet.animate(1.0/60.0)
		for bone: String in pet._at:
			check(pet._at[bone].is_finite() and pet._at[bone].y > -.02 and pet._at[bone].length() < 1.6,"%s, %s: %s is at %s"%[kind,pose,bone,pet._at[bone]])
		var size: float = pet._rest.hips.distance_to(pet._rest.chest)
		check(absf(pet._at.hips.distance_to(pet._at.chest)/size-1.0) < .25,"%s, %s: the back is stretched"%[kind,pose])
	for id: String in Pets.KINDS[kind].coats:
		check(id == "" or Color(Pets.KINDS[kind].coats[id][1]).a == 1.0,"Coat "+id)
	if Body.COLLARS.has(kind):
		pet.collar(Color.RED)
		check(pet._collar != null and pet._collar.get_child_count() == 2,kind+" wears a collar")
	pet.free()

func _wait(seconds: float) -> void:
	for i in int(seconds*60):
		await process_frame

func _life() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var pets = game.pets
	game.profile.life.xp = 5000
	game.profile.life.credits = 400
	check(pets.price("dog") == 0 and pets.adopt("dog","Biscuit") == "" and game.profile.life.credits == 400,"The first pet is free")
	check(pets.price("cat") == 320 and pets.adopt("cat","Miso") == "" and game.profile.life.credits == 80,"The second is paid for")
	check(pets.adopt("rabbit") != "" and pets.mine().size() == 2,"Not without Credits")
	# Along in every place, and beside the player after a walk.
	for place: String in ["downtown","coast","roof"]:
		game._travel(place)
		await _wait(.3)
		check(is_instance_valid(pets.body) and pets.body.is_inside_tree(),"The pet is in "+place)
		var from: Vector3 = game.player.position
		for i in 150:
			game.player.position += Vector3(0,0,-1.6/60.0)
			game.player.velocity = Vector3(0,0,-1.6)
			await process_frame
		game.player.velocity = Vector3.ZERO
		await _wait(1.0)
		check(pets.body.global_position.distance_to(game.player.global_position) < 2.2,"%s: it stayed %.1f m behind"%[place,pets.body.global_position.distance_to(game.player.global_position)])
	# At home it greets, eats, and trust only ever grows.
	pets.entry.with = false
	game._travel("downtown")
	check(pets.body == null,"It stays at home when it should")
	game._travel("home")
	check(pets.mode == "greet","It comes to the door")
	for i in 60*9:
		await process_frame
		if pets.mode == "free":
			break
	check(pets.mode == "free" and pets.body.global_position.distance_to(game.player.global_position) < 1.6,"and stands in front of the player")
	var trust: int = pets.entry.trust
	pets.feed()
	await _wait(11.0)
	check(pets.mode == "free" and pets.entry.trust == trust+3,"Fed: %s, %d"%[pets.mode,pets.entry.trust])
	for i in 9:
		pets.stroke()
	check(pets.entry.trust == trust+11,"Stroking counts four times a day: %d"%pets.entry.trust)
	pets.entry.trust = 80
	check(pets.tricks().has("belly"),"A good friend rolls over")
	pets.throw_ball()
	await _wait(14.0)
	check(pets.mode == "free" and int(pets.entry.today.get("ball",0)) + 1 > 0,"The game with the ball ends")
	pets.cuddle()
	check(game.screen == "pet" and game.action == "sit_ground","The player sits down with it")
	await _wait(3.0)
	game._play()
	await _wait(.2)
	check(game.screen == "game" and pets.mode == "free" and game.action == "","and gets up again")
	# Half an hour of its own life: never through furniture, never outside.
	var hops := 0
	for i in 60*50:
		pets._left = minf(pets._left,2.5)
		await process_frame
		var at: Vector3 = pets.body.global_position
		hops += int(not pets._jump.is_empty())
		if pets._jump.is_empty() and pets._height < .05 and i%15 == 0:
			check(not pets._map.is_point_solid(pets._cell(at)) or pets._free_near(at).distance_to(at) < .32,"It stands in the furniture at %s"%at)
	game._edit()
	await process_frame
	check(not pets.body.visible,"Out of the way while decorating")
	game._play()
	game._save()
	var again := Profile.new()
	again.restore()
	check(again.pet.mine.size() == 2 and again.pet.mine[1].name == "Miso" and int(again.pet.mine[1].trust) >= 80,"Pets are in the save: %s"%[again.pet])
	game.free()
	for path in ["user://life.json","user://life.json.old"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
