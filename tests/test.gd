extends SceneTree
## godot --headless --path . -s tests/test.gd

const GameState = preload("res://model/game_state.gd")
const SaveFile = preload("res://model/save_file.gd")

var failed := false


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FALLA: ", what)
		failed = true


func _init() -> void:
	_test_idle()
	_test_digging()
	_test_items()
	_test_save()
	_test_weather()
	for seed_ in 6:
		_simulate(seed_)
	quit(1 if failed else 0)


## Quieto 10 minutos con todo comprado y la duna a medio cavar: nada avanza.
func _test_idle() -> void:
	var s := GameState.new()
	s.levels = {shovel = 7, barrow = 7, wheel = 4, tarp = 4}
	s.digs = 100 # con los eventos ya permitidos
	s.dig(Vector3(1, 0, 5))
	var before := s.to_dict()
	var kg := s.field.total_kg()
	for i in 600:
		check(s.tick(1.0) == "", "quieto no empieza ningún evento")
	check(s.removed == before.removed and s.money == 0.0 and s.parts == 0 and s.load_kg == before.load_kg, "quieto 10 min no debe dar nada")
	check(absf(s.field.total_kg() - kg) < 0.1, "desmoronarse no crea ni quita arena")
	check(not s.field.awake, "la arena acaba quieta")


func _test_digging() -> void:
	var s := GameState.new()
	check(absf(s.field.total_kg() - GameState.DUNE_KG) < 0.1, "la duna pesa lo previsto")
	s.tick(0.1)
	check(not s.field.awake, "la duna intacta es estable")
	for crate in s.loose:
		for corner: Vector3 in [Vector3(-0.7, 0, -0.45), Vector3(0.7, 0, -0.45), Vector3(-0.7, 0, 0.45), Vector3(0.7, 0, 0.45)]:
			check(s.field.surface(crate.pos + corner) > crate.pos.y + 0.45, "contenedor enterrado en %s" % crate.pos)
	var point := Vector3(2, 0, 5)
	var height := s.field.surface(point)
	check(absf(s.dig(point) - 4.0) < 0.01 and s.field.surface(point) < height, "la primera palada saca 4 kg y hunde la arena")
	for i in 9:
		s.dig(point + Vector3(0, 0, -0.25 * i))
	check(is_equal_approx(s.stat("shovel") * GameState.PRICE, 0.25), "la primera palada vale 25 centavos")
	check(s.barrow_full() and absf(s.removed - 40.0) < 0.05 and s.dig(point) == 0.0, "con la carretilla llena no se cava")
	check(absf(s.sell_sand() - 2.5) < 0.01 and s.load_kg == 0.0, "40 kg se venden por $ 2,50")
	check(s.dig(Vector3(-5, 0, -5)) == 0.0, "la carretilla debe estar cerca")
	check(absf(s.field.total_kg() + s.removed - GameState.DUNE_KG) < 0.2, "lo quitado y lo que queda suman la duna")


func _test_items() -> void:
	var s := GameState.new()
	check(s.loose.size() == GameState.ITEMS.size(), "hay un contenedor por objeto")
	s.held_item = "sofa"
	check(not s.dismantle() and s.held_item == "sofa", "un sofá no da piezas")
	s.sell_item()
	check(s.money == 9.0 and s.held_item == "", "el sofá se vende")
	s.held_item = "engine"
	check(s.dismantle() and s.parts == 3, "el motor da piezas")
	check(s.buy("wheel") and s.parts == 2 and not s.buy("barrow"), "se compra solo si alcanza")


func _test_save() -> void:
	SaveFile.path = "user://prueba_reglas_%d.save" % OS.get_process_id()
	SaveFile.erase()
	check(SaveFile.load_into(GameState.new()) == SaveFile.Result.MISSING, "sin archivo no hay partida")

	var s := GameState.new()
	s.dig(Vector3(2, 0, 5))
	s.hit_crate(s.loose[0])
	s.pick_up(s.loose[1])
	s.levels.barrow = 3
	s.money = 12.5
	s.barrow_pos = Vector3(1, 0, 12)
	check(SaveFile.save(s) and SaveFile.save(s), "se guarda, también encima de otra partida")
	var copy := GameState.new()
	check(SaveFile.load_into(copy) == SaveFile.Result.OK and copy.to_dict() == s.to_dict(), "la partida cargada es igual a la guardada")

	for change: Dictionary in [{version = 99}, {money = "mucho"}, {held_item = "nada"}, {sand = PackedFloat32Array()}, {loose = [{item = "sofa"}]}]:
		var data := s.to_dict()
		data.merge(change, true)
		var fresh := GameState.new()
		check(not fresh.from_dict(data) and fresh.money == 0.0, "se rechazan datos no válidos: %s" % change)

	# Partidas de las versiones 2 y 3: rejilla de 35 × 35
	for version in [2, 3]:
		var old := s.to_dict().duplicate(true)
		old.version = version
		old.weather = {kind = "clear", left = 0.0, kg = 0.0, drifts = []}
		old.sand = PackedFloat32Array()
		for z in 35:
			for x in 35:
				old.sand.append(s.sand[z * 2 * s.field.SIZE + x * 2])
		if version == 2:
			old.levels.erase("tarp")
			for key in ["weather", "tarp_pos", "tarp_on"]:
				old.erase(key)
		copy = GameState.new()
		check(copy.from_dict(old) and copy.removed == s.removed and copy.levels.barrow == 3, "se convierte una partida de la versión %d" % version)
		check(absf(copy.field.total_kg() + copy.removed - GameState.DUNE_KG) < 0.5, "la arena convertida pesa lo mismo")

	_write(func(file: FileAccess) -> void: file.store_var({version = 1, distance = 15.6}))
	check(SaveFile.load_into(GameState.new()) == SaveFile.Result.OUTDATED, "se reconoce una partida de la versión anterior")
	_write(func(file: FileAccess) -> void: file.store_string("roto"))
	check(SaveFile.load_into(GameState.new()) == SaveFile.Result.DAMAGED, "se detecta un archivo dañado")
	for suffix in [".anterior", ".danada"]:
		check(FileAccess.file_exists(SaveFile.path + suffix), "la partida que no sirve se aparta")
		DirAccess.remove_absolute(SaveFile.path + suffix)
	check(not FileAccess.file_exists(SaveFile.path), "y deja libre el sitio")


