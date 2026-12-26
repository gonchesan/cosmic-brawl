class_name ArenaLayout
extends RefCounted
## Puertas y obstáculos de la arena. Cada distribución repite su dibujo alrededor del centro
## para que ninguna puerta tenga ventaja.

enum Kind { ROCK, CRYSTAL }

const COUNT := 3
const GATE_RADIUS := 15.6
## [tipo, cantidad, distancia al centro, radio, giro en octavos de vuelta].
const RINGS := [
	[[Kind.CRYSTAL, 8, 10.8, 1.0, 0.5], [Kind.ROCK, 4, 5.4, 1.4, 0.0]],
	[[Kind.ROCK, 8, 11.8, 1.3, 0.5], [Kind.CRYSTAL, 4, 6.4, 0.8, 0.5], [Kind.CRYSTAL, 4, 6.4, 0.8, 1.5]],
	[[Kind.ROCK, 4, 7.6, 1.9, 0.5], [Kind.CRYSTAL, 8, 12.6, 0.8, 0.5]],
]


class Obstacle:
	var at: Vector2
	var radius: float
	var kind: Kind


var obstacles: Array[Obstacle] = []


## Con un índice negativo la arena queda vacía.
static func create(index: int) -> ArenaLayout:
	var layout := ArenaLayout.new()
	if index < 0:
		return layout
	for ring: Array in RINGS[index % COUNT]:
		for i: int in ring[1]:
			var obstacle := Obstacle.new()
			obstacle.kind = ring[0]
			obstacle.at = Vector2.from_angle(TAU * i / ring[1] + ring[4] * TAU / 8.0) * ring[2]
			obstacle.radius = ring[3]
			layout.obstacles.append(obstacle)
	return layout


## Puerta `index` de `count`, repartidas parejas. La primera queda abajo.
static func gate(index: int, count: int) -> Vector2:
	return Vector2.from_angle(PI / 2.0 + TAU * index / count) * GATE_RADIUS


func blocks(point: Vector2, margin := 0.45) -> bool:
	for obstacle in obstacles:
		if point.distance_to(obstacle.at) < obstacle.radius + margin:
			return true
	return false


## Ningún obstáculo se cruza entre dos puntos. `margin` ensancha los obstáculos.
func is_clear(from: Vector2, to: Vector2, margin := -0.15) -> bool:
	for obstacle in obstacles:
		var reach := obstacle.radius + margin
		if Geometry2D.get_closest_point_to_segment(obstacle.at, from, to).distance_squared_to(obstacle.at) < reach * reach:
			return false
	return true
