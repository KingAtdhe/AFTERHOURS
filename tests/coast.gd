## Run with godot --headless --path client --script ../tests/coast.gd
extends SceneTree

const CHECKPOINTS := [
	Vector3(0,0,6), Vector3(-10,0,-4), Vector3(10,0,-5), Vector3(0,0,-11)
]


func _initialize() -> void:
	var scene := preload("res://world/coast.gd").new()
	root.add_child(scene)
	await physics_frame
	await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.78
	capsule.radius = .32
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	for point: Vector3 in CHECKPOINTS:
		query.transform = Transform3D(Basis.IDENTITY,point+Vector3.UP*.90)
		var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP,point-Vector3.UP)
		var floor_hit := space.intersect_ray(ray)
		if floor_hit.is_empty() or absf(floor_hit.position.y) > .01 or not space.intersect_shape(query).is_empty():
			push_error("Missing floor or obstructed city stop at %s" % point)
			quit(1)
			return
	print("Coast spawn and three discovery points clear.")
	quit()
