extends SceneTree
## godot --headless --path . -s tests/test.gd

const GameState = preload("res://model/game_state.gd")
const SaveFile = preload("res://model/save_file.gd")
const Settings = preload("res://model/settings.gd")

var failed := false


func check(ok: bool, what: String) -> void:
	if not ok:
		printerr("FALLA: ", what)
		failed = true


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	if ["reglas", "casco", "canal", "etapa2", "etapa3", "etapa4"].any(func(part: String) -> bool: return part in only):
		if "etapa2" in only:
			_simulate_deck()
		if "etapa3" in only:
			_simulate_hull()
		if "etapa4" in only:
			_simulate_canal()
		if "canal" in only:
			_test_canal()
		if "reglas" in only:
			_test_rules()
		if "casco" in only:
			_test_stage_3()
		quit(1 if failed else 0)
		return
	for argument in OS.get_cmdline_user_args(): # -- 3: solo la simulación número 3
		_simulate(int(argument))
	if OS.get_cmdline_user_args():
		quit(1 if failed else 0)
		return
	_test_rules()
	_test_stage_3()
	_test_canal()
	_simulate_deck()
	_simulate_hull()
	_simulate_canal()
	for seed_ in 6:
		_simulate(seed_)
	quit(1 if failed else 0)


## Cada texto del juego tiene su traducción en todos los idiomas, con los mismos huecos (%s, %d) y líneas.
func _test_languages() -> void:
	var texts := {}
	var mark := RegEx.create_from_string('\\btr\\("((?:[^"\\\\]|\\\\.)*)"\\)')
	for folder: String in ["res://", "res://model", "res://view"]:
		for file in DirAccess.get_files_at(folder):
			if file.get_extension() == "gd":
				for found in mark.search_all(FileAccess.get_file_as_string(folder.path_join(file))):
					texts[found.get_string(1).c_unescape()] = true
	for table: Dictionary in [GameState.UPGRADES, GameState.BUILDABLES, GameState.ITEMS, GameState.RELICS, GameState.GIFTS]:
		for data: Dictionary in table.values():
			texts[data.name] = true
			if data.has("gives"):
				texts[data.gives] = true
	for name_: String in load("res://view/controls_panel.gd").NAMES.values():
		texts[name_] = true
	for about: String in load("res://view/shop.gd").ABOUT.values() + load("res://view/shop.gd").ABOUT_STAGE.values() + load("res://view/shop.gd").CATEGORIES.keys():
		texts[about] = true
	check(texts.size() > 250, "se encuentran los textos: %d" % texts.size())
	var gaps := RegEx.create_from_string("%[sd%]|\\[[ERT]\\]")
	var shape := func(text: String) -> Array: return gaps.search_all(text).map(func(m: RegExMatch) -> String: return m.get_string()) + [text.count("\n")]
	var all := {}
	for code: String in Settings.LANGUAGES:
		if code == "es":
			continue
		var words: Translation = load("res://translations/%s.po" % code)
		check(words.locale == code, "el archivo es de su idioma: " + code)
		for text in words.get_message_list():
			all[text] = true
		for text: String in texts:
			check(words.get_message(text) != "", "falta en %s: %s" % [code, text])
	for code: String in Settings.LANGUAGES:
		if code != "es":
			var words: Translation = load("res://translations/%s.po" % code)
			for text: String in all:
				check(shape.call(words.get_message(text)) == shape.call(text), "mal traducido en %s: %s" % [code, text])


func _test_rules() -> void:
	_test_languages()
	_test_idle()
	_test_keys()
	_test_guide()
	_test_box()
	_test_stuck()
	_test_digging()
	_test_items()
	_test_save()
	_test_weather()
	_test_tunnels()
	_test_energy()
	_test_tools()
	_test_stages()
	_test_lines()
	_test_pack()
	_test_relics()
	_test_one_excavator()
	_test_belt()
	_test_deck()
	_test_excavator()


func _test_keys() -> void:
	var was := Settings.path
	Settings.path = "user://prueba_teclas_%d.cfg" % OS.get_process_id()
	var s := Settings.new()
	check(s.set_key("use", KEY_F) and s.keys.use == KEY_F, "se cambia una tecla")
	check(s.set_key("turn", KEY_F) and s.keys.turn == KEY_F and s.keys.use == KEY_R, "si ya se usaba, se intercambian")
	check(not s.set_key("use", KEY_ESCAPE) and not s.set_key("use", KEY_3) and not s.set_key("use", KEY_NONE) and s.keys.use == KEY_R, "Esc y los números no se pueden elegir")
	check(s.with_keys("[E]: recoger") == "R: recoger", "los textos muestran la tecla elegida")
	s.invert = true
	s.guide = false
	s.save_file()
	var copy := Settings.new()
	copy.load_file()
	check(copy.keys == s.keys and copy.invert and not copy.guide, "los controles se guardan")
	copy.keys.jump = copy.keys.use # dos acciones con la misma tecla: solo si se toca el archivo a mano
	copy.save_file()
	s.load_file()
	check(s.keys == Settings.KEYS, "unas teclas repetidas vuelven a las originales")
	DirAccess.remove_absolute(Settings.path)
	Settings.path = was


func _test_guide() -> void:
	var s := GameState.new()
	check(s.guide_step() == "dig", "la guía empieza por cavar")
	s.dig(_at(s, 1, 4))
	check(s.guide_step() == "fill", "después, llenar la carretilla")
	s.load_kg = s.stat("barrow")
	check(s.guide_step() == "sell", "llena, venderla")
	s.sell_sand()
	s.money = 0.0
	check(s.guide_step() == "save" and s.cheapest() > 0.0, "sin dinero, seguir")
	s.money = s.cheapest()
	check(s.guide_step() == "buy", "con dinero, mejorar")
	for id: String in GameState.UPGRADES:
		if s.can_buy(id):
			s.buy(id)
			break
	check(s.guide_step() == "", "y con una mejora, se acaba")
	var old := GameState.new()
	old.removed = GameState.STAGES[0].goal
	check(old.guide_step() == "", "no sale en partidas avanzadas")


func _test_box() -> void:
	var s := GameState.new()
	_pass(s, 1.0)
	check(s.box_pos.distance_to(GameState.BOX_SPOT) < 0.06 and not s.field.inside(s.box_pos + Vector3(0, 0.3, 0)), "el contenedor de los golpes asoma desde el principio")
	check(not s.open_box() and not s.box_open, "y no se abre antes de tiempo")
	var money := s.money
	s.removed = GameState.STAGES[0].goal
	check(s.open_box() and s.box_open and not s.open_box() and s.money == money and s.perks.is_empty(), "al acabar la etapa 1 se abre, una vez y sin dar nada")
	var copy := GameState.new()
	check(copy.from_dict(s.to_dict()) and copy.box_open, "se guarda abierto")
	for stage in [1, 2]:
		var old := GameState.new()
		if stage == 2:
			old.next_stage()
		var data := old.to_dict()
		data.version = 24
		data.erase("box_pos")
		data.erase("box_open")
		copy = GameState.new()
		check(copy.from_dict(data) and copy.box_open == (stage > 1) and copy.box_pos == GameState.BOX_SPOT, "una partida anterior de la etapa %d recibe el contenedor" % stage)
	s = GameState.new()
	s.field.dig(GameState.BOX_SPOT - Vector3(0, 0.6, 0), 400.0)
	_pass(s, 3.0)
	check(s.box_pos.y < 0.0 and not s.field.inside(s.box_pos + Vector3(0, 0.3, 0)), "si se cava debajo, baja")
	var dug := s.to_dict()
	dug.version = 24
	copy = GameState.new()
	check(copy.from_dict(dug) and absf(copy.box_pos.y - s.box_pos.y) < 0.1, "y en una partida anterior no aparece flotando")


## Lo que queda donde no se puede sacar vuelve con el rescate, con su carga.
func _test_stuck() -> void:
	var s := GameState.new()
	for i in 3:
		s.next_stage()
	var places := {"un hoyo hondo" = Vector3(20, -12, 0), "una bodega" = Vector3(0, -15, -16), "el agua del canal" = Vector3(0, -30, -150), "el borde del mapa" = Vector3(127, 0, -209), "fuera del mapa" = Vector3(400, -80, 300)}
	for name_: String in places:
		s.barrow_pos = places[name_]
		s.excavator_pos = places[name_]
		s.load_kg = 30.0
		s.hopper_kg = 200.0
		s.money = 100.0
		check(is_equal_approx(s.rescue(), 20.0), "el rescate desde %s cuesta lo de siempre" % name_)
		_pass(s, 0.5)
		check(s.barrow_pos.distance_to(GameState.BARROW_CAMP) < 0.1 and s.excavator_pos.distance_to(GameState.EXCAVATOR_START) < 0.1 and s.load_kg == 30.0 and s.hopper_kg == 200.0, "y trae las dos máquinas con su carga desde %s" % name_)
	s = GameState.new()
	s.load_kg = s.stat("barrow")
	s.field.pile(s.barrow_pos, 20000.0)
	check(s.field.inside(s.barrow_pos + Vector3(0, 0.9, 0)) and not s.store_for(s.barrow_pos), "una carretilla llena y enterrada no se puede desenterrar")
	s.rescue()
	s.field.pile(Vector3(2.5, 0, 13.5), 40000.0) # ni una tormenta pegada al campamento la alcanza
	_pass(s, 2.0)
	check(not s.field.inside(s.barrow_pos + Vector3(0, 0.1, 0)) and not s.excavator_buried(), "el rescate la deja donde la arena no llega")


func _test_stage_3() -> void:
	_test_hull()
	_test_pumps()
	_test_economy()
	_test_grid()
	_test_big_tools()


## Quieto 10 minutos con todo comprado y la duna a medio cavar: nada avanza.
func _test_idle() -> void:
	var s := GameState.new()
	for id: String in GameState.UPGRADES:
		s.levels[id] = GameState.UPGRADES[id].max
	s.levels.grid = 0 # la red no existe hasta la etapa 3
	for kind in ["panel", "turbine"]:
		s.stock[kind] = 1
		check(s.place(kind, Vector3(12 if kind == "panel" else 9, 0.3, 11), 0.0), "se coloca: " + kind)
	s.digs = 100 # con los eventos ya permitidos
	s.dig(_at(s, 1, 5))
	var before := s.to_dict()
	var kg := s.field.total_kg()
	for i in 600:
		check(s.tick(1.0) == "", "quieto no empieza ningún evento")
	check(s.battery == before.battery, "quieto tampoco se carga la batería")
	check(s.removed == before.removed and s.money == 0.0 and s.parts == 0 and s.load_kg == before.load_kg, "quieto 10 min no debe dar nada")
	check(absf(s.field.total_kg() - kg) < 0.1, "desmoronarse no crea ni quita arena")
	check(not s.field.moving(), "la arena acaba quieta")


func _test_digging() -> void:
	var s := GameState.new()
	var all := s.field.total_kg()
	s.field.replace(s.field.from_heights(PackedFloat32Array([0, 0, 0, 0]), 2, 0.0))
	check(absf(all - s.field.total_kg() - GameState.SandField.DUNE_KG) < 0.5, "la duna pesa lo previsto")
	s = GameState.new()
	s.field.wake_changed()
	s.tick(0.1)
	check(not s.field.moving(), "la duna intacta es estable")
	for crate in s.loose:
		for corner: Vector3 in [Vector3(-0.7, 0, -0.45), Vector3(0.7, 0, -0.45), Vector3(-0.7, 0, 0.45), Vector3(0.7, 0, 0.45)]:
			check(s.field.surface(crate.pos + corner) > crate.pos.y + 0.45, "contenedor enterrado en %s" % crate.pos)
	var point := _at(s, 2, 5)
	var height := point.y
	check(absf(s.dig(point) - 4.0) < 0.01 and s.field.surface(point) < height, "la primera palada saca 4 kg y hunde la arena")
	for i in 9:
		s.dig(_at(s, 2, 5 - 0.25 * i))
	check(is_equal_approx(s.stat("shovel") * GameState.PRICE, 0.25), "la primera palada vale 25 centavos")
	check(s.barrow_full() and absf(s.removed - 40.0) < 0.05 and s.dig(point) == 0.0, "con la carretilla llena no se cava")
	check(absf(s.sell_sand() - 2.5) < 0.01 and s.load_kg == 0.0, "40 kg se venden por $ 2,50")
	check(s.dig(_at(s, -5, -5)) == 0.0, "la carretilla debe estar cerca")
	check(absf(s.field.total_kg() + s.removed - all) < 0.5, "lo quitado y lo que queda suman lo que había")
	s.barrow_pos = Vector3(12, 0, 8)
	var removed := s.removed
	check(s.dig(_at(s, 12, 9)) > 3.9 and s.removed == removed, "fuera de la duna se cava y se vende, pero no cuenta para la etapa")


