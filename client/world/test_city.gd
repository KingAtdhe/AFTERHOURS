## Run with godot --headless --path client --script world/test_city.gd
extends SceneTree

const CHECKPOINTS := [
	Vector3(0,0,6), Vector3(-9,0,-8), Vector3(10,0,-8), Vector3(-11,0,6), Vector3(0,0,-14),
	Vector3(0,0,-12.6), Vector3(.3,0,-18.2), Vector3(-10,0,-13), Vector3(9,0,-13)
]


func _initialize() -> void:
	var scene := preload("city.gd").new()
	root.add_child(scene)
	await physics_frame
	await physics_frame
	scene.cycling=false
	scene.set_hour(-1.0)
	scene._process(2.0)
	assert(scene.hour==23.0)
	assert(scene.gradient.get_shader_parameter("night")==1.0)
	assert(scene.bay.get_shader_parameter("night")==1.0)
	var night_energy=scene.sun.light_energy
	scene.set_hour(36.0)
	assert(scene.hour==12.0 and scene.sun.light_energy>night_energy)
	assert(scene.gradient.get_shader_parameter("daylight")==1.0)
	scene.set_hour(17.5)
	assert(scene.gradient.get_shader_parameter("night")==0.0)
	assert(scene.gradient.get_shader_parameter("daylight")==0.0)
	scene.cycling=true
	scene._process(50.0)
	assert(abs(scene.hour-18.5)<.002)
	print("Sky cycle, pause, clock wrapping and bay light passed.")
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
	# Lamps inside stay inside, and no batch is reached by more than eight of them.
	for zone: String in scene.ROOMS:
		var lamps := scene.find_children("*","OmniLight3D",true,false).filter(func(l): return l.light_cull_mask & scene._layer(zone))
		if lamps.size() > 8:
			push_error("%d lamps reach the batches of '%s'"%[lamps.size(),zone])
			quit(1)
			return
	print("Downtown spawn, discovery points, club floor and shop aisles clear.")
	quit()
