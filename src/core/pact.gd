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


## La de la mejora. La desventaja puede ser menor si nadie podía pagar una igual.
func rarity() -> Card.Rarity:
	return boon.rarity


## Texto vacío si la unidad puede recibir las dos partes; si no, el motivo.
func block_reason(unit: UnitState) -> String:
	var reason := boon.block_reason(unit)
	if not reason.is_empty() or boon.kind != Card.Kind.ABILITY:
		return reason if not reason.is_empty() else drawback.block_reason(unit)
	# La habilidad que se gana también cuenta para las desventajas que exigen una.
	var after := unit.clone()
	boon.apply(after)
	return drawback.block_reason(after)


func can_apply(unit: UnitState) -> bool:
	return block_reason(unit).is_empty()


func apply(unit: UnitState, replace_index := 0) -> void:
	boon.apply(unit, replace_index)
	drawback.apply(unit)


func title() -> String:
	return "%s, %s" % [boon.title(), drawback.title()]