func _test_items() -> void:
	var s := GameState.new()
	check(s.loose.size() == GameState.ITEMS.size(), "hay un contenedor por objeto")
	s.held_item = "sofa"
	check(not s.dismantle() and s.held_item == "sofa", "un sofá no da piezas")
	s.sell_item()
	check(s.money == 9.0 and s.held_item == "", "el sofá se vende")
	s.held_item = "engine"
	check(s.dismantle() and s.parts == 3, "el motor da piezas")
	check(s.buy("shovel") and absf(s.money - 6.5) < 0.01 and s.buy("barrow") and not s.buy("shovel"), "se compra solo si alcanza")


func _test_save() -> void:
	SaveFile.path = "user://prueba_reglas_%d.save" % OS.get_process_id()
	SaveFile.erase()
	check(SaveFile.load_into(GameState.new()) == SaveFile.Result.MISSING, "sin archivo no hay partida")

	var s := GameState.new()
	s.dig(_at(s, 2, 5))
	s.hit_crate(s.loose[0])
	s.pick_up(s.loose[1])
	s.levels.barrow = 3
	s.money = 12.5
	s.barrow_pos = Vector3(1, 0, 12)
	check(SaveFile.save(s) and SaveFile.save(s), "se guarda, también encima de otra partida")
	var copy := GameState.new()
	check(SaveFile.load_into(copy) == SaveFile.Result.OK and copy.to_dict() == s.to_dict(), "la partida cargada es igual a la guardada")

	for change: Dictionary in [{version = 99}, {money = "mucho"}, {held_item = "nada"}, {sand = PackedByteArray()}, {sand = PackedByteArray([1, 2, 3])}, {loose = [{item = "sofa"}]}, {placed = [{pos = 3}]}, {stock = {prop = 1}}, {stock = "nada"}, {stage = 5}, {stage = 0}, {gates = [0]}, {hold_motors = ["x", "", "", ""]}, {hold_levers = []}, {wells = [{}]}]:
		var data := s.to_dict()
		data.merge(change, true)
		var fresh := GameState.new()
		check(not fresh.from_dict(data) and fresh.money == 0.0, "se rechazan datos no válidos: %s" % change)

	# Partidas de las versiones 2, 3 y 4: rejillas de alturas
	for version in [2, 3, 4]: # la 5 solo no tenía puntales
		var side := 69 if version == 4 else 35
		var old := s.to_dict().duplicate(true)
		old.version = version
		if version < 4:
			old.weather = {kind = "clear", left = 0.0, kg = 0.0, drifts = []}
		old.sand = PackedFloat32Array()
		for i in side * side:
			var p := Vector3(i % side - side / 2, 0, i / side - side / 2) * 17.0 / (side - 1)
			var in_house := absf(p.x) < 2.75 and absf(p.z) < 2.25
			old.sand.append(maxf(0.0, s.field.surface(p) - (1.0 if in_house else 0.0)))
		if version == 2:
			old.erase("weather")
		copy = GameState.new()
		var all := copy.field.total_kg()
		check(copy.from_dict(old) and copy.removed == s.removed and copy.levels.barrow == 3, "se convierte una partida de la versión %d" % version)
		check(absf(copy.field.total_kg() + copy.removed - all) < 1.0, "la arena convertida pesa lo mismo")
		check(absf(copy.field.surface(Vector3(0.6, 0, -4)) - s.field.surface(Vector3(0.6, 0, -4))) < 0.12, "y conserva su forma")

	var five := s.to_dict().duplicate(true)
	five.version = 5
	five.erase("placed")
	five.erase("stock")
	five.erase("battery")
	five.levels.erase("motor")
	var six := five.duplicate(true)
	six.version = 6
	six.props = []
	six.prop_stock = 2
	copy = GameState.new()
	check(copy.from_dict(six) and copy.stock.prop == 2 and copy.levels.motor == 0, "se convierte una partida de la versión 6")
	var seven := six.duplicate(true)
	seven.version = 7
	seven.battery = 5.0
	seven.levels.merge({panel = 3, motor = 2})
	seven.props = [{pos = Vector3(9, -2, 9), tall = 1.2, yaw = 0.0}]
	var eight := s.to_dict().duplicate(true)
	eight.version = 8
	eight.levels.erase("detector")
	eight.stock = {prop = 1, panel = 2, turbine = 0}
	var nine := s.to_dict().duplicate(true)
	nine.version = 9
	nine.erase("stage")
	var ten := s.to_dict().duplicate(true)
	ten.version = 10
	for id in ["excavator", "hopper", "tracks"]:
		ten.levels.erase(id)
	for key in ["excavator_pos", "excavator_yaw", "hopper_kg"]:
		ten.erase(key)
	copy = GameState.new()
	check(copy.from_dict(ten) and copy.levels.excavator == 0, "se convierte una partida de la versión 10")
	copy = GameState.new()
	check(copy.from_dict(nine) and copy.stage == 1, "se convierte una partida de la versión 9")
	copy = GameState.new()
	check(copy.from_dict(eight) and copy.stock == {prop = 1, panel = 2, turbine = 0, lamp = 0, vibrator = 0, belt = 0, reflector = 0, pump = 0, turbo_pump = 0, ship_motor = 0, ship_turbo = 0, charge = 0} and copy.levels.detector == 0, "se convierte una partida de la versión 8")
	copy = GameState.new()
	check(copy.from_dict(seven) and copy.stock.panel == 3 and copy.levels.motor == 2 and not copy.levels.has("panel") and copy.placed[0].kind == "prop", "se convierte una partida de la versión 7: el panel fijo pasa a paneles sueltos")
	copy = GameState.new()
	check(copy.from_dict(five) and copy.sand == s.sand and copy.placed.is_empty(), "se convierte una partida de la versión 5")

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
		s.field.dig(_at(s, 2, 5), 20.0)
	check(_steepest(s) > 1.5, "recién cavado queda empinado")
	var steps := 0
	while s.field.moving() and steps < 1500:
		s.field.settle()
		steps += 1
	print("120 kg cavados de golpe tardan %.0f s en asentarse" % (steps / 60.0))
	check(_steepest(s) < s.field.DRY_HOLD + 0.03 and not s.field.moving(), "la arena seca cae hasta su ángulo y se queda quieta")

	# Lluvia
	s = GameState.new()
	s._start_weather("rain")
	s.weather.left = 60.0
	check(is_equal_approx(s.shovel_kg(), 4.0), "al empezar a llover la arena aún está seca")
	for i in 150:
		s.tick(0.1)
	check(absf(s.dig(_at(s, 2, 5)) - 2.4) < 0.01, "empapada, se saca un 40 % menos")
	for i in 14:
		s.field.dig(_at(s, 2, 5), 4.0)
		s.tick(0.1)
	for i in 60:
		s.field.settle()
	check(_steepest(s) > 1.5, "mojada, aguanta paredes empinadas")
	s.weather.left = 0.0
	check(s.tick(0.01) == "rain_over", "deja de llover")
	for i in 1200:
		s.tick(0.1)
	check(s.weather.wet == 0.0 and _steepest(s) < s.field.DRY_HOLD + 0.03, "al secarse, se desmorona")

	# Tormenta
	var lost := []
	for i_ in 2:
		s = GameState.new()
		var all := s.field.total_kg()
		s.levels.shovel = 7
		for i in 20:
			s.load_kg = 0.0
			s.dig(_at(s, 1 + i % 3 * 0.5, 4))
			s.tick(0.02)
		var removed := s.removed
		s.money = 7.0
		s._start_weather("storm")
		while s.weather.kind == "storm":
			s.tick(0.1)
		lost.append(removed - s.removed)
		check(absf(s.field.total_kg() + s.removed - all) < 0.5, "la tormenta devuelve justo lo que descuenta")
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
	check(lost.min() > 5.0, "la tormenta devuelve arena a lo cavado: %s kg" % [lost])


## Jugador simulado: cava lo más alto cerca de la carretilla, vende al llenarla y compra lo más barato.
func _simulate(seed_: int) -> void:
	seed(seed_)
	var s := GameState.new()
	var seconds := 0.0
	var first_buy := 0
	var saved := 0.0
	var bought := []
	var events := 0
	while not s.stage_done() and s.digs < 1000:
		s.barrow_pos = _highest(s, false)
		while s.store_for(s.barrow_pos): # llena la carretilla y la bolsa
			var pause := 0.25 + 0.35 / s.dig_speed() # apuntar y cavar
			if s.dig(_highest(s, true)) <= 0.5:
				break
			seconds += pause
			saved += 0.6 - pause
			for i in 3:
				events += _pass(s, pause / 3)
		var trip := 6.0 + 24.0 / GameState.PUSH_SPEED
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
		ids.erase("detector") # la simulación no busca contenedores
		ids.sort_custom(func(a: String, b: String) -> bool: return s.cost(a) < s.cost(b))
		for id: String in ids:
			if not s.outdated(id) and s.buy(id):
				bought.append(s.trips)
				first_buy = bought[0]
		_sell_old(s)
		if s.levels.motor > 0 and not s.placed and s.buy_buildable("panel"):
			s.place("panel", Vector3(12, 0.3, 11), 0.0)
	print("Etapa 1: %d eventos, %d paladas, %d viajes, %.0f min, 1.ª mejora en el viaje %d, niveles %s, hallazgos %s, $%.0f, el motor ahorra %.0f s, compras en los viajes %s" % [events, s.digs, s.trips, seconds / 60, first_buy, s.levels.values(), s.perks, s.money, saved, bought])
	check(s.digs >= 150 and s.digs <= 400, "la etapa 1 debe costar entre 150 y 400 paladas")
	check(first_buy <= 2, "la primera mejora llega como mucho en el segundo viaje")


