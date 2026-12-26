class_name CrateData
extends Resource
## Lo que trae una caja que cae en la arena.

@export var id: StringName
@export var display_name: String
## Para todo el equipo o solo para el capitán que la recoge.
@export var for_team: bool = true
@export var value: float = 0.0
@export var duration: float = 0.0
@export var color: Color = Color.WHITE
