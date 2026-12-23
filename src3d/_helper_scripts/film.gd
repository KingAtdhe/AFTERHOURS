extends SceneTree
var n:=0
func _initialize(): go.call_deferred()
func shot():
	await RenderingServer.frame_post_draw
	var g=root.get_texture().get_image(); g.convert(Image.FORMAT_RGB8); g.save_jpg("/tmp/film/%04d.jpg"%n,.9); n+=1
func go():
	var c=load("res://world/city.gd").new(); root.add_child(c); c.cycling=false; c.set_hour(16.6)
	var cam=Camera3D.new(); root.add_child(cam); cam.make_current(); cam.fov=48
	var L=load("res://actor/local_avatar.gd"); var A=[]
	for m in ["female","male"]:
		var a=L.new(); root.add_child(a); a.dress({}); a.set_model(m); A.append(a)
	A[0].dress_studio({"top":"hoodie","bottom":"cargo_trousers"})
	# across the plaza: stand, walk, run, walk, stop
	var x=[-8.2,-9.0]; var z=[1.5,.35]; var v=0.0
	for f in 300:
		var goal=0.0 if f<15 else 1.75 if f<120 else 4.65 if f<180 else 1.75 if f<235 else 0.0
		v=move_toward(v,goal,9.0/30)
		for i in 2:
			x[i]+=v/30; A[i].position=Vector3(x[i],0,z[i]); A[i].rotation.y=-PI/2; A[i].animate(v,"",1.0/30)
		cam.position=Vector3(x[0]+3.3,1.35,z[0]+1.55); cam.look_at(Vector3(x[0]-.3,.92,z[0]-.55))
		await process_frame; await shot()
	# greeting
	for i in 2: A[i].position=Vector3([-.55,.65][i],0,3.2); A[i].rotation.y=PI+[.12,-.12][i]
	cam.position=Vector3(0,1.5,7.6); cam.look_at(Vector3(0,.98,3))
	for f in 105:
		for i in 2: A[i].animate(0,"wave" if f>=12+i*8 and f<12+i*8+69 else "",1.0/30)
		await process_frame; await shot()
	# seated on the plaza bench
	for i in 2: A[i].position=Vector3(5.7+[-.55,.6][i],-.02,4.98); A[i].rotation.y=PI
	cam.position=Vector3(7.6,1.35,9.0); cam.look_at(Vector3(5.7,.75,5))
	for f in 85:
		for i in 2: A[i].animate(0,"sit",1.0/30)
		await process_frame; await shot()
	quit()
