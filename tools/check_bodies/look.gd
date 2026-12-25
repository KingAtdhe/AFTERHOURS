extends SceneTree
# real pictures of whole people: SPEC=model:face:action:angle,... ; FOCUS=y height span
const Person := preload("res://actor/person.gd")
const Avatar := preload("res://actor/local_avatar.gd")
func _initialize(): go.call_deferred()
func go():
	var env=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color("c9ccd2"); env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color.WHITE; env.environment.ambient_light_energy=.55; root.add_child(env)
	var sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-40,30,0); sun.light_energy=.8; root.add_child(sun)
	var list=OS.get_environment("SPEC").split(","); var cols=int(OS.get_environment("COLS")) if OS.has_environment("COLS") else 8; var cell=Vector2i(200,400)
	var W=Image.create(cols*cell.x,ceili(list.size()/float(cols))*cell.y,false,Image.FORMAT_RGB8)
	var eye=Camera3D.new(); eye.projection=Camera3D.PROJECTION_ORTHOGONAL; eye.size=1.95; root.add_child(eye); eye.make_current(); eye.position=Vector3(0,.93,-5); eye.look_at(Vector3(0,.93,0))
	root.size=cell
	for n in list.size():
		var p=list[n].split(":"); var a=Avatar.new(); root.add_child(a); a.person=Person.DEFAULT[p[0]].merged({"face":p[1]},true); a.set_model(p[0])
		a.rotation.y=deg_to_rad(float(p[3])); var speed=1.25 if p[2]=="walk" else (4.0 if p[2]=="run" else 0.0); var act="" if speed>0 or p[2]=="idle" else p[2]
		var steps=int(p[4]) if p.size()>4 else 50
		for k in steps:
			a.animate(speed,act,1.0/60); 
			if k>steps-4: await process_frame
			else:
				a._imported._player.advance(1.0/60)
		await process_frame; await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); W.blit_rect(im,Rect2i(Vector2i.ZERO,cell),Vector2i((n%cols)*cell.x,(n/cols)*cell.y)); a.free()
	W.save_png("/tmp/def/look.png"); print("# done"); quit()
