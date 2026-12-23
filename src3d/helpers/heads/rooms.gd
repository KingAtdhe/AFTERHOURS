extends SceneTree
# HOME=foundry HOURS=16.5,21 LAYOUT=json OUT=x
func _initialize(): go.call_deferred()
func go():
	var id=OS.get_environment("HOME_ID"); var hours=OS.get_environment("HOURS").split(","); var sheet=Image.create(960*2,540*hours.size(),false,Image.FORMAT_RGB8)
	for h in hours.size():
		var home=load("res://world/home.gd").new(); home.home_id=id; home.cycling=false
		var rows=[]
		var L=OS.get_environment("LAYOUT")
		if L: rows=JSON.parse_string(L).map(func(r): return [r[0],int(r[1]),int(r[2]),int(r[3])])
		home._layout=rows; root.add_child(home); home.set_hour(float(hours[h]))
		if rows: print("problem: ",home._problem(rows))
		var c=Camera3D.new(); c.fov=62; root.add_child(c); c.make_current(); var s=home._spec
		for k in 2:
			c.position=Vector3(s.x[1]-1.2,1.9,s.z[1]-1.2) if k==0 else Vector3(s.x[0]+1.6,1.7,s.z[1]-3.0)
			c.look_at(Vector3(s.x[0]*.35,1.25,s.z[0]) if k==0 else Vector3(s.x[1]*.6,1.2,s.z[0]+1))
			for i in 5: await process_frame
			await RenderingServer.frame_post_draw
			var im=root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(960,540); sheet.blit_rect(im,Rect2i(0,0,960,540),Vector2i(k*960,h*540))
		c.free(); home.free()
	sheet.resize(sheet.get_width()*3/4,sheet.get_height()*3/4); sheet.save_png("/tmp/heads/%s.png"%OS.get_environment("OUT")); print("shot"); quit()
