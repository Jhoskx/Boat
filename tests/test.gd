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
	_simulate()
	quit(1 if failed else 0)


## Quieto 10 minutos con todo comprado y la duna a medio cavar: nada avanza.
func _test_idle() -> void:
	var s := GameState.new()
	s.levels = {shovel = 7, barrow = 7, wheel = 4}
	s.dig(Vector3(1, 0, 5))
	var before := s.to_dict()
	var kg := s.field.total_kg()
	for i in 600:
		s.tick(1.0)
	check(s.removed == before.removed and s.money == 0.0 and s.parts == 0 and s.load_kg == before.load_kg, "quieto 10 min no debe dar nada")
	check(absf(s.field.total_kg() - kg) < 0.1, "desmoronarse no crea ni quita arena")
	check(not s.field.unstable, "la arena acaba quieta")


func _test_digging() -> void:
	var s := GameState.new()
	check(absf(s.field.total_kg() - GameState.DUNE_KG) < 0.1, "la duna pesa lo previsto")
	s.tick(0.1)
	check(not s.field.unstable, "la duna intacta es estable")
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


## Jugador simulado: cava lo más alto cerca de la carretilla, vende al llenarla y compra lo más barato.
func _simulate() -> void:
	var s := GameState.new()
	var seconds := 0.0
	var first_buy := 0
	while not s.stage_done() and s.digs < 1000:
		s.barrow_pos = _highest(s, false)
		while not s.barrow_full() and s.dig(_highest(s, true)) > 0.5:
			seconds += 0.6
			for i in 3:
				s.field.settle()
		seconds += 6.0 + 24.0 / s.stat("wheel")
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
	print("Etapa 1: %d paladas, %d viajes, %.0f min, 1.ª mejora en el viaje %d, niveles %s, $%.0f" % [s.digs, s.trips, seconds / 60, first_buy, s.levels.values(), s.money])
	check(s.digs >= 100 and s.digs <= 250, "la etapa 1 debe costar entre 100 y 250 paladas")
	check(first_buy <= 2, "la primera mejora llega como mucho en el segundo viaje")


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
