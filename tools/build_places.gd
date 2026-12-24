extends SceneTree
## Pictures of every district for the map and the loading cover (assets/ui/places).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path client --rendering-driver opengl3 --resolution 1280x720 -s ../tools/build_places.gd -- [id ...]
const Places := preload("res://world/places.gd")
## [scene, hour, eye, look, field of view]
const VIEWS := {
	"downtown": ["res://world/city.gd",18.0,Vector3(2.4,2.0,8.4),Vector3(-1.2,2.6,-9),58.0],
	"coast": ["res://world/coast.gd",12.6,Vector3(5.6,2.6,6.4),Vector3(-1.4,1.1,-14),56.0],
	"roof": ["res://world/roof.gd",20.4,Vector3(5.2,2.4,6.4),Vector3(-3.2,1.0,-7),58.0],
	"home": ["",18.0,Vector3.ZERO,Vector3.ZERO,58.0],
	"village": ["res://world/village.gd",17.9,Vector3(4.4,2.0,6.2),Vector3(-3.0,2.5,-8.0),58.0],
	"fair": ["res://world/fair.gd",20.2,Vector3(3.6,1.9,9.4),Vector3(-1.4,3.9,-9.0),60.0],
	"park": ["res://world/park.gd",10.2,Vector3(-4.4,2.3,-1.4),Vector3(3.4,.5,-8.6),58.0],
	"glasshouse": ["res://world/glasshouse.gd",22.0,Vector3(3.6,1.8,8.6),Vector3(-1.4,2.6,-6.0),60.0]}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var folder := ProjectSettings.globalize_path("res://assets/ui/places")
	DirAccess.make_dir_recursive_absolute(folder)
	var wanted := OS.get_cmdline_user_args()
	for id: String in VIEWS:
		if wanted and id not in wanted or VIEWS[id][0] and not ResourceLoader.exists(VIEWS[id][0]):
			continue
		load("res://world/season.gd").mode = "off"   # the picture is for the whole year
		var view: Array = VIEWS[id]
		var room: Node3D
		if id == "home":
			room = load("res://world/home.gd").new()
			var profile = load("res://profile.gd").new()
			room.open(profile)
		else:
			room = load(view[0]).new()
		root.add_child(room)
		room.set_hour(view[1])
		var eye := Camera3D.new()
		eye.fov = view[4]
		root.add_child(eye)
		if id == "home":
			eye.look_at_from_position(Vector3(3.4,1.75,5.2),Vector3(-1.6,.9,-1.6))
		else:
			room.cycling = false
			eye.look_at_from_position(view[2],view[3])
			var crowd: Node3D = load("res://world/residents.gd").new()
			crowd.chance = 7
			room.add_child(crowd)
			crowd.open(id,room,null)
			crowd.tags = false
			if load("res://world/resident_cast.gd").of(id):
				await crowd.ready_to_walk
				for i in 90:
					crowd.advance(.1)
		eye.make_current()
		for i in 40:
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(800,450,Image.INTERPOLATE_LANCZOS)
		picture.save_jpg(folder.path_join(id+".jpg"),.86)
		print(id)
		eye.free()
		room.free()
	quit()
