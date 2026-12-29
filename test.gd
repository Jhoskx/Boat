extends SceneTree
## godot --headless --path . -s test.gd

const GameState = preload("res://game_state.gd")

var failed := false


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FALLA: ", what)
		failed = true


func ready_state() -> GameState:
	var s := GameState.new()
	s.sand.fill(0.0)
	s.attached.fill(true)
	return s


func _init() -> void:
	# Quieto 10 minutos con todo comprado y listo: nada avanza.
	var s := ready_state()
	s.levels = [4, 9, 9, 9]
	for i in 600:
		s.tick(1.0)
	check(s.distance == 0.0 and s.money == 0.0 and s.parts == 0, "quieto 10 min no debe dar nada")

	s = ready_state()
	check(is_equal_approx(s.expected_cm(), 2.0), "primer tirón = 2 cm")
	s.time = GameState.TIDE_PERIOD / 2
	check(is_equal_approx(s.expected_cm(), 4.0), "con marea alta = 4 cm")
	var r := s.tug(1.0)
	check(is_equal_approx(r.cm, 4.0) and r.drops.size() == 2, "tirón perfecto suelta 2 contenedores")
	check(s.sand[0] == 1.0 and not s.attached[0], "tras el tirón hay que preparar otra vez")
	check(s.tug(1.0).cm == 0.0 and s.tugs == 1, "sin cables no hay tirón")
	s.attached.fill(true)
	check(s.tug(1.0).drops.is_empty(), "sin cavar no caen contenedores")

	s = ready_state()
	s.levels[GameState.WINCH_L] = 3
	r = s.tug(1.0)
	check(r.snapped == [0] and s.distance == 0.0 and s.attached[1], "mucha fuerza rompe el cable flojo")
	check(not s.buy(GameState.CABLE), "no se compra sin dinero")

	for seed in 5:
		_simulate(seed)
	quit(1 if failed else 0)


## Jugador simulado: prepara todo, espera marea alta, vende o guarda lo que necesita.
func _simulate(seed: int) -> void:
	var s := GameState.new()
	s.rng.seed = seed
	var marks := []
	while not s.won() and s.tugs < 200:
		var digs := ceili(1.0 / (0.2 * pow(1.4, s.levels[0]))) * GameState.MOUNDS
		s.tick(digs * 0.5 + 45.0)
		while s.tide() < 1.9:
			s.tick(1.0)
		s.sand.fill(0.0)
		s.attached.fill(true)
		for item: int in s.tug(s.safe_tension()).drops:
			if s.parts >= 4 or not s.keep(item):
				s.sell(item)
		for pass_ in 3:
			var order := [1, 2, 3]
			order.sort_custom(func(a: int, b: int) -> bool: return s.levels[a] < s.levels[b])
			s.buy(order[0])
		if s.levels[0] < 3 and s.tugs % 4 == 0:
			s.buy(0)
		if s.tugs % 5 == 0:
			marks.append("%d:%.0fcm" % [s.tugs, s.distance])
	print("semilla %d: %d tirones, %d min, niveles %s, $%.0f, %s" % [seed, s.tugs, s.time / 60, s.levels, s.money, marks])
	check(s.tugs >= 15 and s.tugs <= 35, "10 m deben costar entre 15 y 35 tirones")
