extends SceneTree
func _initialize():
	var a=preload("res://actor/local_avatar.gd").new(); root.add_child(a); a.dress({})
	for w in ["female","male"]:
		a.set_model(w)
		for s in ["ankle_boots","suede_sneakers"]:
			a.dress_studio({"shoes":s})
			var f=a._imported.find_children("*","MeshInstance3D",true,false)[0].mesh.get_faces()
			for i in range(0,f.size(),3):
				var c=(f[i]+f[i+1]+f[i+2])/3
				if c.y<.034: print(w,s,c,(f[i]-f[i+1]).cross(f[i]-f[i+2]).length()/2)
	quit()
