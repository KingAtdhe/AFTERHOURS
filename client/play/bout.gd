extends RefCounted
## The rules of a sparring match, without any picture: two sides, best of three rounds.
## Light strikes are quick, a closed guard takes them; a heavy one breaks the guard but
## can be seen coming; whoever dodges or closes the guard at the last moment gets an
## opening. When the balance is gone somebody sits down on the mat, and gets up again.
signal happened(what: String, side: int, data: Dictionary)

const ROUND := 45.0
const NEEDED := 2
## clip: what is played; lands: when it reaches the other; ends: when the next move may
## start; costs: stamina; takes: balance of the one who is hit.
const MOVES := {
	"jab":{"clip":"spar_jab","lands":.26,"ends":.50,"costs":.10,"takes":6.5},
	"cross":{"clip":"spar_cross","lands":.31,"ends":.58,"costs":.11,"takes":8.0},
	"heavy":{"clip":"spar_heavy","lands":.69,"ends":1.12,"costs":.28,"takes":20.0}}
const PERFECT := .20           # guard closed this short before the strike lands
const DODGE := {"length":.62,"from":.03,"until":.46,"costs":.17}
const HIT := .40
const REEL := .92
const OPEN := .85              # how long somebody stays open after a miss
const PUFF := 1.5

class Fighter:
	var balance := 100.0
	var shown := 100.0
	var stamina := 1.0
	var wins := 0
	var state := "guard"       # guard, block, dodge, a move, hit, reel, open, puff, down
	var time := 0.0
	var pace := 1.0            # of the move now
	var landed := false
	var turn := 0              # which hand comes next
	var chain := 0
	var chain_left := 0.0
	var blocking := false      # the button is held
	var since := 9.0           # since the guard was closed
	var wish := ""             # pressed a little early
	var wish_left := 0.0
	var way := 1               # of the dodge

var sides := [Fighter.new(),Fighter.new()]
var round_ := 1
var left := ROUND
var phase := "wait"            # wait, fight, down, done
var winner := -1
var landed_hits := 0
var perfect := 0


func fight() -> void:
	for side: Fighter in sides:
		side.balance = 100.0
		side.stamina = 1.0
		_put(side,"guard")
		side.blocking = false
	left = ROUND
	phase = "fight"
	happened.emit("start",0,{})


func able(side: Fighter) -> bool:
	return side.state in ["guard","block"] or MOVES.has(side.state) and side.time >= MOVES[side.state].ends


func strike(who: int) -> bool:
	return _go(who,"light")

func heavy(who: int) -> bool:
	return _go(who,"heavy")

func dodge(who: int) -> bool:
	return _go(who,"dodge")


func guard(who: int, on: bool) -> void:
	var side: Fighter = sides[who]
	if on and not side.blocking:
		side.since = 0.0
	side.blocking = on
	if phase == "fight":
		if on and side.state == "guard":
			_put(side,"block")
			happened.emit("block",who,{})
		elif not on and side.state == "block":
			_put(side,"guard")


func _go(who: int, what: String) -> bool:
	var side: Fighter = sides[who]
	if phase != "fight":
		return false
	if not able(side):
		side.wish = what          # just before the end of a move it is kept
		side.wish_left = .22
		return false
	side.wish = ""
	if what == "dodge":
		if side.stamina < DODGE.costs*.6:
			return false
		side.stamina -= DODGE.costs
		side.way = -side.way
		_put(side,"dodge")
		happened.emit("dodge",who,{"way":side.way})
		return true
	var move := "heavy" if what == "heavy" else ("jab" if side.turn == 0 else "cross")
	if side.stamina < MOVES[move].costs*.5:
		_puff(who)
		return false
	side.stamina -= MOVES[move].costs
	if move != "heavy":
		side.turn = 1-side.turn
	_put(side,move)
	happened.emit("move",who,{"move":move,"pace":side.pace})
	return true


