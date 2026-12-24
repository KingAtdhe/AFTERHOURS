extends Node
## All sound. main.gd owns one and calls follow() every frame; everything else
## is audio.play("name"). Files are cut and levelled by tools/build_audio.py.
##
## Names for play(name, at := null, db := 0.0). Give `at` (a Vector3) to place it:
##   tap confirm cancel error message      interface
##   coin levelup purchase                 progress (played by themselves, see _progress)
##   camera door cloth espresso cheer clap things and people
##   step step_stone step_wood step_sand   one footstep; "step" picks the ground
##
## Every button makes "tap" by itself. For another sound give the button
## set_meta("sound","confirm"), or "" for silence.
const SOUNDS := {
	"tap": {"files":["tap"]}, "confirm": {"files":["confirm"]}, "cancel": {"files":["cancel"]}, "error": {"files":["error"]},
	"message": {"files":["message"], "duck":.6}, "coin": {"files":["coin"]},
	"levelup": {"files":["levelup"], "duck":1.9}, "purchase": {"files":["purchase"], "duck":.6},
	"camera": {"files":["camera"], "duck":.4}, "door": {"files":["door"]}, "cloth": {"files":["cloth"], "vary":.06},
	"espresso": {"files":["espresso"]}, "cheer": {"files":["cheer"], "duck":1.6}, "clap": {"files":["clap_1","clap_2","clap_3"], "vary":.05},
	"purr": {"files":["purr"], "vary":.05},
	# Pets and things at home, tools/build_home_sounds.py
	"bark": {"files":["bark"], "vary":.06}, "meow": {"files":["meow"], "vary":.07}, "pant": {"files":["pant"], "vary":.05}, "dook": {"files":["dook"], "vary":.08},
	"crunch": {"files":["crunch"], "vary":.06}, "kibble": {"files":["kibble"]}, "ball": {"files":["ball"], "vary":.10}, "cork": {"files":["cork"], "duck":.5}, "water_can": {"files":["water_can"], "vary":.05},
	"pick": {"files":["pick"], "vary":.10}, "doorbell": {"files":["doorbell"], "duck":.8}, "sewing": {"files":["sewing"]},
	"piano": {"files":["piano_1","piano_2","piano_3"], "duck":5.5},
	"firework": {"files":["firework"], "vary":.12}, "bell": {"files":["bell"], "duck":1.2}, "win": {"files":["win"], "duck":.8},
	"note_1": {"files":["note_1"]}, "note_2": {"files":["note_2"]}, "note_3": {"files":["note_3"]}, "note_4": {"files":["note_4"]}, "note_5": {"files":["note_5"]}, "note_6": {"files":["note_6"]}, "note_7": {"files":["note_7"]}, "note_8": {"files":["note_8"]},
	"oar": {"files":["oar"], "vary":.08}, "log": {"files":["step_wood_2","step_wood_3"], "vary":.1},
	# The games (client/play), cut by tools/build_play_sounds.py.
	"punch": {"files":["punch_1","punch_2"], "vary":.08}, "punch_heavy": {"files":["punch_heavy"], "vary":.04}, "block": {"files":["block"], "vary":.08},
	"whoosh": {"files":["whoosh"], "vary":.12}, "whoosh_heavy": {"files":["whoosh_heavy"], "vary":.06}, "mat_fall": {"files":["mat_fall"]}, "ring_bell": {"files":["ring_bell"]},
	"crowd_ooh": {"files":["crowd_ooh"], "vary":.04}, "crowd_cheer": {"files":["crowd_cheer"], "duck":1.4}, "cast": {"files":["cast"]}, "reel": {"files":["reel"]},
	"fish_splash": {"files":["fish_splash"], "vary":.06}, "snow_hit": {"files":["snow_hit"], "vary":.10}, "snow_pack": {"files":["snow_pack"], "vary":.06},
	"whistle": {"files":["whistle"]}, "piece": {"files":["piece"], "vary":.06}, "chest": {"files":["chest"], "duck":1.2}, "clink": {"files":["clink"], "vary":.04}, "creak": {"files":["creak"], "vary":.10},
	"step": {"files":[]},
	"step_snow": {"files":["step_snow_1","step_snow_2","step_snow_3","step_snow_4"], "vary":.07},
	"step_grass": {"files":["step_grass_1","step_grass_2","step_grass_3","step_grass_4"], "vary":.07},
	"step_stone": {"files":["step_stone_1","step_stone_2","step_stone_3","step_stone_4"], "vary":.06},
	"step_wood": {"files":["step_wood_1","step_wood_2","step_wood_3","step_wood_4"], "vary":.06},
	"step_sand": {"files":["step_sand_1","step_sand_2","step_sand_3","step_sand_4"], "vary":.08}}