## Túneles a 2 m bajo el suelo llano.
func _test_tunnels() -> void:
	# Estrecho: aguanta. Es un hueco con techo.
	var s := GameState.new()
	var all := s.field.total_kg()
	var dug := _tunnel(s, 1)
	check(_open(s) >= 4, "un túnel estrecho aguanta (%d de 5 tramos)" % _open(s))
	check(absf(s.field.total_kg() + dug - all) < 0.5, "el túnel no crea ni pierde arena")
	var inside := Vector3(9.6, -2, 9)
	check(s.field.ground_at(inside) < -2.2 and s.field.surface(inside) > -0.1, "dentro del túnel, el suelo es el del túnel")

	# Ancho y seco: se hunde. Mojado: aguanta, hasta que se seca.
	s = GameState.new()
	_tunnel(s, 6)
	check(_open(s) <= 1, "un túnel ancho y seco se derrumba (%d de 5 tramos)" % _open(s))
	s = GameState.new()
	all = s.field.total_kg()
	s.field.wetness = 1.0
	dug = _tunnel(s, 4)
	check(_open(s) >= 4, "mojado aguanta (%d de 5 tramos)" % _open(s))
	var before := _open(s)
	s.field.wetness = 0.0
	for i in 1500:
		s.field.settle()
	print("Túnel de cuatro palas: %d tramos abiertos mojado, %d al secarse" % [before, _open(s)])
	check(_open(s) < before, "al secarse se derrumba")
	check(absf(s.field.total_kg() + dug - all) < 0.5 and not s.field.moving(), "el derrumbe conserva la arena y termina")

	# Puntales: el mismo túnel, al secarse, aguanta. Sin ellos, cae.
	s = GameState.new()
	check(not s.buy_buildable("prop"), "sin dinero no hay puntales")
	s.money = 5.0
	for i in 5:
		s.buy_buildable("prop")
	check(s.money == 0.0 and s.stock.prop == 5, "se compran cinco puntales")
	check(not s.place("prop", Vector3(9, 0.5, 9), 0.0) and s.stock.prop == 5, "al aire libre no se ponen")
	s.field.wetness = 1.0
	_tunnel(s, 4)
	for i in 5:
		check(s.place("prop", Vector3(8.0 + i * 0.85, -2, 9), 0.0), "cabe un puntal")
	check(not s.place("prop", Vector3(8.1, -2, 9), 0.0), "no se ponen dos juntos ni sin tenerlos")
	s.field.wetness = 0.0
	for i in 1500:
		s.field.settle()
	check(_open(s) == 5, "con puntales, el túnel seco aguanta (%d de 5 tramos)" % _open(s))
	var copy := GameState.new()
	check(copy.from_dict(s.to_dict().duplicate(true)) and copy.placed.size() == 5 and copy.field.posts == s.field.posts, "los puntales se guardan y siguen sosteniendo")
	while s.placed:
		s.take(s.placed[0])
	for i in 1500:
		s.field.settle()
	check(s.stock.prop == 5 and _open(s) < 5, "al quitarlos se derrumba (%d de 5 tramos)" % _open(s))

	# Pisadas
	s = GameState.new()
	all = s.field.total_kg()
	var spot := _at(s, 10, 9)
	for i in 50:
		s.field.press(spot, 0.045)
		s.field.settle()
	check(spot.y - s.field.surface(spot) > 0.02 and spot.y - s.field.surface(spot) < 0.08, "pisar deja una huella, y repetir no la ahonda")
	check(absf(s.field.total_kg() - all) < 0.1, "pisar no crea ni quita arena")
	s.field.wetness = 1.0
	_hollow(s.field)
	check(not s.field.moving() and s.field.surface(Vector3(10, 0, 9)) > -0.1, "un techo fino mojado aguanta solo")
	s.field.press(Vector3(10, 0, 9), 0.045)
	for i in 400:
		s.field.settle()
	check(s.field.surface(Vector3(10, 0, 9)) < -0.3, "pero se rompe al pisarlo")

	# Lo que se queda sin apoyo cae, y reaparecer cuesta dinero.
	s = GameState.new()
	var crate := s.loose[0]
	var y: float = crate.pos.y
	for i in 12:
		s.field.dig(crate.pos - Vector3(0, 0.8, 0), 12.0)
	for i in 100:
		s.tick(0.02)
	check(crate.pos.y < y - 0.2, "un contenedor sin arena debajo cae")
	s.money = 50.0
	check(is_equal_approx(s.rescue(), 10.0) and is_equal_approx(s.money, 40.0), "reaparecer cuesta el 20 %")
	s.money = 0.0
	check(s.rescue() == 0.0 and s.money == 0.0, "sin dinero, reaparecer es gratis")


func _test_energy() -> void:
	var s := GameState.new()
	s.time = (0.5 - GameState.START_HOUR) * GameState.DAY_SECONDS # mediodía
	s.weather.clouds = 0.0
	s.weather.goal = 0.0
	s.weather.shift = 999.0
	s.levels.barrow = 7
	check(s.dig_speed() == 1.0 and s.battery_size() == 0.0, "al empezar no hay energía")
	s.levels.motor = 1
	check(s.dig_speed() == 1.0, "sin energía, la pala a motor va a mano")
	s.money = 100.0
	check(s.buildable_cost("turbine") > s.buildable_cost("panel") * 2, "el molino es más caro que el panel")
	check(s.buy_buildable("panel") and s.buy_buildable("panel") and s.money < 86.0, "se compran varios paneles, cada vez más caros")
	check(s.place("panel", Vector3(9, 0.3, 11), 0.0) and not s.place("panel", Vector3(9.5, 0.3, 11), 0.0), "no caben dos en el mismo sitio")
	check(s.place("panel", Vector3(-17, 0.3, 5), 0.0), "también fuera de la arena que se cava")
	for i in 100:
		s.touch()
		s.tick(0.1)
	check(absf(s.battery - 1200.0) < 20.0, "a pleno sol, dos paneles de 60 W dan 1.200 J en 10 s (%.0f)" % s.battery)
	check(s.dig_speed() == 1.15, "con carga cava más rápido")
	var digs := 0
	while s.dig_speed() > 1.0:
		s.dig(_at(s, 2, 5))
		digs += 1
	check(digs in [7, 8] and s.battery >= 0.0 and s.dig(_at(s, 2, 5)) > 3.9, "gasta en cada palada y, sin carga, se sigue a mano")
	s.battery = s.battery_size() - 500.0
	for i in 100:
		s.touch()
		s.tick(1.0)
	check(is_equal_approx(s.battery, s.battery_size()), "la batería tiene un tope")
	s.field.pile(Vector3(9, 0, 11), 60.0)
	check(s.watts(s.placed[0]) == 0.0 and s.power() > 0.0, "un panel tapado por la arena no da energía")

	# De noche solo sirve el molino, y el viento va y viene.
	s.time += GameState.DAY_SECONDS / 2
	check(s.power() == 0.0, "de noche los paneles no dan nada")
	s.stock.turbine = 1
	check(s.place("turbine", Vector3(12, 0.3, 11), 0.0), "se coloca un molino")
	var winds: Array[float] = []
	for i in 600:
		s.time += 1.0
		winds.append(s.wind())
	print("Viento en 10 minutos: de %.2f a %.2f, media %.2f" % [winds.min(), winds.max(), winds.reduce(func(a: float, b: float) -> float: return a + b) / 600])
	check(winds.max() - winds.min() > 0.25, "el viento cambia")
	s._start_weather("storm")
	check(s.wind() == 1.0 and s.watts(s.placed[2]) == 90.0, "en la tormenta el molino da el máximo")


func _test_tools() -> void:
	# Lámpara: solo gasta donde está oscuro, y se apaga sin batería.
	var s := GameState.new()
	s.stock.merge({panel = 1, lamp = 2}, true)
	s.weather.clouds = 0.0
	s.weather.goal = 0.0
	s.weather.shift = 999.0
	check(s.place("panel", Vector3(12, 0.3, 11), 0.0) and s.place("lamp", Vector3(9, 0.3, 11), 0.0), "se colocan panel y lámpara")
	s.battery = 100.0
	check(not s.lit(s.placed[1]), "de día y al aire libre la lámpara está apagada")
	s.time += GameState.DAY_SECONDS / 2
	check(s.lit(s.placed[1]), "de noche se enciende")
	for i in 10:
		s.touch()
		s.tick(1.0)
	check(absf(s.battery - 50.0) < 0.5, "y gasta 5 W")
	for i in 15:
		s.touch()
		s.tick(1.0)
	check(s.battery == 0.0 and not s.lit(s.placed[1]), "sin batería se apaga")
	s = GameState.new()
	s.field.wetness = 1.0
	s.weather.wet = 1.0
	_tunnel(s, 3)
	s.stock.lamp = 1
	s.battery = 10.0
	check(s.place("lamp", Vector3(9.5, -2.2, 9), 0.0) and s.lit(s.placed[0]), "cabe en un túnel, y ahí se enciende de día")

	# Vibrador: baja la cuesta sin crear ni quitar arena, y se detiene solo.
	s = GameState.new()
	s.stock.merge({panel = 1, vibrator = 1}, true)
	s.place("panel", Vector3(12, 0.3, 11), 0.0)
	var all := s.field.total_kg()
	var spot := _at(s, 3.5, 3.5)
	var drop_before := _at(s, 2.3, 2.3).y - _at(s, 4.9, 4.9).y
	check(s.place("vibrator", spot + Vector3(0, 0.3, 0), 0.0) and not s.vibrating(s.placed[1]), "sin batería no vibra")
	s.battery = 2000.0
	for i in 600:
		s.tick(1.0 / 60)
	check(not s.vibrating(s.placed[1]) and s.battery < 1420.0 and s.battery > 1380.0, "vibra 5 s, gasta 600 J y se detiene (%.0f J)" % s.battery)
	var drop_after := _at(s, 2.3, 2.3).y - _at(s, 4.9, 4.9).y
	print("El vibrador deja una cuesta de %.2f m en %.2f m" % [drop_before, drop_after])
	check(drop_after < drop_before * 0.65, "la cuesta se tiende")
	check(absf(s.field.total_kg() - all) < 0.5 and s.removed == 0.0, "sacudir solo cambia la arena de sitio")

	# Detector
	s = GameState.new()
	s.loose.clear()
	check(s.metal_near(Vector3(9, 0, 9)) == 0.0, "sin detector no hay señal")
	s.money = 12.0
	check(s.buy("detector") and s.loose.size() == GameState.CRATES_PER_DETECTOR, "comprarlo revela contenedores enterrados")
	var crate := s.loose[0]
	for drop in s.loose:
		check(s.field.surface(drop.pos) > drop.pos.y + 0.45, "están tapados por la arena")
	check(s.metal_near(crate.pos + Vector3(1, 5, 0)) > s.metal_near(crate.pos + Vector3(3, 0, 0)), "la señal sube al acercarse")
	s.tick(0.1)
	check(crate.pos.y < -0.9, "enterrados, no se mueven")
	for drop in s.loose:
		drop.hits = 0
	check(s.metal_near(crate.pos) == 0.0, "los abiertos no dan señal")


func _test_stages() -> void:
	var s := GameState.new()
	s.stock.merge({panel = 1, prop = 1}, true)
	s.place("panel", Vector3(12, 0.3, 11), 0.0)
	s.field.wetness = 1.0
	s.weather.wet = 1.0
	_tunnel(s, 3)
	check(s.place("prop", Vector3(9.5, -2.2, 9), 0.0), "se pone un puntal en el túnel")
	for i in 5:
		s.dig(_at(s, 2, 5))
	s.levels.shovel = 3
	s.money = 7.0
	s.battery = 500.0
	check(not s.can_advance(), "sin acabar la etapa no se pasa a la siguiente")
	s.removed = 2010.0
	check(s.can_advance(), "al acabarla, sí")
	var spots: Array[Vector3] = [Vector3(3, 0, 5), Vector3(-4, 0, 3), Vector3(0, 0, 5), Vector3(-10, 0, 10), Vector3(5, 0, -4)]
	var before := spots.map(func(p: Vector3) -> float: # media de las cuatro columnas que forman la nueva
		var corner := (p / 0.5).floor() * 0.5
		return [Vector3(0.1, 0, 0.1), Vector3(0.4, 0, 0.1), Vector3(0.1, 0, 0.4), Vector3(0.4, 0, 0.4)].reduce(func(sum: float, q: Vector3) -> float: return sum + s.field.surface(corner + q) / 4.0, 0.0))
	var crates := s.loose.duplicate(true)
	s.next_stage()
	for i in spots.size():
		check(absf(s.field.surface(spots[i]) - before[i]) < 0.35, "el terreno conserva su forma en %s: %.2f, antes %.2f" % [spots[i], s.field.surface(spots[i]), before[i]])
	check(s.field.ceiling_above(Vector3(9.5, -2.2, 9)) > -INF and s.field.ground_at(Vector3(9.5, -2.2, 9)) < -2.4, "el túnel sigue ahí")
	check(s.field.posts.size() == 1 and s.placed.size() == 2 and s.loose.slice(0, crates.size()) == crates and s.loose.size() == crates.size() + 4, "y lo colocado y los contenedores, más los de la cubierta")
	check(s.stage == 2 and s.money == 7.0 and s.levels.shovel == 3 and s.battery == 500.0 and s.removed == 2010.0, "y el dinero, las mejoras y la batería")
	check(not s.stage_done() and not s.can_advance() and s.goal() == 500_000.0, "la meta es otra")
	var copy := GameState.new()
	check(copy.from_dict(s.to_dict().duplicate(true)) and copy.stage == 2 and copy.field.fill == s.field.fill, "la etapa 2 se guarda y se carga")

	# Las mismas reglas valen en el terreno grande.
	s.placed.clear()
	s._set_posts()
	for i in 600:
		s.tick(1.0 / 60)
	var all := s.field.total_kg()
	s.barrow_pos = Vector3(0, 0, -30)
	s.load_kg = 0.0
	var removed := s.removed
	var dug := s.dig(_at(s, 3, -30))
	check(dug > 0.0 and absf(s.removed - removed - dug) < 0.01, "sobre la proa, la arena cuenta")
	check(absf(s.field.total_kg() + dug - all) < 1.0, "y no se pierde ni se crea")
	s.barrow_pos = Vector3(25, 0, -30)
	removed = s.removed
	check(s.dig(_at(s, 25, -30)) > 0.0 and s.removed == removed, "lejos del barco se vende, pero no cuenta")
	var pit := s.field.dig(Vector3(0, -1.5, -20), 60000.0)
	all = s.field.total_kg()
	for i in 600:
		s.tick(1.0 / 60)
	check(pit.x > 59999.0 and absf(s.field.total_kg() - all) < 2.0, "un hoyo grande se desmorona sin perder arena")
	s.removed = 2000.0 + 1000.0
	s._start_weather("storm")
	check(s.weather.kg <= 1000.0 * GameState.STORM_SHARE.y, "la tormenta solo devuelve arena de esta etapa")
	s.money = 12.0
	s.levels.detector = 0
	var count := s.loose.size()
	check(s.buy("detector") and s.loose.size() == count + GameState.CRATES_PER_DETECTOR, "el detector también funciona en el terreno grande")
	s.removed = 500_000.0
	check(s.stage_done() and s.can_advance(), "y de ahí se pasa a la 3")


