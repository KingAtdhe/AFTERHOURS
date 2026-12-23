extends SceneTree
func _initialize():
	var a=preload("res://actor/local_avatar.gd").new(); root.add_child(a); a.dress({}); a.set_model("female")
	for c in [{},{"shoes":"ankle_boots"},{"bottom":"cargo_trousers"},{"bottom":"cargo_trousers","shoes":"ankle_boots"}]:
		a.dress_studio(c)
		for m in a._imported.find_children("*","MeshInstance3D",true,false): 
			var f=m.mesh.get_faces(); var n=0
			for i in range(0,f.size(),3):
				if maxf(f[i].y,maxf(f[i+1].y,f[i+2].y))<.06: n+=1
			print(c," ",m.name," ",f.size()/3," low ",n," vis ",m.visible)
	quit()
