extends Node3D
## The light of a party at home, on the beat of the music that plays. Child of a
## world/home.gd; everything goes back to normal when it is removed.
const Emotes := preload("res://actor/emotes.gd")
const TINTS := [Color("ff3f8e"),Color("41c8ff"),Color("d5ff61")]
var mood := "lights"
var _lamps: Array[OmniLight3D] = []
var _beams: Array[MeshInstance3D] = []
var _beat := 0.0

func _ready() -> void:
	process_priority = 1    # after the home has set its daylight
	if mood != "lights":
		return
	var room := get_parent()
	var top: float = room.HOMES[room.home_id].height
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = .26
	sphere.height = .52
	sphere.radial_segments = 24
	sphere.rings = 12
	ball.mesh = sphere
	var shine := ShaderMaterial.new()
	shine.shader = preload("res://world/mirror_ball.gdshader")
	ball.material_override = shine
	ball.position = Vector3(0,top-.62,1.4)
	add_child(ball)
	var rod := MeshInstance3D.new()
	var pole := CylinderMesh.new()
	pole.top_radius = .012
	pole.bottom_radius = .012
	pole.height = .38
	rod.mesh = pole
	rod.position = Vector3(0,top-.18,1.4)
	add_child(rod)
	var cone := CylinderMesh.new()
	cone.top_radius = .04
	cone.bottom_radius = .6
	cone.height = 3.1
	cone.radial_segments = 18
	cone.rings = 0
	cone.cap_top = false
	cone.cap_bottom = false
	for i in TINTS.size():
		var lamp := OmniLight3D.new()
		lamp.light_color = TINTS[i]
		lamp.omni_range = 6.0
		lamp.omni_attenuation = 1.3
		lamp.position = Vector3([-2.6,2.6,0.0][i],top-1.1,[.2,.2,3.4][i])
		add_child(lamp)
		_lamps.append(lamp)
		var beam := MeshInstance3D.new()
		beam.mesh = cone
		var air := ShaderMaterial.new()
		air.shader = preload("res://world/beam.gdshader")
		air.set_shader_parameter("tint",TINTS[i])
		beam.material_override = air
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(beam)
		_beams.append(beam)

func _process(delta: float) -> void:
	_beat = Emotes.beat if Emotes.beat >= 0.0 else fmod(_beat+delta*Emotes.tempo/60.0,1024.0)
	var room := get_parent()
	var env: Environment = room._env
	var warm := mood == "warm"
	env.ambient_light_energy = minf(env.ambient_light_energy,.34 if warm else .26)
	env.ambient_light_color = Color("ffd2a6") if warm else Color("a9a4e8")
	room._sun.light_energy = minf(room._sun.light_energy,.32 if warm else .14)
	for i in _lamps.size():
		# Each lamp has its own beat of the bar; they swing slowly all the while.
		var pulse := exp(-3.2*fposmod(_beat+i/3.0,1.0))
		_lamps[i].light_energy = 1.1+1.7*pulse
		var swing := _beat*PI/8.0+i*TAU/3.0
		var top: float = room.HOMES[room.home_id].height
		_beams[i].transform = Transform3D(Basis.from_euler(Vector3(.42*sin(swing),0,.42*cos(swing*.8))),Vector3(0,top-.7,1.4))*Transform3D(Basis.IDENTITY,Vector3(0,-1.55,0))
