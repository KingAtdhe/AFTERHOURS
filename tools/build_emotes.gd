extends SceneTree
## Packs the tracks of tools/make_emotes.py into one compact animation library
## per Studio character.
## godot --headless --path client -s ../tools/build_emotes.gd -- <folder with female.bin and male.bin>
## With "duets" after the folder it packs the paired emotes of tools/make_duets.py,
## with "manners" the standing, talking and listening of tools/natural_moves.py.
## With "add" the clips join those that are there already (or replace their namesakes).
const Imported = preload("res://actor/imported_model.gd")

func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var kind := "emotes"
	for other: String in ["duets","manners"]:
		if other in OS.get_cmdline_user_args():
			kind = other
	for id: String in Imported.PATHS:
		var scene := (load(Imported.PATHS[id]) as PackedScene).instantiate()
		var player: AnimationPlayer = scene.find_children("*","AnimationPlayer",true,false)[0]
		var skeleton: Skeleton3D = scene.find_children("*","Skeleton3D",true,false)[0]
		var path := String(player.get_node(player.root_node).get_path_to(skeleton))
		var file := FileAccess.open(folder.path_join(id+".bin"),FileAccess.READ)
		var clips: Array = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
		var out := "res://assets/avatars/%s-%s.res"%[id,kind]
		var library := AnimationLibrary.new()
		if "add" in OS.get_cmdline_user_args():
			library = (load(out) as AnimationLibrary).duplicate()
		for clip: Dictionary in clips:
			var frames := int(clip.frames)
			var fps := float(clip.fps)
			var result := Animation.new()
			result.length = (frames-1)/fps
			result.loop_mode = Animation.LOOP_LINEAR if clip.loop else Animation.LOOP_NONE
			for track: Array in clip.tracks:
				var bone := String(track[0]).replace(":","_")
				assert(skeleton.find_bone(bone) >= 0,bone)
				var turning: bool = track[1] == "r"
				var keys := int(track[2]) if track.size() > 2 else frames # fingers that hardly move have one
				var values := file.get_buffer(keys*(16 if turning else 12)).to_float32_array()
				var index := result.add_track(Animation.TYPE_ROTATION_3D if turning else Animation.TYPE_POSITION_3D)
				result.track_set_path(index,NodePath(path+":"+bone))
				for k in keys:
					if turning:
						result.rotation_track_insert_key(index,k/fps,Quaternion(values[k*4],values[k*4+1],values[k*4+2],values[k*4+3]).normalized())
					else:
						result.position_track_insert_key(index,k/fps,Vector3(values[k*3],values[k*3+1],values[k*3+2]))
			# Dropping keys is safe; Animation.compress() is not: its page edges kick the shoes 3 cm.
			result.optimize(.0015,.003,5)
			if library.has_animation(clip.name):
				library.remove_animation(clip.name)
			library.add_animation(clip.name,result)
		assert(ResourceSaver.save(library,out,ResourceSaver.FLAG_COMPRESS) == OK)
		print(out," ",FileAccess.get_file_as_bytes(out).size()/1024," KB")
		scene.free()
	quit()
