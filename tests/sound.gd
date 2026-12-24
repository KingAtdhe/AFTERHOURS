extends SceneTree
## Every sound loads and sits at a sensible level, loops are marked as loops,
## places change the music, volumes are saved, and all of it fits the budget.
const Audio := preload("res://game/audio.gd")
const Profile := preload("res://profile.gd")
const Emotes := preload("res://actor/emotes.gd")
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok and not failed:
		failed = true
		push_error(reason)

func _peak(stream: AudioStream, seconds: float) -> float:
	var playback := stream.instantiate_playback()
	playback.start(0.0)
	var top := 0.0
	for k in ceili(minf(seconds,4.0)*AudioServer.get_mix_rate()/1024.0):
		for frame: Vector2 in playback.mix_audio(1.0,1024):
			top = maxf(top,maxf(absf(frame.x),absf(frame.y)))
	playback.stop()
	return top

func _run() -> void:
	var audio := Audio.new()
	root.add_child(audio)
	var files := {}
	for id: String in Audio.SOUNDS:
		check(audio.play(id),"Cannot play "+id)
		for file: String in Audio.SOUNDS[id].files:
			files[file] = false
	for id: String in Audio.MUSIC:
		files["music_"+id] = true
	for id: String in Audio.AMBIENCE+["fountain"]:
		files["amb_"+id] = true
	var total := 0
	for file: String in files:
		var path := "res://assets/audio/%s.ogg"%file
		check(ResourceLoader.exists(path),"Missing "+path)
		if failed:
			break
		var stream := audio._stream(file,files[file]) as AudioStreamOggVorbis
		check(stream != null and stream.loop == files[file],file+" has the wrong loop setting")
		var top := _peak(stream,stream.get_length())
		check(top > .03 and top <= .95,"%s peaks at %.3f"%[file,top])
		if file.begins_with("music_"):
			check(stream.get_length() >= 55 and stream.get_length() <= 95,file+" has the wrong length")
			var beats: float = stream.get_length()*Audio.MUSIC[file.trim_prefix("music_")]/60.0
			check(absf(beats-roundf(beats/8.0)*8.0) < .02,file+" is not a whole number of bars")
		elif not files[file]:
			check(stream.get_length() < (12 if file.begins_with("piano_") else 5),file+" is too long for an effect") # the piano plays a whole phrase
		total += FileAccess.get_file_as_bytes(ProjectSettings.globalize_path(path)).size()
	print("Audio: %d files, %.1f MB"%[files.size(),total/1048576.0])
	check(total < 14*1048576,"Audio is over its budget")
	for id: String in Emotes.ITEMS:
		for cue: Array in Emotes.ITEMS[id].get("sounds",[]):
			check(Audio.SOUNDS.has(cue[1]),id+" uses the unknown sound "+str(cue[1]))
	# Places.
	for place: Array in [["home","game",Vector3.ZERO,18.0,"home"],["coast","game",Vector3.ZERO,17.5,"coast"],["downtown","game",Vector3(0,0,6),17.5,"downtown"],
			["downtown","game",Vector3(0,0,6),23.0,"night"],["roof","game",Vector3(0,0,6),23.0,"night"],["roof","game",Vector3(0,0,6),12.0,"home"],["downtown","game",Vector3(0,0,-14.5),17.5,"club"],["downtown","menu",Vector3(0,0,6),17.5,"menu"],["downtown","rhythm",Vector3(0,0,6),17.5,"club"]]:
		check(Audio.mix(place[0],place[1],place[2],place[3]).tune == place[4],"%s %s should play %s"%[place[0],place[2],place[4]])
	var outside := Audio.mix("downtown","game",Vector3(0,0,-9.5),17.5)
	var inside := Audio.mix("downtown","game",Vector3(0,0,-14.5),17.5)
	check(outside.cutoff < 600 and inside.cutoff > 15000 and outside.music.club < .35 and inside.music.club > .9,"The club is not muffled outside")
	check(Audio.mix("downtown","game",Vector3(-9,0,-13),17.5).ambience.get("cafe",0) > .9 and not Audio.mix("downtown","game",Vector3(8,0,6),17.5).ambience.has("cafe"),"Café murmur is in the wrong place")
	check(Audio.ground("coast",Vector3(9,0,6)) == "sand" and Audio.ground("coast",Vector3(0,0,6)) == "wood" and Audio.ground("downtown",Vector3(0,0,6)) == "stone" and Audio.ground("roof",Vector3(0,0,0)) == "wood" and Audio.ground("roof",Vector3(9,0,3)) == "stone" and Audio.ground("coast",Vector3(4,0,-32)) == "wood" and Audio.ground("downtown",Vector3(0,0,-14)) == "wood","Wrong ground")
	var places = load("res://world/places.gd")
	for id: String in places.LIST:
		var heard := Audio.mix(id,"game",Vector3(0,0,6),12.0)
		check(heard.tune == places.LIST[id].tune and heard.ambience.get(places.LIST[id].ambience,0) > .9 and Audio.MUSIC.has(heard.tune),id+" has no sound of its own")
		check(Audio.SOUNDS.has("step_"+Audio.ground(id,Vector3(0,0,6))),id+" has no footsteps")
	check(Audio.ground("village",Vector3(0,0,-13)) == "wood" and Audio.ground("village",Vector3(0,0,6)) == "snow" and Audio.ground("park",Vector3(5,0,-3)) == "wood","Wrong ground in the newer places")
	check(Audio.mix("village","game",Vector3(-8,0,11),12.0).ambience.get("fire",0) > .5 and not Audio.mix("village","game",Vector3(12,0,-3),12.0).ambience.has("fire"),"The fire crackles in the wrong place")
	check(Audio.mix("roof","game",Vector3(-9,0,-7),22.0).ambience.get("cafe",0) > .2 and not Audio.mix("roof","game",Vector3(9,0,3),22.0).ambience.has("cafe"),"The roof bar is in the wrong place")
	var city = load("res://world/city.gd").new()
	root.add_child(city)
	Audio.club_beat = 7.25
	city._process(.016)
	check(is_equal_approx(city.club_beat,7.25) and is_equal_approx(city._panels[0].get_shader_parameter("now"),7.25),"The dance floor does not follow the track")
	Audio.club_beat = -1.0
	city._process(.5)
	check(is_equal_approx(city.club_beat,8.25),"The dance floor stops without music")
	city.free()
	# Settings.
	var profile := Profile.new()
	profile.audio.music = .35
	profile.audio.mute = true
	profile.emotes = ["bow","clap"]
	check(profile.save(),"Could not save")
	var again := Profile.new()
	again.restore()
	check(is_equal_approx(again.audio.music,.35) and again.audio.mute and again.emotes == ["bow","clap"],"Sound settings were not saved")
	check(Audio.sanitize({"music":9,"effects":"x","mute":"x"}) == {"music":1.0,"ambience":.8,"effects":.9,"mute":false},"Bad settings were accepted")
	audio.apply(again.audio)
	check(AudioServer.is_bus_mute(0),"Mute does nothing")
	audio.apply({"music":0,"mute":false})
	check(not AudioServer.is_bus_mute(0) and AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")),"The music slider does nothing")
	audio.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(AudioServer.is_bus_mute(0),"Sound goes on in the background")
	audio.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	check(not AudioServer.is_bus_mute(0),"Sound does not come back")
	audio.free()
	# The real game: moving between places crossfades, a tap and a purchase are heard.
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.audio.apply(Audio.DEFAULTS)
	game.audio.live = true
	await _wait(30)
	check(game.audio.music == "menu","The menu has no theme")
	game.command("play")
	await _wait(130)
	check(game.audio.music == "downtown" and game.audio._players["music_downtown"].playing and not game.audio._players["music_menu"].playing,"Entering the city does not change the music")
	check(game.audio._fountain.playing,"The fountain is silent")
	check(Emotes.beat >= 0 and Emotes.tempo == 108.0,"The beat is not published")
	for go: Array in [["coast","coast"],["home","home"],["downtown","downtown"]]:
		game._travel(go[0])
		await _wait(10)
		check(game.audio.music == go[1],go[0]+" plays the wrong music")
	check(game.audio._levels["music_downtown"] > 0 and game.audio._levels["music_home"] > 0,"Places do not crossfade")
	game.command("settings")
	await _wait(2)
	var sliders: Array = game.sheet.root.find_children("*","HSlider",true,false)
	check(sliders.size() == 3,"Settings has no volume sliders")
	sliders[0].value = .5
	check(is_equal_approx(game.profile.audio.music,.5),"The slider is not connected")
	game.command("play")
	# Footsteps of a walking character.
	var before: int = game.audio._next
	for k in 150:
		game.player.velocity = Vector3(0,0,-1.75)
		game.avatar.animate(1.75,"",1.0/60)
		game.audio._footsteps(game)
		await process_frame
	check(posmod(game.audio._next-before,10) >= 2,"Walking makes no footsteps")
	game.audio.live = false
	for player: Node in game.audio.get_children():
		player.stop()
	await _wait(5)
	game.free()
	await _wait(20)
	OS.delay_msec(200)
	await _wait(5)
	for path in [Profile.FILE,Profile.FILE+".old"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if failed:
		quit(1)
		return
	print("Sound passed")
	quit()

func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
