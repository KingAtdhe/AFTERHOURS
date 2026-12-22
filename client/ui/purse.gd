extends Button
## Credits, level and experience on the game screen. Opens the tasks.
const Kit := preload("res://ui/kit.gd")
var life
var progress
var _shown := 0.0
var _credits: Label
var _level: Label
var _bar := Kit.Bar.new(7)
var _badge: Label

func setup(owner_progress) -> void:
	progress = owner_progress
	life = progress.life
	name = "Purse"
	focus_mode = Control.FOCUS_NONE
	Kit.place(self, Rect2(492, 22, 250, 66))
	for state: Array in [["normal", Color("10131de6")], ["hover", Color("262a38")], ["pressed", Color("404554")]]:
		var style := Kit.box(state[1], 18)
		style.border_color = Color(Kit.IVORY, 0.14)
		style.set_border_width_all(1)
		add_theme_stylebox_override(state[0], style)
	var coin := Kit.Coin.new(30)
	add_child(coin)
	Kit.place(coin, Rect2(16, 18, 30, 30))
	_credits = Kit.text(self, "", 22, Kit.IVORY, true)
	Kit.place(_credits, Rect2(56, 0, 92, 66))
	_level = Kit.text(self, "", 17, Kit.LIME, true)
	Kit.place(_level, Rect2(154, 9, 86, 28))
	add_child(_bar)
	Kit.place(_bar, Rect2(154, 43, 78, 7))
	_badge = Kit.text(self, "", 16, Kit.INK, true)
	_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_badge.add_theme_stylebox_override("normal", Kit.box(Kit.LIME, 13))
	Kit.place(_badge, Rect2(232, 11, 26, 26))
	_shown = life.credits
	life.changed.connect(refresh)
	refresh()

## The parts that change; plate and coin are drawn into the HUD picture.
func live() -> Array:
	return [_credits, _level, _bar, _badge]

func refresh() -> void:
	var level: int = life.level()
	_level.text = "Level %d" % level
	var from: int = life.needed(level)
	_bar.ratio = float(life.xp - from) / (life.needed(level + 1) - from)
	var waiting: int = progress.waiting()
	_badge.visible = waiting > 0
	_badge.text = str(waiting)
	set_process(true)

func _process(delta: float) -> void:
	# About half a second for any amount.
	var gap: float = life.credits - _shown
	_shown = move_toward(_shown, life.credits, maxf(absf(gap) * 7.0, 25.0) * delta)
	var amount := roundi(_shown)
	_credits.text = Kit.number(amount) if amount < 100000 else "%dk" % (amount / 1000)
	if is_equal_approx(_shown, life.credits):
		set_process(false)
