extends SceneTree
# SPEC lines: model|face|what|angle|{person}|from|to   what: walk:1.2, run:4, clip name in the player, or an emote
const Person := preload("res://actor/person.gd")
const Avatar := preload("res://actor/local_avatar.gd")
func _initialize(): go.call_deferred()
func env(k,d): return OS.get_environment(k) if OS.has_environment(k) else d
func go():
	var env_=WorldEnvironment.new(); env_.environment=Environment.new(); env_.environment.background_mode=Environment.BG_COLOR; env_.environment.background_color=Color("c9ccd2"); env_.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env_.environment.ambient_light_color=Color.WHITE; env_.environment.ambient_light_energy=.7; root.add_child(env_)
	var sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-40,30,0); sun.light_energy=1.0; root.add_child(sun)
	var floor_=MeshInstance3D.new(); floor_.mesh=PlaneMesh.new(); floor_.mesh.size=Vector2(6,6); var fm=StandardMaterial3D.new(); fm.albedo_color=Color("a9adb6"); floor_.material_override=fm; root.add_child(floor_)
	var list=env("SPEC","").split("\n",false); var cols=int(env("COLS","10")); var cell=Vector2i(int(env("CELL_W","200")),int(env("CELL_H","380"))); var W=Image.create(cols*cell.x,list.size()*cell.y,false,Image.FORMAT_RGB8)
	var eye=Camera3D.new(); eye.projection=Camera3D.PROJECTION_ORTHOGONAL; var F=env("FOCUS","0.95 2.05").split(" "); eye.size=float(F[1]); root.add_child(eye); eye.make_current(); eye.position=Vector3(0,float(F[0])+.35,-5); eye.look_at(Vector3(0,float(F[0]),0)); root.size=cell
	var fps=float(env("FPS","0"))
	for n in list.size():
		var p=list[n].split("|"); var a=Avatar.new(); root.add_child(a); var more={"face":p[1]}; more.merge(JSON.parse_string(p[4]) if p.size()>4 and p[4]!="" else {}); a.dress(Person.DEFAULT[p[0]].merged(more,true),{}); a.rotation.y=deg_to_rad(float(p[3])+float(env("TURN","0"))); a.life.amount=0.0 if a.life else 0.0
		var pl: AnimationPlayer=a._imported._player; pl.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		var speed=0.0; var act=""; var clip=""
		if ":" in p[2]: speed=float(p[2].get_slice(":",1)) 
		elif "/" in p[2] or p[2] in ["run","walk"] or p[2].begins_with("walk_") or p[2].begins_with("talk") or p[2].begins_with("idle_"): clip=p[2]
		elif p[2]!="idle": act=p[2]
		for k in 40: a.animate(speed if speed else 0.0,"",1.0/30); pl.advance(1.0/30)
		if act: a.animate(0,act,1.0/30)
		if clip: pl.play(clip,0)
		var long=pl.current_animation_length; var from=float(p[5]) if p.size()>5 else 0.0; var to=float(p[6]) if p.size()>6 else long; var total=cols if fps==0 else int((to-from)*fps)
		if n==0: print(p[2]," ",pl.current_animation," ",long)
		for c in total:
			var at=from+(to-from)*c/(total if fps==0 else float(total)); 
			pl.speed_scale=1.0; pl.seek(fposmod(at,long) if at!=long else at,true); await process_frame; await process_frame; await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
			if fps==0: W.blit_rect(im,Rect2i(Vector2i.ZERO,cell),Vector2i(c*cell.x,n*cell.y))
			else: im.save_jpg("%s/%02d_%04d.jpg"%[env("OUT",""),n,c],.92)
		a.free()
	if fps==0: W.save_png(env("OUT",""))
	print("# done"); quit()
