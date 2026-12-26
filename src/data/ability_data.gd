class_name AbilityData
extends Resource

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Usa Card.Rarity: 0 común, 1 rara, 2 épica.
@export var rarity: int = 1
## Segundos entre usos, antes de aplicar Energía.
@export var cooldown: float = 10.0
## Multiplicador de ataque o fracción de vida, según la habilidad.
@export var power: float = 1.0
@export var duration: float = 0.0
## Distancia máxima al objetivo, en celdas. 0 = sin objetivo a distancia.
@export var reach: int = 0
## Radio de efecto en celdas.
@export var radius: int = 0
@export var max_targets: int = 1
## No sirve a distancia: ni se ofrece ni le toca a un capitán de ese alcance.
@export var melee_only: bool = false
@export var icon: String = "?"
@export var color: Color = Color.WHITE
