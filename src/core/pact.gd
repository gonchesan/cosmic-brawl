class_name Pact
extends RefCounted
## Una mejora y la desventaja leve que trae. Las dos van a la misma unidad.

var boon: Card
var drawback: Card


static func make(up: Card, down: Card) -> Pact:
	var pact := Pact.new()
	pact.boon = up
	pact.drawback = down
	return pact


## La de la mejora. La desventaja puede ser menor si la unidad no podía pagar una igual.
func rarity() -> Card.Rarity:
	return boon.rarity


func apply(unit: UnitState, replace_index := 0) -> void:
	boon.apply(unit, replace_index)
	drawback.apply(unit)


func title() -> String:
	return "%s, %s" % [boon.title(), drawback.title()]
