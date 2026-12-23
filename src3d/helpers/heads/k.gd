extends SceneTree
func _initialize(): go.call_deferred()
func go():
	for m in ["female","male"]:
		var a=load("res://actor/local_avatar.gd").new(); root.add_child(a); a.person=load("res://actor/person.gd").DEFAULT[m]; a.set_model(m); a.dress_studio({})
		await process_frame
		for h in a.find_children("*","MeshInstance3D",true,false):
			if h.skin and h.visible: var b=h.mesh.get_aabb(); print(m," ",h.name," ",b.position.y," ",b.end.y," scale ",h.global_transform.basis.get_scale()," o ",h.global_position)
	quit()
