extends SceneTree
## Paired emotes: every clip exists for every mix, hands that should meet do meet,
## shoes stay on the ground and in place, and loops close.
const Duets := preload("res://actor/duets.gd")
## duet -> [moment, hand of role 0, hand of role 1, largest distance between the knuckles in metres:
## two hands are 6 to 9 cm thick, and a handshake reaches past the other's knuckles]
const MEET := {
	"handshake": [1.4,"Right","Right",.16], "fist_bump": [.86,"Right","Right",.16], "high_five": [.8,"Right","Right",.09],
	"dance_salsa": [1.3,"Right","Left",.09], "dance_boogie": [2.6,"Left","Right",.10], "dance_slow": [2.0,"Left","Right",.10],
	"hold_hands": [2.0,"Right","Left",.08], "pose_cheer": [1.0,"Right","Left",.08], "offer_flower": [2.36,"Right","Right",.20]}
var failed := 0

func check(good: bool, what: String) -> void:
	if not good:
		failed += 1
		printerr("ERROR: duets: ", what)

func _initialize() -> void:
	go.call_deferred()

func bone(avatar: Node3D, name: String) -> Vector3:
	var rig: Skeleton3D = avatar._imported.find_children("*","Skeleton3D",true,false)[0]
	return rig.global_transform*rig.get_bone_global_pose(rig.find_bone("mixamorig_"+name)).origin

## The middle of the palm: halfway to the middle finger's knuckle.
func palm(avatar: Node3D, side: String) -> Vector3:
	return bone(avatar,side+"Hand").lerp(bone(avatar,side+"HandMiddle1"),.8)

func go() -> void:
	var actors := {}
	for role in 2:
		for model: String in Duets.MODELS:
			var avatar: Node3D = load("res://actor/local_avatar.gd").new()
			root.add_child(avatar)
			avatar.set_model(model)
			actors["%d%s"%[role,model]] = avatar
	for id: String in Duets.ITEMS:
		var item: Dictionary = Duets.ITEMS[id]
		for a: String in Duets.MODELS:
			for b: String in Duets.MODELS:
				var pair := [actors["0"+a],actors["1"+b]]
				var mix := "%s %s and %s"%[id,a,b]
				for role in 2:
					pair[role].transform = Duets.stand(id,role)
					for walking in ([false,true] if item.has("walk") else [false]):
						var clip := Duets.clip(id,role,[b,a][role],walking)
						var player: AnimationPlayer = pair[role]._imported._player
						check(player.has_animation("duets/"+clip),"missing "+clip)
						if not player.has_animation("duets/"+clip):
							continue
						var motion := player.get_animation("duets/"+clip)
						check(walking or absf(motion.length-item.length) < .04,"%s lasts %.2f"%[clip,motion.length])
						check((motion.loop_mode == Animation.LOOP_LINEAR) == item.loop,clip+" loops wrongly")
				if MEET.has(id):
					var want: Array = MEET[id]
					for role in 2:
						Duets.pose(pair[role],id,role,[b,a][role],want[0])
					var gap := palm(pair[0],want[1]).distance_to(palm(pair[1],want[2]))
					check(gap < want[3],"%s: hands %.3f m apart"%[mix,gap])
				# Shoes: never below the ground, and only moving when lifted.
				for role in 2:
					var last := {}
					var worst := 0.0
					for k in 41:
						Duets.pose(pair[role],id,role,[b,a][role],float(item.length)*k/40.0)
						for side in ["Left","Right"]:
							var toe := bone(pair[role],side+"ToeBase")
							check(toe.y > -.01,"%s: shoe in the ground"%mix)
							if last.has(side) and toe.y < last[side+"y"]+.004 and toe.y < .045:
								worst = maxf(worst,Vector2(toe.x-last[side].x,toe.z-last[side].z).length())
							last[side] = toe
							last[side+"y"] = minf(toe.y,last.get(side+"y",toe.y))
					check(worst < .052,"%s: a planted shoe slides %.3f m"%[mix,worst])
	await _wholes()
	# The clips follow a clock, so two phones show the same moment.
	var one: Node3D = actors["0female"]
	one._imported.together("dance_salsa_a_male",7.3)
	for i in 30:
		await process_frame
	one._imported.together("dance_salsa_a_male",7.3+.5)
	check(absf(one._imported._player.current_animation_position-3.8) < .13 or one._imported._player.speed_scale != 1.0,"the clock is followed")
	print("DUETS PASS" if failed == 0 else "DUETS FAILED %d"%failed)
	quit(1 if failed else 0)

## Whole people with quite different arms: their hands still find each other.
func _wholes() -> void:
	var people := []
	var joints := [{},{}]
	for who: Array in [["female","w_amara",""],["male","r_andre","o_lars"]]:
		var avatar: Node3D = load("res://actor/local_avatar.gd").new()
		root.add_child(avatar)
		avatar.person = avatar.Person.DEFAULT[who[0]].merged({"face":who[1],"outfit":who[2]},true)
		avatar.set_model(who[0])
		var rig: Skeleton3D = avatar._imported.find_children("*","Skeleton3D",true,false)[0]
		var mine: Dictionary = joints[people.size()]
		rig.skeleton_updated.connect(func():
			for part: String in ["LeftHand","RightHand","LeftHandMiddle1","RightHandMiddle1"]:
				mine[part] = rig.global_transform*rig.get_bone_global_pose(rig.find_bone("mixamorig_"+part)).origin)
		people.append(avatar)
	for id: String in MEET:
		var want: Array = MEET[id]
		for k in 40:
			for role in 2:
				people[role].transform = Duets.stand(id,role,"average")
				Duets.pose(people[role],id,role,["male","female"][role],want[0])
			await process_frame
		var a: Vector3 = joints[0][want[1]+"Hand"].lerp(joints[0][want[1]+"HandMiddle1"],.8)
		var b: Vector3 = joints[1][want[2]+"Hand"].lerp(joints[1][want[2]+"HandMiddle1"],.8)
		check(a.distance_to(b) < want[3]+.035,"%s of two whole people: hands %.3f m apart"%[id,a.distance_to(b)])
	for avatar: Node3D in people:
		avatar.free()
