extends SceneTree
# After importing client, run godot --headless --path client -s character_test.gd
func _initialize():
	call_deferred("test")

func test():
	var actor = preload("res://actor/local_avatar.gd").new()
	root.add_child(actor)
	actor.dress({})
	actor.set_street(true)
	var rig = actor.skeleton
	var feet = [rig.find_bone("Foot.L"),rig.find_bone("Foot.R")]
	var modes = ["idle","walk","run","stop","dance","sit","wave","slow","walk","sit","idle"]
	for mode in modes:
		var speed: float = {"slow":0.55,"walk":2.15,"run":4.65}.get(mode,0.0)
		var smallest := [PI,PI]
		var largest := [0.0,0.0]
		var contacts := 0
		var previous := [Vector3.UP,Vector3.UP]
		for frame in 120:
			actor.animate(speed,mode,1.0/60)
			rig.force_update_all_bone_transforms()
			for k in rig.get_bone_count():
				if not rig.get_bone_global_pose(k).is_finite():
					return fail(mode,frame,"invalid transform")
			if frame < 60:
				continue
			for i in 2:
				var suffix := ".R" if i==0 else ".L"
				var shoulder = rig.get_bone_global_pose(rig.find_bone("UpperArm"+suffix))
				var elbow = rig.get_bone_global_pose(rig.find_bone("Forearm"+suffix))
				var wrist = rig.get_bone_global_pose(rig.find_bone("Hand"+suffix))
				if mode=="run" and atan2(shoulder.origin.z-elbow.origin.z,shoulder.origin.y-elbow.origin.y)>deg_to_rad(58.0):
					return fail(mode,frame,"excessive rear arm swing")
				var flex = (elbow.origin-shoulder.origin).angle_to(wrist.origin-elbow.origin)
				smallest[i] = minf(smallest[i],flex)
				largest[i] = maxf(largest[i],flex)
				if flex>deg_to_rad(135.0):
					return fail(mode,frame,"excessive elbow bend")
				if mode=="wave" and i==0:
					var palm = wrist*rig.get_bone_global_rest(rig.find_bone("Hand.R")).affine_inverse()
					if palm.basis.x.z<0.7:
						return fail(mode,frame,"palm turned away")
			var planted := false
			for i in 2:
				var skin = rig.get_bone_global_pose(feet[i])*rig.get_bone_global_rest(feet[i]).affine_inverse()
				# Bottom centre of the sneaker in the imported rest mesh.
				var sole: Vector3 = skin*Vector3((1-2*i)*0.1173,0,0.06375)
				if mode=="sit":
					sole.y += 0.026 # sofa seat origin above the room floor
				if speed==0.0 and absf(sole.y)>0.001:
					return fail(mode,frame,"stationary shoe off ground")
				if sole.y < -0.001:
					return fail(mode,frame,"floor penetration")
				if absf(sole.y)<0.0001:
					planted = true
					if absf(previous[i].y)<0.0001 and absf(sole.z-previous[i].z+speed/60)>0.001:
						return fail(mode,frame,"foot sliding")
				previous[i]=sole
			if planted:
				contacts+=1
			elif mode!="run":
				return fail(mode,frame,"no ground contact")
		for i in 2:
			if mode in ["walk","run"] and largest[i]-smallest[i]<deg_to_rad(8.0):
				return fail(mode,119,"rigid elbow")
		if contacts<20:
			return fail(mode,119,"too few contact frames")
	actor.set_street(false)
	if actor.street.visible or not actor._rig.visible:
		return fail("wardrobe",0,"classic switch")
	print("PASS Street 01 motion and wardrobe")
	quit()

func fail(mode,frame,reason):
	push_error("%s at %s frame %d"%[reason,mode,frame])
	quit(1)
