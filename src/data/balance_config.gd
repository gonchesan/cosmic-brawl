class_name BalanceConfig
extends Resource
## Todos los números de balance. Se ajustan en data/balance.tres.

@export_group("Partida")
@export var team_count: int = 8
@export var team_life: int = 100
@export var loss_base: int = 5
@export var loss_per_round: int = 1
@export var loss_per_survivor: int = 2
@export var starting_minions: int = 2
@export var reinforcement_rounds: PackedInt32Array = [4, 8]
@export var reinforcement_points: PackedInt32Array = [64, 68]
@export var offer_size: int = 3
## Segundos para elegir carta y para acomodar las piezas.
@export var card_seconds: float = 25.0
@export var position_seconds: float = 20.0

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
@export var defense_divisor: float = 40.0
@export var speed_base: float = 0.5
@export var speed_per_point: float = 0.02
@export var energy_per_point: float = 0.01
@export var ranged_multiplier: float = 0.8

@export_group("Combate")
@export var cells_per_second: float = 2.0
@export var retarget_seconds: float = 2.0
@export var initial_cooldown_fraction: float = 0.5
@export var overtime_start: float = 30.0
@export var overtime_per_second: float = 0.10
@export var time_limit: float = 45.0

@export_group("Capitán controlado")
## Distancias en unidades del tablero: dos celdas vecinas están a 1,73.
@export var captain_speed: float = 3.8
## Fracción de la velocidad mientras dura un golpe.
@export var captain_swing_slow: float = 0.45
@export var captain_swing_seconds: float = 0.25
@export var captain_melee_range: float = 2.3
@export var captain_arc_degrees: float = 120.0
@export var captain_ranged_width: float = 0.75
## Daño a los enemigos del arco después del más cercano.
@export var captain_cleave: float = 0.6
## Un golpe al aire cuesta menos que uno acertado.
@export var captain_whiff_seconds: float = 0.4
@export var captain_aim_assist_degrees: float = 35.0
## Aviso de los ataques enemigos contra el capitán y margen para esquivarlos.
@export var captain_warning_seconds: float = 0.45
@export var captain_dodge_melee: float = 2.1
@export var captain_dodge_ranged: float = 0.65

@export_group("Cartas")
## Índice por rareza: común, rara, épica.
@export var boon_amounts: PackedInt32Array = [6, 10, 15]
@export var drawback_amounts: PackedInt32Array = [2, 3, 5]
@export var rarity_early: PackedFloat32Array = [0.70, 0.25, 0.05]
@export var rarity_mid: PackedFloat32Array = [0.50, 0.35, 0.15]
@export var rarity_late: PackedFloat32Array = [0.30, 0.40, 0.30]
@export var mid_from_round: int = 4
@export var late_from_round: int = 8
@export var ability_chance: float = 0.40
@export var special_drawback_chance: float = 0.35
@export var guaranteed_ability_round: int = 2
@export var ability_slots: int = 2


func rarity_weights(round_number: int) -> PackedFloat32Array:
	if round_number >= late_from_round:
		return rarity_late
	if round_number >= mid_from_round:
		return rarity_mid
	return rarity_early


func loss_damage(round_number: int, survivors: int) -> int:
	return loss_base + loss_per_round * round_number + loss_per_survivor * survivors
