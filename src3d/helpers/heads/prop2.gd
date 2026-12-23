extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(1500,900); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.6; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,200,0); s.light_energy=.8; v.add_child(s)
	var c=Camera3D.new(); c.projection=Camera3D.PROJECTION_ORTHOGONAL; c.size=2.0; v.add_child(c); c.position=Vector3(0,.95,-5); c.look_at(Vector3(0,.95,0)); c.make_current()
	var P=load("res://actor/person.gd"); var i=0
	for spec in [["female",{},{}],["female",P.DEFAULT.female,{"top":"white_tee","bottom":"black_jeans","shoes":"white_sneakers"}],["female",P.DEFAULT.female.merged({"shape":"curvy","hair":"waves","face":"f1"},true),{"top":"sun_dress","bottom":"","shoes":"ballet_flats"}],["female",P.DEFAULT.female.merged({"shape":"average","hair":"bun","face":"f6"},true),{"top":"blazer","bottom":"wide_trousers","shoes":"loafers"}],["male",P.DEFAULT.male,{"top":"teal_tee","bottom":"indigo_jeans","shoes":"court_sneakers"}],["male",P.DEFAULT.male.merged({"shape":"athletic","face":"m8","hair":"taper"},true),{"top":"polo_shirt","bottom":"chino_shorts","shoes":"runners"}]]:
		var who=load("res://actor/local_avatar.gd").new(); v.add_child(who); who.position=Vector3(1.4-i*.56,0,0); who.person=spec[1]; who.set_model(spec[0]); who.dress_studio(spec[2],{})
		for k in 30: who.animate(0,"",.05); await process_frame
		if spec[1] and i in [1,4]:
			var rig=who._imported.find_children("*","Skeleton3D",true,false)[0]; var g=rig.global_transform
			for b in ["Hips","LeftUpLeg","LeftLeg","LeftFoot","Spine","Spine1","Spine2","Neck","Head","HeadTop_End","LeftArm","LeftForeArm","LeftHand","LeftHandMiddle1"]:
				for nm in ["mixamorig:"+b,"mixamorig_"+b,"mixamorig"+b]:
					var id=rig.find_bone(nm)
					if id>=0: print(spec[0]," ",b," ",(g*rig.get_bone_global_pose(id)).origin.snapped(Vector3.ONE*.001)-who.position); break
			var ap=who._imported.find_children("*","AnimationPlayer",true,false)
			if ap: 
				var a=ap[0].get_animation(ap[0].get_animation_list()[0]); var t={}
				for k in a.get_track_count(): if a.track_get_type(k)==Animation.TYPE_POSITION_3D: t[str(a.track_get_path(k))]=1
				print(ap[0].get_animation_list()," position tracks ",t.keys().size()," ",t.keys().slice(0,4))
		i+=1
	await RenderingServer.frame_post_draw
	v.get_texture().get_image().save_png("/tmp/heads/prop2.png"); quit()
