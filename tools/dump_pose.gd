extends SceneTree
## Writes the skin matrices of both characters sitting on the ground, in the space of
## their meshes, for the skirt shapes of tools/fit_person.py: tools/ground_pose.json.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var result := {}
	for model: String in ["female","male"]:
		var actor := preload("res://actor/local_avatar.gd").new()
		root.add_child(actor)
		actor.dress({})
		actor.set_model(model)
		actor.animate(0.0,"sit_ground",1.0)
		var player: AnimationPlayer = actor._imported._player
		player.play(actor._imported._clips["sit_ground_loop"],0.0)
		player.seek(player.current_animation_length*.4,true)
		player.pause()
		await process_frame
		var rig: Skeleton3D = actor._imported.find_children("*","Skeleton3D",true,false)[0]
		var body: MeshInstance3D = rig.get_parent().find_children("*","MeshInstance3D",true,false)[0]
		var skin := body.skin
		var rows := {}
		var to_mesh := Transform3D.IDENTITY
		for i in skin.get_bind_count():
			var bone := skin.get_bind_bone(i)
			if bone < 0:
				bone = rig.find_bone(skin.get_bind_name(i))
			if i == 0:
				to_mesh = (rig.get_bone_global_rest(bone)*skin.get_bind_pose(i)).affine_inverse()
			var m := to_mesh*rig.get_bone_global_pose(bone)*skin.get_bind_pose(i)
			rows[rig.get_bone_name(bone).replace("mixamorig","").trim_prefix(":").trim_prefix("_")] = [m.basis.x.x,m.basis.y.x,m.basis.z.x,m.origin.x,m.basis.x.y,m.basis.y.y,m.basis.z.y,m.origin.y,m.basis.x.z,m.basis.y.z,m.basis.z.z,m.origin.z]
		result[model] = rows
		actor.queue_free()
	var file := FileAccess.open(ProjectSettings.globalize_path("res://")+"../tools/ground_pose.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(result))
	file.close()
	print("poses written")
	quit()
