extends SceneTree
## Film strips of the paired emotes, to look at them from the front, the side and behind.
## godot --path client --rendering-driver opengl3 -s ../tools/render_duets.gd -- <out folder> <a> <b> <duet,...> [frames] [top_a,bottom_a,top_b,bottom_b]
const Duets := preload("res://actor/duets.gd")

func _initialize() -> void:
	go.call_deferred()

func go() -> void:
	var args := OS.get_cmdline_user_args()
	var frames := int(args[4]) if args.size() > 4 else 8
	var wear := args[5].split(",") if args.size() > 5 else PackedStringArray(["","","",""])
	var world := WorldEnvironment.new()
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color(.62,.66,.72)
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color.WHITE
	sky.ambient_light_energy = .75
	world.environment = sky
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38,150,0)
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	root.add_child(ground)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.95
	var pair := []
	var models := []
	for i in 2:
		var avatar: Node3D = load("res://actor/local_avatar.gd").new()
		root.add_child(avatar)
		avatar.dress({})
		# A character, or somebody whole by the name of the face, for example w_bella.
		var model: String = args[1+i]
		if model not in Duets.MODELS:
			model = "female" if avatar.Person.FACES.female.has(args[1+i]) else "male"
			avatar.person = avatar.Person.DEFAULT[model].merged({"face":args[1+i]},true)
		avatar.set_model(model)
		models.append(model)
		avatar.dress_studio({"top":wear[i*2],"bottom":wear[i*2+1]})
		pair.append(avatar)
	var cell := Vector2i(300,390)
	for id: String in args[3].split(","):
		var item: Dictionary = Duets.ITEMS[id]
		var strip := Image.create(cell.x*frames,cell.y*3,false,Image.FORMAT_RGB8)
		var length: float = Duets.length(id)
		for i in 2:
			pair[i].transform = Duets.stand(id,i)
		for k in frames:
			var at: float = length*(k+.5)/frames
			for i in 2:
				Duets.pose(pair[i],id,i,models[1-i],at)
				load("res://play/props.gd").duet(pair[i],item,i,at)
			for view in 3:
				var side: Vector3 = [Vector3(5,1.5,.6),Vector3(.5,1.4,-5),Vector3(-4,3.2,3)][view]
				camera.look_at_from_position(side,Vector3(0,.93,0))
				await process_frame
				await RenderingServer.frame_post_draw
				var shot := root.get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				var high := shot.get_height()
				shot = shot.get_region(Rect2i((shot.get_width()-high*cell.x/cell.y)/2,0,high*cell.x/cell.y,high))
				shot.resize(cell.x,cell.y)
				strip.blit_rect(shot,Rect2i(Vector2i.ZERO,cell),Vector2i(k*cell.x,view*cell.y))
		strip.save_jpg(args[0].path_join("%s_%s_%s.jpg"%[id,args[1],args[2]]),.9)
	quit()
