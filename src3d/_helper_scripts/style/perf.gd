extends SceneTree
func _initialize(): go.call_deferred()
func go():
	for on in [false,true]:
		var all=[]
		for i in 120:
			var a=load("res://actor/local_avatar.gd").new(); root.add_child(a); a.set_model("female" if i%2 else "male"); a.dress_studio({"top":"long_coat","bottom":"wide_trousers"}); all.append(a)
			if not on:
				for m in a.find_children("ArmRoom*","",true,false): m.free()
		for i in 20: await process_frame
		var t=Time.get_ticks_usec()
		for f in 200:
			for a in all: a.animate(1.2,"",.016)
			await process_frame
		print(on," ms per character and frame ",(Time.get_ticks_usec()-t)/1000.0/200/120)
		for a in all: a.free()
	quit()
