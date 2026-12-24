extends "res://play/round.gd"
## Four in a row: seven columns, six rows, discs fall to the lowest free place. The old
## game, with an opponent of three strengths who thinks one, three or five moves ahead.
const COLUMNS := 7
const ROWS := 6
const CELL := 74.0
var board := PackedInt32Array()  # 0 empty, 1 the player, 2 the other; column + row*7 from below
var turn := 1
var stage := "play"              # play, over
var time := 0.0
var line: Array = []             # the four that won
var moves := 0
var _drop := {}                  # disc -> height it still has to fall
var _view_: Control
var _think := 0.0
var _hover := -1
var _hint_used := false
var winner := 0


func begin() -> void:
	board.resize(COLUMNS*ROWS)
	board.fill(0)
	cast()
	face_off(1.7)
	for one: Figure in people: one.act("")
	var eye := clear_view(centre.origin+Vector3.UP*1.2,centre.basis.x,[0.0,PI,.5,-.5,PI-.5,PI+.5],2.6,.25)
	var way := ((eye-centre.origin)*Vector3(1,0,1)).normalized()
	view(centre.origin+way*3.3+Vector3.UP*1.45,centre.origin+Vector3.UP*1.12-way.cross(Vector3.UP)*.92,44.0,8.0)
	_view_ = Control.new()
	ui.add_child(_view_)
	Kit.place(_view_,Rect2(-COLUMNS*CELL-50,-ROWS*CELL*.5-2,COLUMNS*CELL+24,ROWS*CELL+24),Vector2(1,.5))
	_view_.draw.connect(_paint)
	_view_.gui_input.connect(_touched)
	turn = 1 if int(game.profile.life.stats.get("g_four",0))%2 == 0 else 2
	hint("Tap a column. Four in a line wins: across, up or slanting.",7.0)
	word("You begin" if turn == 1 else "%s begins"%rival_name(),Kit.LIME if turn == 1 else Kit.CORAL,1.2)
	_think = 1.3


# ----------------------------------------------------------------------- rules

static func room_in(b: PackedInt32Array, column: int) -> int:
	for row in ROWS:
		if b[column+row*COLUMNS] == 0: return row
	return -1


static func four_at(b: PackedInt32Array, at: int) -> Array:
	var who := b[at]
	var x := at%COLUMNS
	var y := at/COLUMNS
	for way: Vector2i in [Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(1,-1)]:
		var found := [at]
		for side in [1,-1]:
			for k in range(1,4):
				var p: Vector2i = Vector2i(x,y)+way*k*side
				if p.x < 0 or p.x >= COLUMNS or p.y < 0 or p.y >= ROWS or b[p.x+p.y*COLUMNS] != who: break
				found.append(p.x+p.y*COLUMNS)
		if found.size() >= 4: return found
	return []


static var _lines: Array = []

## How good the board is for `who`: open threes and twos, and the middle.
static func value(b: PackedInt32Array, who: int) -> int:
	if _lines.is_empty():
		for y in ROWS:
			for x in COLUMNS:
				for way: Vector2i in [Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(1,-1)]:
					var last := Vector2i(x,y)+way*3
					if last.x >= COLUMNS or last.y >= ROWS or last.y < 0: continue
					_lines.append(PackedInt32Array([x+y*7,x+way.x+(y+way.y)*7,x+way.x*2+(y+way.y*2)*7,last.x+last.y*7]))
	var total := 0
	for row: PackedInt32Array in _lines:
		var mine := 0
		var theirs := 0
		for at in row:
			if b[at] == who: mine += 1
			elif b[at] != 0: theirs += 1
		if theirs == 0: total += [0,1,5,18,500][mine]
		elif mine == 0: total -= [0,1,5,20,500][theirs]
	for y in ROWS: total += 2*int(b[3+y*7] == who)-2*int(b[3+y*7] == 3-who)
	return total


## The best column for `who`, looking `deep` moves ahead: [value, column].
static func search(b: PackedInt32Array, who: int, deep: int, low := -100000, high := 100000) -> Array:
	var best_ := -100000
	var pick := -1
	for column: int in [3,2,4,1,5,0,6]:
		var row := room_in(b,column)
		if row < 0: continue
		var at := column+row*COLUMNS
		b[at] = who
		var worth: int
		if not four_at(b,at).is_empty(): worth = 10000+deep
		elif deep <= 1: worth = value(b,who)
		else:
			var answer: Array = search(b,3-who,deep-1,-high,-low)
			worth = -answer[0] if answer[1] >= 0 else 0
		b[at] = 0
		if worth > best_:
			best_ = worth
			pick = column
		low = maxi(low,best_)
		if low >= high: break
	return [best_,pick]


