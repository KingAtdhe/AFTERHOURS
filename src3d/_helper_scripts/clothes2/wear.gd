extends SceneTree
## JOBS: {out, cols, cell:[w,h], cells:[{who, person, clothes, dyes, worn, act, t, angle, zoom, y}]}
func _initialize(): go.call_deferred()
func go():
	var job=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("JOBS")))
	var cw=int(job.cell[0]); var ch=int(job.cell[1])
	var view=SubViewport.new(); view.size=Vector2i(cw,ch); view.own_world_3d=true; view.msaa_3d=Viewport.MSAA_4X; view.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(view)
	var w=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.75; w.environment=e; view.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,-30,0); view.add_child(s)
	var cam=Camera3D.new(); view.add_child(cam); cam.make_current(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	var a=preload("res://actor/local_avatar.gd").new(); view.add_child(a); a.dress({})
	var cells:Array=job.cells; var cols=int(job.cols); var rows=ceili(cells.size()/float(cols)); var im=Image.create(cw*cols,ch*rows,false,Image.FORMAT_RGB8); var last=""
	for i in cells.size():
		var c:Dictionary=cells[i]; var key=JSON.stringify([c.who,c.get("person",{}),c.get("clothes",{}),c.get("dyes",{}),c.get("worn",{})])
		if key!=last:
			a.dress_studio({}); a.person=c.get("person",{}); a.set_model(c.who); a.wear(c.get("worn",{})); a.dress_studio(c.get("clothes",{}),c.get("dyes",{})); last=key
		var zoom:float=c.get("zoom",1.0); cam.size=2.0/zoom; cam.position=Vector3(0,c.get("y",.93),5)
		a.rotation.y=c.get("angle",.35)
		var act:String=c.get("act","idle"); var speed:float={"walk":1.75,"run":4.65}.get(act,0.0); var name_:="" if act in ["idle","walk","run"] else act
		for q in 8: a.animate(0.0,"wave" if act=="idle" else "",.05); a._imported._player.advance(.05)
		var steps:=int(ceil((.6+c.get("t",.5))/.04))
		for q in steps:
			a.animate(speed,name_,.04); a._imported._player.advance(.04)
		await process_frame; await process_frame
		await RenderingServer.frame_post_draw
		var g=view.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); im.blit_rect(g,Rect2i(0,0,cw,ch),Vector2i((i%cols)*cw,(i/cols)*ch))
	im.save_png(job.out); print("sheet ",job.out," tris ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