func _write(fill: Callable) -> void:
	var file := FileAccess.open(SaveFile.path, FileAccess.WRITE)
	fill.call(file)
	file.close()


func _test_weather() -> void:
	# Descanso entre eventos, pero sin patrón. Y nublarse no anuncia lluvia.
	seed(7)
	var s := GameState.new()
	s.digs = 100
	var waits: Array[float] = []
	var kinds := {rain = 0, warning = 0}
	var waited := 0.0
	var overcast := 0
	var overcast_rained := 0
	var covered := false
	var minutes := 0.0
	while waits.size() < 400:
		s.touch()
		s._tick_sky(0.25)
		var event := s._tick_weather(0.25)
		waited += 0.25
		minutes += 0.25 / 60.0
		if s.weather.clouds > GameState.RAIN_CLOUDS and not covered:
			overcast += 1
		covered = s.weather.clouds > GameState.RAIN_CLOUDS
		if event == "rain":
			overcast_rained += 1
		if event in ["rain", "warning"]:
			waits.append(waited)
			kinds[event] += 1
		if s.weather.kind != "clear":
			waited = 0.0
	waits.remove_at(0) # antes del primero no hay descanso
	waits.sort()
	print("Espera entre eventos: mínimo %.0f s, mediana %.0f s, máximo %.0f s; %.1f eventos cada 10 min; %s" % [waits[0], waits[200], waits[-1], 400 / minutes * 10, kinds])
	print("De %d veces que se nubló, llovió en %d" % [overcast, overcast_rained])
	check(waits[0] >= GameState.COOLDOWN.x - 1.0, "hay descanso entre eventos")
	check(waits[360] - waits[40] > 100.0, "las esperas no siguen un patrón")
	check(kinds.rain > 80 and kinds.warning > 80, "salen los dos eventos")
	check(overcast_rained > overcast * 0.1 and overcast_rained < overcast * 0.6, "nublarse no anuncia lluvia")

	# Día y noche
	s = GameState.new()
	check(s.sunlight() > 0.3, "se empieza de día")
	s.weather.clouds = 0.0
	s.time = (0.5 - GameState.START_HOUR) * GameState.DAY_SECONDS
	var noon := s.sunlight()
	s.weather.clouds = 1.0
	check(is_equal_approx(noon, 1.0) and s.sunlight() < 0.3, "las nubes tapan el sol")
	s.time += GameState.DAY_SECONDS / 2
	check(s.sunlight() == 0.0, "de noche no hay sol")

	# Avalancha: un corte se viene abajo hasta el ángulo de la arena seca
	s = GameState.new()
	for i in 6:
		s.field.dig(Vector3(2, 0, 5), 20.0)
	check(_steepest(s) > 1.5, "recién cavado queda empinado")
	for i in 600:
		s.field.settle()
	check(_steepest(s) < s.field.DRY_HOLD + 0.03 and not s.field.awake, "la arena seca cae hasta su ángulo y se queda quieta")

	# Lluvia
	s = GameState.new()
	s._start_weather("rain")
	s.weather.left = 60.0
	check(is_equal_approx(s.shovel_kg(), 4.0), "al empezar a llover la arena aún está seca")
	for i in 150:
		s.tick(0.1)
	check(absf(s.dig(Vector3(2, 0, 5)) - 2.4) < 0.01, "empapada, se saca un 40 % menos")
	for i in 14:
		s.field.dig(Vector3(2, 0, 5), 4.0)
		s.tick(0.1)
	for i in 60:
		s.field.settle()
	check(_steepest(s) > 1.5, "mojada, aguanta paredes empinadas")
	s.weather.left = 0.0
	check(s.tick(0.01) == "rain_over", "deja de llover")
	for i in 1200:
		s.tick(0.1)
	check(s.weather.wet == 0.0 and _steepest(s) < s.field.DRY_HOLD + 0.03, "al secarse, se desmorona")

	# Tormenta, sin lona y con ella
	var lost := []
	for with_tarp in [false, true]:
		s = GameState.new()
		s.levels.shovel = 7
		for i in 20:
			s.load_kg = 0.0
			s.dig(Vector3(1 + i % 3 * 0.5, 0, 4))
			s.tick(0.02)
		if with_tarp:
			check(not s.toggle_tarp(Vector3(1.5, 0, 4)), "sin comprarla no hay lona")
			s.levels.tarp = 4
			s.toggle_tarp(Vector3(1.5, 0, 4))
			check(s.tarp_on and s.dig(Vector3(1.5, 0, 4)) == 0.0, "la lona tapa y no deja cavar")
		var removed := s.removed
		s.money = 7.0
		s._start_weather("storm")
		while s.weather.kind == "storm":
			s.tick(0.1)
		lost.append(removed - s.removed)
		check(absf(s.field.total_kg() + s.removed - GameState.DUNE_KG) < 0.5, "la tormenta devuelve justo lo que descuenta")
		check(s.money == 7.0, "la tormenta no quita dinero")
		check(lost[-1] <= removed * GameState.STORM_SHARE.y + 0.1, "la tormenta no pasa de su límite")
	s = GameState.new()
	s.removed = 1900.0
	var sizes: Array[float] = []
	for i in 200:
		s._start_weather("storm")
		sizes.append(s.weather.kg)
		check(s.weather.left >= 30.0 and s.weather.left <= 70.0, "la tormenta dura entre 30 y 70 segundos")
	print("Con 1.900 kg quitados, una tormenta trae entre %.0f y %.0f kg" % [sizes.min(), sizes.max()])
	check(sizes.max() > 200.0, "una tormenta puede traer más de 60 kg")
	print("Una tormenta devuelve %.1f kg sin lona y %.1f con ella" % lost)
	check(lost[0] > 5.0 and lost[1] < lost[0] * 0.5, "la lona protege")


