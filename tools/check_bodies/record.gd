extends SceneTree
# every person, every clip: the final bone matrices as the picture uses them
const Person := preload("res://actor/person.gd")
const Avatar := preload("res://actor/local_avatar.gd")
func _initialize(): go.call_deferred()
func grid(o): return o
func go():
	Engine.max_fps=0
	var eye=Camera3D.new(); root.add_child(eye); eye.position=Vector3(0,1.2,-3); eye.look_at(Vector3(0,1,0)); eye.make_current()
	var who=[]
	for m in ["female","male"]:
		for f in Person.FACES[m]: who.append([m,f])
	var part=int(OS.get_environment("PART")); var of=int(OS.get_environment("OF"))
	for n in who.size():
		if n%of!=part: continue
		var m=who[n][0]; var f=who[n][1]; var id=f.substr(2)
		var a=Avatar.new(); root.add_child(a); a.person=Person.DEFAULT[m].merged({"face":f},true); a.set_model(m)
		await process_frame
		var item=a.find_children("Whole*","MeshInstance3D",true,false)[0]
		var ar=item.mesh.surface_get_arrays(0)
		var file=FileAccess.open("/tmp/def/%s.bin"%id,FileAccess.WRITE)
		file.store_32(ar[0].size()); file.store_32(ar[12].size()); file.store_32(ar[10].size()/ar[0].size())
		file.store_buffer(ar[0].to_byte_array()); file.store_buffer(PackedInt32Array(ar[12]).to_byte_array()); file.store_buffer(PackedInt32Array(ar[10]).to_byte_array()); file.store_buffer(ar[11].to_byte_array())
		var player=a._imported._player; var rows=[]
		var sk=item.get_skin_reference(); var rid=sk.get_skeleton(); var count=RenderingServer.skeleton_get_bone_count(rid)
		file.store_32(count)
		var node=item.global_transform
		var ts=FileAccess.open("/tmp/def/%s.txt"%id,FileAccess.WRITE)
		for clip in player.get_animation_list():
			var an=player.get_animation(clip); if an.length<=0.01: continue
			player.stop(); player.play(clip,0.0); var steps=6
			for k in steps:
				player.seek(an.length*(k+.5)/steps,true); player.advance(0)
				await process_frame
				await process_frame
				var buf=PackedFloat32Array()
				for b in count:
					var t=node*RenderingServer.skeleton_bone_get_transform(rid,b) if false else RenderingServer.skeleton_bone_get_transform(rid,b)
					for c in [t.basis.x,t.basis.y,t.basis.z,t.origin]: buf.append_array([c.x,c.y,c.z])
				file.store_buffer(buf.to_byte_array()); ts.store_line("%s|%.3f"%[clip,an.length*(k+.5)/steps])
		file.close(); ts.close(); a.free(); print("# ",id," ",count)
	quit()
