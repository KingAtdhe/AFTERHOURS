extends SceneTree
# watches the residents by themselves for a while and writes down what they say to each other and to the player
func _initialize(): go.call_deferred()
func go():
	load("res://world/mind.gd")._loaded=true
	var g=load("res://main.tscn").instantiate(); root.add_child(g)
	for i in 30: await process_frame
	g._be("w_dante"); for i in 30: await process_frame
	g._play(); for i in 300: await process_frame
	var r=g.locals.residents; var said={}; var walked={}; var log=[]; var shot=false
	for i in 60*150:
		await process_frame
		for one in r.people:
			if one.state=="walk": walked[one.person.id]=true
			if one.speaking() and said.get(one.person.id,"")!=one.words.text:
				said[one.person.id]=one.words.text; log.append("%3ds %s: %s"%[i/60,one.person.name,one.words.text])
				if not shot and r._chats.size()>0 and i>600:
					shot=true; var a=r._chats[0].who[0]; var b=r._chats[0].who[1]; var mid=(a.global_position+b.global_position)*.5; var side=(a.global_position-b.global_position).normalized().cross(Vector3.UP); var cam=Camera3D.new(); g.add_child(cam); cam.fov=45; cam.global_position=mid+side*3.1+Vector3.UP*1.6; cam.look_at(mid+Vector3.UP*1.2); cam.make_current(); g.hud.hide()
					for k in 25: a.shown=true; b.shown=true; cam.make_current(); await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("/tmp/glam/chat.png"); cam.free(); g.hud.show(); g.player.camera.make_current()
	print("\n".join(log.slice(0,34))); print(walked.keys()," walked, ",log.size()," lines"); quit()
