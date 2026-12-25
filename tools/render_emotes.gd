extends SceneTree
## Pictures for the emote picker, in the order of Emotes.ITEMS, six in a row.
## xvfb-run godot --path client --rendering-driver opengl3 --resolution 512x512 -s ../tools/render_emotes.gd
const Emotes := preload("res://actor/emotes.gd")
const Avatar := preload("res://actor/local_avatar.gd")
## Who shows them, in turn: women and men.
const WHO := ["w_bella","w_milo","w_zuri","w_samir","w_hana","w_tane","w_tess","w_dante","w_mei","w_jamal","w_carmen","w_hiro"]
const CELL := 128
## [moment, view height, centre height, turn in degrees]
const VIEW := {"wave":[1.15,1.15,1.40,0], "clap":[.52,1.15,1.28,25], "laugh":[2.0,1.3,1.24,30], "cheer":[.95,2.35,1.22,0], "heart_hands":[1.9,1.0,1.36,0],
	"blow_kiss":[1.5,1.15,1.30,45], "thumbs_up":[.95,1.1,1.28,-22], "point":[1.2,1.25,1.28,40], "shrug":[1.1,1.3,1.28,0], "think":[2.6,1.1,1.30,-10], "facepalm":[1.4,1.1,1.36,20],
	"bow":[1.5,1.9,.92,50], "selfie":[2.2,1.2,1.36,-25], "stretch":[2.1,2.15,1.05,0], "sit_ground":[1.7,1.35,.5,35], "dance":[3.2,2.05,.95,15], "dance_two_step":[.80,2.05,.92,0], "dance_hands_up":[.5,2.2,1.05,0],
	"stance":[1.0,2.05,.92,20], "celebrate":[1.7,2.2,1.12,15], "arms_crossed":[2.0,1.25,1.25,15], "sulk":[2.0,2.05,.92,25], "beckon":[.9,1.2,1.28,-30], "salute":[.9,1.15,1.38,20], "flex":[1.0,1.35,1.32,0], "finger_wag":[1.1,1.15,1.35,-10], "mind_blown":[1.3,1.6,1.42,0], "yawn":[1.7,1.65,1.4,15],
	"curtsy":[1.5,2.05,.88,25], "plead":[1.3,1.4,1.2,30], "look_out":[1.0,1.2,1.36,25], "shiver":[1.4,1.3,1.22,20], "dance_disco":[0.05,2.3,1.08,0], "dance_robot":[.40,2.05,.98,0], "dance_wave":[1.0,2.05,1.0,0], "dance_stomp":[.75,2.05,.95,20], "lean_rail":[1.0,1.6,.95,60],
	"dance_hiphop":[.60,2.05,.95,0], "dance_latin":[1.8,2.05,.95,0], "laugh_hard":[1.75,1.75,.80,30]}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.transparent_bg = true
	root.msaa_3d = Viewport.MSAA_4X
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("e4e2ff")
	world.environment.ambient_light_energy = .75
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30,150,0)
	sun.light_energy = 1.1
	root.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(camera)
	camera.make_current()
	var names := Emotes.ITEMS.keys()
	var sheet := Image.create(CELL*6,CELL*ceili(names.size()/6.0),false,Image.FORMAT_RGBA8)
	for i in names.size():
		var id: String = names[i]
		var face: String = WHO[i%WHO.size()]
		var body := "male" if Avatar.Person.FACES.male.has(face) else "female"
		var model := Avatar.new()
		root.add_child(model)
		model.dress(Avatar.Person.DEFAULT[body].merged({"face":face},true))
		var player: AnimationPlayer = model._imported._player
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for k in 40:
			model.animate(0.0,"",1.0/30)
			player.advance(1.0/30)
		model.animate(0.0,id,1.0/30)
		player.clear_queue()
		player.play(player.current_animation,0.0)
		for k in 40: # the face follows
			model.animate(0.0,id,1.0/30)
			player.seek(VIEW[id][0],true)
			await process_frame
		camera.size = VIEW[id][1]
		camera.position = Vector3(0,VIEW[id][2],0)+Vector3(0,0,-6).rotated(Vector3.UP,deg_to_rad(VIEW[id][3]))
		camera.look_at(Vector3(0,VIEW[id][2],0))
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		picture.fix_alpha_edges()
		picture.resize(CELL,CELL,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(picture,Rect2i(0,0,CELL,CELL),Vector2i(i%6*CELL,i/6*CELL))
		model.free()
	sheet.save_webp("res://assets/ui/emotes.webp",true,.9)
	quit()