## Cada herramienta tiene 3 mejoras, y después hace falta otra mejor.
func _test_lines() -> void:
	for id: String in GameState.UPGRADES:
		check(GameState.UPGRADES[id].max == (6 if id == "excavator" else 1 if id == "grid" else 4 if id in GameState.FROM_NOTHING else 3), "3 mejoras, y 5 la excavadora: " + id)
	var s := GameState.new()
	s.stage = 2
	s.money = 1.0e6
	s.parts = 10
	for line: Array in [["shovel", "wide_shovel"], ["barrow"], ["excavator"]]:
		var last := 0.0
		for i in line.size():
			while s.can_buy(line[i]):
				s.buy(line[i])
				var now := s.stat(line[0])
				check(now > last * 1.08 and (last == 0.0 or now < last * 1.75), "%s: cada compra se nota sin saltos (%.1f a %.1f)" % [line[i], last, now])
				last = now
			check(s.tier(line[0]) == i, "se usa la mejor que se tiene")
	check(absf(s.stat("excavator") - 2197.0) < 10.0, "la excavadora acaba cavando como la antigua grande")

	# Sin bloqueos: se compra cualquiera, y no hace falta tener las anteriores.
	s = GameState.new()
	s.money = 1000.0
	s.parts = 2
	for id in ["wide_shovel", "motor", "vacuum"]:
		check(s.buy(id), "se compra sin tener las anteriores: " + id)
	check(s.locked("excavator") and s.locked("tracks"), "la excavadora espera a la etapa 2")
	s.stage = 2
	check(s.locked("tracks") and s.buy("excavator") and s.has("excavator") and not s.locked("tracks"), "con ella se compran sus mejoras")
	check(s.scoop(_at(s, 3, -20)) > 149.0, "y cava")

	# Vender
	s = GameState.new()
	s.money = 1000.0
	for id: String in GameState.UPGRADES:
		s.stage = 2
		s.parts = 2
		var before := s.money
		while s.can_buy(id):
			s.buy(id)
		var spent := before - s.money
		check(absf(s.resale(id) - spent * 0.3) < 0.01, "se recupera el 30 % de lo pagado: " + id)
		s.sell_tool(id)
		check(absf(s.money - (before - spent * 0.7)) < 0.01 and s.levels[id] == 0 and s.resale(id) == 0.0, "y solo una vez: " + id)
		s.money = 1.0e5
	check(s.stat("shovel") == 4.0 and s.stat("barrow") == 40.0, "la pala y la carretilla del principio no se pierden")
	var crates := s.loose.size()
	s.buy("detector")
	check(s.loose.size() == crates, "recomprar el detector no entierra más contenedores")
	s.money = 100.0
	s.buy_buildable("panel")
	s.buy_buildable("panel")
	s.sell_buildable("panel")
	check(absf(s.money - (100.0 - 6.0 - 9.0 + 2.7)) < 0.01 and s.stock.panel == 1 and absf(s.buildable_cost("panel") - 9.0) < 0.01, "un panel se vende por el 30 % del último precio")

	var old := GameState.new().to_dict()
	old.version = 11
	old.levels = {shovel = 0, barrow = 1, wheel = 4, tarp = 0, motor = 2, detector = 0, excavator = 3, hopper = 5, tracks = 4}
	s = GameState.new()
	check(s.from_dict(old) and s.stat("shovel") == 4.0 and s.stat("barrow") >= 56.0 and s.levels.motor == 2 and not s.levels.has("wheel") and s.stat("excavator") >= 315.0, "se convierte una partida de la versión 11, sin perder")

	# Cada panel o molino encarece el siguiente, también los ya colocados: no se pueden poner cientos.
	for kind in ["panel", "turbine"]:
		s = GameState.new()
		s.money = 1.0e5
		var price := s.buildable_cost(kind)
		for i in 9:
			s.buy_buildable(kind)
			check(is_equal_approx(s.buildable_cost(kind), price * 1.5), "sube el precio: " + kind)
			price = s.buildable_cost(kind)
		s.place(kind, Vector3(12, 0.3, 11), 0.0)
		check(is_equal_approx(s.buildable_cost(kind), price) and price > 200.0, "colocarlo no lo abarata")

	# Lo que se gasta y se genera
	s = GameState.new()
	s.stock.merge({panel = 1, lamp = 2}, true)
	s.weather.merge({clouds = 0.0, goal = 0.0, shift = 999.0}, true)
	s.place("panel", Vector3(12, 0.3, 11), 0.0)
	check(s.using() == 0.0 and absf(s.power() - 60.0 * s.sunlight()) < 0.01 and s.power_size() == 60.0, "un panel genera según el sol")
	s.levels.motor = 1
	s.battery = 1000.0
	s.dig(_at(s, 2, 5))
	check(absf(s.using() - s.tool_use("motor")) < 0.01 and s.using() > 400.0, "al cavar a motor se ve el gasto")
	for i in 60:
		s.tick(1.0 / 60)
	check(s.using() == 0.0, "y al parar, deja de gastar")
	s.time += GameState.DAY_SECONDS / 2
	s.place("lamp", Vector3(9, 0.3, 11), 0.0)
	check(s.using() == 5.0 and s.power() == 0.0, "de noche la lámpara gasta y el panel no genera")
	s.stock.reflector = 1
	check(s.place("reflector", Vector3(6, 0.3, 11), 1.0) and s.lit(s.placed[-1]) and s.using() == 20.0, "el reflector se enciende solo y gasta")
	s.time += GameState.DAY_SECONDS / 2
	check(not s.dark() and not s.lit(s.placed[-1]) and s.using() == 0.0, "y de día se apaga")
	s.placed[-1].tall = 5.0
	var tall := GameState.new()
	check(tall.from_dict(s.to_dict().duplicate(true)) and tall.placed[-1].tall == 2.2, "los reflectores altos de antes se bajan")
	var old19 := s.to_dict().duplicate(true)
	old19.version = 19
	old19.placed = []
	old19.stock.erase("reflector")
	s = GameState.new()
	check(s.from_dict(old19) and s.stock.reflector == 0, "se convierte una partida de la versión 19")


func _test_pack() -> void:
	var s := GameState.new()
	var far := _at(s, -12, -11)
	check(s.dig(far) == 0.0 and s.store_for(far) == "" and s.suck(far, 0.1) == 0.0, "sin aspiradora, lejos de la carretilla no se cava")
	s.money = 22.0
	check(s.buy("vacuum") and s.money == 0.0, "la aspiradora cuesta $ 22, con la bolsa")
	var full := s.pack_size()
	s.levels.barrow = 3
	check(full > 60.0 and is_equal_approx(full, s.stat("barrow")), "la bolsa empieza cargando como la carretilla con 3 mejoras")
	for level in [2, 3, 4]:
		var before := s.pack_size()
		s.levels.vacuum = level
		check(is_equal_approx(s.pack_size(), before * 1.15), "cada mejora de la aspiradora agranda la bolsa")
	s.levels.vacuum = 1
	s.levels.barrow = 0
	var all := s.field.total_kg()
	for i in 20:
		s.dig(_at(s, -12 + i % 4, -11)) # en varios sitios: el terreno tiene fondo
	check(absf(s.pack_kg - full) < 0.01 and s.load_kg == 0.0 and s.store_for(far) == "", "se cava lejos hasta llenarla")
	check(absf(s.field.total_kg() + full - all) < 0.5, "lleva justo lo que falta")
	s.pour_pack()
	check(absf(s.load_kg - 40.0) < 0.01 and absf(s.pack_kg - full + 40.0) < 0.01, "se vacía en la carretilla hasta donde cabe")
	s.load_kg = 50.0
	s.pour_pack()
	check(s.load_kg == 50.0, "y no al revés, si la carretilla lleva de más")
	s.load_kg = 20.0
	s.pack_kg = 0.0
	s.dig(_at(s, 2, 5))
	check(absf(s.load_kg - 24.0) < 0.01 and s.pack_kg == 0.0, "cerca de la carretilla, la arena va a ella")
	s.load_kg = 40.0
	s.dig(_at(s, 2, 5))
	check(absf(s.pack_kg - 4.0) < 0.01, "y si está llena, a la bolsa")
	check(absf(s.sell_pack() - 0.25) < 0.01 and s.pack_kg == 0.0 and s.load_kg == 40.0, "se vende sin la carretilla")

	check(s.suck(far, 0.1) == 0.0, "sin batería no aspira")
	s.battery = 60.0
	far = _at(s, -12, -11) # el hoyo ha bajado la superficie
	var digs := s.digs
	check(absf(s.suck(far, 0.1) - 1.4) < 0.01 and absf(s.battery - 30.0) < 0.01 and s.digs == digs, "aspira 14 kg por segundo y gasta 300 W")
	check(s.using() == 300.0, "y se ve el gasto")
	s.weather.wet = 1.0
	check(s.suck(far, 0.1) == 0.0, "mojada, se atasca")
	var old := s.to_dict().duplicate(true)
	old.version = 12
	old.erase("detector_seen")
	old.erase("pack_kg")
	old.levels.erase("vacuum")
	s = GameState.new()
	check(s.from_dict(old) and s.levels.vacuum == 0 and s.pack_kg == 0.0, "se convierte una partida de la versión 12")

	for vacuum in 2: # con mochila y carretillas de la versión 14: se devuelve lo pagado
		old = GameState.new().to_dict().duplicate(true)
		old.version = 14
		old.money = 10.0
		old.pack_kg = 16.0
		old.levels.merge({backpack = 2, double_barrow = 3, cart = 1, vacuum = vacuum}, true)
		s = GameState.new()
		check(s.from_dict(old) and s.parts == 2 and not s.levels.has("cart"), "se convierte una partida de la versión 14")
		var back := 14.1 + 18.0 + 9.0 + 11.7 + 45.0
		check(absf(s.money - (10.0 + back + (-6.0 if vacuum else 1.0))) < 0.01 and s.pack_kg == (16.0 if vacuum else 0.0), "y devuelve lo pagado")


func _test_one_excavator() -> void:
	for had: Array in [[1, 0, 0, 1, 0.0], [0, 1, 0, 3, 0.0], [2, 4, 0, 5, 104.0 * 0.3], [4, 4, 4, 6, (370.24 + 2437.5) * 0.3], [0, 0, 0, 0, 0.0]]: # niveles de las tres, el nuevo y lo que devuelven
		var old := GameState.new().to_dict().duplicate(true)
		old.version = 16
		old.money = 5.0
		old.levels.merge({excavator = had[0], excavator_medium = had[1], excavator_large = had[2]}, true)
		var s := GameState.new()
		check(s.from_dict(old) and s.levels.excavator == had[3] and not s.levels.has("excavator_large") and absf(s.money - 5.0 - had[4]) < 0.01, "se convierten las excavadoras %s: nivel %d, $ %.2f" % [had, s.levels.excavator, s.money])


