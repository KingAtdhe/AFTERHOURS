extends RefCounted
## Emotes for two. The motion lives in assets/avatars/<character>-duets.res, one clip
## per role and partner, so that the hands meet for any mix (tools/make_duets.py).
##
##   way    "" facing each other, "side" next to each other, "back" back to back
##   gap    metres between the two; the same as in tools/duet_moves.py
##   loop   goes on until one of them stops
##   same   both play role a
##   bpm    a dance written at this tempo
##   touch  [seconds, sound] when the hands meet
##   near   bodies touch: a fuller figure stands back by ROOM
##   ask    the question the other player reads
##   date   for two who like each other
##   props  [what, role that holds it in the right hand, from, until (seconds)]
const ITEMS := {
	"hug": {"title":"Hug", "ask":"would like to give you a hug", "way":"", "gap":.50, "near":true, "loop":false, "length":4.2, "same":true, "touch":[[1.1,"cloth"]]},
	"handshake": {"title":"Handshake", "ask":"offers you a handshake", "way":"", "gap":1.02, "loop":false, "length":2.9, "same":true, "touch":[]},
	"fist_bump": {"title":"Fist bump", "ask":"offers you a fist bump", "way":"", "gap":1.16, "loop":false, "length":2.0, "same":true, "touch":[[.8,"tap"]]},
	"high_five": {"title":"High five", "ask":"wants a high five", "way":"", "gap":.98, "loop":false, "length":2.0, "same":true, "touch":[[.74,"clap"]]},
	"dance_salsa": {"title":"Salsa", "ask":"asks you to dance salsa", "way":"", "gap":.74, "loop":true, "length":4.0, "bpm":120.0, "touch":[]},
	"dance_boogie": {"title":"Boogie", "ask":"asks you to dance a boogie", "way":"", "gap":.92, "loop":true, "length":4.0, "bpm":120.0, "touch":[]},
	"dance_slow": {"title":"Slow dance", "ask":"asks you for a slow dance", "way":"", "gap":.50, "near":true, "loop":true, "length":4.0, "bpm":120.0, "touch":[]},
	"hold_hands": {"title":"Walk hand in hand", "ask":"would like to walk hand in hand", "way":"side", "gap":.62, "loop":true, "length":5.0, "walk":true, "touch":[]},
	"walk_arm": {"title":"Walk arm in arm", "ask":"offers you an arm for a walk", "way":"side", "gap":.50, "loop":true, "length":5.0, "walk":["arms_walk","arms_stand"], "date":true, "touch":[]},
	"offer_flower": {"title":"Give a flower", "ask":"has a flower for you", "way":"", "gap":.98, "loop":false, "length":6.0, "date":true, "touch":[[2.35,"cloth"]], "props":[["flower",0,.55,2.36],["flower",1,2.36,6.0]]},
	"toast": {"title":"A toast", "ask":"would like to raise a glass with you", "way":"", "gap":1.02, "loop":false, "length":5.4, "same":true, "date":true, "touch":[[1.3,"clink"]], "props":[["glass",0,.45,4.9],["glass",1,.45,4.9]]},
	"dance_turn": {"title":"Slow dance with a turn", "ask":"asks you for a slow dance", "way":"", "gap":.56, "loop":true, "length":8.0, "bpm":120.0, "date":true, "touch":[]},
	"pose_friends": {"title":"Side by side", "ask":"would like a photo with you", "way":"side", "gap":.54, "near":true, "loop":true, "length":5.0, "photo":true, "touch":[]},
	"pose_cheer": {"title":"Hands up", "ask":"would like a photo with you", "way":"side", "gap":.76, "loop":true, "length":5.0, "photo":true, "touch":[]},
	"pose_back": {"title":"Back to back", "ask":"would like a photo with you", "way":"back", "gap":.27, "near":true, "loop":true, "length":5.0, "same":true, "photo":true, "touch":[]}}
const LIBRARY := "res://assets/avatars/%s-duets.res"
const MODELS := ["female","male"]
## Seconds for the last step into place; both walk there from where they stand.
const APPROACH := 1.6

static func length(id: String) -> float:
	return ITEMS[id].length

## Metres a figure reaches further than the average one, to the front and to the side.
## People of one's own reach a little less far than the Studio characters.
const CLOSER := .93
const ROOM := {"plus":[.055,.045], "curvy":[.018,.012], "athletic":[.010,.010]}

## Where role 0 (who asked) or 1 stands, around the middle of the pair. The pair's
## own forward is -Z: role 0 looks along it, or both do when side by side.
static func stand(id: String, role: int, shape := "") -> Transform3D:
	var item: Dictionary = ITEMS[id]
	var k := -1.0 if role == 0 else 1.0
	var half: float = item.gap*.5*(CLOSER if shape else 1.0)
	if item.has("near") and ROOM.has(shape):
		half += ROOM[shape][1 if item.way == "side" else 0]
	match item.way:
		"side": return Transform3D(Basis.IDENTITY,Vector3(k*half,0,0))
		"back": return Transform3D(Basis(Vector3.UP,PI if role == 0 else 0.0),Vector3(0,0,-k*half))
	return Transform3D(Basis(Vector3.UP,0.0 if role == 0 else PI),Vector3(0,0,-k*half))

## Name of the clip for this role with that partner.
static func clip(id: String, role: int, partner: String, walking := false) -> String:
	if ITEMS.has(id) and ITEMS[id].has("walk"):
		var clips: Array = ITEMS[id].walk if ITEMS[id].walk is Array else ["hands_walk","hands_stand"]
		id = clips[0 if walking else 1]
	return "%s_%s_%s"%[id,"a" if role == 0 or ITEMS.get(id,{}).has("same") else "b",partner]

## Show one moment, for pictures and tests.
static func pose(avatar: Node3D, id: String, role: int, partner: String, at: float, walking := false) -> void:
	avatar._imported.together(clip(id,role,partner,walking),at,0.0)
	avatar._rig.hide()
