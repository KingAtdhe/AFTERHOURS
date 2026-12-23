extends SceneTree
func _initialize(): go.call_deferred()
func go():
	var a=preload("res://actor/local_avatar.gd").new(); root.add_child(a); a.dress({})
	for m in ["street","","female","male"]:
		a.set_model(m); var rig=a._rig if m=="" else (a.skeleton if m=="street" else a._imported.find_children("*","Skeleton3D",true,false)[0])
		var t=Transform3D.IDENTITY; var n=rig
		while n!=a: t=n.transform*t; n=n.get_parent()
		for i in rig.get_bone_count():
			var b=rig.get_bone_name(i)
			if b.containsn("arm") or b.containsn("hand") and not b.containsn("index") and not b.containsn("ring") and not b.containsn("thumb") and not b.containsn("middle") and not b.containsn("pinky") or b.containsn("neck") or b.containsn("head") or b.containsn("chest") or b.containsn("spine"): print(m,"|",b,"|",(t*rig.get_bone_global_rest(i)).origin.snapped(Vector3.ONE*.001))
	quit()
