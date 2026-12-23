extends RefCounted
## While somebody is being dressed or made, nobody walks through the picture. The
## creator and the wardrobe say where their camera and the person stand; residents
## and other players in that strip are not drawn until it is free again.
const WIDE := 1.35        ## metres to each side of the line of sight
const BEHIND := .9        ## and behind the person
static var _owner := 0
static var _from := Vector2.ZERO
static var _to := Vector2.ZERO

static func hold(owner: Node, camera: Vector3, person: Vector3) -> void:
	_owner = owner.get_instance_id()
	_from = Vector2(camera.x,camera.z)
	_to = Vector2(person.x,person.z)

static func blocks(at: Vector3) -> bool:
	if _owner == 0:
		return false
	if not is_instance_id_valid(_owner):
		_owner = 0
		return false
	var end := _to+(_to-_from).normalized()*BEHIND
	return Vector2(at.x,at.z).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(at.x,at.z),_from,end)) < WIDE
