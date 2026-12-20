extends SceneTree

const Avatar = preload("res://actor/avatar.gd")

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var actor := Avatar.new()
	root.add_child(actor)
	var largest := 0
	for k in 4:
		for j in 4:
			var look := {"eyes": j, "face": k, "skin": j, "top": k, "hair": k, "style": j, "bottom": j}
			actor.dress(look)
			var original := actor.get_child(0)
			actor.dress(look)
			if actor.get_child_count()!=1 or original!=actor.get_child(0):
				return _fail("Appearance refresh rebuilt an unchanged model.")
			var meshes := actor.find_children("*","MeshInstance3D",true,false)
			if meshes.size() != 1:
				return _fail("Expected a single skinned surface.")
			var rig := original as Skeleton3D
			if not rig or rig.get_bone_count() != (12 if j==2 else 11):
				return _fail("Missing skeleton or garment bone.")
			var triangles := 0
			for item in meshes:
				var arrays: Array = item.mesh.surface_get_arrays(0)
				var n: int = arrays[Mesh.ARRAY_VERTEX].size()
				if n == 0 or arrays[Mesh.ARRAY_TEX_UV].size() != n or arrays[Mesh.ARRAY_NORMAL].size() != n:
					return _fail("Incomplete vertex data.")
				if item.skin.get_bind_count() != rig.get_bone_count():
					return _fail("Incorrect skin binding count.")
				var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
				var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
				if bones.size()!=n*4 or weights.size()!=n*4:
					return _fail("Expected four weight entries per vertex.")
				var hinges := {}
				for v in n:
					var root_index := v*4
					var total := 0.0
					for q in 4:
						var slot := root_index+q
						if bones[slot]<0 or bones[slot]>=rig.get_bone_count():
							return _fail("Invalid bone index.")
						total += weights[slot]
					if absf(total-1.0)>0.0001:
						return _fail("Weights no longer sum to one.")
					if weights[root_index+1]>0.01 and weights[root_index]>0.01:
						hinges[rig.get_bone_name(bones[root_index+1])] = true
				for bone in ["Knee-1","Knee1","Elbow-1","Elbow1"]:
					if not hinges.has(bone):
						return _fail("Missing blend at "+bone)
				triangles += int(arrays[Mesh.ARRAY_INDEX].size()/3)
			largest = maxi(largest,triangles)
			for action in ["wave","dance","sit",""]:
				for frame in 75:
					actor.animate(4.0 if action=="" else 0.0,action,1.0/60)
				for bone in rig.get_bone_count():
					if not rig.get_bone_global_pose(bone).is_finite():
						return _fail("Invalid joint transform.")
	print("Avatar checks passed for 16 looks. Max triangles sampled = ",largest)
	quit()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
