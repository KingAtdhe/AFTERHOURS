## Run with godot --headless --path client --script ../tests/coast.gd
extends SceneTree

const CHECKPOINTS := [
	Vector3(0,0,6), Vector3(-10,0,-4), Vector3(10,0,-5), Vector3(0,0,-11),
	Vector3(0,0,-20), Vector3(0,0,-32), Vector3(-10.6,0,6.8), Vector3(9,0,6)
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
	# The same clock as Downtown, and nobody can walk into the sea.
	scene.cycling = false
	scene.set_hour(12.0)
	assert(scene.bay.get_shader_parameter("daylight") == 1.0)
	var lamp: OmniLight3D = scene._lamps[0][0]
	var noon := lamp.light_energy
	scene.set_hour(23.0)
	assert(scene.bay.get_shader_parameter("night") == 1.0 and lamp.light_energy > noon)
	for x in [-19.0,-10.0,-3.2,3.2,10.0,19.0]:
		query.transform = Transform3D(Basis.IDENTITY,Vector3(x,.9,-12.9))
		if space.intersect_shape(query).is_empty():
			push_error("The shore is open at %.1f"%x)
			quit(1)
			return
	print("Coast spawn, discovery points, pier and shoreline passed.")
	quit()
