extends RefCounted
## The districts beyond the first three, in one list: title, scene, passport stops, the
## ground people can walk on (x0, z0, x1, z1), the map pin and the sound of the place.
## main.gd, ui/map.gd, ui/cover.gd, game/audio.gd, game/progress.gd, online/protocol.gd,
## profile.gd and world/residents.gd read it, so a new place is one entry and one scene.
const LIST := {
	"village": {"title":"Tannfell", "scene":"res://world/village.gd", "bounds":[-20,-19,20,18], "pin":Vector2(520,180), "tune":"village", "ambience":"winter", "ground":"snow",
		"wood":[Rect2(-3.7,-15.7,7.4,4),Rect2(11.2,-18,6.4,5)], "sounds":[["fire",-8.2,11.6,7.0,.9]],
		"line":"A village in the snow", "stops":{"Countdown Square":Vector3(-.4,0,-8.6), "Mirror Lake":Vector3(8.6,0,-3.0), "Warm Springs":Vector3(9.4,0,9.0), "Star Lookout":Vector3(14.2,0,-14.0)}},
	"fair": {"title":"Merrylight Quay", "scene":"res://world/fair.gd", "bounds":[-20,-19,20,18], "pin":Vector2(730,600), "tune":"fair", "ambience":"fair", "ground":"wood",
		"line":"A funfair over the water", "stops":{"Big Wheel":Vector3(-8.0,0,-9.2), "Carousel":Vector3(9.4,0,-2.0), "Catwalk":Vector3(-8.6,0,7.4), "Paper Moon":Vector3(1.6,0,-14.0)}},
	"park": {"title":"Alderwater Park", "scene":"res://world/park.gd", "bounds":[-20,-19,20,18], "pin":Vector2(800,190), "tune":"park", "ambience":"park", "ground":"grass", "wood":[Rect2(4,-7,2.4,6.8)], "stone":[Rect2(-5.2,0,7.2,7.0),Rect2(-14.8,-14.6,6.4,6.4),Rect2(-2.2,6,2.6,12)],
		"line":"A lake, roses and room to breathe", "stops":{"Rose Pavilion":Vector3(-10.8,0,-9.6), "Rowing Pier":Vector3(5.2,0,-2.6), "Training Yard":Vector3(-9.6,0,8.8), "Picnic Meadow":Vector3(8.0,0,10.0)}},
	"glasshouse": {"title":"Moonfern House", "scene":"res://world/glasshouse.gd", "bounds":[-19,-19,19,19], "pin":Vector2(1100,270), "tune":"glasshouse", "ambience":"glasshouse", "ground":"stone",
		"line":"A garden that glows at night", "stops":{"Moon Pool":Vector3(0,0,2.4), "Bell Flowers":Vector3(10.2,0,3.6), "Fern Grove":Vector3(-10.4,0,-7.0), "Lily Lounge":Vector3(-8.8,0,7.4)}}}


static func has(id: String) -> bool:
	return LIST.has(id)


static func stops(id: String) -> Dictionary:
	return LIST[id].stops


## Every passport stop of the newer places, in order.
static func badges() -> Array:
	var result := []
	for id: String in LIST:
		result.append_array(LIST[id].stops.keys())
	return result
