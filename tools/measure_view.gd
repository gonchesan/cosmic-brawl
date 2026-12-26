extends SceneTree
## godot --path . --disable-vsync -s res://tools/measure_view.gd -- [x1|x2] [reducido]
## Reproduce una ronda de 8 equipos de 5 llenos de habilidades: mide cuadros por segundo y comprueba
## que la vista termina con la misma vida que calculó el simulador.

var _board := BoardView.new()
var _combat := CombatView.new()
var _sim := CombatSim.new()
var _result: CombatSim.Result
var _frames: Array[float] = []
var _last := 0
var _started := false
var _wait := 0


func _initialize() -> void:
	Settings.persistent = false
	root.theme = UITheme.build()
	root.add_child(Nav.new())
	Settings.reduced_motion = OS.get_cmdline_user_args().has("reducido")
	root.add_child(_board)
	root.add_child(_combat)
	_combat.set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait == 20:
		_start()
	if not _started:
		return false
	var now := Time.get_ticks_usec()
	if _last > 0:
		_frames.append((now - _last) / 1000.0)
	_last = now
	return false


func _start() -> void:
	var teams: Array[TeamState] = []
	for i in 8:
		teams.append(_team(i + 1, Color.from_hsv(i / 8.0, 0.7, 0.95)))
	_sim.record = true
	_sim.setup(teams.map(func(t: TeamState) -> Array: return t.units), 7, range(8).map(func(_i: int) -> int: return 60), [], 0)
	_result = _sim.result()
	_combat.autopilot = true
	_board.show_fight(_sim, teams.map(func(t: TeamState) -> Color: return t.color))
	_combat.speed = 2.0 if OS.get_cmdline_user_args().has("x2") else 1.0
	_combat.finished.connect(_report)
	_combat.play(_board, _sim, teams)
	_started = true


func _team(team_seed: int, color: Color) -> TeamState:
	var rng := RandomNumberGenerator.new()
	rng.seed = team_seed
	var team := TeamState.new()
	team.color = color
	for i in 5:
		var unit := UnitGenerator.generate(rng, 80, i, i == 0)
		unit.abilities = [GameData.ABILITY_IDS[(i * 2 + team_seed) % 8], GameData.ABILITY_IDS[(i * 2 + 3) % 8]] as Array[StringName]
		if i == 2:
			unit.drawbacks = [&"parasites", &"scent"] as Array[StringName]
		team.add_unit(unit)
	return team


func _report() -> void:
	var mismatches := 0
	for i in _result.fighters.size():
		var expected := _result.fighters[i].hp
		# Los parásitos solo informan una vez por segundo.
		var margin := _result.fighters[i].bleed * CombatSim.TICKS_PER_SECOND + 0.1
		if absf(_board.views[i].hp - expected) > margin or _board.views[i].alive != (expected > 0.0):
			mismatches += 1
	_frames.sort()
	var total := 0.0
	for ms in _frames:
		total += ms
	print("Combate de %.1f s, ganador %d, diferencias con el simulador: %d" % [_result.seconds(), _result.winner, mismatches])
	print("Media %.0f cuadros/s; el 1%% más lento, %.0f cuadros/s; peor cuadro %.1f ms" % [
		1000.0 * _frames.size() / total, 1000.0 / _frames[_frames.size() * 99 / 100], _frames[-1]])
	quit(1 if mismatches > 0 else 0)
