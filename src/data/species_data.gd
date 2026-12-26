class_name SpeciesData
extends Resource

@export var id: StringName
@export var display_name: String
@export var reach: int = 1
@export var attack_name: String
## Lo aplica CombatSim. Vacío = sin rasgo.
@export var trait_id: StringName
@export var trait_text: String
## Fracción o cantidad, según el rasgo.
@export var trait_value: float = 0.0
@export var color: Color = Color.WHITE
@export var accent: Color = Color.BLACK


func is_ranged() -> bool:
	return reach > 2
