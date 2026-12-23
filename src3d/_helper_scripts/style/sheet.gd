extends SceneTree
## jobs: JSON array of {who,top,bottom,worn,out,clips,zoom,hair}
func _initialize(): go.call_deferred()
func go():
	var w=WorldEnvironment.new(); var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.62,.65,.7); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color.WHITE; e.ambient_light_energy=.8; w.environment=e; root.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-35,150,0); root.add_child(s)
	var cam=Camera3D.new(); root.add_child(cam); cam.make_current(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	var acts={"idle":[0.0,""],"walk":[1.75,""],"run":[4.65,""],"dance":[0.0,"dance"],"wave":[0.0,"wave"],"sit":[0.0,"sit"]}
	var jobs=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("JOBS")))
	var actors=[]
	for k in 3:
		var a=preload("res://actor/local_avatar.gd").new(); root.add_child(a); a.dress({}); actors.append(a)
	var size:Vector2i=root.size
	for job in jobs:
		var clips:Array=job.get("clips",["idle"])
		var zoom:float=job.get("zoom",1.0); cam.size=1.96/zoom; cam.position=Vector3(0,job.get("y",.95),5)
		var gap:float=cam.size*size.x/size.y/3.0
		for k in 3:
			var a=actors[k]; a.dress_studio({}); a.set_model(job.who); a.position.x=(k-1)*gap
			a.wear(job.get("worn",{})); a.dress_studio(job.get("clothes",{}),job.get("dyes",{}))
		var im:Image=null; var cols:=mini(2,clips.size()); var rows:=ceili(clips.size()/2.0)
		im=Image.create(size.x*cols,size.y*rows,false,Image.FORMAT_RGB8)
		for i in clips.size():
			var act=acts[clips[i]]
			for k in 3: actors[k].rotation.y=PI-job.get("angles",[.35,1.75,3.4])[k]
			for q in 40:
				for a in actors:
					a.animate(act[0],act[1],job.get("step",.02))
					if a._imported:
						a._imported._player.advance(job.get("step",.02))
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var g=root.get_texture().get_image(); g.convert(Image.FORMAT_RGB8)
			im.blit_rect(g,Rect2i(Vector2i.ZERO,size),Vector2i((i%2)*size.x,(i/2)*size.y))
		im.save_png(job.out); print("sheet ",job.out)
	quit()