func _test_belt() -> void:
	var s := GameState.new()
	s.money = 1000.0
	check(not s.buy_buildable("belt"), "en la etapa 1 no hay cinta")
	s.stage = 2
	s.removed = 2000.0
	check(s.locked("belt_motor") and s.feed_belt(false, true) == 0.0, "sin cinta no hay motor ni tolva")
	for i in 3:
		s.buy_buildable("belt")
	check(not s.locked("belt_motor") and absf(s.money - (1000.0 - 25.0 * (1.0 + 1.12 + 1.12 * 1.12))) < 0.01, "cada tramo cuesta algo más")
	check(s.fit("belt", Vector3(2.7, 0.3, 2.0)).is_empty(), "lejos de la punta no cabe")
	check(s.place("belt", Vector3(9.0, 0.3, 14.0), 0.0) and s.place("belt", Vector3(14.0, 0.3, 10.0), 0.0), "se alarga por tramos")
	var points := s.chain_points("belt")
	check(points.size() == 3 and points[1].distance_to(points[0]) <= 6.3 and points[2].distance_to(points[1]) <= 6.3, "de hasta 6 m")

	s.hopper_kg = 10000.0
	check(s.feed_belt(true, false) == 7200.0 and s.hopper_kg == 2800.0 and s.belt_kg == 7200.0, "en la tolva cabe un minuto de cinta")
	var money := s.money
	s.tick(1.0)
	check(s.money == money and s.belt_trouble() != "", "sin batería no se mueve")
	s.stock.panel = 20
	for i in 20:
		s.placed.append({kind = "panel", pos = Vector3(-28 + i, 0, 12), tall = 0.9, yaw = 0.0})
	s.battery = 9000.0
	s.active = -1.0
	s.tick(1.0)
	check(absf(s.money - money - 7.5) < 0.01 and absf(s.belt_kg - 7080.0) < 0.1 and absf(s.battery - 8950.0 - s.power()) < 1.0 and s.using() >= 50.0, "lleva 120 kg por segundo, también con el jugador quieto, y gasta energía")
	var copy := GameState.new()
	check(copy.from_dict(s.to_dict().duplicate(true)) and copy.belt_kg == s.belt_kg and copy.chain_points("belt") == s.chain_points("belt"), "se guarda")
	s.field.pile(points[2] - Vector3(1, 0, -1), 9000.0)
	money = s.money
	s._run_belt(1.0)
	check(s.money == money and "arena" in s.belt_trouble(), "si la arena la tapa, se para")
	var owed := s.belt_value
	s.take_belt()
	check(s.belt().size() == 1 and s.stock.belt == 2 and s.belt_kg > 0.0, "se recoge desde la punta")
	s.take_belt()
	check(s.belt().is_empty() and s.belt_kg == 0.0 and absf(s.money - money - owed) < 0.01, "con el último tramo se cobra lo que quedaba")

	s.place("belt", Vector3(9.0, 0.3, 14.0), 0.0)
	s.double_sales = 1
	s.pack_kg = 30.0
	s.load_kg = 40.0
	check(s.feed_belt(false, true) == 70.0 and s.pack_kg == 0.0 and s.load_kg == 0.0 and absf(s.belt_value - 8.75) < 0.01 and s.double_sales == 0, "la brújula también vale por la cinta")
	money = s.money
	s._run_belt(5.0)
	check(absf(s.money - money - 8.75) < 0.01 and s.belt_kg == 0.0 and not s.belt_running(), "y al vaciarse, descansa")
	var old := s.to_dict().duplicate(true)
	old.version = 17
	old.placed = []
	old.stock.erase("belt")
	old.levels.erase("belt_motor")
	old.erase("belt_kg")
	old.erase("belt_value")
	s = GameState.new()
	check(s.from_dict(old) and s.stock.belt == 0, "se convierte una partida de la versión 17")


func _test_deck() -> void:
	var s := GameState.new()
	s.removed = 2000.0
	s.next_stage()
	s.placed.append({kind = "panel", pos = Vector3(20, 0, 12), tall = 0.9, yaw = 0.0})
	s.weather.wet = 1.0
	s.battery = 1.0
	var room := s.battery_size()
	var speed := s.drive_speed()
	check(s.shovel_kg() < 4.0 and s.vacuum_trouble() != "", "mojada, frena")
	for crate in s.loose.slice(-4):
		check(s.field.inside(crate.pos) and s.field.in_zone(Vector2(crate.pos.x, crate.pos.z)), "los contenedores de la cubierta empiezan enterrados")
	for i in 4:
		check(s.field.inside(GameState.HATCHES[i] + Vector3(0, 0.6, 0)), "las escotillas empiezan enterradas")
		check(s.open_hatch(i) != "" and s.open_hatch(i) == "", "cada escotilla se abre una vez")
	check(s.hatches.size() == 4 and GameState.GIFTS.keys().all(s.has_gift) and s.parts == 3 and s.money == 0.0, "las cuatro dan cosas distintas, y no dinero")
	check(s.battery_size() == room * 2.0 and is_equal_approx(s.drive_speed(), speed * 1.25) and s.shovel_kg() == 4.0 and s.vacuum_trouble() == "", "y todas sirven")

	s.parts = 5
	check(not s.crane_free() and not s.repair_crane(), "con la base enterrada no se repara la grúa")
	s.field.dig(GameState.CRANE + Vector3(-1.2, 2, 0), 60000.0)
	check(s.crane_free(), "se desentierra cavando")
	s.parts = 4
	check(not s.repair_crane(), "faltan piezas")
	s.parts = 6
	check(s.repair_crane() and s.parts == 1 and not s.repair_crane(), "se repara una vez")
	s.removed = 102_000.0
	for i in 50:
		s._start_weather("storm")
		check(s.weather.kg <= 100_000.0 * GameState.STORM_SHARE.y * 0.5 + 0.1, "la grúa deja la tormenta en la mitad")
	var copy := GameState.new()
	check(copy.from_dict(s.to_dict().duplicate(true)) and copy.crane and copy.hatches == s.hatches, "se guarda")
	for stage in [1, 2]:
		var old := (s if stage == 2 else GameState.new()).to_dict().duplicate(true)
		old.version = 18
		old.erase("hatches")
		old.erase("crane")
		old.loose = []
		var back := GameState.new()
		check(back.from_dict(old) and back.loose.size() == (4 if stage == 2 else 0) and back.hatches.is_empty(), "se convierte una partida de la versión 18, etapa %d" % stage)


## Una partida recién llegada a la etapa 3, con la cubierta despejada.
func _at_hull() -> GameState:
	var s := GameState.new()
	s.removed = 2000.0
	s.next_stage()
	for c in s.field.NX * s.field.NZ:
		if s.field.DECK.grow(1.0).has_point(s.field.center_of(c)):
			for y in range(s.field.solid[c], s.field.NY):
				s.field.fill[c * s.field.NY + y] = 0.0
	s.field.replace(s.field.fill)
	s.removed = 500_000.0
	s.next_stage()
	return s


## Deja sin arena un rectángulo hasta una altura.
func _clear(s: GameState, area: Rect2, bottom: float) -> void:
	for c in s.field.NX * s.field.NZ:
		if area.has_point(s.field.center_of(c)):
			for y in range(maxi(s.field.solid[c], roundi((bottom - s.field.origin.y) / s.field.cell)), s.field.NY):
				s.field.fill[c * s.field.NY + y] = 0.0
	s.field.replace(s.field.fill)


func _test_hull() -> void:
	var s := _at_hull()
	check(s.stage == 3 and not s.stage_done(), "se pasa a la etapa 3")
	check(absf(s.field.surface(Vector3(0, 0, -8)) + 5.0) < 0.6 and s.field.inside(Vector3(0, -12, -8)), "las bodegas empiezan llenas")
	check(is_equal_approx(s.field.surface(Vector3(6, 0, -8)), -5.0) and not s.field.inside(Vector3(6, -12, -8)), "y el casco no tiene arena dentro")
	var reachable := 0.0
	for c in s.field.NX * s.field.NZ:
		if s.field.in_zone(s.field.center_of(c)):
			for y in s.field.NY:
				reachable += s.field.fill[c * s.field.NY + y] * s.field.kg_per_block
	check(reachable > 49_500_000.0 * 1.2, "hay arena de sobra para la meta: %.0f t" % (reachable / 1000))
	check(not s.open_gate(0) and s.gates.is_empty(), "tapada, la compuerta no se abre")
	_clear(s, Rect2(-20, -20, 13, 24), -17.0)
	var all := s.field.total_kg()
	var hold := s.field.surface(Vector3(-3, 0, -8))
	check(s.open_gate(0) and not s.open_gate(0), "despejada, se abre una vez")
	for i in 3000:
		s.field.settle()
	check(s.field.surface(Vector3(-3, 0, -8)) < hold - 2.0 and s.field.surface(Vector3(-9, 0, -8)) > -16.0, "la arena de la bodega sale sola")
	check(absf(s.field.total_kg() - all) < all * 0.000001, "sin perder ni un kilo")
	var copy := GameState.new()
	check(copy.from_dict(s.to_dict().duplicate(true)) and copy.gates == [0] and copy.field.solid == s.field.solid and copy.field.fill == s.field.fill, "se guarda con la compuerta abierta")
	check(not s.repair_engine() and not s.engine_free(), "el motor empieza enterrado")
	_clear(s, Rect2(7, -4, 10, 14), -12.0)
	var worth := 0
	for drop in s.loose:
		if drop.pos.y < -10.0:
			worth += GameState.ITEMS[drop.item].parts
	check(s.engine_free() and not s.repair_engine() and worth >= GameState.ENGINE_PARTS, "en las bodegas hay piezas para repararlo")
	s.parts = GameState.ENGINE_PARTS
	check(s.repair_engine() and s.parts == 0 and s.power() == 4000.0 and s.battery_size() == 800_000.0, "y reparado da energía")
	s.active = -1.0
	s.tick(1.0)
	check(s.battery == 4000.0, "también con el jugador quieto")
	var old := GameState.new().to_dict().duplicate(true)
	old.version = 20
	for key in ["gates", "engine", "hold_motors", "hold_levers", "wells"]:
		old.erase(key)
	for id in ["pump", "turbo_pump", "ship_motor", "ship_turbo"]:
		old.stock.erase(id)
	for id in ["turbo_vacuum", "cannon", "quaker", "pump_power", "auger", "drone"]:
		old.levels.erase(id)
	check(GameState.new().from_dict(old), "se convierte una partida de la versión 20")