## Loops of whole four-beat bars; the first beat is FIRST_BEAT seconds in.
const MUSIC := {"menu":112.0, "downtown":108.0, "night":92.0, "coast":100.0, "home":80.0, "club":120.0, "village":90.0, "fair":116.0, "park":84.0, "glasshouse":88.0}
const FIRST_BEAT := .018
const AMBIENCE := ["city", "night", "waves", "cafe", "crowd", "winter", "fair", "park", "fire", "skate", "glasshouse", "aquarium"]
const Places := preload("res://world/places.gd")
const DEFAULTS := {"music":.8, "ambience":.8, "effects":.9, "mute":false}
const BUSES := {"music":"Music", "ambience":"Ambience", "effects":"Effects"}
const Emotes := preload("res://actor/emotes.gd")
const CLUB_DOOR := Vector3(0,0,-12)
const CAFE := Vector3(-10,0,-14)
const FOUNTAIN := Vector3(0,.9,-2)
const MACHINE := Vector3(-8.85,1.2,-15.45)

## Beats into the club track wherever it can be heard, even muffled; -1 when it
## is silent. The floor, the screens and the dancers of After Dark follow it.
static var club_beat := -1.0

var settings := DEFAULTS.duplicate()
var music := ""                # what is playing now
var _players := {}             # loop name -> AudioStreamPlayer
var _levels := {}              # loop name -> 0..1, eased towards the target
var _targets := {}
var _pool: Array[AudioStreamPlayer] = []
var _placed: Array[AudioStreamPlayer3D] = []
var _next := 0
var _duck := 0.0
var _duck_level := 1.0
var _club_filter := AudioEffectLowPassFilter.new()
var _fountain := AudioStreamPlayer3D.new()
var _streams := {}
var _step := -1.0
var _ground := "stone"
var _wear := 0
var _credits := -1
var _owned := -1
var _life: RefCounted
var _coffee := 9.0
var _cues := []
var _cue_time := 0.0
var _emote := ""
var _asleep := false
## Set by game/phone.gd: a call is on, or another app was already playing music.
var in_call := false
var guest_music := false
## Headless tests that quit in the middle of a loop would report its stream as
## leaked, so nothing is really started there. tests/sound.gd turns it on.
var live := DisplayServer.get_name() != "headless" or OS.get_environment("AFTERHOURS_TEST") != "1"

static func sanitize(value: Variant) -> Dictionary:
	var result := DEFAULTS.duplicate()
	if value is Dictionary:
		for key: String in BUSES:
			if typeof(value.get(key)) in [TYPE_FLOAT,TYPE_INT] and is_finite(float(value[key])):
				result[key] = clampf(value[key],0.0,1.0)
		result.mute = value.get("mute") is bool and value.mute
	return result

