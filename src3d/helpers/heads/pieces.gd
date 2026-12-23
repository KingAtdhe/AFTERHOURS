extends SceneTree
# IDS=a,b OUT=x : furniture as the game builds it, front quarter, side, back, with a sitting person if it has seats
const F=preload("res://world/furniture.gd")
func _initialize(): go.call_deferred()
func go():
	var ids=OS.get_environment("IDS").split(","); var W=300
	var v:=SubViewport.new(); v.size=Vector2i(W,W); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("e9ecff"); e.ambient_light_energy=.55; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-42,38,0); s.light_energy=.7; v.add_child(s)
	var c=Camera3D.new(); c.fov=26; v.add_child(c); c.make_current()
	var per=4; var sheet=Image.create(W*per*(2 if ids.size()>3 else 1),W*(ceili(ids.size()/(2.0 if ids.size()>3 else 1.0))),false,Image.FORMAT_RGB8)
	for i in ids.size():
		var en=F.ITEMS[ids[i]]; var p=F.build(ids[i]); v.add_child(p)
		var tall=maxf(en.height,1.55 if en.has("seats") else 0.0); var mid=Vector3(0,tall*.5,0); var far=maxf(tall,Vector2(en.footprint.x,en.footprint.y).length())*2.55
		if en.get("mount"): mid=Vector3.ZERO; far=maxf(en.height,en.footprint.x)*2.8
		for k in 4:
			var who=null
			if k==3 and en.has("seats"):
				who=load("res://actor/local_avatar.gd").new(); v.add_child(who); who.set_model("female" if i%2==0 else "male"); var q=en.seats[0]; who.transform=Transform3D(Basis(Vector3.UP,PI),Vector3(q[0],q[1]-.409,q[2]))
				for n in 30: who.animate(0.0,"sit",.05); await process_frame
			var a=[.45,1.5,PI+.4,.75][k]; c.position=mid+Vector3(sin(a),[.35,.15,.3,.2][k],cos(a)).normalized()*far; c.look_at(mid)
			for n in 3: await process_frame
			await RenderingServer.frame_post_draw
			var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,W,W),Vector2i((k+per*(i%2 if ids.size()>3 else 0))*W,(i/2 if ids.size()>3 else i)*W))
			if who: who.free()
		p.free()
	sheet.save_png("/tmp/heads/%s.png"%OS.get_environment("OUT")); print("shot ",sheet.get_size()); quit()
