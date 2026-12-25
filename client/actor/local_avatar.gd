extends Node3D
## Somebody on the ground of the game: the player, a resident, another player. person
## says who (person.gd), worn what else they have on (accessories.gd). The parent owns
## the position; animate() is called every frame. Local forward is -Z.
const Imported := preload("res://actor/imported_model.gd")
const Accessories := preload("res://actor/accessories.gd")
const Wear := preload("res://actor/whole_wear.gd")
const Person := preload("res://actor/person.gd")
const Life := preload("res://actor/life.gd")
const MODELS := ["female","male"]

## Another way to walk or to sit (names in emotes.gd STYLES), "" for the usual one.
var styles := {}
func style(role: String, id := "") -> void:
	if styles.get(role,"") == id:
		return
	styles[role] = id
	if is_instance_valid(_imported):
		_imported.styles = styles
		if _imported._role == role:
			_imported._role = ""

var person := {}
var worn := Accessories.EMPTY.duplicate()
var life: SkeletonModifier3D
var _imported: Node3D
var _model := ""

## "female" or "male", "" before anybody was chosen.
func get_model() -> String:
	return _model

## The skeleton and clips of a woman or a man, dressed as `person`.
func set_model(id: String) -> bool:
	if not id in MODELS:
		return false
	if id != _model or not is_instance_valid(_imported):
		var made := Imported.new()
		made.name = "ImportedAvatar"
		if not made.prepare(id):
			made.free()
			return false
		if is_instance_valid(_imported):
			remove_child(_imported)
			_imported.free()
		_imported = made
		_imported.styles = styles
		_model = id
		add_child(_imported)
	_dress()
	animate(0,"",0)
	return true

## Call before set_model(), or at any time later.
func set_person(value: Variant) -> void:
	person = value.duplicate(true) if value is Dictionary else {}
	if _model:
		_dress()

## The changed person (person.gd, one dictionary) and what they carry, in one go. The
## body follows the face: a man's face makes a man.
func dress(value: Dictionary, items := {}) -> void:
	person = value.duplicate(true)
	worn = Accessories.sanitize(items)
	var body := "male" if Person.FACES.male.has(value.get("face","")) else "female"
	if body == _model:
		_dress()
	else:
		set_model(body)

func wear(items: Dictionary) -> void:
	worn = Accessories.sanitize(items)
	if _model:
		_dress()

func skeleton() -> Skeleton3D:
	return _imported.find_children("*","Skeleton3D",true,false)[0] if is_instance_valid(_imported) else null

func _dress() -> void:
	var rig := skeleton()
	life = null
	for old in rig.find_children("Worn_*","BoneAttachment3D",false,false):
		rig.remove_child(old)
		old.free()
	var custom := Person.sanitize(person,_model)
	if custom.is_empty():
		custom = Person.DEFAULT[_model]
	Person.apply(_imported,_model,custom)
	var who := Person.model_of(custom,_model)
	Wear.put(rig,who,custom.outfit.trim_prefix("o_") if custom.outfit else who,worn)
	life = Life.fit(rig,_imported)

## [place in the step cycle, moments a shoe lands], empty when standing.
func footfall() -> Array:
	return _imported.footfall() if is_instance_valid(_imported) else []

func animate(speed: float, action: String, delta: float) -> void:
	if not is_instance_valid(_imported):
		return
	if is_instance_valid(life):
		life.doing(action if speed <= .15 else "")
		_imported.manner = ("excited" if life.eager() else "talk") if life.speaking() else "listen" if life.listening() else ""
	if not _imported.drive(speed,action): # nobody knows this movement while walking
		_imported.drive(speed,"")

# --------------------------------------------- what other parts of the game ask for
# All of it is safe at any time; on somebody far away nothing happens.

## They talk: lips, head, brows and, standing or on a chair, their hands. Again before it
## ends: longer. force .4 is a murmur, 1 ordinary, 1.3 excited, with wider gestures.
func speak(seconds: float, force := 1.0) -> void:
	if is_instance_valid(life):
		life.speak(seconds,force)

func hush() -> void:
	if is_instance_valid(life):
		life.hush()

## They listen: weight on one leg, now and then a nod or a tilt of the head.
func listen(seconds: float) -> void:
	if is_instance_valid(life):
		life.listen(seconds)

## A small sign on top of whatever they do, also seated or walking: nod, shake, tilt,
## laugh, smile, surprise, shrug, think, sigh, wink, agree. False if there is none.
func react(kind: String) -> bool:
	return is_instance_valid(life) and life.react(kind)

## Head and eyes follow a point in the world (aim at a face: about 1.6 m up).
func look_at_point(point: Vector3, seconds := -1.0) -> void:
	if is_instance_valid(life):
		life.look_at_point(point,seconds)

func look_away() -> void:
	if is_instance_valid(life):
		life.look_away()

## -1 low, 0 as usual, 1 happy: stays on the face.
func feel(mood: float) -> void:
	if is_instance_valid(life):
		life.mood = clampf(mood,-1.0,1.0)

func speaking() -> bool:
	return is_instance_valid(life) and life.speaking()