func _test_pumps() -> void:
	var s := GameState.new()
	s.money = 1_000_000.0
	for id: String in ["pump_power", "drone", "turbo_vacuum", "cannon", "quaker"]:
		check(not s.buy(id), "antes de la etapa 3 no se vende: " + id)
	for id: String in ["pump", "turbo_pump", "ship_motor", "ship_turbo"]:
		check(not s.buy_buildable(id), "ni esto: " + id)
	seed(5)
	s = _at_hull()
	s.money = 1_000_000.0
	check(s.missing("pump_power") == "pump" and s.buy_buildable("pump") and s.buildable_cost("pump") == 32_000.0 and s.buy_buildable("turbo_pump"), "cada bomba encarece la siguiente")
	var here := Vector3(-18, s.field.surface(Vector3(-18, 0, 0)), 0)
	var there := Vector3(18, s.field.surface(Vector3(18, 0, -20)), -20)
	check(not s.fit("pump", here) and not s.drill(here, 1.0), "sin pozo no cabe, y sin barrena no hay pozo")
	check(s.buy("auger") and not s.drill(here, 1.0), "la barrena necesita batería")
	s.battery = 100_000.0
	check(s.drill(here, 11.0) and not s.fit("pump", here) and s.battery == 83_500.0, "a medias tampoco cabe, y gasta")
	check(s.drill(here, 2.0) and not s.drill(here, 1.0) and s.wells.size() == 1 and s.wells[0].depth == 6.0, "a los 6 m está listo")
	check(not s.drill(Vector3(6, -4.9, -14), 1.0), "en la chapa no se perfora")
	check(s.place("pump", here, 0.0) and s.wells.is_empty(), "y la bomba cabe")
	s.take(s.placed[0])
	check(s.wells.size() == 1 and s.place("pump", here, 0.0), "al recogerla queda el pozo")
	check(s.drill(there, 12.0) and s.place("turbo_pump", there, 0.0), "cada bomba, en su pozo")
	s.battery = 0.0
	var pump: Dictionary = s.placed[0]
	var removed := s.removed
	var money := s.money
	var digs := s.digs
	s._run_pumps(1.0)
	check(s.removed == removed and s.pumping() == 0.0 and "batería" in s.pump_trouble(pump), "sin batería no bombean")
	s.battery = 5000.0
	s.tool_left = 0.0 # la barrena ya paró
	check(s.pumping() == 4000.0 and s.using() == 1400.0, "1.000 y 3.000 kg por segundo, y gastan")
	s._run_pumps(1.0)
	check(absf(s.removed - removed - 4000.0) < 1.0 and absf(s.money - money - 250.0) < 0.1 and s.battery == 3600.0 and s.digs == digs, "la arena se vende sola")
	pump.broken = true
	s.placed[1].broken = false
	check(s.pumping() == 3000.0, "atascada no saca")
	s.levels.drone = 1
	check(s.drone_job() == pump.pos, "el dron va a la atascada")
	for i in 31:
		s.battery = 1000.0
		s._run_drone(1.0)
	check(not pump.broken and s.drone_job() == GameState.NOWHERE, "y la arregla")
	_clear(s, Rect2(-40, -14, 33, 28), -18.0)
	pump.wait = 0.0
	s._run_pumps(0.1)
	check(pump.dry and "no queda" in s.pump_trouble(pump), "sin arena alrededor, avisa")
	s.take(pump)
	check(s.wells.is_empty(), "y ese pozo ya no sirve")

	# Las bombas del barco: un motor por bodega.
	s.placed.clear()
	for i in 3:
		check(s.buy_buildable("ship_motor"), "se compra un motor")
	check(s.buy_buildable("ship_motor") and not s.buy_buildable("ship_motor"), "solo hacen falta 4")
	s.pull_lever(0)
	check(not s.hold_levers[0] and s.install_motor(0) and s.hold_motors[0] == "ship_motor" and s.stock.ship_motor == 3 and not s.install_motor(0) and s.owned("ship_motor") == 4, "sin motor no hay palanca")
	s.battery = 5000.0
	check(s.pumping() == 0.0, "instalado, espera a la palanca")
	s.pull_lever(0)
	check(s.pumping() == 1000.0, "que la enciende")
	var hold := s.hold_kg(0)
	removed = s.removed
	money = s.money
	s.hold_wait = 0.0
	s._run_pumps(0.1)
	check(absf(hold - s.hold_kg(0) - 1000.0) < 1.0 and absf(s.removed - removed - 1000.0) < 1.0 and absf(s.money - money - 62.5) < 0.1, "vacía su bodega y se vende")
	check(s.buy_buildable("ship_turbo") and s.install_motor(0) and s.stock.ship_motor == 4 and s.pumping() == 3000.0, "el turbo saca el triple y devuelve el normal")
	var copy := GameState.new()
	check(copy.from_dict(s.to_dict().duplicate(true)) and copy.hold_motors == s.hold_motors and copy.hold_levers == s.hold_levers, "se guarda")
	_clear(s, s.field.HOLDS[0], -16.0)
	s.hold_wait = 0.0
	s._run_pumps(0.1)
	check(not s.hold_levers[0], "vacía, la palanca salta sola")

	var old := s.to_dict().duplicate(true) # con el tren
	old.version = 21
	old.money = 100.0
	for id in ["pump", "turbo_pump", "ship_motor", "ship_turbo"]:
		old.stock.erase(id)
	old.stock.rail = 1
	old.levels.erase("pump_power")
	old.levels.erase("auger")
	old.erase("wells")
	old.levels.merge({train = 1, wagons = 2, loader = 1})
	old.placed = [{kind = "rail", pos = Vector3.ZERO, tall = 0.9, yaw = 0.0}, {kind = "lamp", pos = Vector3.ZERO, tall = 0.8, yaw = 0.0}]
	s = GameState.new()
	check(s.from_dict(old) and s.placed.size() == 1 and s.money == 100.0 + 500.0 + 6000.0 + 120_000.0 + 15_000.0, "del tren se devuelve lo pagado")


func _test_grid() -> void:
	var s := GameState.new()
	s.money = 5000.0
	check(not s.buy("grid"), "la red espera a la etapa 3")
	s = _at_hull()
	s.money = 5000.0
	check(s.battery_size() == 0.0 and s.buy("grid") and s.money == 3500.0, "y ahí se contrata")
	s._run_grid(0.1)
	check(s.battery == 20_000.0 and is_equal_approx(s.grid_bill(), 1200.0), "hay un cargo fijo, llena una reserva, y la apunta")
	s.battery -= 1000.0
	s._run_grid(0.1)
	check(s.battery == 20_000.0 and is_equal_approx(s.grid_bill(), 1210.0), "1.000 W cuestan $ 10 por segundo")
	s.placed.append({kind = "turbine", pos = Vector3(-30, 0.0, 12), tall = 3.0, yaw = 0.0})
	s.placed[0].pos.y = s.field.surface(s.placed[0].pos)
	s.weather.kind = "storm"
	s.weather.left = 1000.0
	s.active = 0.0
	s.tick(1.0)
	check(is_equal_approx(s.grid_bill(), 1210.0) and absf(s.battery - 20_090.0) < 0.1, "lo de los molinos no se paga, y carga con el jugador quieto")
	s.time = GameState.DAY_SECONDS * (1.0 + GameState.GRID_BILL_HOUR - GameState.START_HOUR) - 0.5
	check(not s._run_grid(0.1) and s.money == 3500.0, "antes del amanecer no cobran")
	s.time += 1.0
	check(s._run_grid(1.0) and is_equal_approx(s.money, 2290.0) and s.grid_joules == 0.0 and not s._run_grid(0.1), "al amanecer, una vez")
	s.grid_joules = 400_000.0
	check(s._run_grid(1.0) and s.money == 0.0 and is_equal_approx(s.grid_debt, 2710.0) and not s.grid_on(), "sin dinero, cortan la luz")
	s.battery = 0.0
	s.money = 3000.0
	s.time += 10.0
	var copy := GameState.new()
	check(copy.from_dict(s.to_dict().duplicate(true)) and copy.grid_debt == s.grid_debt, "la deuda se guarda")
	s._run_grid(0.1)
	check(is_equal_approx(s.money, 290.0) and s.grid_on() and s.battery == 20_000.0, "al pagarla, vuelve")
	var old := s.to_dict().duplicate(true)
	old.version = 22
	for key in ["grid_joules", "grid_debt"]:
		old.erase(key)
	old.levels.erase("grid")
	old.levels.tarp = 2
	old.money = 10.0
	copy = GameState.new()
	check(copy.from_dict(old) and not copy.levels.has("tarp") and absf(copy.money - 18.1) < 0.01, "se convierte una partida de la versión 22, y se devuelve lo pagado por la lona")
	s.grid_joules = 0.0
	s.money = 5000.0
	s.time += GameState.DAY_SECONDS
	s.time -= s.time - floorf(s.time / GameState.DAY_SECONDS) * GameState.DAY_SECONDS
	s.time += GameState.DAY_SECONDS * (1.0 + GameState.GRID_BILL_HOUR - GameState.START_HOUR)
	check(s._run_grid(1.0) and s.money == 4000.0, "sin gastar nada, se paga el cargo fijo")


func _test_economy() -> void:
	var s := GameState.new()
	var last := 0.0 # lo más caro de la maquinaria
	for id: String in GameState.MACHINES:
		last = maxf(last, s._cost_of(id, GameState.UPGRADES[id].max - 1) if id in s.levels else s.buildable_cost(id))
		check(GameState.FROM_STAGE[id] == 2, "la maquinaria es de la etapa 2: " + id)
	for id: String in GameState.PUMP_GOODS:
		check(GameState.FROM_STAGE[id] == 3 and (s.cost(id) if id in s.levels else s.buildable_cost(id)) > last, "las bombas cuestan más que toda la maquinaria: " + id)
	for id: String in ["turbo_vacuum", "cannon", "quaker"]:
		check(s.cost(id) < s.buildable_cost("ship_motor"), "y lo manual, menos que las bombas: " + id)


func _test_big_tools() -> void:
	var s := _at_hull()
	s.money = 1_000_000.0
	var spot := _at(s, 12, -20)
	check(s.buy("turbo_vacuum") and s.stat("vacuum") == 600.0 and s.pack_size() == 9000.0 and s.has("vacuum"), "la aspiradora industrial se tiene sin la otra")
	s.barrow_pos = Vector3(60, 0, 10)
	s.battery = 1000.0
	check(absf(s.suck(spot, 0.1) - 60.0) < 0.1 and absf(s.battery - 910.0) < 0.1, "y aspira 600 kg por segundo")
	check(s.blast(spot) == 0.0, "sin tenerlo no hay cañonazo")
	check(s.buy("cannon") and s.blast(spot) == 0.0, "ni sin batería")
	s.battery = 5000.0
	var removed := s.removed
	var pack := s.pack_kg
	var money := s.money
	check(absf(s.blast(spot) - 3000.0) < 1.0 and s.removed > removed + 2900.0 and s.pack_kg == pack and s.money == money and s.battery == 2000.0, "el cañón quita 3 t que no se venden")
	_clear(s, Rect2(12, -30, 12, 20), -8.0)
	for i in 2000:
		s.field.settle()
	var high := s.field.surface(Vector3(27, 0, -20))
	check(s.buy("quaker") and not s.hammer(Vector3(24, -4, -20)), "el martillo también pide batería")
	s.battery = 4000.0
	check(s.hammer(Vector3(24, -4, -20)), "y con ella golpea")
	var before := s.field.total_kg()
	var fallen := s.field.version
	for i in 250:
		s.tick(1.0 / 60)
	check(s.quake.left <= 0.0 and s.field.version > fallen + 50 and s.field.surface(Vector3(27, 0, -20)) <= high and absf(s.field.total_kg() - before) < before * 0.000001, "las cuestas caen sin perder arena")


func _test_relics() -> void:
	var s := GameState.new()
	s.loose.clear()
	s.removed = 490.0
	s.dig(_at(s, 1, 5))
	check(s.loose.is_empty(), "antes de los 500 kg no hay hallazgos")
	s.removed = 1600.0 # le tocan los tres
	for i in 3:
		for j in 3:
			s.load_kg = 0.0
			s.dig(_at(s, 1, 5))
		check(s.loose.size() == 1 and s.loose[0].item in GameState.RELICS, "asoman de uno en uno")
		var copy := GameState.new()
		check(copy.from_dict(s.to_dict()) and copy.loose == s.loose and copy.perks == s.perks, "y se guardan")
		s.pick_up(s.loose[0])
		check(s.held_item == "" and s.perks.size() == i + 1, "dan su ayuda sin ocupar las manos")
	s.load_kg = 0.0
	s.dig(_at(s, 1, 5))
	check(s.loose.is_empty() and GameState.RELICS.keys().all(func(id: String) -> bool: return id in s.perks) and s.money == 0.0, "son tres distintos y no dan dinero")

	for i in 11:
		s.load_kg = 40.0
		var pays := 5.0 if i < 10 else 2.5
		check(absf(s.sand_value(40.0) - pays) < 0.01 and absf(s.sell_sand() - pays) < 0.01, "la brújula dobla 10 ventas, y la 11 ya no")
		s.sell_sand() # sin arena no gasta ninguna
	s.levels.vacuum = 1
	check(absf(s.resale("vacuum") - 11.0) < 0.01, "la placa sube el reciclaje al 50 %")
	check(s.tool_use("vacuum") == 150.0 and s.tool_energy("motor") == 75.0 and s.scoop_energy() == 200.0, "la dinamo deja el gasto en la mitad")
	var old := s.to_dict().duplicate(true)
	old.version = 15
	old.erase("perks")
	old.erase("double_sales")
	s = GameState.new()
	check(s.from_dict(old) and s.perks.is_empty(), "se convierte una partida de la versión 15")


