class_name TeamState
extends RefCounted

var id: int
var display_name: String
var color: Color
var is_player: bool
var profile: AIProfile
## Líquido de clonación: revivir y perder una ronda lo gastan, y matar se lo quita a un rival.
## Quien termina una ronda en 0 queda eliminado.
var life: int
var life_at_round_start: int
var units: Array[UnitState] = []
## Favor del Emperador, de 0 a 100. Se conserva entre rondas.
var favor: float = 0.0
## Unidades que subieron de nivel en el último combate y todavía no eligieron carta.
var level_ups: Array[UnitState] = []
var fluid_spent: int = 0
var fluid_stolen: int = 0
## Puesto en la última ronda que jugó y líquido que perdió por él.
var round_place: int = 0
var round_loss: int = 0
## 0 mientras sigue en juego.
var placement: int = 0
## Rondas ganadas y jugadas.
var wins: int = 0
var rounds_played: int = 0
var card_log: Array[String] = []
## Id de cada carta aplicada, para medir el balance.
var card_keys: Array[String] = []
## Sorteos propios: las decisiones de un equipo no cambian las ofertas de otro.
var rng := RandomNumberGenerator.new()


func is_alive() -> bool:
	return life > 0


func add_unit(unit: UnitState) -> void:
	units.append(unit)
