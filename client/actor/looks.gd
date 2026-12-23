extends RefCounted
## Complete looks: whole people (person.gd FACES with "whole") the player can be, with
## their price and level. The ids are those of the faces.
const ITEMS := {
	"w_bella":{"title":"Bella","model":"female","price":0},
	"w_dante":{"title":"Dante","model":"male","price":0},
	"w_amara":{"title":"Amara","model":"female","price":0},
	"w_malik":{"title":"Malik","model":"male","price":0}}
## Whole people start like this; everything but the height is fixed.
static func person(id: String) -> Dictionary:
	var made: Dictionary = preload("res://actor/person.gd").DEFAULT[ITEMS[id].model].duplicate(true)
	made.face = id
	return made
