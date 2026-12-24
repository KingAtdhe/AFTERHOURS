extends "res://play/round.gd"
## Rock, paper, scissors: first to three. Everybody has habits: lively people like to
## start with the fist, calm ones repeat what won, strong ones watch the player's habits.
const SIGNS := ["rock","paper","scissors"]
const NAMES := ["Rock","Paper","Scissors"]
const SHOW := 1.36                # when the hand is open in the clip
var wins := [0,0]
var stage := "choose"             # choose, throw, over
var time := 0.0
var mine := -1
var theirs := -1
var turns := 0
var draws := 0
var _habits := [0,0,0]            # what the player has shown so far
var _last := [-1,-1,0]            # both hands of the last turn and who won it
var _told := false


func begin() -> void:
	cast()
	face_off(1.42)
	for one: Figure in people: one.act("")
	var eye := clear_view(centre.origin+Vector3.UP*1.2,centre.basis.x,[0.0,PI,.5,-.5,PI-.5,PI+.5],2.3,.3)
	var way := ((eye-centre.origin)*Vector3(1,0,1)).normalized()
	view(centre.origin+way*2.35+centre.basis.z*.7+Vector3.UP*1.5,centre.origin+Vector3.UP*1.12,42.0,8.0)
	for k in 3:
		pads.add(SIGNS[k],Vector2(330-k*124,96),114,NAMES[k],[KEY_J,KEY_K,KEY_L][k],[Color("4a5670"),Color("3567c9"),Color("c0489a")][k])
	hint("Pick one. First to three wins.",5.0)


func step(delta: float) -> void:
	time += delta
	match stage:
		"throw":
			for beat_: float in [.45,.90]:
				if time >= beat_ and time-delta < beat_:
					sound("tap")
					word("Rock..." if beat_ < .6 else "paper...",Kit.IVORY,.4)
			if time >= SHOW and not _told: _tell()
			if time > 2.8:
				if maxi(wins[0],wins[1]) >= 3:
					stage = "over"
					time = 0.0
					people[0].act("celebrate" if wins[0] > wins[1] else "shrug")
					people[1].act("celebrate" if wins[1] > wins[0] else "clap")
				else:
					stage = "choose"
					time = 0.0
					for one: Figure in people: one.act("")
		"over":
			if time > 2.4:
				end({"won":wins[0] > wins[1],"score":wins[0]*100-wins[1]*30,"lines":["%d : %d   ·   %d draws"%[wins[0],wins[1],draws]],"back":false})
	for one in pads.pads: one.off = stage != "choose"
	bar("You   %d"%wins[0],"First to three","%s   %d"%[rival_name(),wins[1]])


func pressed(id: String) -> void:
	if stage != "choose" or time < .2: return
	mine = SIGNS.find(id)
	theirs = _pick()
	_habits[mine] += 1
	turns += 1
	stage = "throw"
	time = 0.0
	_told = false
	people[0].play("rps_"+SIGNS[mine],1.0,.18)
	people[1].play("rps_"+SIGNS[theirs],1.0,.18)


## What beats k is k+1.
func _pick() -> int:
	var guess := -1
	if turns == 0:
		guess = 2 if temper == "lively" and dice.randf() < .55 else -1       # so that their own is rock
	elif dice.randf() < [.10,.32,.50][strength]:
		guess = _habits.find(_habits.max())
	elif temper == "calm" and _last[2] == 1 and dice.randf() < .5:
		return _last[1]
	return (guess+1)%3 if guess >= 0 else dice.randi()%3


func _tell() -> void:
	_told = true
	sound("whoosh",null,2)
	var way := posmod(mine-theirs,3)            # 0 draw, 1 won, 2 lost
	_last = [mine,theirs,way if way else 0]
	match way:
		0:
			draws += 1
			word("Both %s"%NAMES[mine].to_lower(),Kit.IVORY,1.2)
		1:
			wins[0] += 1
			sound("confirm")
			word("%s beats %s"%[NAMES[mine],NAMES[theirs].to_lower()],Kit.LIME,1.2)
			people[1].avatar.react("sigh")
			people[0].avatar.react("smile")
		2:
			wins[1] += 1
			sound("cancel")
			word("%s beats %s"%[NAMES[theirs],NAMES[mine].to_lower()],Kit.CORAL,1.2)
			people[1].avatar.react("laugh")


func demo(_delta: float, skill: float) -> void:
	if stage == "choose" and time > .3:
		# Tests need sure ways to win and to lose.
		pressed(SIGNS[turns%3])
		if skill > .8: theirs = posmod(mine-1,3)
		elif skill < .1: theirs = (mine+1)%3
		people[1].play("rps_"+SIGNS[theirs],1.0,.18)
