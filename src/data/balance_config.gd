class_name BalanceConfig
extends Resource
## Todos los números de balance. Se ajustan en data/balance.tres.

@export_group("Partida")
@export var team_count: int = 8
@export var team_life: int = 100
@export var loss_base: int = 3
@export var loss_per_round: int = 2
## Por cada puesto por debajo del segundo.
@export var loss_per_place: int = 1
@export var starting_minions: int = 2
@export var reinforcement_rounds: PackedInt32Array = [2, 4]
@export var reinforcement_points: PackedInt32Array = [64, 68]
@export var offer_size: int = 3
## Segundos para decidir en cada fase.
@export var card_seconds: float = 25.0

@export_group("Generación")
@export var minion_points: int = 60
@export var captain_points: int = 75
@export var stat_base: int = 5
@export var stat_initial_max: int = 25
@export var stat_min: int = 1
@export var stat_max: int = 40
@export var favorite_count: int = 2
@export var favorite_weight: float = 3.0

@export_group("Fórmulas")
@export var hp_base: float = 200.0
@export var hp_per_point: float = 20.0
@export var attack_base: float = 10.0
@export var attack_per_point: float = 2.0
## Reducción de daño = puntos / (puntos + divisor).
@export var defense_divisor: float = 30.0
@export var speed_base: float = 0.5
@export var speed_per_point: float = 0.02
## Parte del cooldown que quita cada punto de Energía.
@export var energy_per_point: float = 0.015
@export var ranged_multiplier: float = 0.8

@export_group("Combate")
@export var cells_per_second: float = 2.0
@export var retarget_seconds: float = 2.0
@export var initial_cooldown_fraction: float = 0.5
@export var overtime_start: float = 60.0
@export var overtime_per_second: float = 0.10
@export var time_limit: float = 120.0

@export_group("Capitán")
## Distancias en unidades del tablero: dos celdas vecinas están a 1,73.
@export var captain_speed: float = 3.6
@export var captain_arc_degrees: float = 120.0
## Daño a los enemigos del arco después del más cercano.
@export var captain_cleave: float = 0.5
## Aviso de los ataques enemigos contra un capitán y margen para esquivarlos.
@export var captain_warning_seconds: float = 0.45
@export var captain_dodge_melee: float = 2.1
@export var captain_dodge_ranged: float = 0.65
@export var banner_radius: float = 3.2

@export_group("Escuadra")
## Distancias en celdas: desde dónde pelean los esbirros y cuánto se alejan del capitán.
@export var squad_engage: int = 5
@export var squad_leash: int = 7
@export var squad_spacing: float = 2.2
## Duración de un paso al seguir al capitán, comparada con la normal.
@export var squad_hurry: float = 0.8

@export_group("Cajas")
@export var crate_first: float = 8.0
@export var crate_every: float = 12.0
@export var crate_warning: float = 3.0
@export var crate_lifetime: float = 10.0
@export var crate_pickup: float = 1.35
## Distancia máxima al centro.
@export var crate_radius: float = 13.0

@export_group("Órdenes")
@export var order_cooldown: float = 12.0
@export var regroup_seconds: float = 4.0
@export var advance_seconds: float = 4.0
@export var defend_seconds: float = 6.0

@export_group("Clonación")
## El líquido es la vida y el puntaje del equipo. Matar se lo quita al rival.
@export var steal_minion: int = 2
@export var steal_captain: int = 5
@export var clone_seconds: float = 4.0
@export var clone_captain_seconds: float = 6.0
@export var clone_cost: int = 1
@export var clone_captain_cost: int = 3
## Cada clon repetido en el mismo combate cuesta esto de más.
@export var clone_repeat_cost: int = 1
@export var clone_cap: int = 6
@export var clone_life: float = 0.5

@export_group("Favor del Emperador")
@export var favor_full: float = 100.0
@export var favor_kill: float = 12.0
@export var favor_streak: float = 6.0
@export var favor_streak_seconds: float = 3.0
@export var favor_dodge: float = 3.0
@export var favor_crate: float = 8.0
@export var favor_idle_seconds: float = 10.0
@export var favor_idle_loss: float = 2.0
## Cuánto mejor es la caja que envía el Emperador.
@export var favor_crate_bonus: float = 1.5

@export_group("Experiencia")
@export var xp_fight: float = 30.0
## Se reparte según el daño y la curación de cada unidad; el doble del promedio es el tope.
@export var xp_share: float = 20.0
@export var xp_kill: float = 5.0
@export var xp_kill_max: float = 15.0
@export var xp_first_level: float = 110.0
@export var xp_per_level: float = 25.0

@export_group("Cartas")
## Índice por rareza: común, rara, épica.
@export var boon_amounts: PackedInt32Array = [6, 10, 15]
@export var drawback_amounts: PackedInt32Array = [2, 3, 5]
@export var rarity_early: PackedFloat32Array = [0.70, 0.25, 0.05]
@export var rarity_mid: PackedFloat32Array = [0.50, 0.35, 0.15]
@export var rarity_late: PackedFloat32Array = [0.30, 0.40, 0.30]
@export var mid_from_round: int = 3
@export var late_from_round: int = 6
@export var ability_chance: float = 0.40
@export var special_drawback_chance: float = 0.20
@export var ability_slots: int = 2


func rarity_weights(round_number: int) -> PackedFloat32Array:
	if round_number >= late_from_round:
		return rarity_late
	if round_number >= mid_from_round:
		return rarity_mid
	return rarity_early


## Experiencia para pasar de `level` al siguiente.
func xp_needed(level: int) -> float:
	return xp_first_level + xp_per_level * (level - 1)


## Líquido que pierde un equipo por no ganar la ronda. `place` empieza en 1.
func round_loss(round_number: int, place: int) -> int:
	if place <= 1:
		return 0
	return loss_base + loss_per_round * round_number + loss_per_place * (place - 2)