## Jugador simulado: cava lo más alto cerca de la carretilla, vende al llenarla y compra lo más barato.
func _simulate(seed_: int) -> void:
	seed(seed_)
	var s := GameState.new()
	var seconds := 0.0
	var first_buy := 0
	var events := 0
	while not s.stage_done() and s.digs < 1000:
		s.barrow_pos = _highest(s, false)
		while not s.barrow_full() and s.dig(_highest(s, true)) > 0.5:
			seconds += 0.6
			for i in 3:
				events += _pass(s, 0.2)
		var trip := 6.0 + 24.0 / s.stat("wheel")
		seconds += trip
		for i in int(trip):
			events += _pass(s, 1.0)
		s.sell_sand()
		for crate in s.loose.duplicate():
			if s.field.surface(crate.pos) < crate.pos.y + 0.45:
				s.pick_up(crate)
				seconds += 12.0
				if not s.dismantle():
					s.sell_item()
		var ids := s.levels.keys()
		ids.sort_custom(func(a: String, b: String) -> bool: return s.cost(a) < s.cost(b))
		for id: String in ids:
			if s.buy(id) and first_buy == 0:
				first_buy = s.trips
	print("Etapa 1: %d eventos, %d paladas, %d viajes, %.0f min, 1.ª mejora en el viaje %d, niveles %s, $%.0f" % [events, s.digs, s.trips, seconds / 60, first_buy, s.levels.values(), s.money])
	check(s.digs >= 150 and s.digs <= 350, "la etapa 1 debe costar entre 150 y 350 paladas")
	check(first_buy <= 2, "la primera mejora llega como mucho en el segundo viaje")


## Mayor pendiente entre columnas vecinas con arena, fuera del puente.
func _steepest(s: GameState) -> float:
	var f := s.field
	var worst := 0.0
	for i in f.heights.size() - f.SIZE:
		for j in [i + 1, i + f.SIZE]:
			if i % f.SIZE < f.SIZE - 1 and f.base[i] == 0.0 and f.base[j] == 0.0:
				worst = maxf(worst, absf(f.heights[i] - f.heights[j]) / f.CELL)
	return worst


func _pass(s: GameState, seconds: float) -> int:
	s.touch()
	return 1 if s.tick(seconds) in ["rain", "warning"] else 0


func _highest(s: GameState, near_barrow: bool) -> Vector3:
	var best := s.barrow_pos
	var top := 0.0
	for i in s.field.heights.size():
		if s.field.heights[i] > top:
			var p := s.field.position_of(i)
			var point := Vector3(p.x, 0, p.y)
			if not near_barrow or s.barrow_near(point):
				top = s.field.heights[i]
				best = point
	return best
