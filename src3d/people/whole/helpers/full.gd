extends SceneTree
# whole people in soft studio light on white. SPEC=f:face:hair:tint:makeup:skin:beard:top:bottom:shoes:action,...
func _initialize(): go.call_deferred()
func go():
	var v:=SubViewport.new(); v.size=Vector2i(500,1000); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.95,.94,.94); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("fff6ee"); e.ambient_light_energy=.55; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-32,212,0); s.light_energy=.42; s.shadow_enabled=true; v.add_child(s)
	var c=Camera3D.new(); c.fov=17; v.add_child(c); c.make_current(); c.position=Vector3(-.5,1.05,-6.6); c.look_at(Vector3(0,.94,0))
	var P=load("res://actor/person.gd"); var L=OS.get_environment("SPEC").split(","); var sheet=Image.create(500*L.size(),1000,false,Image.FORMAT_RGB8); var n=0
	for t in L:
		var a=t.split(":"); var m="female" if a[0]=="f" else "male"
		var who=load("res://actor/local_avatar.gd").new(); v.add_child(who); who.person=P.DEFAULT[m].merged({"face":a[1],"hair":a[2],"tint":a[3],"makeup":a[4],"skin":int(a[5]),"beard":a[6]},true); who.set_model(m); who.dress_studio({"top":a[7],"bottom":a[8],"shoes":a[9]},{})
		for k in 40: who.animate(0,a[10],.05); await process_frame
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,500,1000),Vector2i(n*500,0)); n+=1; who.free()
	sheet.save_png("/tmp/glam/full.png"); quit()
