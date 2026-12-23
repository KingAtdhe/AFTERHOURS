extends SceneTree
# what a new player sees: creator as it opens, then in the street: idle front, face, walking, running
func _initialize(): go.call_deferred()
var n=0
func snap():
	await RenderingServer.frame_post_draw
	var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.save_png("/tmp/heads/f%d.png"%n); n+=1
func go():
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 40: await process_frame
	print("model=",g.profile.model_id," person=",g.profile.person," clothes=",g.profile.clothes," fresh=",g.profile.fresh)
	g._create(true)
	for i in 60: await process_frame
	await snap()
	var c=g.creator if "creator" in g else null
	print("person in creator=",g.avatar.person)
	g._play()
	for i in 20: await process_frame
	for l in g.get_children(): if l is CanvasLayer: l.visible=false
	var cam=Camera3D.new(); g.add_child(cam); cam.fov=30
	for k in 5:
		var act=["idle","idle","idle","",""][k]; var speed=[0.0,0.0,0.0,1.6,4.0][k]
		for i in 50:
			await process_frame
			if k>2: g.avatar.animate(speed,"",.03)
		var f=g.avatar.global_position; var a=g.avatar.global_rotation.y+[.35,.25,1.4,.9,.9][k]
		var aim=f+Vector3(0,[.92,1.62,.92,.92,.92][k],0); var far=[4.2,1.15,4.2,4.2,4.2][k]
		cam.global_position=aim+Vector3(-sin(a),.05,-cos(a))*far; cam.look_at(aim); cam.make_current()
		for i in 3: await process_frame
		await snap()
	quit()
