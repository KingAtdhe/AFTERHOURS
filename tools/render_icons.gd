extends SceneTree
## Shop and tray pictures for every furniture item, from the real models.
## xvfb-run godot --path client --rendering-driver opengl3 --resolution 960x720 -s ../tools/render_icons.gd [-- id ...]
const Furniture := preload("res://world/furniture.gd")
const OUT := "res://assets/home/icons/"
const SIZE := 224

func _initialize() -> void:
	_run.call_deferred()

func _shot(view: SubViewport) -> Image:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var only := OS.get_cmdline_user_args()
	var view := SubViewport.new()
	view.size = Vector2i(SIZE,SIZE)*2
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e9ecff")
	env.ambient_light_energy = .52
	var world := WorldEnvironment.new()
	world.environment = env
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,38,0)
	sun.light_energy = .62
	sun.light_color = Color("fff1df")
	view.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 24
	view.add_child(camera)
	camera.make_current()
	for id: String in Furniture.ITEMS:
		var entry: Dictionary = Furniture.ITEMS[id]
		if entry.kind in ["home","view","curtain","ceiling"] or (only and id not in only):
			continue
		var piece := Furniture.build(id)
		view.add_child(piece)
		for bulb in piece.find_children("*","OmniLight3D",true,false):
			bulb.light_energy = .25
		if entry.has("flame") and entry.flame.size() > 3:
			piece.find_child("Fire",true,false).free() # added light has nothing to shine on here
		var box := AABB()
		var points := PackedVector3Array()
		for node: MeshInstance3D in piece.find_children("*","MeshInstance3D",true,false):
			for i in 8:
				points.append(node.global_transform*node.get_aabb().get_endpoint(i))
		box.position = points[0]
		for point in points:
			box = box.expand(point)
		var center := box.get_center()
		var way := Vector3(.62,.52,1)
		if entry.kind == "rug" or (entry.has("finish") and entry.kind == "floor"):
			way = Vector3(.25,1.1,.9)
		elif entry.kind in ["wall","wallart"]:
			way = Vector3(.28,.08,1)
		camera.position = center+way.normalized()*20
		camera.look_at(center)
		# Tight framing: fit the projected bounds.
		var reach := 0.0
		for point in points:
			var seen := camera.global_transform.affine_inverse()*point
			reach = maxf(reach,maxf(absf(seen.x),absf(seen.y)))
		camera.position = center+way.normalized()*(reach*1.06/tan(deg_to_rad(12))+box.size.length()*.12)
		var image: Image = await _shot(view)
		image.resize(SIZE,SIZE,Image.INTERPOLATE_LANCZOS)
		image.save_png(OUT+id+".png")
		piece.free()
	view.free()
	# Curtains, ceilings and views: the real room.
	for id: String in Furniture.ITEMS:
		var kind: String = Furniture.ITEMS[id].kind
		if kind not in ["view","curtain","ceiling"] or (only and id not in only):
			continue
		var home: Node3D = load("res://world/home.gd").new()
		home.home_id = "atelier"
		home.cycling = false
		home._layout = []
		home.style = {kind:id}
		root.add_child(home)
		home.set_hour(15.5)
		var eye := Camera3D.new()
		root.add_child(eye)
		eye.fov = 50 if kind != "view" else 40
		eye.position = {"view":Vector3(0,2.1,1.5),"curtain":Vector3(1.0,1.7,1.2),"ceiling":Vector3(1,1.2,6)}[kind]
		eye.look_at({"view":Vector3(0,2.0,-5),"curtain":Vector3(4.4,1.9,-5),"ceiling":Vector3(-1.2,3.9,-2)}[kind])
		eye.make_current()
		for i in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image = image.get_region(Rect2i((image.get_width()-image.get_height()*4/3)/2,0,image.get_height()*4/3,image.get_height()))
		image.resize(224,168,Image.INTERPOLATE_LANCZOS)
		image.save_png(OUT+id+".png")
		eye.free()
		home.free()
	# Homes: the real room at sunset.
	for id: String in ["home_atelier","home_beach","home_lodge","home_foundry","home_garden"]:
		if only and id not in only:
			continue
		var home: Node3D = load("res://world/home.gd").new()
		home.home_id = Furniture.ITEMS[id].home
		home.cycling = false
		if id == "home_beach":
			home._layout = [["sofa_cloud",-2,1,2],["rug_loom",-1,-3,0],["table_coffee",-2,-3,0],["plant_paradise",9,-7,0],["books_stack",-2,-3,0]]
		if id == "home_lodge":
			home._layout = [["sofa_cognac",-1,-3,2],["table_trolley",-2,-6,0],["fireplace",11,-5,3],["rug_berber",-2,-6,0],["armchair_rust",-6,-6,1],["telescope",5,-8,2]]
		if id == "home_foundry":
			home._layout = [["sofa_orange",-2,-2,2],["table_coffee",-2,-6,0],["piano",9,-9,2],["shelf_pipe",15,-3,3],["drum_kit",4,-8,0],["rug_loom",-2,-6,0],["plant_palm",-9,-9,0]]
		if id == "home_garden":
			home._layout = [["sofa_nordic",-5,-3,1],["rug_berber",-2,-2,0],["table_coffee",-2,-2,0],["raised_bed",-7,-11,0],["raised_bed",-7,-16,0],["bench_garden",8,-18,3],["parasol",8,-13,0]]
		root.add_child(home)
		home.set_hour(17.2 if id == "home_beach" else 16.2)
		var eye := Camera3D.new()
		eye.fov = 58
		root.add_child(eye)
		eye.position = Vector3(3.4,1.75,3.4)
		eye.look_at(Vector3(-1.6,.9,-4))
		eye.make_current()
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.resize(448,336,Image.INTERPOLATE_LANCZOS)
		image.save_png(OUT+id+".png")
		eye.free()
		home.free()
	quit()