func _test_excavator() -> void:
	var s := GameState.new()
	s.money = 1000.0
	check(not s.can_buy("excavator"), "en la etapa 1 no hay excavadora")
	s.removed = 2000.0
	s.next_stage()
	check(not s.can_buy("hopper") and s.scoop(_at(s, 3, -20)) == 0.0, "sin excavadora no hay tolva ni paladas")
	check(s.buy("excavator") and s.can_buy("hopper"), "se compra en la etapa 2")
	var all := s.field.total_kg()
	check(absf(s.scoop(_at(s, 3, -20)) - 150.0) < 0.1 and absf(s.removed - 2150.0) < 0.1, "la primera palada mueve 150 kg, lejos de la carretilla")
	check(s.scoop_seconds() == GameState.SCOOP_SECONDS_FLAT, "sin batería va despacio")
	s.battery = 500.0
	check(s.scoop_seconds() == GameState.SCOOP_SECONDS, "con batería, no")
	s.scoop(_at(s, 3, -20))
	check(absf(s.battery - 100.0) < 0.1, "y la gasta")
	for i in 10:
		s.scoop(_at(s, 3, -20))
	check(s.hopper_full() and absf(s.hopper_kg - 1200.0) < 0.1 and s.scoop(_at(s, 3, -20)) == 0.0, "con la tolva llena se detiene")
	check(absf(s.field.total_kg() + 1200.0 - all) < 2.0, "la tolva lleva justo lo que falta")
	var money := s.money
	check(absf(s.sell_hopper() - 75.0) < 0.01 and s.hopper_kg == 0.0 and absf(s.money - money - 75.0) < 0.01, "1.200 kg se venden por $ 75")
	s.excavator_pos = _at(s, 3, -30)
	s.field.pile(s.excavator_pos, 9000.0)
	check(s.excavator_buried(), "la arena puede enterrarla")
	s.field.dig(s.excavator_pos + Vector3(0, 1, 0), 20000.0)
	for i in 120:
		s.tick(1.0 / 60)
	check(not s.excavator_buried(), "y se desentierra cavando")


## Vende lo que ya tiene sustituta.
func _sell_old(s: GameState) -> void:
	for id: String in GameState.UPGRADES:
		if s.levels[id] > 0 and s.outdated(id):
			s.sell_tool(id)


## La etapa 2 con números: paladas de verdad, y el tiempo de conducir según la distancia al kiosko.
func _simulate_deck() -> void:
	seed(7)
	var s := GameState.new()
	s.removed = 2000.0
	s.next_stage()
	s.money = 10.0
	s.perks = GameState.RELICS.keys() # llega con los hallazgos de la etapa 1
	s.levels.merge({shovel = 3, wide_shovel = 3, barrow = 3}, true)
	var seconds := 0.0
	var digs := 0
	var first := 0.0
	var waited := 0.0
	var bought := []
	var spots: Array[int] = []
	for c in s.field.NX * s.field.NZ:
		var p := s.field.center_of(c)
		if s.field.DECK.grow(1.0).has_point(p) and (absf(p.x) > 3.0 or p.y < -3.0):
			spots.append(c)
	while not s.stage_done() and seconds < 3.0 * 3600:
		if s.removed > 100_000.0 * (s.hatches.size() + 0.5) and s.hatches.size() < 4: # las destapa según avanza
			s.open_hatch(s.hatches.size())
		if not s.has("excavator"): # con la carretilla
			s.money += s.stat("barrow") * GameState.PRICE
			seconds += s.stat("barrow") / s.shovel_kg() * 0.35 + 40.0 / GameState.PUSH_SPEED + 6.0
			first = seconds
		else:
			var best := spots[0]
			for c in spots: # lo más alto, y a igual altura lo más cercano
				if s.field.top(c) + s.field.center_of(c).y * 0.03 > s.field.top(best) + s.field.center_of(best).y * 0.03:
					best = c
			var p := s.field.center_of(best)
			var way := 18.0 - p.y
			var sections := s.belt().size()
			if sections > 0: # hasta la punta de la cinta, y descarga a distancia
				way = maxf(1.0, absf(p.y - (19.0 - 6.0 * sections)) - 5.0)
			var started := seconds
			while not s.hopper_full():
				var at := Vector3(p.x, s.field.surface(Vector3(p.x, 0, p.y)) - 0.3, p.y)
				seconds += s.scoop_seconds() + 0.4 # apuntar
				s.battery = minf(s.battery_size(), s.battery + s.battery_size() / GameState.BATTERY_SECONDS * 0.45 * 1.6)
				if s.scoop(at) == 0.0:
					break
				digs += 1
			for i in 10:
				s.field.settle()
			seconds += 2.0 * way / s.drive_speed() + (3.0 if sections > 0 else 6.0)
			s.battery = minf(s.battery_size(), s.battery + s.battery_size() / GameState.BATTERY_SECONDS * 0.45 * way / s.drive_speed())
			if sections > 0:
				s._run_belt(seconds - started)
				var kg := s.hopper_kg
				if kg > s.funnel_size() - s.belt_kg: # espera a que haya sitio
					var pause := (kg - s.funnel_size() + s.belt_kg) / s.stat("belt_motor") + 0.1
					waited += pause
					seconds += pause
					s.battery = maxf(s.battery, s.belt_watts() * pause * 1.1)
					s._run_belt(pause)
				s.feed_belt(true, false)
			else:
				s.sell_hopper()
		for i in 3: # lo más barato primero; un panel si la batería se queda corta
			if s.has("excavator") and (s.battery_size() / GameState.BATTERY_SECONDS) < 900.0 and s.money >= s.buildable_cost("panel") and s.buildable_cost("panel") < 10.0 + 0.2 * s.money:
				s.buy_buildable("panel")
				s.placed.append({kind = "panel", pos = Vector3(-28 + s.placed.size(), 0, 12), tall = 0.9, yaw = 0.0})
				s.stock.panel = 0
			if s.has("excavator") and s.belt().size() < 6 and s.money >= 3.0 * s.buildable_cost("belt"):
				s.buy_buildable("belt")
				s.stock.belt = 0
				s.placed.append({kind = "belt", pos = Vector3(26, 0, 14.0 - s.belt().size() * 4), tall = 0.9, yaw = 0.0}) # a un lado, donde no la tapa la arena
			var id := ""
			for other: String in GameState.MACHINES:
				if other in s.levels and s.can_buy(other) and not s.outdated(other) and (not id or s.cost(other) < s.cost(id)):
					id = other
			if id:
				s.buy(id)
				bought.append(roundi(seconds / 60))
				_sell_old(s)
				seconds += 4.0
	print("Etapa 2: excavadora a los %.0f min, %d paladas, %d viajes, %.0f min, niveles %s, %d paneles y tramos, esperando a la cinta %.0f s, $%.0f, compras en los minutos %s" % [first / 60, digs, s.trips, seconds / 60, GameState.MACHINES.map(func(id: String) -> int: return s.levels.get(id, 0)), s.placed.size(), waited, s.money, bought])
	check(s.stage_done() and seconds > 35 * 60 and seconds < 70 * 60, "la etapa 2 debe durar entre 35 y 70 minutos")


## Cava por x, de lado a lado width palas. Devuelve los kg.
func _tunnel(s: GameState, width: int) -> float:
	var kg := 0.0
	for i in 14:
		for w in width:
			kg += s.field.dig(Vector3(8.0 + i * 0.25, -2, 9 + (w - (width - 1) / 2.0) * 0.6), 2.5).x
		for k in 10:
			s.field.settle()
	for i in 900:
		s.field.settle()
	return kg


## Tramos del túnel que siguen abiertos con el suelo entero encima, de 5.
func _open(s: GameState) -> int:
	var open := 0
	for i in 5:
		var point := Vector3(8.6 + i * 0.5, -2, 9)
		if not s.field.inside(point) and s.field.surface(point) > -0.25:
			open += 1
	return open


## Un hueco de 7 × 7 bloques bajo un techo de 3, en terreno llano alrededor de (10, 9).
func _hollow(f: GameState.SandField) -> void:
	var blocks := f.fill.duplicate()
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var c := f.column(Vector3(10 + dx * 0.25, 0, 9 + dz * 0.25))
			for y in range(f.GROUND - 7, f.GROUND - 3):
				blocks[c * f.NY + y] = 0.0
	f.replace(blocks)
	for i in 200:
		f.settle()


func _at(s: GameState, x: float, z: float) -> Vector3:
	return Vector3(x, s.field.surface(Vector3(x, 0, z)), z)


## Mayor pendiente entre columnas vecinas con arena, fuera del puente.
func _steepest(s: GameState) -> float:
	var f := s.field
	var worst := 0.0
	for c in f.NX * (f.NZ - 1):
		for other in [c + 1, c + f.NX]:
			if c % f.NX < f.NX - 1 and f.solid[c] == 0 and f.solid[other] == 0:
				worst = maxf(worst, absf(f.top(c) - f.top(other)) / f.cell)
	return worst


func _pass(s: GameState, seconds: float) -> int:
	s.touch()
	return 1 if s.tick(seconds) in ["rain", "warning"] else 0


func _highest(s: GameState, near_barrow: bool) -> Vector3:
	var f := s.field
	var best := s.barrow_pos
	var top := -9.0
	for z in range(24, 88): # la zona de la duna
		for x in range(32, 96):
			var c := z * f.NX + x
			var height := f.top(c)
			if height > top and f.fill[c * f.NY + f.top_row[c]] > 0.0:
				var p := f.center_of(c)
				var point := Vector3(p.x, height, p.y)
				if not near_barrow or s.barrow_near(point):
					top = height
					best = point
	return best


## La etapa 3 con bombas dentro y fuera, que se mueven cuando acaban, y la excavadora mientras tanto.
func _simulate_hull() -> void:
	seed(11)
	var s := _at_hull()
	s.money = 9000.0
	s.buy("grid") # sin paneles ni molinos: toda la energía se paga
	var paid := 0.0
	var cut := 0.0
	s.levels.merge({excavator = 6, hopper = 3, tracks = 3, belt_motor = 3}, true)
	var seconds := 0.0
	var moves := 0
	var mine := 0.0
	var stopped := 0.0
	var peak := 0.0
	var bought := []
	var sites := []
	for z: float in [4, -12, -28, -44, -56]:
		for x: float in [-16.0, 16.0]:
			sites.append(Vector2(x, z))
	sites.append(Vector2(0, -50))
	while not s.stage_done() and seconds < 5.0 * 3600:
		s.time += 1.0
		s.battery = maxf(0.0, s.battery - 550.0) # la excavadora y las luces
		if s._run_grid(1.0):
			paid += s.last_bill
		cut += 0.0 if s.grid_on() else 1.0
		s._run_pumps(1.0)
		s._run_drone(1.0)
		for thing in s.placed:
			if thing.broken:
				stopped += 1.0
				if randf() < 0.03: # va el jugador
					s.unclog(thing)
			elif thing.dry and randf() < 0.02: # perfora otro pozo y la lleva adonde quede más alta la arena
				var best: Vector2 = sites[0]
				for site: Vector2 in sites:
					if s.field.top(s.field.column(Vector3(site.x, 0, site.y))) > s.field.top(s.field.column(Vector3(best.x, 0, best.y))):
						best = site
				thing.pos = Vector3(best.x, 0, best.y)
				thing.dry = false
				moves += 1
		if fmod(seconds, 10.0) < 1.0: # la excavadora, unos 0,8 t/s contando los viajes
			var spot := Vector3(12, 0, -10 - fmod(seconds / 60.0, 30.0))
			var got := s.field.dig(Vector3(spot.x, s.field.surface(spot) - 0.3, spot.z), 8000.0)
			s.removed += got.y
			mine += got.y
			s.money += got.x * GameState.PRICE
		for i in 2:
			s.field.settle()
		s._drop_placed(1.0)
		seconds += 1.0
		peak = maxf(peak, s.pumping())
		if fmod(seconds, 1200.0) == 0.0:
			print("  %d min: %.0f t, $%.0f, %.0f kg/s, tarda %d s" % [seconds / 60, s.removed / 1000, s.money, s.pumping(), Time.get_ticks_msec() / 1000])
		var next := "" # lo más barato
		for id: String in ["turbo_vacuum", "cannon", "quaker"] + GameState.PUMP_GOODS:
			if id in GameState.PUMPS and not s.has("auger"):
				continue
			var price := s.cost(id) if id in s.levels else s.buildable_cost(id)
			var most: bool = s.levels[id] >= (GameState.UPGRADES[id].max if id in GameState.PUMP_GOODS else 1) if id in s.levels else s.owned(id) >= 4 or id == "ship_turbo" and "" in s.hold_motors
			if not s.locked(id) and not most and (not next or price < (s.cost(next) if next in s.levels else s.buildable_cost(next))):
				next = id
		if next in s.levels and s.can_buy(next):
			s.buy(next)
			bought.append("%s %d" % [next, seconds / 60])
		elif next in s.stock and s.buy_buildable(next):
			bought.append("%s %d" % [next, seconds / 60])
			if next in GameState.SHIP_MOTORS:
				var i := s.hold_motors.find("" if next == "ship_motor" else "ship_motor")
				s.install_motor(i)
				s.hold_levers[i] = true
			else:
				var site: Vector2 = sites[s.placed.size() % sites.size()]
				s.stock[next] = 0
				s.placed.append({kind = next, pos = Vector3(site.x, 0, site.y), tall = 1.6, yaw = 0.0, broken = false, dry = false, wait = 1.0, fix = 0.0})
	print("Etapa 3: %.0f t en %.0f min, la excavadora quitó el %.0f %%, hasta %.0f kg/s, %d cambios de sitio, %.0f min de atascos, $%.0f, luz $%.0f y %.0f min cortada, compras %s" % [s.removed / 1000, seconds / 60, 100.0 * mine / (s.removed - 500_000.0), peak, moves, stopped / 60, s.money, paid, cut / 60, bought])
	check(s.stage_done() and seconds > 60 * 60 and seconds < 150 * 60, "la etapa 3 debe durar entre 60 y 150 minutos")