func _init() -> void:
	name = "Audio"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus: String in ["Music","Ambience","Effects","Club"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
			AudioServer.set_bus_send(AudioServer.bus_count-1,"Music" if bus == "Club" else "Master")
	var club := AudioServer.get_bus_index("Club")
	while AudioServer.get_bus_effect_count(club) > 0:
		AudioServer.remove_bus_effect(club,0)
	_club_filter.cutoff_hz = 480
	_club_filter.db = AudioEffectFilter.FILTER_12DB
	AudioServer.add_bus_effect(club,_club_filter)
	apply(settings)

func _ready() -> void:
	for i in 10:
		var player := AudioStreamPlayer.new()
		player.bus = "Effects"
		add_child(player)
		_pool.append(player)
	for i in 4:
		var player := AudioStreamPlayer3D.new()
		player.bus = "Effects"
		player.unit_size = 3.0
		player.max_distance = 16.0
		add_child(player)
		_placed.append(player)
	add_child(_fountain)
	_fountain.stream = _stream("amb_fountain",true)
	_fountain.bus = "Ambience"
	_fountain.unit_size = 2.2
	_fountain.max_distance = 15.0
	_fountain.position = FOUNTAIN
	get_tree().node_added.connect(_hook)
	for button in get_tree().root.find_children("*","BaseButton",true,false):
		_hook(button)

func _hook(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_pressed.bind(node)):
		node.pressed.connect(_pressed.bind(node))

func _pressed(button: BaseButton) -> void:
	var id: String = button.get_meta("sound","tap")
	if not id.is_empty():
		play(id)

func _stream(file: String, loop := false) -> AudioStream:
	if not _streams.has(file):
		var stream := load("res://assets/audio/%s.ogg"%file) as AudioStream
		if stream is AudioStreamOggVorbis:
			stream.loop = loop
		_streams[file] = stream
	return _streams[file]

## True when the sound exists. A wrong name is an error in tests and silent in the game.
func play(id: String, at: Variant = null, db := 0.0) -> bool:
	if not SOUNDS.has(id):
		if OS.get_environment("AFTERHOURS_TEST") == "1":
			push_error("Unknown sound: "+id)
		return false
	if id == "step":
		id = "step_"+_ground
	var sound: Dictionary = SOUNDS[id]
	var stream := _stream((sound.files as Array).pick_random())
	var pitch := 1.0+randf_range(-1,1)*float(sound.get("vary",0.0))
	if _asleep or not live or not is_inside_tree():
		return true
	if at is Vector3:
		var player: AudioStreamPlayer3D = _placed.filter(func(p): return not p.playing).front() if _placed.any(func(p): return not p.playing) else _placed[0]
		player.stream = stream
		player.position = at
		player.volume_db = db
		player.pitch_scale = pitch
		player.play()
	else:
		_next = (_next+1)%_pool.size()
		var player := _pool[_next]
		player.stream = stream
		player.volume_db = db
		player.pitch_scale = pitch
		player.play()
	_duck = maxf(_duck,sound.get("duck",0.0))
	return true

func apply(values: Dictionary) -> void:
	settings = sanitize(values)
	AudioServer.set_bus_mute(0,settings.mute or _asleep or in_call)
	for key: String in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[key])
		AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(pow(settings[key],1.6),.0001)))
		AudioServer.set_bus_mute(bus,settings[key] < .01 or key == "music" and guest_music)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_RESUMED]:
		_asleep = what == NOTIFICATION_APPLICATION_PAUSED
		for player: Node in find_children("*","AudioStreamPlayer",true,false)+find_children("*","AudioStreamPlayer3D",true,false):
			player.stream_paused = _asleep
		AudioServer.set_bus_mute(0,settings.mute or _asleep or in_call)

## The pose changed: its sounds follow at the right moments.
func _emoted(id: String) -> void:
	if id == _emote:
		return
	_emote = id
	_cue_time = 0.0
	_cues = Emotes.ITEMS.get(id,{}).get("sounds",[]).duplicate()

## Which ground is under a place. Districts without an entry are paved.
static func ground(district: String, p: Vector3) -> String:
	match district:
		"home":
			return "wood"
		"downtown":
			return "wood" if p.z < -11 and absf(p.x+10) < 5 or p.z < -12 and absf(p.x) < 4.3 else "stone"
		"coast":
			var deck := absf(p.x) < (2.9 if p.z < -8 else 1.6) or p.z < -30 or Rect2(-16.5,-9,11,10).has_point(Vector2(p.x,p.z))
			return "wood" if deck else "sand"
		"roof":
			# The teak walk and the boards around the fire.
			var boards := Rect2(-1.5,-6,3,16).has_point(Vector2(p.x,p.z)) or Rect2(-12,-.9,5.6,5.8).has_point(Vector2(p.x,p.z))
			return "wood" if boards else "stone"
	if Places.has(district):
		for deck: Rect2 in Places.LIST[district].get("wood",[]):
			if deck.has_point(Vector2(p.x,p.z)):
				return "wood"
		for path: Rect2 in Places.LIST[district].get("stone",[]):
			if path.has_point(Vector2(p.x,p.z)):
				return "stone"
		return Places.LIST[district].ground
	return "stone"