func _put(side: Fighter, state: String) -> void:
	side.state = state
	side.time = 0.0
	side.landed = false


func _puff(who: int) -> void:
	_put(sides[who],"puff")
	happened.emit("puff",who,{})


func advance(delta: float) -> void:
	if phase != "fight":
		return
	left -= delta
	for who in 2:
		var side: Fighter = sides[who]
		side.time += delta*(side.pace if MOVES.has(side.state) else 1.0)
		side.since += delta
		side.chain_left -= delta
		if side.chain_left <= 0.0:
			side.chain = 0
		if side.state in ["guard","block","hit"]:
			side.stamina = minf(1.0,side.stamina+delta*(.10 if side.state == "block" else .24))
		if side.wish:
			side.wish_left -= delta
			if side.wish_left <= 0.0:
				side.wish = ""
			elif able(side):
				_go(who,side.wish)
		match side.state:
			"dodge":
				if side.time >= DODGE.length: _rest(who)
			"hit":
				if side.time >= HIT: _rest(who)
			"reel":
				if side.time >= REEL: _rest(who)
			"open":
				if side.time >= OPEN: _rest(who)
			"puff":
				side.stamina = minf(1.0,side.stamina+delta*.45)
				if side.time >= PUFF: _rest(who)
			"jab","cross","heavy":
				var move: Dictionary = MOVES[side.state]
				if not side.landed and side.time >= move.lands:
					side.landed = true
					_land(who,side.state)
				elif side.time >= move.ends+(.14 if side.state != "heavy" else .10):
					_rest(who)
		if phase != "fight":
			return
	if left <= 0.0:
		var gap: float = sides[0].balance-sides[1].balance
		_down(1 if gap > 0.0 else 0 if gap < 0.0 else (0 if sides[1].stamina > sides[0].stamina else 1),true)


func _rest(who: int) -> void:
	var side: Fighter = sides[who]
	_put(side,"block" if side.blocking else "guard")
	happened.emit("rest",who,{"block":side.blocking})


func _land(who: int, move: String) -> void:
	var from: Fighter = sides[who]
	var to: Fighter = sides[1-who]
	var much: float = MOVES[move].takes
	var is_heavy := move == "heavy"
	if to.state == "dodge" and to.time >= DODGE.from and to.time <= DODGE.until:
		_put(from,"open")
		happened.emit("missed",who,{"move":move})
		return
	if to.state == "block":
		if to.since <= PERFECT:
			perfect += int(who == 1)
			to.stamina = minf(1.0,to.stamina+.25)
			_put(from,"open")
			happened.emit("perfect",1-who,{"move":move})
			return
		to.stamina = maxf(0.0,to.stamina-(.30 if is_heavy else .09))
		to.balance -= 9.0 if is_heavy else 1.5
		if is_heavy or to.stamina <= 0.02:
			_put(to,"reel" if is_heavy else "hit")
			happened.emit("broken",1-who,{"move":move})
		else:
			happened.emit("blocked",1-who,{"move":move})
		_check(1-who)
		return
	# A clean one. More when the other was open or winding up; a third in a row counts more.
	from.chain += 1
	from.chain_left = 1.1
	if who == 0:
		landed_hits += 1
	var opened: bool = to.state in ["open","puff"] or to.state == "heavy" and not to.landed
	if opened:
		much *= 1.45
	if from.chain >= 3 and not is_heavy:
		much *= 1.35
	to.balance -= much
	_put(to,"reel" if is_heavy or from.chain == 3 and opened else "hit")
	happened.emit("hit",1-who,{"move":move,"open":opened,"chain":from.chain,"much":much})
	_check(1-who)


func _check(who: int) -> void:
	if sides[who].balance <= 0.0:
		_down(who,false)


