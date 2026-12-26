class_name AIProfile
extends Resource

@export var id: StringName
@export var display_name: String
## Peso por stat, en el orden de Stats: vida, ataque, defensa, velocidad, energía.
@export var stat_weights: PackedFloat32Array = [1.0, 1.0, 1.0, 1.0, 1.0]
## Peso por id de habilidad. Las que faltan valen 1.
@export var ability_weights: Dictionary = {}
@export var epic_bonus: float = 0.0
## Variación aleatoria del puntaje: 0.1 = más o menos 10%.
@export var noise: float = 0.1
## front, wall, corners o random.
@export var formation: StringName = &"wall"
