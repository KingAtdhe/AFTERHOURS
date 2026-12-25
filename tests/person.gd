extends SceneTree
## People: safe data, every whole person and every outfit on every body of its sex,
## colours, expressions, height and build, emotes for two, saves and residents.
const Person = preload("res://actor/person.gd")
const Looks = preload("res://actor/looks.gd")
const Outfits = preload("res://actor/outfits.gd")
const Palette = preload("res://actor/palette.gd")
const Data = preload("res://actor/whole_data.gd")
const Mix = preload("res://actor/whole_mix.gd")
const Profile = preload("res://profile.gd")
const Cast = preload("res://world/resident_cast.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for step: Callable in [_data,_wholes,_mixed,_legs,_painted,_alive,_figures,_together,_saves,_residents]:
		var since := Time.get_ticks_msec()
		var problem: String = await step.call()
		if problem:
			push_error(problem)
			quit(1)
			return
		print("%s %d ms"%[step.get_method(),Time.get_ticks_msec()-since])
	print("Person passed")
	quit()

func _data() -> String:
	var dice := RandomNumberGenerator.new()
	for model: String in ["female","male"]:
		for bad: Variant in [null,7,"x",[],{},{"face":3},{"face":"m99"},{"face":"w_nobody"},{"face":"w_dante" if model == "female" else "w_bella"}]:
			var one := Person.sanitize(bad,model)
			if one != {} and one.face != Person.DEFAULT[model].face:
				return "Accepted for %s: %s became %s"%[model,bad,one]
		for i in 60:
			dice.seed = i
			var met := Looks.stranger(dice)
			var sex: String = met[0]
			var one: Dictionary = met[1]
			if Person.sanitize(one,sex) != one or Person.sanitize(JSON.parse_string(JSON.stringify(one)),sex) != one:
				return "A stranger is not valid: %s"%[one]
	if Person.sanitize({"face":"w_bella"},"street") != {} or Person.sanitize({"face":"w_bella"},"../x") != {}:
		return "Accepted for an unknown body"
	var wild := Person.sanitize({"face":"w_yuna","outfit":"o_dante","skin":99,"eyes":"../../x","hair":{},"lips":"Mud","top":4,"build":"cube","height":-1e300,"more":"x"},"female")
	if wild.keys() != Person.KEYS or wild != Looks.person("w_yuna").merged({"height":-3},true):
		return "Wild data was not tamed: %s"%[wild]
	if Person.sanitize({"face":"w_yuna","outfit":"o_scarlet"},"female").outfit != "" or Person.sanitize({"face":"w_finn","outfit":"o_malik"},"male").outfit != "":
		return "An outfit that is not offered was put on"
	# The headscarf has the colours of cloth, takes no hat, and stays with every outfit.
	var veiled := Person.sanitize({"face":"w_aisha","outfit":"o_lena","hair":"Emerald"},"female")
	if veiled.hair != "Emerald" or veiled.outfit != "o_lena" or Person.sanitize({"face":"w_aisha","hair":"Copper"},"female").hair != "" or Person.sanitize({"face":"w_ada","hair":"Emerald"},"female").hair != "":
		return "The colour of the headscarf is wrong"
	for hat: String in preload("res://actor/accessories.gd").SLOTS.head.slice(1):
		if preload("res://actor/whole_wear.gd").fits(hat,"aisha"):
			return "A hat on the headscarf"
	if Person.clean_name("  <b>Zoë\n  Anne-Marie of the Hills</b>") != "bZoë Anne-Marie" or Person.clean_name(4) != "" or Person.clean_name("{}[]") != "":
		return "Names are not cleaned: "+Person.clean_name("  <b>Zoë\n  Anne-Marie of the Hills</b>")
	return ""

## Light enough, on the ground, on the shared skeleton, alone in the picture.
func _wholes() -> String:
	for data: Dictionary in Cast.DOWNTOWN+Cast.COAST+Cast.ROOF:
		if not Person.FACES[data.model].has("r_"+data.id):
			return data.name+" has no body of their own"
	var women := 0
	for id: String in Looks.ITEMS:
		women += 1 if Looks.ITEMS[id].model == "female" else 0
		if Person.sanitize(Looks.person(id),Looks.ITEMS[id].model) != Looks.person(id):
			return "The look %s is not valid"%id
	if women < 10 or Looks.ITEMS.size()-women < 10:
		return "Too few people: %d women of %d"%[women,Looks.ITEMS.size()]
	for model: String in ["female","male"]:
		var actor := _actor(model,Person.DEFAULT[model])
		for face: String in Person.FACES[model]:
			var id := face.substr(2)
			if not Person.Whole.has(id) or not Data.COLOURS.has(id) or not ResourceLoader.exists("res://assets/people/whole/%s_m.png"%id):
				return "%s was never made"%face
			actor.set_person(Person.DEFAULT[model].merged({"face":face},true))
			var shown := _shown(actor)
			if shown.size() != 1 or shown[0].name != "Whole":
				return "%s is not alone in the picture"%face
			var mesh: ArrayMesh = shown[0].mesh
			var box := mesh.get_aabb()
			if mesh.get_faces().size()/3 > 21000 or absf(box.position.y) > .01 or box.size.y < .93 or box.size.y > .99 or not shown[0].material_override.get_shader_parameter("albedo") or not shown[0].material_override.get_shader_parameter("relief"):
				return "%s is too heavy, too tall or without a picture: %s"%[face,box]
			for action: String in ["","sit","dance","wave","sit_ground"]:
				actor.animate(0,action,.1)
			var trouble := _face_of(mesh)
			if trouble:
				return "%s: %s"%[face,trouble]
		actor.free()
	return ""

## Eyes and mouth of a whole person: found, in the picture, and in the right order.
func _face_of(mesh: ArrayMesh, moved := 0.0) -> String:
	if not mesh.has_meta("face"):
		return "no face was found (tools/whole_faces.py)"
	var face: Dictionary = mesh.get_meta("face")
	var arrays := mesh.surface_get_arrays(0)
	var places: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var marks: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var shape: PackedVector4Array = face.shape
	if shape.size() != 12 or places.size() != arrays[Mesh.ARRAY_VERTEX].size() or marks.size() != places.size():
		return "the face is incomplete"
	var picture := Image.new()
	if picture.load_webp_from_buffer(face.picture) != OK or picture.get_width() < 256:
		return "no picture of the face"
	for i: int in [0,4]:
		var eye := shape[i]
		if eye.y < .05 or eye.y > .25 or shape[i+2].x-shape[i+1].x < .02 or shape[i+2].x-shape[i+1].x > .12 or shape[i+3].y > shape[i+1].x:
			return "an eye is not where eyes are: %s"%[shape.slice(i,i+4)]
		var near := 0
		var far := 0
		for k in places.size():
			if places[k].distance_to(Vector2(eye.x,shape[i+1].x)) < eye.y*1.4:
				near += 1 if marks[k].r > .5 else 0
				far += 1 if marks[k].r < .5 and arrays[Mesh.ARRAY_VERTEX][k].x > face.marks[3].x-.004+moved else 0
		if near < 4 or far*2 > near:
			return "a lid would only half close: %d of %d points"%[near,near+far]
	if shape[0].x >= shape[4].x or shape[9].x < shape[2].x or shape[8].z <= shape[10].x or shape[8].w >= shape[9].x:
		return "the mouth is not where mouths are"
	var chin := 0
	for mark in marks:
		chin += 1 if mark.g > .5 else 0
	return "" if chin > 8 else "the chin stays when the mouth opens"

## Every outfit on every body of its sex: two pieces that meet, nothing lost, no more
## than one body's worth of triangles and a half, and the own clothes come back. Every
## eighth pair; AFTERHOURS_ALL_PAIRS=1 takes them all.
func _mixed() -> String:
	var pairs := 0
	var turn := 0
	var longest := 0
	for outfit: String in Outfits.ITEMS:
		var model: String = Outfits.ITEMS[outfit]["for"][0]
		var clothes := outfit.substr(2)
		for face: String in Person.FACES[model]:
			var id := face.substr(2)
			turn += 1
			if id == clothes or face in Outfits.STAYS or (turn%8 and OS.get_environment("AFTERHOURS_ALL_PAIRS") != "1"):
				continue
			var since := Time.get_ticks_msec()
			var pair := Mix.pair(id,clothes,load(Person.Whole.file(id)),load(Person.Whole.file(clothes)))
			longest = maxi(longest,Time.get_ticks_msec()-since)
			pairs += 1
			var head: AABB = pair.head.get_aabb()
			var body: AABB = pair.body.get_aabb()
			var trouble := _face_of(pair.head,(load(Person.Whole.file(clothes)).get_meta("joints").Head-load(Person.Whole.file(id)).get_meta("joints").Head).x)
			if trouble:
				return "%s in %s: %s"%[id,clothes,trouble]
			if head.end.y < .9 or head.end.y > 1.02 or absf(body.position.y) > .01 or body.end.y < .74 or head.position.y > body.end.y-.01:
				return "%s in %s: head %s, body %s"%[id,clothes,head,body]
			if (pair.head.get_faces().size()+pair.body.get_faces().size())/3 > 32000:
				return "%s in %s is too heavy: %d + %d"%[id,clothes,pair.head.get_faces().size()/3,pair.body.get_faces().size()/3]
			for mesh: ArrayMesh in [pair.head,pair.body]:
				for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					if not point.is_finite():
						return "%s in %s has a broken point"%[id,clothes]
	if pairs < 80:
		return "Only %d pairs"%pairs
	if Mix._pairs.size() > Mix.KEEP:
		return "%d pairs are kept in memory"%Mix._pairs.size()
	print("%d pairs of heads and outfits, the slowest in %d ms"%[pairs,longest])
	var actor := _actor("female",Person.DEFAULT.female.merged({"outfit":"o_lena"},true))
	var shown := _shown(actor)
	if shown.size() != 2 or shown[0].skin != shown[1].skin or shown[0].skeleton != shown[1].skeleton:
		return "Head and clothes do not move together"
	actor.set_person(Person.DEFAULT.female)
	if _shown(actor).size() != 1:
		return "Her own clothes do not come back"
	actor.free()
	return ""

## Trousers under the upper clothes of somebody else: complete, on the ground, and inside
## the hem all round.
func _legs() -> String:
	var Legs := preload("res://actor/whole_legs.gd")
	var pairs := 0
	var turn := 0
	for over: String in Legs.Data.UNDER:
		for under: String in Legs.Data.UNDER[over]:
			turn += 1
			if turn%5 and OS.get_environment("AFTERHOURS_ALL_PAIRS") != "1":
				continue
			pairs += 1
			var upper: ArrayMesh = load(Person.Whole.file(over))
			var lower: ArrayMesh = load(Person.Whole.file(under))
			var mesh := Legs.mesh(over,under,upper,lower)
			var box := mesh.get_aabb()
			var waist: Dictionary = upper.get_meta("parts").waist
			var highest := 0.0
			for hem: float in waist.hem:
				highest = maxf(highest,hem)
			if absf(box.position.y) > .012 or box.end.y < highest-.004 or box.end.y > .80 or mesh.get_faces().size()/3 > 16000:
				return "The trousers of %s under %s: %s, hem at %.3f"%[under,over,box,highest]
			for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if not point.is_finite():
					return "The trousers of %s under %s have a broken point"%[under,over]
	if pairs < 40:
		return "Only %d pairs of upper clothes and trousers"%pairs
	var mixed := Person.sanitize({"face":"w_ada","outfit":"o_lena","legs":"o_noor"},"female")
	if mixed.legs != "o_noor" or Person.sanitize({"face":"w_ada","legs":"o_noor"},"female").legs != "" or Person.sanitize({"face":"w_ada","outfit":"o_lena","legs":"o_dante"},"female").legs != "":
		return "Trousers go where they do not fit"
	var actor := _actor("female",mixed)
	if _shown(actor).size() != 3:
		return "Head, upper clothes and trousers are not all there"
	for action: String in ["sit","dance","wave","sit_ground",""]:
		actor.animate(0,action,.1)
	actor.free()
	print("%d pairs of upper clothes and trousers"%pairs)
	return ""

## A colour reaches its region and no other; without one the picture is as it was made.
func _painted() -> String:
	for model: String in ["female","male"]:
		var actor := _actor(model,Person.DEFAULT[model])
		if _shown(actor)[0].material_override.get_shader_parameter("coloured") != 0.0:
			return "Somebody unchanged is coloured"
		for id: String in Looks.ITEMS:
			if Looks.ITEMS[id].model != model:
				continue
			for part: Array in [["skin","Porcelain",0],["skin","Espresso",0],["hair","Copper" if Palette.hair_of(id.substr(2)) == Palette.HAIR else "Emerald",1],["top","Navy",2]]:
				if not Data.COLOURS[id.substr(2)].has(part[0]) and part[0] != "skin":
					continue
				actor.set_person(Looks.person(id).merged({part[0]:part[1]},true))
				var look: ShaderMaterial = _shown(actor)[0].material_override
				var rows: Array = Array(look.get_shader_parameter("turn"))
				if look.get_shader_parameter("coloured") != 1.0 or rows.size() != 18:
					return "%s stays as it was: %s"%[id,part]
				for region in 6:
					if (rows.slice(region*3,region*3+3) == Array(Palette.same())) != (region != part[2]):
						return "%s on %s changes region %d"%[part,id,region]
		for part: Array in [["lips","lipstick",Palette.LIPS],["eyes","iris",Palette.EYES],["lids","shadow",Palette.LIDS],["cheeks","blush",Palette.CHEEKS]]:
			for name: String in part[2]:
				actor.set_person(Person.DEFAULT[model].merged({part[0]:name},true))
				if (_shown(actor)[0].material_override.get_shader_parameter(part[1]) as Vector4).w < .1:
					return "%s %s does not show"%[part[0],name]
		actor.free()
	return ""

## Blinking, talking, looking, listening: what other parts of the game may ask for.
func _alive() -> String:
	var eye := Camera3D.new()
	eye.fov = 60.0
	root.add_child(eye)
	eye.make_current()
	var one := _actor("female",Person.DEFAULT.female.merged({"face":"r_mara"},true))
	var two := _actor("female",Person.DEFAULT.female.merged({"face":"w_yuna","outfit":"o_lena"},true))
	two.position.x = 1.0
	eye.position = Vector3(0,1.5,-2.5)
	eye.look_at(Vector3(0,1.4,0))
	for actor: Node3D in [one,two]:
		if not is_instance_valid(actor.life):
			return "A whole person has no life"
	var look: ShaderMaterial = one.life._item.material_override
	var hold := BoneAttachment3D.new()
	one._imported.find_children("*","Skeleton3D",true,false)[0].add_child(hold)
	hold.bone_name = "mixamorig_Head"
	var rest: Basis = one.life._rest
	var blinks := 0
	var open := 0.0
	var shut := true
	var stands := {}
	for frame in 900: # 15 seconds of standing about
		for actor: Node3D in [one,two]:
			actor.animate(0.0,"",1.0/60)
		await process_frame
		var lids: float = (look.get_shader_parameter("lids") if look.get_shader_parameter("lids") != null else Vector4.ZERO).x
		if lids > .9 and shut:
			blinks += 1
			shut = false
		elif lids < .1:
			shut = true
		open = maxf(open,one.life.open)
		stands[one._imported._standing] = true
	if blinks < 2 or blinks > 14 or open > .05:
		return "In 15 seconds %d blinks, mouth open %.2f"%[blinks,open]
	if stands.size() < 2:
		return "Always the same way to stand"
	if absf(one._imported._player.current_animation_position-two._imported._player.current_animation_position) < .02 and one._imported._standing == two._imported._standing:
		return "Two people breathe in step"
	if look.get_shader_parameter("moves") != 1.0 or not look.get_shader_parameter("front"):
		return "The face is not moving nearby"
	# Talking.
	one.speak(3.0)
	two.listen(3.0)
	var closed := 0
	open = 0.0
	for frame in 150:
		for actor: Node3D in [one,two]:
			actor.animate(0.0,"",1.0/60)
		await process_frame
		open = maxf(open,one.life.open)
		closed += 1 if one.life.open < .08 else 0
	if open < .2 or closed < 5 or not String(one._imported._standing).begins_with("talk") or one._imported.active_role() != "idle":
		return "Talking: mouth %.2f, closed %d times, %s"%[open,closed,one._imported._standing]
	if not two._imported._standing in ["listen","listen_b"] or two.life.open > .05:
		return "Nobody listens"
	one.hush()
	for frame in 40:
		one.animate(0.0,"",1.0/60)
		await process_frame
	if one.speaking() or one.life.open > .05 or String(one._imported._standing).begins_with("talk"):
		return "She does not stop talking"
	# Looking: forward is -Z, her left is -X.
	var ways := []
	for side: float in [-1.0,1.0]:
		one.look_at_point(Vector3(side*3.0,1.6,-2.0))
		for frame in 90:
			one.animate(0.0,"",1.0/60)
			await process_frame
		ways.append(((hold.global_basis.orthonormalized()*rest)*Vector3.RIGHT).x)
	if ways[0] > -.4 or ways[1] < .4:
		return "The head does not follow: %s"%[ways]
	one.look_away()
	for kind: String in one.Life.REACTIONS:
		if not one.react(kind):
			return "No reaction "+kind
		var before := hold.global_basis
		var most := 0.0
		var mouth := 0.0
		for frame in 60:
			one.animate(0.0,"sit",1.0/60)
			await process_frame
			most = maxf(most,(hold.global_basis.orthonormalized().inverse()*before.orthonormalized()).get_euler().length())
			mouth = maxf(mouth,one.life.open)
		if most < .03 or (kind == "laugh" and mouth < .25):
			return "Nobody sees the reaction %s: %.3f"%[kind,most]
	if one.react("juggle"):
		return "An unknown reaction"
	# Far away the face costs nothing.
	eye.position = Vector3(0,1.5,-40.0)
	for frame in 40:
		one.animate(0.0,"",1.0/60)
		await process_frame
	if look.get_shader_parameter("moves") != 0.0:
		return "A face forty metres away is still moving"
	# Changing in the middle of a sentence, or being nobody, harms nothing.
	one.speak(2.0)
	one.react("nod")
	one.set_person(Person.DEFAULT.female.merged({"outfit":"o_nadia","hair":"Rose"},true))
	one.look_at_point(Vector3.ZERO)
	one.animate(0.0,"",.1)
	one.set_model("")
	one.speak(1.0)
	one.react("nod")
	one.animate(0.0,"",.1)
	for node: Node in [one,two,eye]:
		node.free()
	return ""

func _actor(model: String, person: Dictionary) -> Node3D:
	var actor: Node3D = load("res://actor/local_avatar.gd").new()
	root.add_child(actor)
	actor.person = person
	actor.set_model(model)
	return actor

func _shown(actor: Node3D) -> Array:
	return actor.find_children("*","MeshInstance3D",true,false).filter(func(item): return item.visible and item.skin)

func _figures() -> String:
	for model: String in ["female","male"]:
		var actor := _actor(model,Person.DEFAULT[model])
		var hands := {}
		for shape: String in Looks.BUILDS:
			for height in [-3,3]:
				actor.set_person(Person.DEFAULT[model].merged({"build":shape,"height":height,"outfit":"o_mara" if model == "female" else "o_malik"},true))
				actor.wear({"back":"backpack","head":"cap"})
				var rig: Skeleton3D = actor.skeleton()
				if not is_equal_approx(actor._imported.scale.y,1.0+height*Person.STEP):
					return "Height does not work"
				for doing in [[0.0,""],[1.75,""],[0.0,"sit"],[0.0,"cheer"]]:
					for i in 20:
						actor.animate(doing[0],doing[1],.03)
						actor._imported._player.advance(.03)
					for bone in rig.get_bone_count():
						if not rig.get_bone_global_pose(bone).is_finite():
							return "A bone is lost with figure "+shape
			for i in 20:
				actor.animate(0,"",.03)
				actor._imported._player.advance(.05)
			var rig: Skeleton3D = actor.skeleton()
			actor._imported._player.play(actor._imported._clips.idle,0.0) # the same moment for all
			actor._imported._player.seek(1.0,true)
			hands[shape] = absf(rig.get_bone_global_pose(rig.find_bone("mixamorig_LeftHand")).origin.z)
		if hands.soft < hands.average+.003:
			return "The arms make no room for a wider body: %s"%[hands]
		actor.free()
	return ""

## Emotes for two: hands still meet between the widest, the slimmest, the tallest
## and the smallest, at the shared size together.gd gives them.
func _together() -> String:
	var duets := preload("res://actor/duets.gd")
	var meet := {"handshake":[1.4,"Right","Right",.16], "high_five":[.8,"Right","Right",.09], "dance_salsa":[1.3,"Right","Left",.10], "hold_hands":[2.0,"Right","Left",.09]}
	var pair := [_actor("female",Person.DEFAULT.female.merged({"build":"soft","height":-3,"outfit":"o_lena"},true)),_actor("male",Person.DEFAULT.male.merged({"build":"lean","height":3,"outfit":"o_malik"},true))]
	# Where the hands really are: after the build and the clothes had their say.
	var spots := []
	for role in 2:
		var rig: Skeleton3D = pair[role]._imported.find_children("*","Skeleton3D",true,false)[0]
		spots.append({})
		for part in ["RightHand","RightHandMiddle1","LeftHand","LeftHandMiddle1"]:
			var mark := BoneAttachment3D.new()
			rig.add_child(mark)
			mark.bone_name = "mixamorig_"+part
			spots[role][part] = mark
	for id: String in meet:
		var palms := []
		for role in 2:
			pair[role].transform = duets.stand(id,role,["soft","lean"][role])
			pair[role]._imported.scale = Vector3.ONE
		for i in 20: # long enough for the arms to give way
			for role in 2:
				duets.pose(pair[role],id,role,["male","female"][role],meet[id][0])
			await process_frame
		for role in 2:
			var side: String = meet[id][1+role]
			palms.append(spots[role][side+"Hand"].global_position.lerp(spots[role][side+"HandMiddle1"].global_position,.8))
		print("%s %.3f m"%[id,palms[0].distance_to(palms[1])])
		if palms[0].distance_to(palms[1]) > meet[id][3]:
			return "%s: hands %.3f m apart"%[id,palms[0].distance_to(palms[1])]
	for one: Node3D in pair:
		one.free()
	return ""

func _saves() -> String:
	var old := Profile.new()
	var mine := Person.DEFAULT.male.merged({"skin":"Honey","hair":"Copper","top":"Navy","height":2,"build":"strong"},true)
	old.person = mine
	old.model_id = "male"
	old.name = "Ari"
	old.looks = [{"model":"male","person":mine,"worn":{}}]
	if not old.save():
		return "Could not save"
	var again := Profile.new()
	again.restore()
	for path in [Profile.FILE,Profile.FILE+".old"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if again.person != mine or again.model_id != "male" or again.name != "Ari" or again.looks.size() != 1 or again.looks[0].person != mine:
		return "The person was not saved: %s"%[again.person]
	if not Profile.new().fresh:
		return "A first start is not noticed"
	return ""

func _residents() -> String:
	# A resident who becomes somebody else in the middle of a step walks on.
	var one := preload("res://world/resident.gd").new()
	root.add_child(one)
	one.setup(Cast.DOWNTOWN[0])
	one.speed = 1.0
	for person: Dictionary in [Person.DEFAULT.female,Person.DEFAULT.female.merged({"outfit":"o_lena"},true),Looks.person("w_yuna")]:
		one.animate(.05)
		one.avatar.set_person(person)
		one.animate(.05)
		if one._player != one.avatar._imported._player or one._player.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			return "A walking resident lost the animation"
	one.free()
	return ""
