extends SceneTree
# whole people through the game's own actor. SPEC=f:w_bella:action,...
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(330,700); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.80,.80,.82); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("fff8f2"); e.ambient_light_energy=.7; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-30,205,0); s.light_energy=.6; s.shadow_enabled=true; v.add_child(s)
	var f=MeshInstance3D.new(); var pm=PlaneMesh.new(); pm.size=Vector2(4,4); f.mesh=pm; var fm=StandardMaterial3D.new(); fm.albedo_color=Color(.62,.62,.66); f.material_override=fm; v.add_child(f)
	var c=Camera3D.new(); v.add_child(c); c.make_current(); c.fov=17; c.position=Vector3(-1.4,1.2,-6.6); c.look_at(Vector3(0,.92,0))
	var L=OS.get_environment("SPEC").split(","); var cols=mini(L.size(),6); var sheet=Image.create(330*cols,700*ceili(L.size()/6.0),false,Image.FORMAT_RGB8); var n=0; var P=load("res://actor/person.gd")
	for t in L:
		var a=t.split(":"); var m="female" if a[0]=="f" else "male"; var who=load("res://actor/local_avatar.gd").new(); v.add_child(who); who.person=P.DEFAULT[m].merged({"face":a[1]},true); who.set_model(m); who.dress_studio({"top":"ribbed_top","bottom":"","shoes":""},{})
		var speed=1.3 if a[2]=="walk" else 4.2 if a[2]=="run" else 0.0; var act="" if speed>0 else a[2]
		for k in 34: who.animate(speed,act,.05); await process_frame
		await RenderingServer.frame_post_draw
		var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,330,700),Vector2i((n%6)*330,(n/6)*700)); n+=1; who.free()
	sheet.save_png("/tmp/glam/w.png"); quit()
