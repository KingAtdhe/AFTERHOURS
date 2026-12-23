extends SceneTree
## JOBS: [{out, cols, cells:[{who,shape,clothes,dyes,worn,clip,share,angle,person}], zoom, y}]
const Person=preload("res://actor/person.gd")
func _initialize(): go.call_deferred()
func go():
	var view=SubViewport.new(); view.own_world_3d=true; view.render_target_update_mode=SubViewport.UPDATE_DISABLED; view.msaa_3d=Viewport.MSAA_4X; root.add_child(view)
	var w=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.55; w.environment=e; view.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,-35,0); s.light_energy=.9; view.add_child(s)
	var cam=Camera3D.new(); view.add_child(cam); cam.make_current(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	var actors=[]
	for job in JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("JOBS"))):
		var cells:Array=job.cells; var cols:int=job.get("cols",cells.size()); var rows:=ceili(cells.size()/float(cols)); var zoom:float=job.get("zoom",1.0)
		var cw:=int(job.get("w",250)); var ch:=int(job.get("h",440)); var tall:=1.98/zoom; var wide:=tall*cw/ch
		while actors.size()<cells.size():
			var a=preload("res://actor/local_avatar.gd").new(); view.add_child(a); a.dress({}); actors.append(a)
		view.size=Vector2i(cw*cols,ch*rows); cam.size=tall*rows; cam.position=Vector3(0,0,20)
		for i in actors.size():
			var a=actors[i]; a.visible=i<cells.size()
			if not a.visible: continue
			var c=cells[i]; var p=Person.DEFAULT[c.who].duplicate(true); p.shape=c.get("shape","average"); p.merge(c.get("person",{}),true)
			var key=JSON.stringify([c.who,p,c.get("clothes",{}),c.get("dyes",{}),c.get("worn",{})])
			if a.get_meta("key","")!=key:
				a.set_meta("key",key); a.set_model(c.who); a.set_person(p); a.wear(c.get("worn",{})); a.dress_studio(c.get("clothes",{}),c.get("dyes",{}))
			a.position=Vector3((i%cols-(cols-1)*.5)*wide,((rows-1)*.5-i/cols)*tall-tall*.5+.05-(job.get("y",.0)),0); a.rotation.y=PI-float(c.get("angle",.35)); a.position.x-=.45*sin(float(c.get("angle",.35))) if c.get("clip","")=="sit_ground" else 0.0
			var clip:String=c.get("clip","idle"); a.animate({"walk":1.2,"run":4.25}.get(clip,0.0),"" if clip in ["idle","walk","run"] else clip,1.0)
			var m=a._imported; var pl:AnimationPlayer=m._player; var from:float=c.get("share",.3)
			for q in 3: a.animate(0.0 if not clip in ["walk","run"] else 1.7,"" if clip in ["idle","walk","run"] else clip,1.0)
			if clip=="sit_ground": pl.play(m._clips["sit_ground_loop"],0.0)
			else: pl.play(m._clips[clip],0.0)
			pl.seek(from*pl.current_animation_length,true); pl.pause()
		await process_frame
		view.render_target_update_mode=SubViewport.UPDATE_ONCE
		await process_frame
		await RenderingServer.frame_post_draw
		var g=view.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.save_jpg(job.out,.9); print("look ",job.out)
	quit()
