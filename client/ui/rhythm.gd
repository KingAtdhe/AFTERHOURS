extends CanvasLayer
## Local dance challenge. `pay` is called once per finished round with its score and
## returns the line shown under it.
signal finished(score: int)

const INK := Color("10131df2")
const CREAM := Color("fff9eb")
const LIME := Color("d5ff61")
const LILAC := Color("bba4ff")
const MUTED := Color("afb2c3")
const KEYS := [KEY_D, KEY_F, KEY_J, KEY_K]
const CHART := [0,1,2,1,3,2,1,2, 0,1,2,3,2,3,1,0,
	0,1,2,1,3,2,1,2, 0,1,2,3,2,3,1,0]
const STEP := 0.5
const WINDOW := 0.18
const RATE := 16000
const TARGET := 462
const LANE := 106
var board := Control.new()
var audio := AudioStreamPlayer.new()
var replay := Button.new()
var score := 0
var best := 0
var streak := 0
var elapsed := 0.0
var cursor := 0
var feedback := ""
var flash := 0.0
var last_pad := -1
var ended := false
var latency := 0.0
var pay := Callable()
var earned := ""

func _ready() -> void:
	layer = 12
	add_child(board)
	board.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	board.offset_left = 32
	board.offset_top = -325
	board.offset_right = 520
	board.offset_bottom = 325
	board.draw.connect(_paint)
	var button := Button.new()
	_button(button,"Exit",Rect2(362,24,94,58),_exit)
	_button(replay,"Replay",Rect2(105,344,278,68),_start)
	add_child(audio)
	audio.stream = _compose()
	latency = AudioServer.get_output_latency()
	_start()

func _button(btn: Button, caption: String, rect: Rect2, callback: Callable) -> void:
	board.add_child(btn)
	btn.text = caption
	btn.position = rect.position
	btn.size = rect.size
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size",20)
	var style := _paint_box(LIME if btn == replay else Color("313545"),16)
	btn.add_theme_stylebox_override("normal",style)
	btn.add_theme_stylebox_override("hover",style)
	btn.add_theme_stylebox_override("pressed",_paint_box(Color("82889b"),16))
	for state in ["font_color","font_hover_color","font_pressed_color"]:
		btn.add_theme_color_override(state,INK if btn == replay else CREAM)
	btn.pressed.connect(callback)