## Wanted loudness of every loop in a place: {"music": {...}, "ambience": {...}, "cutoff": Hz}.
static func mix(district: String, screen: String, p: Vector3, hour: float) -> Dictionary:
	var dark := hour >= 20.0 or hour < 6.0
	var tune := "menu" if screen == "menu" else {"home":"home","coast":"coast","roof":"night" if dark else "home", "village":"village","fair":"fair","park":"park","glasshouse":"glasshouse"}.get(district,"night" if dark else "downtown") as String
	var result := {"tune":tune, "music":{tune:1.0}, "ambience":{}, "cutoff":480.0, "fountain":false}
	var beds: Dictionary = result.ambience
	match district:
		"home":
			beds["night" if dark else "city"] = .35
		"coast":
			# The surf is on three sides; it is quietest in the middle of the beach.
			beds["waves"] = clampf(.55+.45*maxf(absf(p.x)/19.0,absf(p.z-1.0)/13.0),0,1)
			if dark:
				beds["night"] = .35
			# Voices at the Tide Club bar, busier in the evening.
			var bar := clampf(1.0-Vector2(p.x+11,p.z+4).length()/8.0,0,1)
			if bar > 0:
				beds["cafe"] = bar*(.45 if dark or hour > 17.0 else .25)
		"roof":
			# Sixty floors up the city is only a murmur; the bar and the fire have company.
			beds["night" if dark else "city"] = .5
			var bar := clampf(1.0-Vector2(p.x+10.1,p.z+8.6).length()/8.0,0,1)
			var fire := clampf(1.0-Vector2(p.x+9.2,p.z-2.0).length()/7.0,0,1)
			if maxf(bar,fire*.7) > 0:
				beds["cafe"] = .4*maxf(bar,fire*.7)
		_ when Places.has(district):
			beds[Places.LIST[district].ambience] = 1.0
			for spot: Array in Places.LIST[district].get("sounds",[]):   # [loop, x, z, reach, loudness]
				var near := clampf(1.0-Vector2(p.x-spot[1],p.z-spot[2]).length()/spot[3],0,1)
				if near > 0:
					beds[spot[0]] = maxf(beds.get(spot[0],0.0),near*spot[4])
		_:
			beds["night" if dark else "city"] = 1.0
			if district == "downtown":
				result.fountain = true
				var out := Vector2(maxf(absf(p.x-CAFE.x)-4.6,0),maxf(absf(p.z-CAFE.z)-3.0,0)).length()
				var cafe := clampf(1.0-out/4.0,0,1)
				if cafe > 0:
					beds["cafe"] = cafe*cafe
					beds["city"] = float(beds.get("city",0))*(1.0-.65*cafe)
				if screen != "menu":
					var away := Vector2(maxf(absf(p.x)-4.0,0),maxf(p.z-CLUB_DOOR.z,0)).length()
					var inside := smoothstep(1.6,0.0,away)*float(absf(p.x) < 4.4)
					var heard := clampf(1.0-away/9.0,0,1)
					if heard > 0:
						result.music["club"] = maxf(.34*heard*heard,inside)
						result.music[tune] = 1.0-maxf(inside,.45*heard)
						result.cutoff = 380.0*pow(20000.0/380.0,inside)
						beds["crowd"] = inside*.8
						for id: String in ["city","night"]:
							if beds.has(id):
								beds[id] = float(beds[id])*(1.0-inside)
						if inside > .5:
							result.tune = "club"
	if screen == "rhythm":
		result.music = {}      # the dance challenge plays the club track itself
		result.tune = "club"
	return result

func follow(game: Node, delta: float) -> void:
	var p: Vector3 = game.player.position
	var hour: float = game.room.hour if "hour" in game.room else game.hour
	var want := mix(game.district,game.screen,p,hour)
	if game.district == "home" and game.screen != "menu" and "tune" in game.room and want.music:
		want.tune = game.room.tune   # the record the player put on
		want.music = {game.room.tune:1.0} if game.room.tune else {}
		if want.tune == "club":
			want.cutoff = 20000.0
	if "beds" in game.room:   # loops of what the player is doing there
		want.ambience.merge(game.room.beds,true)
		var near: float = game.room.nearest("aquarium",p) if game.room.has_method("nearest") else INF
		if near < 5.0:
			want.ambience["aquarium"] = 1.0-near/5.0
	var party: Dictionary = game.link.party()
	if party and game.screen != "rhythm":
		want.tune = party.music
		want.music = {party.music:1.0}
		want.cutoff = 20000.0
	if game.games.busy() and game.games.now.get("own_music") == true:
		want.music = {}        # a dance battle brings its own track
		want.tune = "club"
	_targets = {}
	for id: String in want.music:
		_targets["music_"+id] = want.music[id]
	for id: String in want.ambience:
		_targets["amb_"+id] = want.ambience[id]
	music = want.tune
	_club_filter.cutoff_hz = lerpf(_club_filter.cutoff_hz,want.cutoff,1.0-exp(-6.0*delta))
	if want.fountain != _fountain.playing and live and not _asleep:
		if want.fountain:
			_fountain.play()
		else:
			_fountain.stop()
	_footsteps(game)
	_emoted(game.action)
	_progress(game)
	if game.district == "downtown" and p.distance_to(CAFE) < 8.0:
		_coffee -= delta
		if _coffee < 0:
			_coffee = randf_range(24,42)
			play("espresso",MACHINE)