func choose() -> int:
	# Weak ones overlook things now and then, calm ones less than lively ones.
	if dice.randf() < [.34,.12,.02][strength]*(1.3 if temper == "lively" else .8):
		var free := range(COLUMNS).filter(func(c): return room_in(board,c) >= 0)
		return free[dice.randi()%free.size()]
	return search(board.duplicate(),2,[1,3,5][strength])[1]


func play(column: int, who: int) -> bool:
	if stage != "play" or turn != who or column < 0 or column >= COLUMNS: return false
	var row := room_in(board,column)
	if row < 0: return false
	var at := column+row*COLUMNS
	board[at] = who
	moves += 1
	_drop[at] = float(ROWS-row)
	line = four_at(board,at)
	if not line.is_empty() or moves == COLUMNS*ROWS:
		winner = who if not line.is_empty() else 0
		stage = "over"
		time = 0.0
		people[0].act("celebrate" if winner == 1 else "shrug" if winner == 2 else "clap")
		people[1].act("celebrate" if winner == 2 else "clap")
		word("Four!" if winner else "The board is full",Kit.LIME if winner == 1 else Kit.CORAL,2.0)
		sound("crowd_cheer" if winner == 1 else "crowd_ooh",null,-8)
		return true
	turn = 3-who
	if turn == 2:
		_think = dice.randf_range(.7,1.5)
		people[1].act("think" if dice.randf() < .6 else "")
	return true


# ------------------------------------------------------------------------ course

func step(delta: float) -> void:
	time += delta
	for at: int in _drop.keys():
		var before: float = _drop[at]
		_drop[at] = maxf(0.0,before-delta*(6.0+(ROWS-before)*5.0))
		if _drop[at] == 0.0:
			_drop.erase(at)
			sound("piece",null,-2)
	if stage == "play" and turn == 2:
		_think -= delta
		if _think <= 0.0 and _drop.is_empty():
			people[1].act("")
			play(choose(),2)
	if stage == "over" and time > 2.8:
		end({"won":true if winner == 1 else false if winner == 2 else null,"score":maxi(1,60-moves) if winner == 1 else 0,"stars":(1+int(moves < 30)+int(moves < 18)) if winner == 1 else 0,"lines":["Decided after %d discs"%moves if winner else "Nobody found four"],"back":false})
	bar("You","Your turn" if turn == 1 and stage == "play" else ("%s thinks"%rival_name() if stage == "play" else ""),rival_name())
	_view_.queue_redraw()


func _touched(event: InputEvent) -> void:
	if event is InputEventMouseMotion: _hover = _column(event.position)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if turn == 1 and _drop.is_empty(): play(_column(event.position),1)


func _column(point: Vector2) -> int:
	return clampi(floori((point.x-12.0)/CELL),0,COLUMNS-1)


func _paint() -> void:
	_view_.draw_style_box(Kit.box(Color("24468f"),26,0,Color("3a62b8")),Rect2(Vector2.ZERO,_view_.size))
	if _hover >= 0 and turn == 1 and stage == "play":
		_view_.draw_style_box(Kit.box(Color(1,1,1,.10),18),Rect2(12+_hover*CELL,8,CELL,ROWS*CELL+8))
	for at in board.size():
		var place := Vector2(12+(at%COLUMNS+.5)*CELL,12+(ROWS-1-at/COLUMNS+.5)*CELL)
		_view_.draw_circle(place,CELL*.42,Color("10131d"),true,-1,true)
	for at in board.size():
		if board[at] == 0: continue
		var place := Vector2(12+(at%COLUMNS+.5)*CELL,12+(ROWS-1-at/COLUMNS+.5-float(_drop.get(at,0.0)))*CELL)
		if place.y < -20: continue
		var tint := Kit.LIME if board[at] == 1 else Kit.CORAL
		_view_.draw_circle(place,CELL*.40,tint,true,-1,true)
		_view_.draw_circle(place,CELL*.29,tint.darkened(.14),false,4.0,true)
		if at in line: _view_.draw_circle(place,CELL*.42,Kit.IVORY,false,5.0,true)


func demo(_delta: float, skill: float) -> void:
	if stage != "play" or not _drop.is_empty(): return
	if turn == 1 and skill > .2:
		play(search(board.duplicate(),1,4 if skill > .5 else 1)[1],1)
	elif turn == 1:
		# Loses as fast as it can: beside the action, never blocking.
		for c in [0,6,1,5,2,4,3]:
			if room_in(board,c) >= 0 and room_in(board,c) < 2 or c == 3:
				if play(c,1): break
