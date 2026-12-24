extends RefCounted
## Settings panel: volumes, mute and graphics. Changes are heard at once and
## saved when the panel closes.
const Season := preload("res://world/season.gd")
const ROWS := [["music","Music"],["ambience","Ambience"],["effects","Effects"]]

static func open(sheet, profile, audio, quality: Node, done: Callable) -> void:
	sheet.open("Settings")
	for entry: Array in ROWS:
		var row: HBoxContainer = sheet.row()
		var title: Label = sheet.label(entry[1],20)
		title.reparent(row)
		title.custom_minimum_size = Vector2(112,56)
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var slider := HSlider.new()
		slider.name = entry[0]
		slider.max_value = 1.0
		slider.step = .05
		slider.value = profile.audio[entry[0]]
		slider.custom_minimum_size = Vector2(236,56)
		slider.focus_mode = Control.FOCUS_NONE
		_style(slider,sheet)
		row.add_child(slider)
		var amount := Label.new()
		amount.custom_minimum_size.x = 58
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		amount.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		amount.add_theme_font_size_override("font_size",18)
		row.add_child(amount)
		var show_amount := func(value: float): amount.text = "%d %%"%roundi(value*100)
		show_amount.call(slider.value)
		slider.value_changed.connect(func(value: float):
			profile.audio[entry[0]] = value
			audio.apply(profile.audio)
			show_amount.call(value))
		if entry[0] == "effects":
			slider.drag_ended.connect(func(_changed): audio.play("confirm"))
	var again := func(): open(sheet,profile,audio,quality,done)
	sheet.button(sheet.column,"Sound   /   "+("Off" if profile.audio.mute else "On"),func():
		profile.audio.mute = not profile.audio.mute
		audio.apply(profile.audio)
		again.call())
	sheet.button(sheet.column,"Graphics   /   "+quality.title(),func():
		quality.next_mode()
		again.call())
	sheet.button(sheet.column,"Frame rate   /   "+("60" if profile.fps == 60 else "30, saves battery"),func():
		profile.fps = 30 if profile.fps == 60 else 60
		quality.apply()
		again.call())
	sheet.button(sheet.column,"Snow in the city   /   "+Season.TITLES[Season.mode],func():
		Season.next_mode()
		again.call())
	sheet.button(sheet.column,"Done",done,true).set_meta("sound","confirm")

static func _style(slider: HSlider, sheet) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color("272c3d")
	track.set_corner_radius_all(6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var filled := track.duplicate() as StyleBoxFlat
	filled.bg_color = sheet.LIME
	slider.add_theme_stylebox_override("slider",track)
	slider.add_theme_stylebox_override("grabber_area",filled)
	slider.add_theme_stylebox_override("grabber_area_highlight",filled)
	var knob := GradientTexture2D.new()
	knob.width = 34
	knob.height = 34
	knob.fill = GradientTexture2D.FILL_RADIAL
	knob.fill_from = Vector2(.5,.5)
	knob.fill_to = Vector2(1,.5)
	knob.gradient = Gradient.new()
	knob.gradient.offsets = [0.0,.90,1.0]
	knob.gradient.colors = [Color("fff9eb"),Color("fff9eb"),Color(1,.98,.92,0)]
	for icon in ["grabber","grabber_highlight"]:
		slider.add_theme_icon_override(icon,knob)
