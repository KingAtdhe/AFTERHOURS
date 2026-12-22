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
	_ask_in -= delta
	if _ask_in > 0.0 or not _manager:
		return
	_ask_in = 1.0
	# 0 is normal; ringing, a call and a video call are 1, 2 and 3.
	var busy: bool = int(_manager.getMode()) > 0
	if busy != audio.in_call:
		audio.in_call = busy
		audio.apply(audio.settings)


## Android 16 reports one press of Back twice, which closed two screens at once.
var _back_at := -1000
func first_back() -> bool:
	var now := Time.get_ticks_msec()
	var fresh := now-_back_at > 150
	_back_at = now
	return fresh


func leave() -> void:
	if _activity:
		_activity.moveTaskToBack(true)
	else:
		get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_listen()
