extends SceneTree
# Plays the game's own clips on the new skeletons: every bone turns in the world as it does on
# the Studio skeleton, measured from a common pose (limb directions of the clip skeleton).
var P={"w":"female","m":"male"}
func _initialize(): go.call_deferred()
func plain(n): return String(n).replace("mixamorig","").trim_prefix(":").trim_prefix("_")
func unused(): pass
func go():
	var v:=SubViewport.new(); v.size=Vector2i(420,840); v.own_world_3d=true; v.msaa_3d=Viewport.MSAA_4X; v.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var e=Environment.new(); e.background_mode=Environment.BG_COLOR; e.background_color=Color(.86,.86,.87); e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color=Color("fff8f2"); e.ambient_light_energy=.75; var w=WorldEnvironment.new(); w.environment=e; v.add_child(w)
	var s=DirectionalLight3D.new(); s.rotation_degrees=Vector3(-30,-65,0); s.light_energy=.7; s.shadow_enabled=true; v.add_child(s)
	var c=Camera3D.new(); v.add_child(c); c.make_current(); c.fov=16; c.position=Vector3(6.6,1.05,-1.6); c.look_at(Vector3(0,.88,0)); var n=0
	var shots=[["idle",2.0],["emotes/stance",2.0],["walk",.35],["run",.2],["emotes/wave",1.0],["sit",1.0]]
	var sheet=Image.create(420*shots.size(),1680,false,Image.FORMAT_RGB8)
	for who in ["w","m"]:
		var d=GLTFDocument.new(); var st=GLTFState.new(); d.append_from_file("/tmp/glam/whole_%s.glb"%who,st); var m=d.generate_scene(st); v.add_child(m); m.scale=Vector3.ONE*1.8
		var rig: Skeleton3D=m.find_children("*","Skeleton3D",true,false)[0]
		var src=load("res://assets/avatars/%s-avatar-mobile.glb"%P[who]).instantiate(); v.add_child(src); src.visible=false; var sr: Skeleton3D=src.find_children("*","Skeleton3D",true,false)[0]; var ap: AnimationPlayer=src.find_children("*","AnimationPlayer",true,false)[0]; ap.add_animation_library("emotes",load("res://assets/avatars/%s-emotes.res"%P[who]))
		var names={}; for b in rig.get_bone_count(): names[plain(rig.get_bone_name(b))]=b
		var snames={}; for b in sr.get_bone_count(): snames[plain(sr.get_bone_name(b))]=b
		if n==0: print(ap.get_animation_list()); print("missing ",names.keys().filter(func(k): return not snames.has(k)))
		var next={"LeftArm":"LeftForeArm","LeftForeArm":"LeftHand","LeftHand":"LeftHandMiddle1","LeftUpLeg":"LeftLeg","LeftLeg":"LeftFoot","LeftShoulder":"LeftArm","Spine":"Spine1","Spine1":"Spine2","Neck":"Head"}
		for k in next.keys(): if k.begins_with("Left"): next[k.replace("Left","Right")]=next[k].replace("Left","Right")
		# the two skeletons' space against the world
		var A=rig.global_transform.basis.orthonormalized(); var B=sr.global_transform.basis.orthonormalized()
		var align={}
		for k in names:
			var q=Quaternion.IDENTITY; var kk=k
			if k.contains("Hand") and k.length()>9: kk=k.substr(0,k.find("Hand")+4) # fingers go with the hand
			if next.has(kk) and names.has(next[kk]):
				var a=A*(rig.get_bone_global_rest(names[next[kk]]).origin-rig.get_bone_global_rest(names[kk]).origin); var b=B*(sr.get_bone_global_rest(snames[next[kk]]).origin-sr.get_bone_global_rest(snames[kk]).origin); q=Quaternion(a.normalized(),b.normalized())
				if not (k.contains("Arm") or k.contains("Hand") or k.contains("Leg") or k.contains("Shoulder")): q=Quaternion.IDENTITY
			align[k]=Basis(q)
		var hip=snames["Hips"]; var size=(A*rig.get_bone_global_rest(names["Hips"]).origin).y/(B*sr.get_bone_global_rest(hip).origin).y
		for shot in shots:
			if not ap.has_animation(shot[0]): print("no ",shot[0]); n+=1; continue
			ap.play(shot[0]); ap.seek(shot[1],true); ap.advance(0.0); await process_frame
			ap.seek(shot[1],true); ap.pause()
			for b in rig.get_bone_count(): # parents come first is not certain: write in global terms by depth
				pass
			var order=[]; var todo=[]; for b in rig.get_bone_count(): if rig.get_bone_parent(b)<0: todo.append(b)
			while todo: var b=todo.pop_front(); order.append(b); todo.append_array(rig.get_bone_children(b))
			for b in order:
				var k=plain(rig.get_bone_name(b)); if not snames.has(k): continue
				var sb=snames[k]; var turn=B*(sr.get_bone_global_pose(sb).basis.orthonormalized()*sr.get_bone_global_rest(sb).basis.orthonormalized().inverse())*B.inverse()
				var want=A.inverse()*turn*align[k]*A*rig.get_bone_global_rest(b).basis.orthonormalized(); var pa=rig.get_bone_parent(b); var pb=rig.get_bone_global_pose(pa).basis.orthonormalized() if pa>=0 else Basis.IDENTITY
				rig.set_bone_pose_rotation(b,(pb.inverse()*want).orthonormalized().get_rotation_quaternion())
				if k=="Hips": var off=B*(sr.get_bone_global_pose(sb).origin-sr.get_bone_global_rest(sb).origin)*size; var at=rig.get_bone_global_rest(b).origin+A.inverse()*off; var pt=rig.get_bone_global_pose(pa) if pa>=0 else Transform3D.IDENTITY; rig.set_bone_pose_position(b,pt.affine_inverse()*at)
			for k in 3: await process_frame
			await RenderingServer.frame_post_draw
			var im=v.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); sheet.blit_rect(im,Rect2i(0,0,420,840),Vector2i((n%shots.size())*420,(n/shots.size())*840)); n+=1
		m.free(); src.free()
	sheet.save_png("/tmp/glam/move.png"); quit()
