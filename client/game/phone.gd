extends Node
## Good manners on Android: silent during a call, the player's own music goes first,
## and Back in the menu leaves the game the way other apps do.
var audio
var _manager: Variant
var _activity: Variant
var _ask_in := 1.0


func setup(sound) -> void:
	audio = sound
	if not Engine.has_singleton("AndroidRuntime"):
		set_process(false)
		return
	_activity = Engine.get_singleton("AndroidRuntime").getActivity()
	if _activity:
		_manager = _activity.getSystemService("audio")
	_listen()


## Asked before the game makes a sound itself, at the start and after a return.
func _listen() -> void:
	if _manager:
		audio.guest_music = _manager.isMusicActive()
		audio.apply(audio.settings)


func _process(delta: float) -> void:
	if _still_since and Time.get_ticks_msec()-_still_since > 2000:
		_draw(true)     # still running, so still visible: split screen or an open notification bar
	_ask_in -= delta
	if _ask_in > 0.0 or not _manager:
		return
	_ask_in = 1.0
	# 0 is normal; ringing, a call and a video call are 1, 2 and 3.
	var busy: bool = int(_manager.getMode()) > 0
	if busy != audio.in_call:
		audio.in_call = busy
		audio.apply(audio.settings)


## Android 16 reports one press of Back twice in the same frame, which closed two screens.
var _back_at := -1000
var _back_frame := -1
func first_back() -> bool:
	var now := Time.get_ticks_msec()
	var fresh := now-_back_at > 40 and Engine.get_process_frames() != _back_frame
	_back_at = now
	_back_frame = Engine.get_process_frames()
	return fresh


func leave() -> void:
	if _activity:
		_activity.moveTaskToBack(true)
	else:
		get_tree().quit()


## A frame that is being drawn while Android takes the window away leaves Godot 4.8 with a
## surface it believes broken: black and frozen after the return, until the player leaves
## once more. So nothing is drawn from the moment the window loses the focus.
var _still_since := 0
func _draw(on: bool) -> void:
	RenderingServer.render_loop_enabled = on
	_still_since = 0 if on else Time.get_ticks_msec()


func _notification(what: int) -> void:
	if OS.get_name() == "Android":
		if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
			_draw(false)
		elif what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:
			_draw(true)
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_listen()
