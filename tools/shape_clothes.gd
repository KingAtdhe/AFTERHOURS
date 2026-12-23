extends SceneTree
## The new shape for everything people wear, in two steps round tools/people_body2.py:
##   godot --headless --path client -s ../tools/shape_clothes.gd -- dump
##   python tools/people_body2.py clothes
##   godot --headless --path client -s ../tools/shape_clothes.gd -- pack
## dump writes the points as the game sees them (the import may reorder them), pack
## puts the ways they have to go into client/assets/people/shape_<who>.res.
const Garments := preload("res://actor/garments.gd")
const Person := preload("res://actor/person.gd")

func _initialize() -> void:
	var folder := (OS.get_environment("PEOPLE_SOURCE") if OS.has_environment("PEOPLE_SOURCE") else "/home/claude/src3d/people").path_join("build")
	var dump: bool = "dump" in OS.get_cmdline_user_args()
	for model: String in ["female","male"]:
		var ids: Array = Garments.ITEMS.keys().filter(func(id): return ResourceLoader.exists("res://assets/garments/%s_%s.glb"%[model,id]))
		if dump:
			var file := FileAccess.open(folder.path_join("points_%s.bin"%model),FileAccess.WRITE)
			var names := ["body"]
			var sizes := [Person.data().bodies[model].v.size()]
			var all: Array[PackedVector3Array] = [Person.data().bodies[model].v]
			for id: String in ids:
				var points: PackedVector3Array = _mesh(model,id).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				names.append(id)
				sizes.append(points.size())
				all.append(points)
			var hair: Dictionary = (load("res://assets/people/hair.res") as Resource).get_meta("hair")
			for style: String in Person.HAIR:
				if Person.HAIR[style].has("low"):
					names.append("hair:"+style)
					sizes.append(hair[style][model].v.size())
					all.append(hair[style][model].v)
			for points in all:
				file.store_buffer(points.to_byte_array())
			FileAccess.open(folder.path_join("points_%s.json"%model),FileAccess.WRITE).store_string(JSON.stringify({"names":names,"sizes":sizes,"tops":ids.filter(func(id): return Garments.ITEMS[id].slot == "top" and not Garments.ITEMS[id].has("whole")),"shut":ids.filter(func(id): return Garments.ITEMS[id].has("closed") or id in ["big_tee","white_tee","teal_tee","polo_shirt","camp_shirt"])}))
			print(model," ",names.size()," meshes")
		else:
			var head: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("shape_%s.json"%model)))
			var blob := FileAccess.get_file_as_bytes(folder.path_join("shape_%s.bin"%model))
			var data := {"head":PackedFloat32Array(head.head), "joints":{}, "ways":{}}
			for bone: String in head.joints:
				data.joints[bone] = Vector3(head.joints[bone][0],head.joints[bone][1],head.joints[bone][2])
			var at := 0
			for i in head.names.size():
				var bytes := int(head.sizes[i])*6 # three half floats
				data.ways[head.names[i]] = blob.slice(at,at+bytes)
				at += bytes
			var result := Resource.new()
			result.set_meta("shape",data)
			var out := "res://assets/people/shape_%s.res"%model
			assert(ResourceSaver.save(result,out,ResourceSaver.FLAG_COMPRESS) == OK)
			print(out," ",FileAccess.get_file_as_bytes(out).size()/1024," KB")
	quit()

func _mesh(model: String, id: String) -> Mesh:
	var scene := (load("res://assets/garments/%s_%s.glb"%[model,id]) as PackedScene).instantiate()
	var mesh := (scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D).mesh
	scene.free()
	return mesh
