extends SceneTree
# real pictures of whole people: SPEC lines: model|face|action|angle|steps|{more of the person}|{worn}
const Person := preload("res://actor/person.gd")
const Avatar := preload("res://actor/local_avatar.gd")
func _initialize(): go.call_deferred()
func go():
	var env=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color("c9ccd2"); env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color.WHITE; env.environment.ambient_light_energy=.55; root.add_child(env)
	var sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-40,30,0); sun.light_energy=.8; root.add_child(sun)
	var list=OS.get_environment("SPEC").split("\n",false); var cols=int(OS.get_environment("COLS")) if OS.has_environment("COLS") else 8; var cell=Vector2i(int(OS.get_environment("CELL_W")) if OS.has_environment("CELL_W") else 240,int(OS.get_environment("CELL_H")) if OS.has_environment("CELL_H") else 460)
	var W=Image.create(cols*cell.x,ceili(list.size()/float(cols))*cell.y,false,Image.FORMAT_RGB8)
	var eye=Camera3D.new(); eye.projection=Camera3D.PROJECTION_ORTHOGONAL; var F=(OS.get_environment("FOCUS") if OS.has_environment("FOCUS") else "0.93 1.95").split(" "); eye.size=float(F[1]); root.add_child(eye); eye.make_current(); eye.position=Vector3(0,float(F[0]),-5); eye.look_at(Vector3(0,float(F[0]),0))
	root.size=cell
	for n in list.size():
		var p=list[n].split("|"); var a=Avatar.new(); root.add_child(a); var more={"face":p[1]}; more.merge(JSON.parse_string(p[5]) if p.size()>5 and p[5]!="" else {}); a.dress(Person.sanitize(Person.DEFAULT[p[0]].merged(more,true),p[0]) if false else Person.DEFAULT[p[0]].merged(more,true),JSON.parse_string(p[6]) if p.size()>6 else {})
		a.rotation.y=deg_to_rad(float(p[3])); var speed=1.25 if p[2]=="walk" else (4.0 if p[2]=="run" else 0.0); var act="" if speed>0 or p[2]=="idle" else p[2]
		var steps=int(p[4]) if p.size()>4 and p[4]!="" else 50
		for k in steps:
			a.animate(speed,act,1.0/60); 
			if k>steps-4: await process_frame
			else:
				a._imported._player.advance(1.0/60)
		await process_frame; await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); W.blit_rect(im,Rect2i(Vector2i.ZERO,cell),Vector2i((n%cols)*cell.x,(n/cols)*cell.y)); a.free()
	W.save_png(OS.get_environment("OUT")); print("# done"); quit()