func _paint_box(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style

func _start() -> void:
	cursor = 0
	ended = false
	score = 0
	streak = 0
	elapsed = 0
	flash = 0
	last_pad = -1
	replay.hide()
	audio.play()

func _exit() -> void:
	set_process(false)
	set_process_input(false)
	audio.stop()
	finished.emit(best)
	queue_free()

# Synthesize an eight-bar original instrumental from one four-bar pattern.
# The bass drops on the quarter note, with a bright offbeat and a lead on each cue.
func _compose() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	var bytes := PackedByteArray()
	var bar_samples := RATE * 8
	bytes.resize(bar_samples * 2)
	var bass := [55.0,65.406,49.0,43.654]
	var lead := [440.0,523.251,659.255,783.991]
	for i in bar_samples:
		var step := floori(i / float(RATE) / STEP)
		var t := float(i) / RATE - step * STEP
		var root: float = bass[step >> 2]
		var freq: float = lead[CHART[(step+12)%16]]
		var kick := sin(TAU*(48.0*t+2.6*(1.0-exp(-39*t))))*exp(-16*t)
		var low := sin(TAU*root*t)*sin(TAU*t)*exp(-2*t)
		var note := sin(TAU*freq*t)+0.25*sin(TAU*freq*2*t)
		var voice := note*exp(-7*t)*minf(t*180,1.0)
		var off := maxf(t-0.25,0)
		var bell := sin(TAU*root*12*off)*exp(-23*off)
		var mix := kick*0.42+low*0.34+voice*0.19+bell*0.1
		bytes.encode_s16(i*2,roundi(mix*30000*minf(1,(STEP-t)*200)))
	# Reuse the generated phrase in memory, including the count-in and tail.
	var track := bytes + bytes + bytes.slice(0, RATE*5)
	sound.data = track
	return sound

func _process(_delta: float) -> void:
	if ended:
		return
	var current := audio.get_playback_position() + AudioServer.get_time_since_last_mix() - latency
	if not audio.playing:
		current = 18.5
	_advance(maxf(elapsed,current))

func _advance(now: float) -> void:
	flash = maxf(0,flash-(now-elapsed))
	elapsed = now
	while cursor < CHART.size() and _due(cursor)+WINDOW < elapsed:
		cursor += 1
		_judge("Miss",0,-1)
	if elapsed >= 18.0:
		ended = true
		best = maxi(best,score)
		earned = pay.call(score) if pay.is_valid() else ""
		replay.show()
	board.queue_redraw()

func _due(index: int) -> float:
	return 2.0 + STEP*index

func _input(event: InputEvent) -> void:
	if ended:
		return
	var pad := -1
	if event is InputEventKey and event.pressed and not event.echo:
		pad = KEYS.find(event.keycode)
	elif event is InputEventScreenTouch and event.pressed:
		pad = _pad(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		pad = _pad(event.position)
	if pad >= 0:
		_tap(pad)
		get_viewport().set_input_as_handled()

func _pad(pos: Vector2) -> int:
	var local := pos - board.global_position
	if Rect2(32,150,LANE*4,412).has_point(local):
		return floori((local.x-32)/LANE)
	return -1

func _tap(pad: int) -> void:
	if cursor >= CHART.size():
		return
	var offset := elapsed - _due(cursor)
	if absf(offset) > WINDOW:
		_judge("Early",0,pad)
		return
	var correct: bool = CHART[cursor] == pad
	cursor += 1
	if not correct:
		_judge("Miss",0,pad)
	elif absf(offset) <= 0.085:
		_judge("Perfect",100,pad)
	else:
		_judge("Good",60,pad)

func _judge(word: String, points: int, pad: int) -> void:
	feedback = word
	streak = streak+1 if points > 0 else 0
	flash = 0.34
	last_pad = pad
	score += points

func _label(words: String, x: int, y: int, width: int, size: int, color: Color) -> void:
	board.draw_string(ThemeDB.fallback_font,Vector2(x,y),words,HORIZONTAL_ALIGNMENT_CENTER,width,size,color)

func _paint() -> void:
	board.draw_style_box(_paint_box(INK,26),Rect2(Vector2.ZERO,board.size))
	_label("N I G H T   S H I F T",32,50,194,20,LIME)
	_label("120 BPM",32,78,100,16,MUTED)
	if ended:
		_label("Round complete",0,214,488,28,CREAM)
		_label("%d / 3200" % score,0,295,488,48,LIME)
		_label(earned,0,447,488,22,LIME)
		_label("Best this session   %d" % best,0,490,488,20,MUTED)
		return
	_label("%04d" % score,32,132,90,30,CREAM)
	_label("Streak  %d" % streak,318,130,138,20,MUTED)
	if flash > 0:
		_label(feedback,130,131,180,24,LIME if streak else LILAC)
	for i in 4:
		var x := 32+i*LANE
		board.draw_rect(Rect2(x+2,154,LANE-4,350),Color("212637"))
		var fill := LIME if last_pad == i and flash > 0.17 else Color("343a50")
		board.draw_rect(Rect2(x+2,TARGET,LANE-4,92),fill)
		_label("DFJK"[i],x,522,LANE,26,INK if fill == LIME else CREAM)
	board.draw_line(Vector2(32,TARGET),Vector2(456,TARGET),LIME,3)
	for i in range(cursor,mini(cursor+5,CHART.size())):
		var y := TARGET-(_due(i)-elapsed)*180
		if y >= 164:
			board.draw_rect(Rect2(40+CHART[i]*LANE,y-10,LANE-16,20),LILAC if i%2 else LIME)
	_label("Tap the lane as the bar meets the line.",0,611,488,20,CREAM)
