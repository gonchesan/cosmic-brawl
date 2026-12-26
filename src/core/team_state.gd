class_name TeamState
extends RefCounted

var id: int
var display_name: String
var color: Color
var is_player: bool
var profile: AIProfile
var life: int
var life_at_round_start: int
var units: Array[UnitState] = []
var last_opponent_id: int = -1
## Copia de la formación usada en el último combate; vacía si aún no peleó.
var last_formation: Array[UnitState] = []
var last_formation_round: int = 0
## 0 mientras sigue en juego.
var placement: int = 0
var wins: int = 0
var losses: int = 0
var card_log: Array[String] = []
## Id de cada carta aplicada, para medir el balance.
var card_keys: Array[String] = []
## Sorteos propios: las decisiones de un equipo no cambian las ofertas de otro.
var rng := RandomNumberGenerator.new()


func is_alive() -> bool:
	return life > 0


func unit_at(slot: Vector2i) -> UnitState:
	for unit in units:
		if unit.slot == slot:
			return unit
	return null


## Mueve una pieza; si la celda está ocupada, las intercambia.
func move_unit(unit: UnitState, slot: Vector2i) -> void:
	if slot.x < 0 or slot.x >= HexGrid.COLS or slot.y < 0 or slot.y >= HexGrid.HALF_ROWS:
		return
	var other := unit_at(slot)
	if other != null:
		other.slot = unit.slot
	unit.slot = slot


## Agrega una unidad en la primera celda libre de su zona natural.
func add_unit(unit: UnitState) -> void:
	var rows: Array = [2, 1, 0] if unit.species.is_ranged() else [0, 1, 2]
	for row: int in rows:
		for col: int in [2, 3, 1, 4, 0, 5]:
			if unit_at(Vector2i(col, row)) == null:
				unit.slot = Vector2i(col, row)
				units.append(unit)
				return


func snapshot() -> Array[UnitState]:
	var out: Array[UnitState] = []
	for unit in units:
		out.append(unit.clone())
	return out