func _process(delta: float) -> void:
	if _asleep:
		return
	_duck = maxf(_duck-delta,0)
	_duck_level = move_toward(_duck_level,.38 if _duck > 0 else 1.0,delta*(6.0 if _duck > 0 else 1.1))
	for id: String in _targets:
		if not _players.has(id):
			var player := AudioStreamPlayer.new()
			player.stream = _stream(id,true)
			player.bus = "Club" if id == "music_club" else ("Music" if id.begins_with("music_") else "Ambience")
			add_child(player)
			_players[id] = player
			_levels[id] = 0.0
	for id: String in _players:
		var player: AudioStreamPlayer = _players[id]
		var goal: float = _targets.get(id,0.0)
		_levels[id] = move_toward(_levels[id],goal,delta/1.4)
		if _levels[id] <= 0.0 and goal <= 0.0:
			player.stop()
			continue
		if live and not player.playing:
			player.play()
		# Equal-power curve, so that the middle of a crossfade does not dip.
		var gain := sin(float(_levels[id])*PI/2)
		player.volume_db = linear_to_db(maxf(gain*(_duck_level if id.begins_with("music_") else 1.0),.0001))
	_beat()
	if not _cues.is_empty():
		_cue_time += delta
		while not _cues.is_empty() and _cue_time >= float(_cues[0][0]):
			play(_cues.pop_front()[1])

func _beat() -> void:
	var club: AudioStreamPlayer = _players.get("music_club")
	if club and club.playing:
		club_beat = maxf(club.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()-FIRST_BEAT,0)*MUSIC.club/60.0
	else:
		club_beat = Emotes.beat if music == "club" else -1.0
	var player: AudioStreamPlayer = _players.get("music_"+music)
	if player and player.playing and float(_levels["music_"+music]) > .2:
		Emotes.tempo = MUSIC[music]
		Emotes.beat = maxf(player.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()-FIRST_BEAT,0)*MUSIC[music]/60.0
	else:
		Emotes.beat = -1.0
		Emotes.tempo = MUSIC.get(music,120.0)

func _footsteps(game: Node) -> void:
	_ground = ground(game.district,game.player.position)
	var fall: Array = game.avatar.footfall()
	var speed: float = game.player.velocity.length()
	if fall.is_empty() or speed < .4 or game.screen != "game":
		_step = -1.0
		return
	var now: float = fposmod(fall[0],1.0)
	if _step >= 0:
		for moment: float in fall[1]:
			if fposmod(now-_step,1.0) < .5 and fposmod(moment-_step,1.0) <= fposmod(now-_step,1.0) and moment != _step:
				play("step",null,lerpf(-9.0,0.0,clampf(speed/4.65,0,1)))
				break
	_step = now

## Coins, purchases, new levels and changes of clothes need no call from others.
func _progress(game: Node) -> void:
	var profile: RefCounted = game.profile
	if _life != profile.life:
		_life = profile.life
		_life.levelled.connect(func(_level): play("levelup"))
		_credits = -1
	if _credits >= 0:
		if _life.owned.size() > _owned:
			play("purchase")
		elif _life.credits > _credits:
			play("coin")
	_credits = _life.credits
	_owned = _life.owned.size()
	var wearing := hash([profile.clothes,profile.worn,profile.look])
	if wearing != _wear and _wear != 0 and game.screen == "wardrobe":
		play("cloth")
	_wear = wearing
