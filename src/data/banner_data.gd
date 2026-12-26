class_name BannerData
extends Resource
## Estandarte del capitán: ayuda a los suyos dentro de su círculo.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## Fracción que suma o quita, según el estandarte.
@export var value: float = 0.0
@export var color: Color = Color.WHITE
