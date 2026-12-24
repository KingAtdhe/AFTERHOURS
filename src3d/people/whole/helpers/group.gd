extends SceneTree
# several people on white, like a cast picture. SPEC as in full.gd, plus x:z:turn
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(1800,1150); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.96,.95,.95); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("fff6ee"); e.ambient_light_energy=.55; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-38,212,0); s.light_energy=.45; s.shadow_enabled=true; s.shadow_blur=3.0; v.add_child(s)
	var f=MeshInstance3D.new(); var pm=PlaneMesh.new(); pm.size=Vector2(30,30); f.mesh=pm; var mat=StandardMaterial3D.new(); mat.albedo_color=Color(.96,.95,.95); mat.emission_enabled=true; mat.emission=Color(.12,.12,.12); f.material_override=mat; v.add_child(f)
	var c=Camera3D.new(); c.fov=16.5; v.add_child(c); c.make_current(); c.position=Vector3(0,1.25,-7.6); c.look_at(Vector3(0,.90,0))
	var P=load("res://actor/person.gd"); var all=[]; var acts=[]
	for t in OS.get_environment("SPEC").split(","):
		var a=t.split(":"); var m="female" if a[0]=="f" else "male"
		var who=load("res://actor/local_avatar.gd").new(); v.add_child(who); who.person=P.DEFAULT[m].merged({"face":a[1],"hair":a[2],"tint":a[3],"makeup":a[4],"skin":int(a[5]),"beard":a[6]},true); who.set_model(m); who.dress_studio({"top":a[7],"bottom":a[8],"shoes":a[9]},{})
		who.position=Vector3(-float(a[11]),0,float(a[12])); who.rotation_degrees.y=float(a[13]); all.append(who); acts.append(a[10])
	for k in 45:
		for i in all.size(): all[i].animate(0,acts[i],.05)
		await process_frame
	for k in 3: await process_frame
	await RenderingServer.frame_post_draw
	v.get_texture().get_image().save_png("/tmp/glam/group.png"); quit()
