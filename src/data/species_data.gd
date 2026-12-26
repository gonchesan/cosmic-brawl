class_name SpeciesData
extends Resource

@export var id: StringName
@export var display_name: String
@export var reach: int = 1
@export var attack_name: String
@export var color: Color = Color.WHITE
@export var accent: Color = Color.BLACK


func is_ranged() -> bool:
	return reach > 1
