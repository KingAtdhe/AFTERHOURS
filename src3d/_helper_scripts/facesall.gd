extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(300,330); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.55,.57,.62); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("fff4ea"); e.ambient_light_energy=.62; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-28,205,0); s.light_energy=.75; v.add_child(s)
	var c=Camera3D.new(); c.fov=17; v.add_child(c); c.make_current()
	var P=load("res://actor/person.gd"); var hairs={"f1":"waves","f2":"braids","f3":"bob","f4":"long","f5":"waves","f6":"bun","f7":"braids","f8":"bun","f9":"coils","m1":"crop","m2":"crop","m3":"locs","m4":"swept","m5":"swept","m6":"buzz","m7":"taper","m8":"taper","m9":"curls","m10":"buzz"}; var skins={"f1":3,"f2":7,"f3":2,"f4":4,"f5":0,"f6":5,"f7":4,"f8":1,"f9":8,"m1":3,"m2":2,"m3":7,"m4":2,"m5":4,"m6":7,"m7":5,"m8":3,"m9":1,"m10":5}
	var sheet=Image.create(300*7,330*3,false,Image.FORMAT_RGB8); var n=0
	for m in ["female","male"]:
		for f in P.FACES[m]:
			var who=load("res://actor/local_avatar.gd").new(); v.add_child(who); who.person=P.DEFAULT[m].merged({"face":f,"hair":hairs[f],"skin":skins[f],"tint":P.TINT_OF.get(f,"Espresso")},true); who.set_model(m); who.dress_studio({"top":"white_tee" if m=="female" else "teal_tee","bottom":"","shoes":""},{})
			for k in 20: who.animate(0,"",.05); await process_frame
			var rig=who._imported.find_children("*","Skeleton3D",true,false)[0]; var at=(rig.global_transform*rig.get_bone_global_pose(rig.find_bone("mixamorig_Head"))).origin+Vector3(0,.09,0)
			c.position=at+Vector3(-.35,.03,-1).normalized()*1.25; c.look_at(at)
			for k in 2: await process_frame
			await RenderingServer.frame_post_draw
			var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,300,330),Vector2i(n%7*300,n/7*330)); n+=1; who.free()
	sheet.save_png("/tmp/heads/facesall.png"); quit()
