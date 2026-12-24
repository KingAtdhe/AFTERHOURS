extends SceneTree
## Contact sheets of motions, one row for each person: to look at them on several bodies.
## godot --path client --rendering-driver opengl3 --resolution 640x640 -s ../tools/render_play.gd -- <out.jpg> <w_bella,w_kai,...> <clip,clip,...> [frames] [turn in degrees] [size in metres]
## A clip is a name of the emotes (emotes.gd) or one of client/play/moves.gd.
const Emotes := preload("res://actor/emotes.gd")
const Avatar := preload("res://actor/local_avatar.gd")
const Person := preload("res://actor/person.gd")

func _initialize() -> void:
	go.call_deferred()

func go() -> void:
	var args := OS.get_cmdline_user_args()
	var frames := int(args[3]) if args.size() > 3 else 8
	var turn := deg_to_rad(float(args[4])) if args.size() > 4 else -.9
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
	sun.shadow_enabled = true
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(3,3)
	root.add_child(ground)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = float(args[5]) if args.size() > 5 else 2.15
	camera.look_at_from_position(Vector3(5*sin(turn),1.5,-5*cos(turn)),Vector3(0,.95,0))
	var who := args[1].split(",")
	var clips := args[2].split(",")
	var cell := Vector2i(190,230)
	var sheet := Image.create(cell.x*frames,cell.y*who.size()*clips.size(),false,Image.FORMAT_RGB8)
	for w in who.size():
		var id := who[w]
		var avatar := Avatar.new()
		root.add_child(avatar)
		var model := "female" if id in ["female"] else "male" if id == "male" else ("female" if Person.FACES.female.has(id) else "male")
		if id not in ["female","male"]:
			avatar.person = Person.DEFAULT[model].merged({"face":id},true)
		avatar.dress({})
		avatar.set_model(model)
		var player: AnimationPlayer = avatar._imported._player
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for c in clips.size():
			var emote: bool = Emotes.ITEMS.has(clips[c])
			var name := StringName(("emotes/" if player.has_animation("emotes/"+clips[c]) else "duets/")+clips[c])
			var length := player.get_animation(name).length
			for k in frames:
				var at := length*(k+.5)/frames
				if emote and clips[c] != "sit_ground":
					avatar.animate(0.0,clips[c],0.0)
					player.play(name,0.0)
					player.seek(at,true)
				elif name.begins_with("duets/"):
					avatar._imported.together(clips[c],at,0.0)
					player.seek(at,true)
				else:
					avatar.animate(0.0,"",0.0)
					player.play(name,0.0)
					player.seek(at,true)
				for n in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				var shot := root.get_texture().get_image()
				shot.convert(Image.FORMAT_RGB8)
				var high := shot.get_height()
				shot = shot.get_region(Rect2i((shot.get_width()-high*cell.x/cell.y)/2,0,high*cell.x/cell.y,high))
				shot.resize(cell.x,cell.y)
				sheet.blit_rect(shot,Rect2i(Vector2i.ZERO,cell),Vector2i(k*cell.x,(c*who.size()+w)*cell.y))
		avatar.free()
	sheet.save_jpg(args[0],.9)
	quit()
