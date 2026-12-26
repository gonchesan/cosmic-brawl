class_name HexGrid
## Celdas de la arena redonda: hexágonos con filas desplazadas. Una celda es un entero:
## fila * COLS + columna. Las que quedan fuera del círculo no se usan.

const COLS := 23
const ROWS := 27
const CELL_COUNT := COLS * ROWS
## Radio de la arena, hasta el muro.
const RADIUS := 19.0

static var _axials: Array[Vector2i] = _build_axials()
static var _centers: PackedVector2Array = _build_centers()
static var _neighbors: Array[PackedInt32Array] = _build_neighbors()


## Centro de una celda en el plano de la arena, con hexágonos de radio 1.
static func center(cell: int) -> Vector2:
	return _centers[cell]


static func is_inside(cell: int) -> bool:
	return _centers[cell].length() <= RADIUS - 0.8


static func distance(a: int, b: int) -> int:
	var d := _axials[a] - _axials[b]
	@warning_ignore("integer_division")
	return (absi(d.x) + absi(d.y) + absi(d.x + d.y)) / 2


## Vecinas dentro de la arena.
static func neighbors(cell: int) -> PackedInt32Array:
	return _neighbors[cell]


## Celda de la arena más cercana a un punto. Con `occupied`, solo entre las que tienen 0.
static func nearest(point: Vector2, occupied := PackedByteArray()) -> int:
	var best := -1
	var best_distance := INF
	for cell in CELL_COUNT:
		if is_inside(cell) and (occupied.is_empty() or occupied[cell] == 0):
			var away := _centers[cell].distance_squared_to(point)
			if away < best_distance:
				best = cell
				best_distance = away
	return best


## Como nearest(), sin mirar si está ocupada y sin recorrer toda la arena.
static func cell_at(point: Vector2) -> int:
	var row := clampi(roundi(point.y / 1.5 + (ROWS - 1) / 2.0), 0, ROWS - 1)
	var col := clampi(roundi(point.x / sqrt(3.0) - 0.5 * (row & 1) + COLS / 2.0 - 0.25), 0, COLS - 1)
	var cell := row * COLS + col
	if not is_inside(cell):
		return nearest(point)
	var best := cell
	for next in _neighbors[cell]:
		if _centers[next].distance_squared_to(point) < _centers[best].distance_squared_to(point):
			best = next
	return best


static func _build_axials() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in CELL_COUNT:
		@warning_ignore("integer_division")
		var row := cell / COLS
		@warning_ignore("integer_division")
		out.append(Vector2i(cell % COLS - (row - (row & 1)) / 2, row))
	return out


static func _build_centers() -> PackedVector2Array:
	var out := PackedVector2Array()
	for cell in CELL_COUNT:
		@warning_ignore("integer_division")
		var row := cell / COLS
		out.append(Vector2(sqrt(3.0) * (cell % COLS + 0.5 * (row & 1) - COLS / 2.0 + 0.25), 1.5 * (row - (ROWS - 1) / 2.0)))
	return out


static func _build_neighbors() -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for cell in CELL_COUNT:
		var list := PackedInt32Array()
		@warning_ignore("integer_division")
		var row := cell / COLS
		for other_row in range(maxi(row - 1, 0), mini(row + 2, ROWS)):
			for other in range(other_row * COLS, (other_row + 1) * COLS):
				if is_inside(other) and distance(cell, other) == 1:
					list.append(other)
		out.append(list)
	return out