func _down(who: int, timeout: bool) -> void:
	sides[who].balance = maxf(0.0,sides[who].balance) if timeout else 0.0
	sides[1-who].wins += 1
	_put(sides[who],"down")
	_put(sides[1-who],"guard")
	for side: Fighter in sides:
		side.blocking = false
	phase = "down"
	if sides[1-who].wins >= NEEDED:
		winner = 1-who
	happened.emit("down",who,{"time":timeout,"last":winner >= 0})


func next() -> void:
	if winner >= 0:
		phase = "done"
		return
	round_ += 1
	fight()


# ------------------------------------------------------------------ the opponent

## Somebody who plays by their nature. strength 0 to 2; temper "calm", "lively",
## "competitive". Reads only what a person could see.
class Mind:
	var bout
	var who := 1
	var strength := 1
	var temper := "calm"
	var dice := RandomNumberGenerator.new()
	var _wait := 1.0
	var _seen := ""            # the move of the other that was thought about
	var _react := -1.0
	var _answer := ""
	var _guard_left := 0.0
	var _combo := 0

	func setup(rules, side: int, how_strong: int, how: String, seed_ := 0) -> void:
		bout = rules
		who = side
		strength = how_strong
		temper = how
		if seed_: dice.seed = seed_
		else: dice.randomize()
		# A weaker one also winds up more slowly.
		bout.sides[who].pace = [.74,.86,1.0][strength]

	func advance(delta: float) -> void:
		if bout.phase != "fight":
			_wait = dice.randf_range(.7,1.2)
			_guard_left = 0.0
			_answer = ""
			return
		var mine = bout.sides[who]
		var other = bout.sides[1-who]
		# Something is coming: after a moment they see it, and sometimes know what to do.
		var coming: bool = bout.MOVES.has(other.state) and not other.landed
		if coming and _seen != other.state+str(other.landed) and _react < 0.0:
			_seen = other.state+str(other.landed)
			_react = [.30,.20,.12][strength]*dice.randf_range(.8,1.3)
			var knows: float = [.30,.52,.74][strength]+(.10 if temper == "calm" else 0.0)
			_answer = ""
			if dice.randf() < knows:
				if other.state == "heavy": _answer = "dodge" if dice.randf() < .75 else "strike"
				else: _answer = "guard"
		if not coming:
			_seen = ""
			if _react < 0.0: _answer = ""
		if _react >= 0.0:
			_react -= delta
			if _react < 0.0:
				if _answer == "guard":
					bout.guard(who,true)
					_guard_left = dice.randf_range(.35,.8)
				elif _answer == "dodge": bout.dodge(who)
				elif _answer == "strike": bout.strike(who)
				_answer = ""
		if _guard_left > 0.0:
			_guard_left -= delta
			if _guard_left <= 0.0:
				bout.guard(who,false)
				_wait = minf(_wait,dice.randf_range(.15,.5))
			return
		_wait -= delta
		if other.state in ["open","puff"]:
			_wait = minf(_wait,[.45,.28,.14][strength])
		if _wait > 0.0 or not bout.able(mine):
			return
		if mine.stamina < (.18 if other.state in ["open","puff"] else .30):
			_wait = dice.randf_range(.4,.8)
			return
		if _combo > 0:
			_combo -= 1
			bout.strike(who)
			_wait = .02 if _combo else _pause()
			return
		var heavy_share: float = {"lively":.34,"competitive":.26,"calm":.16}[temper]
		if other.state == "block": heavy_share += .35
		if other.state == "puff": heavy_share += .5
		if dice.randf() < heavy_share:
			bout.heavy(who)
			_wait = _pause()
		elif temper == "calm" and dice.randf() < .35:
			bout.guard(who,true)
			_guard_left = dice.randf_range(.6,1.2)
			_wait = _pause()
		else:
			_combo = dice.randi_range(0,[1,2,2][strength])
			bout.strike(who)
			_wait = .02 if _combo else _pause()

	func _pause() -> float:
		return dice.randf_range(.55,1.35)*{"lively":.72,"competitive":.88,"calm":1.25}[temper]*[1.45,1.05,.78][strength]
