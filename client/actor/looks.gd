extends RefCounted
## Complete looks: whole people (person.gd FACES with "whole") the player can be, with
## their price and level. The ids are those of the faces.
const ITEMS := {
	"w_bella":{"title":"Bella","model":"female","price":0},
	"w_dante":{"title":"Dante","model":"male","price":0},
	"w_amara":{"title":"Amara","model":"female","price":0},
	"w_malik":{"title":"Malik","model":"male","price":0},
	"w_yuna":{"title":"Yuna","model":"female","price":150},
	"w_kai":{"title":"Kai","model":"male","price":150},
	"w_nadia":{"title":"Nadia","model":"female","price":190,"level":2},
	"w_rio":{"title":"Rio","model":"male","price":190,"level":2},
	"w_scarlet":{"title":"Scarlet","model":"female","price":320,"level":3},
	"w_leon":{"title":"Leon","model":"male","price":320,"level":3},
	"w_selene":{"title":"Selene","model":"female","price":480,"level":5},
	"w_finn":{"title":"Finn","model":"male","price":480,"level":5}}
## Whole people start like this; everything but the height is fixed.
static func person(id: String) -> Dictionary:
	var made: Dictionary = preload("res://actor/person.gd").DEFAULT[ITEMS[id].model].duplicate(true)
	made.face = id
	return made
