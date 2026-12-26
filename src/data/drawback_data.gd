class_name DrawbackData
extends Resource

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Usa Card.Rarity: 0 común, 1 rara, 2 épica.
@export var rarity: int = 0
## Magnitud principal: segundos, fracción o porcentaje, según la desventaja.
@export var value: float = 0.0
@export var radius: int = 0
@export var requires_ability: bool = false
## Costo estimado por la IA, en puntos de stat equivalentes.
@export var ai_cost: float = 5.0
