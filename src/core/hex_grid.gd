class_name HexGrid
## Tablero de 6x6 hexágonos con filas desplazadas. Una celda es un entero: fila * COLS + columna.
## Las formaciones usan (columna, profundidad), con profundidad 0 en la fila del frente.

const COLS := 6
const ROWS := 6
const HALF_ROWS := 3
const CELL_COUNT := COLS * ROWS

static var _distances: PackedInt32Array = _build_distances()
static var _neighbors: Array[PackedInt32Array] = _build_neighbors()


static func axial(cell: int) -> Vector2i:
	@warning_ignore("integer_division")
	var row := cell / COLS
	var col := cell % COLS
	@warning_ignore("integer_division")
	return Vector2i(col - (row - (row & 1)) / 2, row)


## Centro de una celda en el plano del tablero, con hexágonos de radio 1.
static func center(cell: int) -> Vector2:
	@warning_ignore("integer_division")
	var row := cell / COLS
	return Vector2(sqrt(3.0) * (cell % COLS + 0.5 * (row & 1) - 2.75), 1.5 * (row - 2.5))


static func distance(a: int, b: int) -> int:
	return _distances[a * CELL_COUNT + b]


static func neighbors(cell: int) -> PackedInt32Array:
	return _neighbors[cell]


## El lado 1 es el lado 0 girado 180 grados, así ninguno tiene ventaja de tablero.
static func formation_to_cell(slot: Vector2i, side: int) -> int:
	var cell := (HALF_ROWS + slot.y) * COLS + slot.x
	return cell if side == 0 else CELL_COUNT - 1 - cell


static func cell_to_formation(cell: int, side: int) -> Vector2i:
	var own := cell if side == 0 else CELL_COUNT - 1 - cell
	@warning_ignore("integer_division")
	return Vector2i(own % COLS, own / COLS - HALF_ROWS)


## Primer paso del camino más corto hasta quedar a `reach` del objetivo; -1 si no hay camino.
static func next_step(from: int, target: int, reach: int, occupied: PackedByteArray) -> int:
	var first := PackedInt32Array()
	first.resize(CELL_COUNT)
	first.fill(-1)
	first[from] = from
	var queue := PackedInt32Array([from])
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		if cell != from and distance(cell, target) <= reach:
			return first[cell]
		# Primero los vecinos que acercan al objetivo, para avanzar en línea natural.
		for closer: bool in [true, false]:
			for next in _neighbors[cell]:
				if (distance(next, target) < distance(cell, target)) != closer:
					continue
				if first[next] != -1 or occupied[next] != 0:
					continue
				first[next] = next if cell == from else first[cell]
				queue.append(next)
	return -1


static func _build_distances() -> PackedInt32Array:
	var out := PackedInt32Array()
	for a in CELL_COUNT:
		for b in CELL_COUNT:
			var d := axial(a) - axial(b)
			@warning_ignore("integer_division")
			out.append((absi(d.x) + absi(d.y) + absi(d.x + d.y)) / 2)
	return out


static func _build_neighbors() -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for a in CELL_COUNT:
		var list := PackedInt32Array()
		for b in CELL_COUNT:
			if _distances[a * CELL_COUNT + b] == 1:
				list.append(b)
		out.append(list)
	return out