## Acaba la etapa 3 con el casco despejado y pasa a la 4.
func _at_canal() -> GameState:
	var s := _at_hull()
	_clear(s, Rect2(-18, -45, 36, 58), -17.0)
	for i in 1500:
		s.field.settle()
	s.removed = 50_000_000.0
	s.next_stage()
	return s


func _test_canal() -> void:
	seed(4)
	var s := _at_hull()
	s.money = 10_000_000.0
	for id in ["hose", "blast_power", "dredge", "pipeline"]:
		check(not s.buy(id), "espera a la etapa 4: " + id)
	s = _at_canal()
	s.money = 10_000_000.0
	check(s.stage == 4 and s.goal() == GameState.TOTAL_KG and not s.stage_done(), "la etapa 4 llega a los mil millones")
	check(is_equal_approx(s.field.surface(Vector3(6, 0, -14)), -5.0) and s.field.surface(Vector3(14, 0, -16)) < -8.0 and absf(s.field.surface(Vector3(0, 0, -120))) < 0.01, "la cubierta y lo cavado siguen en su sitio, y el canal está sin tocar")
	var sand := 0.0
	for c in s.field.NX * s.field.NZ:
		if s.field.CANAL.has_point(s.field.center_of(c)):
			for y in s.field.NY:
				if s.field.origin.y + y * s.field.cell >= s.field.CANAL_FLOOR:
					sand += s.field.fill[c * s.field.NY + y] * s.field.kg_per_block
	print("En el canal hay %.0f t hasta los 24 m; hacen falta 950.000, contando lo que cae de los lados" % (sand / 1000))
	check(s.water_at(Vector3(0, -12, -100)) == s.WATER and s.water_at(Vector3(0, -12, -20)) == -INF and GameState.new().water_at(Vector3.ZERO) == -INF, "hay agua en el canal, no en las bodegas")

	var far := Vector3(0, -0.1, -100)
	var removed := s.removed
	var money := s.money
	check(s.spray(far, 1.0) == 0.0 and s.buy("hose") and s.spray(far, 1.0) == 0.0, "el cañón de agua necesita batería")
	money = s.money
	s.battery = 5000.0
	check(absf(s.spray(far, 1.0) - 60_000.0) < 10.0 and absf(s.removed - removed - 60_000.0) < 10.0 and s.money == money and s.battery < 5000.0, "se lleva 60 t por segundo, que cuentan y no se venden")

	check(s.buy_buildable("charge") and s.buy_buildable("charge") and s.fit("charge", far).is_empty(), "la carga pide un pozo")
	var spots := [Vector3(-10, 0, -100), Vector3(-10, 0, -112)]
	for spot: Vector3 in spots:
		s.wells.append({pos = Vector3(spot.x, s.field.surface(spot), spot.z), depth = 6.0})
		check(s.place("charge", s.wells[-1].pos, 0.0), "y ahí cabe")
	s.take(s.placed[0])
	check(s.stock.charge == 1 and s.wells.size() == 1 and s.place("charge", s.wells[0].pos, 0.0), "se puede recoger")
	removed = s.removed
	s._run_charges(100.0)
	check(s.placed.size() == 2, "sin encenderla no explota")
	s.light_fuse(s.placed[0])
	s._run_charges(7.0)
	check(s.placed.size() == 2 and s.booms.is_empty(), "da tiempo a alejarse")
	s._run_charges(1.5)
	check(s.placed.size() == 1 and s.booms.size() == 1 and absf(s.removed - removed - 2_000_000.0) < 100.0, "quita 2.000 t")
	s._run_charges(0.5)
	check(s.placed.is_empty() and s.booms.size() == 2, "y enciende la de al lado")

	s = _at_canal()
	s.money = 10_000_000.0
	s.battery = 1_000_000.0
	check(s.buy("dredge"), "se compra la draga")
	s.dredge_pos.z = -190.0
	var from := s.dredge_pos
	_fill_canal(s)
	s._run_dredge(1.0)
	check(s.dredge_goal == GameState.NOWHERE and "espera" in s.dredge_trouble() and s.dredge_pos == from, "sin camino abierto no hace nada")
	_clear(s, Rect2(-10, -196, 20, 14), -12.0)
	removed = s.removed
	money = s.money
	for i in 5:
		s._run_dredge(1.0)
	check(s.removed - removed > 100_000.0 and s.money > money + 5000.0 and s.dredge_trouble() == "", "donde se ha bajado la arena, la saca y la vende")
	check(s.stat("pipeline") == 0.0 and s.pump_rate("pump") == 1000.0 and s.buy("pipeline") and s.pump_rate("pump") == 2000.0, "la tubería dobla las bombas")
	money = s.money
	s._pump_out(Vector3(0, -1, -80), 2000.0, 0.0, 1.0 / s.pipe_share())
	check(absf(s.money - money - 62.5) < 0.5, "y se cobra lo mismo que sin ella")

	var copy := GameState.new()
	check(copy.from_dict(s.to_dict().duplicate(true)) and copy.stage == 4 and copy.dredge_pos == s.dredge_pos and copy.field.fill == s.field.fill, "se guarda")
	check(not s.sail(), "la última pared espera a la meta")
	s.removed = GameState.TOTAL_KG
	s.placed.append({kind = "lamp", pos = Vector3(6, -5, -30), tall = 0.8, yaw = 0.0})
	check(s.can_sail() and not s.can_advance() and s.sail() and not s.sail() and s.placed.is_empty() and s.stock.lamp == 1, "y entonces entra el mar, y lo del barco se recoge")
	check(s.field.surface(Vector3(0, 0, -120)) <= -23.0 and s.water_at(Vector3(0, -1, -20)) == s.SEA, "el canal queda abierto e inundado")
	var old := GameState.new().to_dict()
	old.version = 23
	for id in ["hose", "blast_power", "dredge", "pipeline"]:
		old.levels.erase(id)
	old.stock.erase("charge")
	old.erase("dredge_pos")
	old.erase("sailed")
	check(GameState.new().from_dict(old), "se convierte una partida de la versión 23")


## Todo el canal hasta arriba, sin la rampa que deja el casco.
func _fill_canal(s: GameState) -> void:
	for c in s.field.NX * s.field.NZ:
		if s.field.CANAL.has_point(s.field.center_of(c)):
			for y in s.field.GROUND:
				s.field.fill[c * s.field.NY + y] = 1.0 if y >= s.field.solid[c] else 0.0
	s.field.replace(s.field.fill)


## La etapa 4 con lo que se tiene al llegar: el jugador alterna cargas y cañón de agua, y mueve las bombas.
func _simulate_canal() -> void:
	seed(12)
	var s := _at_canal()
	s.money = 300_000.0
	s.levels.merge({grid = 1, pump_power = 2, auger = 2, excavator = 6}, true)
	for i in 7:
		s.placed.append({kind = "pump" if i < 4 else "turbo_pump", pos = Vector3(-12 + i % 3 * 12, 0, -46 - i / 3 * 14), tall = 1.6, yaw = 0.0, broken = false, dry = false, wait = 1.0, fix = 0.0})
	var seconds := 0.0
	var busy := 0.0
	var got := {pumps = 0.0, dredge = 0.0, hose = 0.0, charges = 0.0}
	var bought := []
	var blasts := 0
	var idle := 0.0
	while not s.stage_done() and seconds < 4.0 * 3600:
		seconds += 1.0
		s.time += 1.0
		s._run_grid(1.0)
		var before := s.removed
		s._run_pumps(1.0)
		got.pumps += s.removed - before
		before = s.removed
		s._run_dredge(1.0)
		got.dredge += s.removed - before
		idle += 1.0 if s.has("dredge") and s.dredge_goal == GameState.NOWHERE else 0.0
		busy -= 1.0
		for thing in s.placed:
			if thing.kind in GameState.PUMPS and (thing.broken or thing.dry) and randf() < 0.02:
				s.unclog(thing)
				if thing.dry:
					thing.pos = _high_spot(s)
					thing.dry = false
		if busy <= 0.0:
			var spot := _high_spot(s)
			before = s.removed
			if s.money > s.buildable_cost("charge") and randf() < 0.3 and s.buy_buildable("charge"): # perforar, ponerla y alejarse
				s.stock.charge -= 1
				s._take_quietly(spot - Vector3(0, 5, 0), s.stat("blast_power"))
				s.field.shake(spot, s.BLAST_REACH)
				got.charges += s.removed - before
				blasts += 1
				busy = 30.0
			elif s.has("hose"): # apuntar y moverse se lleva un tercio del tiempo
				s.spray(spot, 0.65)
				got.hose += s.removed - before
		s.field.settle()
		s.field.settle()
		if int(seconds) % 5 == 0:
			for id: String in ["hose", "dredge", "pipeline", "blast_power"]:
				if s.can_buy(id) and s.cost(id) == ["hose", "dredge", "pipeline", "blast_power"].filter(func(other: String) -> bool: return s.levels[other] < GameState.UPGRADES[other].max).map(func(other: String) -> float: return s.cost(other)).min():
					s.buy(id)
					bought.append("%s %d" % [id, seconds / 60])
		if fmod(seconds, 900.0) == 0.0:
			print("  %d min: %.0f t, $%.0f, tarda %d s" % [seconds / 60, s.removed / 1000, s.money, Time.get_ticks_msec() / 1000])
	var all: float = got.values().reduce(func(sum: float, kg: float) -> float: return sum + kg)
	print("Etapa 4: %.0f t en %.0f min; %s; %d cargas, la draga esperó %.0f min, $%.0f, compras %s" % [s.removed / 1000, seconds / 60, got.keys().map(func(id: String) -> String: return "%s %.0f %%" % [id, 100.0 * got[id] / all]), blasts, idle / 60, s.money, bought])
	check(s.stage_done() and seconds > 60 * 60 and seconds < 150 * 60, "la etapa 4 debe durar entre 60 y 150 minutos")


## Lo más alto del canal entre unos cuantos sitios al azar.
func _high_spot(s: GameState) -> Vector3:
	var best := Vector3(0, -99, 0)
	for i in 40:
		var at := Vector3(randf_range(-22, 22), 0, randf_range(-206, -42))
		at.y = s.field.surface(at) - 0.1
		if at.y > best.y:
			best = at
	return best
