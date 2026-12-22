extends Node
## Picture quality for the phone at hand. "auto" picks a level at the first start from
## the graphics chip and memory, then watches real frame times and corrects it. The
## player can fix a level and choose 30 or 60 frames. An untouched phone gets fewer
## frames, and later its normal screen timeout back.
signal changed

const MODES := ["auto","low","medium","high"]
const TITLES := {"low":"Low","medium":"Medium","high":"High"}
## Lines of the 3D picture, edge smoothing, shadow map, residents in view.
const LEVELS := {
	"low": {"lines":540, "msaa":Viewport.MSAA_DISABLED, "shadow":1024, "people":3},
	"medium": {"lines":720, "msaa":Viewport.MSAA_2X, "shadow":2048, "people":4},
	"high": {"lines":1080, "msaa":Viewport.MSAA_2X, "shadow":2048, "people":5}}
## Graphics chips by what they really sustain in a 3D game, not by release year.
const SLOW := "adreno[^0-9]*(3|4|5)\\d\\d|adreno[^0-9]*6(0|1)\\d|mali-(4|t|g31|g51|g52|g57 mc[12]\\b)|powervr|vivante|videocore|swiftshader|llvmpipe|software"
const FAST := "adreno[^0-9]*(6[5-9]\\d|7[3-9]\\d|8\\d\\d)|mali-g(7[1-9]|6[1-9][05])|immortalis|xclipse|apple"
const IDLE_AFTER := 30.0
const SLEEP_AFTER := 180.0
const WINDOW := 4.0

var profile
## Scenes that are still being built or covered say nothing about the phone.
var steady := func() -> bool: return true
var level := "high"
var idle := 0.0
var _frames := 0
var _span := 0.0
var _slow := 0
var _good := 0.0
var _ceiling := 2


func setup(from) -> void:
	profile = from
	if profile.auto_level not in LEVELS:
		var info := OS.get_memory_info()
		profile.auto_level = guess(RenderingServer.get_video_adapter_name(),float(info.get("physical",0))/1073741824.0,OS.get_processor_count())
	apply()


static func guess(chip: String, gigabytes: float, cores: int) -> String:
	var test := RegEx.new()
	var name_of := chip.to_lower()
	if (gigabytes > 0.0 and gigabytes < 3.2) or cores < 6 and OS.get_name() == "Android":
		return "low"
	test.compile(SLOW)
	if test.search(name_of):
		return "low"
	test.compile(FAST)
	if test.search(name_of):
		return "high"
	return "medium" if OS.get_name() in ["Android","iOS"] else "high"


func apply() -> void:
	level = profile.auto_level if profile.quality == "auto" else profile.quality
	profile.low = level == "low"
	var values: Dictionary = LEVELS[level]
	var view := get_viewport()
	var window := DisplayServer.window_get_size()
	var lines := float(mini(window.x,window.y))
	view.scaling_3d_scale = clampf(values.lines/lines,.45,1.0) if lines > 0 else 1.0
	view.msaa_3d = values.msaa
	RenderingServer.directional_shadow_atlas_set_size(values.shadow,true)
	_frames = 0
	_span = 0.0
	_rate()
	changed.emit()


func people() -> int:
	return LEVELS[level].people


func title() -> String:
	return "Auto (%s)"%TITLES[level] if profile.quality == "auto" else TITLES[level]


func next_mode() -> void:
	profile.quality = MODES[(MODES.find(profile.quality)+1)%MODES.size()]
	apply()


func _rate() -> void:
	Engine.max_fps = mini(profile.fps,30) if idle > IDLE_AFTER else profile.fps


func _input(_event: InputEvent) -> void:
	if idle > IDLE_AFTER:
		idle = 0.0
		_rate()
		DisplayServer.screen_set_keep_on(true)
	idle = 0.0


func _process(delta: float) -> void:
	var before := idle
	idle += delta
	if before <= IDLE_AFTER and idle > IDLE_AFTER:
		_rate()
	if before <= SLEEP_AFTER and idle > SLEEP_AFTER:
		DisplayServer.screen_set_keep_on(false)
	if profile.quality != "auto" or idle > IDLE_AFTER or not steady.call():
		_frames = 0
		_span = 0.0
		return
	_frames += 1
	_span += delta
	if _span >= WINDOW:
		judge(_frames/_span,_span)
		_frames = 0
		_span = 0.0


## One finding: frames per second over some seconds. Two slow findings in a row go one
## level down; two smooth minutes go one up, but never back to a level that was too slow.
func judge(rate: float, seconds: float) -> void:
	var names := LEVELS.keys()
	var at := names.find(level)
	if rate < Engine.max_fps*.78:
		_good = 0.0
		_slow += 1
		if _slow >= 2 and at > 0:
			_slow = 0
			_ceiling = at-1
			profile.auto_level = names[at-1]
			apply()
		return
	_slow = 0
	_good = _good+seconds if rate > Engine.max_fps*.95 else 0.0
	if _good > 120.0 and at < _ceiling:
		_good = 0.0
		profile.auto_level = names[at+1]
		apply()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		idle = 0.0
		_frames = 0
		_span = 0.0
		_rate()
