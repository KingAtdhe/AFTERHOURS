extends SceneTree
## People of one's own: safe data, every face, hairstyle, figure and garment on
## the shared body, expressions, the creator screen, and saves old and new.
const Person = preload("res://actor/person.gd")
const Garments = preload("res://actor/garments.gd")
const Profile = preload("res://profile.gd")
const Accessories = preload("res://actor/accessories.gd")
const Cast = preload("res://world/resident_cast.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var steps := [_data,_bodies,_wholes,_alive,_clothes,_figures,_together,_saves,_creator,_residents]
	for step: Callable in steps:
		var problem: String = await step.call()
		if problem:
			push_error(problem)
			quit(1)
			return
	print("Person passed")
	quit()

func _data() -> String:
	for bad: Variant in [null,7,"x",[],{},{"face":"f1"},{"face":"m99"},{"face":3},{"skin":2}]:
		if Person.sanitize(bad,"male") != {}:
			return "Accepted as a man: %s"%[bad]
	if Person.sanitize({"face":"f1"},"street") != {} or Person.sanitize({"face":"f1"},"../x") != {}:
		return "Accepted for an unknown body"
	var wild := Person.sanitize({"face":"f2","skin":99,"eyes":"../../x","hair":{},"tint":"Mud","makeup":4,"beard":"full","shape":"cube","height":-1e300,"tune":[9,-9,NAN,"a",INF,2.0],"more":"x"},"female")
	if wild.keys() != Person.KEYS or wild.skin != 9 or wild.hair != Person.DEFAULT.female.hair or wild.beard != "" or wild.shape != "average" or wild.height != -3 or wild.tune != [5,-5,0,0,0,2]:
		return "Wild data was not tamed: %s"%[wild]
	if Person.DEFAULT.female.tune != [0,0,0,0,0,0]:
		return "The defaults can be changed from outside"
	for model: String in ["female","male"]:
		for i in 60:
			var one := Person.random(model)
			if Person.sanitize(one,model) != one or JSON.stringify(one).length() > 220:
				return "A random person is not valid: %s"%[one]
			# As it comes back from a save or the network.
			if Person.sanitize(JSON.parse_string(JSON.stringify(one)),model) != one:
				return "A person changes on the way through JSON"
	if Person.clean_name("  <b>Zoë\n  Anne-Marie of the Hills</b>") != "bZoë Anne-Marie" or Person.clean_name(4) != "" or Person.clean_name("{}[]") != "":
		return "Names are not cleaned: "+Person.clean_name("  <b>Zoë\n  Anne-Marie of the Hills</b>")
	return ""

func _bodies() -> String:
	if Person.SKIN.size() < 8 or Person.FACES.female.size() < 5 or Person.FACES.male.size() < 5 or Person.HAIR.size() < 8:
		return "Too little to choose from"
	for model: String in ["female","male"]:
		var body := Person.body_mesh(model,[])
		if body.get_faces().size()/3 > 10000 or absf(body.get_aabb().position.y) > .004:
			return "The body of %s is too heavy or not on the ground"%model
		var seen := {}
		var made: Array = Person.FACES[model].keys().filter(func(id): return not Person.FACES[model][id].has("whole"))
		for face: String in made:
			for tune in [[0,0,0,0,0,0],[5,5,5,5,5,5],[-5,-5,-5,-5,-5,-5]]:
				var mesh := Person.head_mesh(model,face,tune)
				var arrays := mesh.surface_get_arrays(0)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				if mesh.get_surface_count() != 3 or mesh.get_blend_shape_count() != 2 or mesh.get_faces().size()/3 > 4500:
					return "The head %s is incomplete"%face
				for i in points.size():
					if not points[i].is_finite() or not is_equal_approx((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i].length(),1.0):
						return "%s has a broken point"%face
				# Closed eyes: upper and lower lid meet in front of the ball.
				if tune == [0,0,0,0,0,0]:
					var blink: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
					var most := 0.0
					for offset in blink:
						most = maxf(most,offset.length())
					if most < .003 or most > .02:
						return "%s cannot blink (%.4f)"%[face,most]
				seen[points[600]+points[900]] = true
		if seen.size() != made.size()*3:
			return "Faces or sliders of %s are alike"%model
	return ""

## People in one piece: light enough, on the ground, on the shared skeleton, and
## nothing of the other bodies shows through.
func _wholes() -> String:
	var Looks := load("res://actor/looks.gd")
	for id: String in Looks.ITEMS:
		if Person.sanitize(Looks.person(id),Looks.ITEMS[id].model) != Looks.person(id):
			return "The look %s is not valid"%id
	for data: Dictionary in Cast.DOWNTOWN+Cast.COAST+Cast.ROOF:
		if not Person.FACES[data.model].has("r_"+data.id):
			return data.name+" has no body of their own"
	for model: String in ["female","male"]:
		var actor := _actor(model,Person.DEFAULT[model])
		for face: String in Person.FACES[model]:
			var id: String = Person.FACES[model][face].get("whole","")
			if id == "":
				continue
			if not Person.Whole.has(id):
				return "%s was never made"%face
			actor.set_person(Person.DEFAULT[model].merged({"face":face},true))
			var shown: Array = actor._imported.find_children("*","MeshInstance3D",true,false).filter(func(item): return item.visible and item.skin)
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
		actor.set_person(Person.DEFAULT[model])
		if actor._imported.find_children("Whole*","MeshInstance3D",true,false) or not _parts(actor).body.visible:
			return "The body in parts does not come back"
		actor.free()
	return ""

## Eyes and mouth of a whole person: found, in the picture, and in the right order.
func _face_of(mesh: ArrayMesh) -> String:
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
				far += 1 if marks[k].r < .5 and arrays[Mesh.ARRAY_VERTEX][k].x > face.marks[3].x-.004 else 0
		if near < 4 or far*2 > near:
			return "a lid would only half close: %d of %d points"%[near,near+far]
	if shape[0].x >= shape[4].x or shape[9].x < shape[2].x or shape[8].z <= shape[10].x or shape[8].w >= shape[9].x:
		return "the mouth is not where mouths are"
	var chin := 0
	for mark in marks:
		chin += 1 if mark.g > .5 else 0
	return "" if chin > 8 else "the chin stays when the mouth opens"

## Blinking, talking, looking, listening: what other parts of the game may ask for.
func _alive() -> String:
	var eye := Camera3D.new()
	eye.fov = 60.0
	root.add_child(eye)
	eye.make_current()
	var one := _actor("female",Person.DEFAULT.female.merged({"face":"r_mara"},true))
	var two := _actor("female",Person.DEFAULT.female.merged({"face":"r_noor"},true))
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
	if not two._imported._standing in ["listen","idle_b"] or two.life.open > .05:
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
	# On other models the same calls are harmless.
	one.set_person({})
	one.speak(1.0)
	one.react("nod")
	one.look_at_point(Vector3.ZERO)
	one.animate(0.0,"",.1)
	one.set_model("street")
	one.speak(1.0)
	one.animate(0.0,"",.1)
	for node: Node in [one,two,eye]:
		node.free()
	return ""

func _actor(model: String, person: Dictionary) -> Node3D:
	var actor: Node3D = load("res://actor/local_avatar.gd").new()
	root.add_child(actor)
	actor.dress({})
	actor.person = person
	actor.set_model(model)
	return actor

func _parts(actor: Node3D) -> Dictionary:
	var result := {}
	for item: MeshInstance3D in actor._imported.find_children("*","MeshInstance3D",true,false):
		result[item.get_meta("part",item.get_meta("garment",item.name))] = item
	return result

func _clothes() -> String:
	for model: String in ["female","male"]:
		var person: Dictionary = Person.DEFAULT[model].duplicate(true)
		var actor := _actor(model,person)
		var full: int = _parts(actor).body.mesh.get_faces().size()/3
		for id: String in Garments.ITEMS:
			var item: Dictionary = Garments.ITEMS[id]
			if model not in item["for"]:
				continue
			if Person.covers(model,id).size() != ceili(full/8.0):
				return "Run tools/people_covers.py: nothing known about %s on %s"%[id,model]
			actor.dress_studio({item.slot:id})
			var on := _parts(actor)
			if not on.has(id) or on[id].skin != on.body.skin or on[id].skeleton != on.body.skeleton:
				return "%s does not follow %s"%[id,model]
			var left: int = on.body.mesh.get_faces().size()/3
			if left >= full or left < full*.25:
				return "%s leaves %d of %d body triangles on %s"%[id,left,full,model]
			for color: String in item.colors:
				actor.dress_studio({item.slot:id},{id:color})
				if not _parts(actor)[id].material_override is ShaderMaterial:
					return "%s in %s has no colour"%[id,color]
			actor.dress_studio({},{})
		# A dress is worn without trousers; the Studio character does not get it at all.
		# Long hair hangs inside a backpack and comes back when it is taken off.
		var maned := person.duplicate(true)
		maned.hair = "long"
		actor.set_person(maned)
		var hanging: int = _parts(actor).hair.mesh.get_faces().size()
		actor.wear({"back":"backpack"})
		if _parts(actor).hair.mesh.get_faces().size() >= hanging:
			return "Hair hangs through the backpack"
		actor.wear({})
		if _parts(actor).hair.mesh.get_faces().size() != hanging:
			return "Hair is short after taking off the backpack"
		actor.set_person(person)
		if model == "female":
			actor.dress_studio({"top":"summer_dress","bottom":"black_jeans"})
			if _parts(actor).has("black_jeans"):
				return "Trousers are worn under a dress"
			actor.set_person({})
			if _parts(actor).has("summer_dress") or _parts(actor).has("head"):
				return "The Studio character wears clothes of the new body"
			actor.set_person(person)
		# Every hairstyle, with a hat, inside a collar, and gone again.
		for hair: String in Person.HAIR:
			var other := person.duplicate(true)
			other.hair = hair
			actor.wear({})
			actor.dress_studio({"top":"ribbed_top"})
			actor.set_person(other)
			var with_mesh := _parts(actor).has("hair")
			if with_mesh != (hair not in ["","buzz"]):
				return "Hair %s is missing on %s"%[hair,model]
			if not with_mesh:
				continue
			var loose: int = _parts(actor).hair.mesh.get_faces().size()/3
			if loose > (5600 if hair == "glam" else 4800):
				return "%s has %d triangles"%[hair,loose]
			actor.wear({"head":"beanie"})
			if _parts(actor).hair.mesh.get_faces().size()/3 >= loose or _parts(actor).head.mesh.get_blend_shape_count() != 2:
				return "%s does not fit under a hat"%hair
			actor.wear({})
			if _parts(actor).hair.mesh.get_faces().size()/3 != loose:
				return "%s did not come back from under the hat"%hair
			if Person.HAIR[hair].has("low"):
				actor.dress_studio({"top":"hoodie"})
				if _parts(actor).hair.mesh.get_faces().size()/3 >= loose:
					return "%s is not worn inside a hood"%hair
		actor.free()
	return ""

func _figures() -> String:
	for model: String in ["female","male"]:
		var actor := _actor(model,Person.DEFAULT[model])
		actor.dress_studio({"top":"ribbed_top","bottom":"denim_shorts"})
		var rig: Skeleton3D = _parts(actor).body.get_node(_parts(actor).body.skeleton)
		var hands := {}
		for shape: String in Person.SHAPES:
			for height in [-3,3]:
				var person: Dictionary = Person.DEFAULT[model].duplicate(true)
				person.shape = shape
				person.height = height
				actor.set_person(person)
				actor.wear({"back":"crossbody_bag","wrist":"watch"})
				rig = _parts(actor).body.get_node(_parts(actor).body.skeleton)
				for part: MeshInstance3D in _parts(actor).values():
					if part.skin and part.skin != _parts(actor).body.skin:
						return "%s does not share the figure %s"%[part.name,shape]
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
			hands[shape] = absf(rig.get_bone_global_pose(rig.find_bone("mixamorig_LeftHand")).origin.z)
		if hands.plus < hands.average+.01:
			return "The arms make no room for a wider body: %s"%[hands]
		# Blinking and smiling reach the head.
		var head: MeshInstance3D = _parts(actor).head
		var shut := 0.0
		for i in 400:
			actor.animate(0,"laugh",.02)
			shut = maxf(shut,head.get_blend_shape_value(0))
		if shut < .8 or head.get_blend_shape_value(1) < .9:
			return "The face does not move"
		actor.free()
	return ""

## Emotes for two: hands still meet between the widest, the slimmest, the tallest
## and the smallest, at the shared size together.gd gives them.
func _together() -> String:
	var duets := preload("res://actor/duets.gd")
	var meet := {"handshake":[1.4,"Right","Right",.16], "high_five":[.8,"Right","Right",.09], "dance_salsa":[1.3,"Right","Left",.10], "hold_hands":[2.0,"Right","Left",.09]}
	var wide := Person.DEFAULT.female.duplicate(true)
	wide.merge({"shape":"plus","height":-3},true)
	var lean := Person.DEFAULT.male.duplicate(true)
	lean.merge({"shape":"slim","height":3},true)
	var pair := [_actor("female",wide),_actor("male",lean)]
	pair[0].dress_studio({"top":"ribbed_top","bottom":"denim_shorts"})
	pair[1].dress_studio({"top":"teal_tee","bottom":"indigo_jeans"})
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
			pair[role].transform = duets.stand(id,role,["plus","slim"][role])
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
	# A save from before there were people looks as it did.
	var file := FileAccess.open(Profile.FILE,FileAccess.WRITE)
	file.store_string(JSON.stringify({"schema":1,"look":Profile.DEFAULT,"model_id":"male","clothes":{"top":"hoodie"},"life":{}}))
	file.close()
	var old := Profile.new()
	old.restore()
	if old.person != {} or old.me != {} or old.fresh or old.model_id != "male" or old.clothes.top != "hoodie":
		return "An old save changed"
	var mine := Person.random("male")
	old.person = mine
	old.me = {"model":"male","person":mine}
	old.name = "Ari"
	if not old.save():
		return "Could not save"
	var again := Profile.new()
	again.restore()
	_clean()
	if again.person != mine or again.me != old.me or again.name != "Ari":
		return "The person was not saved"
	if not Profile.new().fresh:
		return "A first start is not noticed"
	return ""

func _clean() -> void:
	for path in [Profile.FILE,Profile.FILE+".old"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _creator() -> String:
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game._create(true)
	var screen: CanvasLayer = game.creator
	for model: String in ["female","male"]:
		screen.choose_body(model)
		for tab: String in screen.tabs():
			screen.open_tab(tab)
			if screen._page.get_child_count() == 0:
				return "Nothing on the page "+tab
			for button: Button in screen.find_children("*","Button",true,false):
				if button.is_visible_in_tree() and button.size.y < 55.5:
					return "A button on %s is only %d high"%[tab,button.size.y]
	screen.choose_body("female")
	screen.choose("face","f4")
	screen.choose("hair","bun")
	screen.choose("skin",7)
	screen.choose("tune",[0,0,0,0,0,0])
	screen._tune(2.0,1)
	screen._tune(99.0,0)
	screen.title = "  Nia "
	if game.avatar.person != screen.person or screen.person.tune != [5,2,0,0,0,0]:
		return "The preview does not follow"
	if game.profile.person != {}:
		return "The profile changed before Done"
	screen._finish()
	await process_frame
	if game.creator or game.screen != "menu" or game.profile.name != "Nia" or game.profile.person.face != "f4" or game.profile.model_id != "female" or game.profile.clothes.top != "flannel_shirt":
		return "The first person was not taken over: %s %s"%[game.screen,game.profile.clothes]
	# The Back key leaves the creator like Skip.
	game._create(true)
	game._back()
	if game.creator or game.screen != "menu":
		return "Back does not leave the creator"
	# From the wardrobe: Cancel changes nothing, the Studio woman and back again.
	game.command("wardrobe")
	if not game.closet or not game.closet._me or "hair" in game.closet.tabs():
		return "The wardrobe does not know the person"
	game.closet.open_tab("bottom")
	if "denim_shorts" not in game.closet._choices():
		return "The new clothes are not offered"
	game._create()
	game.creator.choose("face","f1")
	game.creator.closed.emit()
	await process_frame
	if game.creator or game.profile.person.face != "f4" or game.avatar.person.face != "f4" or not game.closet:
		return "Cancel did not go back"
	game.closet.model_wanted.emit("female")
	if game.profile.person != {} or game.closet._me or "denim_shorts" in game.closet._choices() or game.avatar._imported_person:
		return "The Studio woman is not available any more"
	game.closet.model_wanted.emit("me")
	if game.profile.person.get("face","") != "f4" or not game.avatar._imported_person:
		return "There is no way back to the person"
	game._play()
	if game.screen != "game":
		return "The game does not go on"
	game.free()
	_clean()
	return ""

func _residents() -> String:
	var seen := {}
	for data: Dictionary in Cast.DOWNTOWN+Cast.COAST+Cast.ROOF:
		var person: Dictionary = Cast.PEOPLE.get(data.id,{})
		var clean := Person.sanitize(person,data.model)
		for key: String in clean:
			if str(clean[key]) != str(person[key]):
				return "%s has a wrong %s"%[data.name,key]
		seen["%s %s %s"%[clean.get("face"),clean.get("skin"),clean.get("hair")]] = true
	# A resident who becomes somebody else in the middle of a step walks on.
	var one := preload("res://world/resident.gd").new()
	root.add_child(one)
	one.setup(Cast.DOWNTOWN[0])
	one.speed = 1.0
	for person: Dictionary in [{},Person.DEFAULT.female,{},Person.random("female")]:
		one.animate(.05)
		one.avatar.set_person(person)
		one.animate(.05)
		if one._player != one.avatar._imported._player or one._player.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			return "A walking resident lost the animation"
	one.free()
	if seen.size() != (Cast.DOWNTOWN+Cast.COAST+Cast.ROOF).size():
		return "Two residents look the same"
	return ""
