extends SceneTree
## godot --headless --path . -s tests/test_main.gd
## Juega la etapa 1, y el paso a la 2, con teclado y ratón simulados. Busca los objetos por el tamaño de su colisión.

const SaveFile = preload("res://model/save_file.gd")
const Settings = preload("res://model/settings.gd")
const COUNTER := Vector3(3.2, 2.8, 0.9)
const BIN := Vector3(2.0, 1.4, 1.2)
const FUNNEL := Vector3(2.0, 1.7, 2.0)
const HATCH := Vector3(1.8, 0.6, 1.8)
const CRATE := Vector3(1.4, 0.9, 0.9)
const ITEM := Vector3(1.1, 1.1, 1.1)
const BARROW := Vector3(1.0, 0.9, 1.4)

var failed := false
var main: Node3D


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FALLA: ", what)
	failed = failed or not ok


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		printerr("FALLA: la prueba no terminó")
		quit(1))
	# Archivos propios de cada ejecución: la partida y los ajustes del jugador no se tocan.
	SaveFile.path = "user://prueba_partida_%d.save" % OS.get_process_id()
	Settings.path = "user://prueba_ajustes_%d.cfg" % OS.get_process_id()
	Settings.system_language = "es"
	clean()
	await check_empty_title()
	var state = main.state

	# Caminar: se sube a la duna sin hundirse.
	key(KEY_W, true)
	await wait(1.9)
	key(KEY_W, false)
	var ground: float = state.field.surface(main.player.position)
	check(ground > 0.5 and absf(main.player.position.y - ground) < 0.35, "el jugador sube por la duna")

	main.player.position = Vector3(0, 0.05, 15)
	await wait(0.3)
	key(KEY_SPACE, true)
	await wait(0.4)
	check(main.player.position.y > 0.6, "Espacio salta")
	key(KEY_SPACE, false)
	await wait(0.8)
	check(main.player.is_on_floor() and main.player.position.y < 0.1, "y vuelve a caer")
	key(KEY_CTRL, true)
	await wait(0.4)
	check(main.player.camera.position.y < 0.9, "Ctrl agacha")
	key(KEY_CTRL, false)
	await wait(0.4)
	check(main.player.camera.position.y > 1.6, "y al soltarlo se levanta")

	await check_box_closed()
	check("Cava en la duna" in main.hud.guide.text and main.hud.guide.visible, "la guía empieza por cavar")
	await look(Vector3(1, 0, 5), Vector3(0, 0, 3.5))
	var before: float = state.field.surface(Vector3(1, 0, 5))
	var seen := {tossed = 0, landed = 0}
	main.player.tossed.connect(func(_from: Vector3) -> void: seen.tossed += 1)
	main.grains.landed.connect(func() -> void: seen.landed += 1)
	hold(true)
	await wait(1.6)
	check(main.hud.get_children().any(func(part: Node) -> bool: return part is Label and part.text == "+4 kg"), "cada palada muestra los kilos que saca")
	hold(false)
	check("Llena la carretilla" in main.hud.guide.text, "después pide llenar la carretilla")
	check(state.digs >= 4 and state.field.surface(Vector3(1, 0, 5)) < before, "mantener el clic cava y hunde la arena")
	check(is_equal_approx(state.removed, state.load_kg), "lo cavado va a la carretilla")
	var digs: int = state.digs
	await wait(0.6)
	check(state.digs == digs, "al soltar el clic se deja de cavar")
	await wait(0.4)
	check(seen.tossed == digs and seen.landed == digs, "la pala lanza la arena de cada palada, y cae: %d y %d de %d" % [seen.tossed, seen.landed, digs])

	state.barrow_pos = Vector3(-7, 0, -7)
	await click()
	check(state.digs == digs and main.player.blocked, "lejos de la carretilla no se cava, y se avisa")
	state.barrow_pos = Vector3(3, 0, 9)
	await wait(0.2)

	# Con la carretilla donde empieza, se cava desde todo el frente de la duna.
	state.levels.barrow = 7
	for x in [-6.0, -4.0, -2.0, 0.0, 2.0, 4.0, 6.0]:
		var count: int = state.digs
		await look(Vector3(x, 0, 4), Vector3(0, 0, 4))
		await click()
		check(state.digs == count + 1, "la pala recoge arena en x = %d" % x)
	state.levels.barrow = 0
	state.load_kg = 40.0

	await push_and_sell()
	check(state.load_kg == 0.0 and state.money >= 0.99, "la arena se vende")
	key(KEY_S, true) # empujar mientras se camina
	await wait(0.4)
	key(KEY_S, false)
	main.player.position = Vector3(4, 0.05, 10)
	main.player.rotation.y = 0.0
	await wait(0.2)
	await press(KEY_E)
	check(not main.player.pushing and state.barrow_pos.distance_to(Vector3(4, 0, 8.5)) < 0.6, "la carretilla se queda donde se suelta")

	state.dig(at(1, 5))
	await check_save_and_reload()
	state = main.state

	check(find(CRATE).size() == 5, "hay cinco contenedores")
	for crate in find(CRATE):
		await aim(crate, Vector3(0, 0, 2.5))
		check(main.player.target() != crate, "el contenedor está tapado por la arena")
	state.field.replace(state.field.from_heights(PackedFloat32Array([0, 0, 0, 0]), 2, 0.0))
	await wait(1.5) # se redibuja todo, por partes
	while not find(CRATE).is_empty() and not failed:
		var count := find(CRATE).size()
		var crate: Node3D = find(CRATE)[0]
		await aim(crate, side(crate))
		for i in 3:
			await click()
		await wait(0.1)
		check(find(CRATE).size() == count - 1, "se abre un contenedor")
	check(find(ITEM).size() == 5, "aparecen cinco objetos")
	for i in 5:
		if failed:
			break
		await aim(find(ITEM)[0], side(find(ITEM)[0]))
		await press(KEY_E)
		check(state.held_item != "", "se recoge un objeto")
		var worth: float = state.ITEMS[state.held_item].value
		var had: float = state.money
		await aim(find(BIN)[0], Vector3(0, 0, -2.5))
		await press(KEY_E)
		main.shop.buttons["sell"].pressed.emit()
		await press(KEY_E)
		check(absf(state.money - had - worth) < 0.01, "un objeto encontrado se vende por su valor completo")
		check(state.held_item == "", "y deja las manos libres")
	check(state.money >= 50.0, "los objetos dan dinero")

	state.money = 0.0
	await aim(kiosk(), Vector3(0, 0, -2.5))
	await press(KEY_E)
	check(main.shop.visible and paused and main.shop.buttons.shovel.disabled, "E abre la tienda, y sin dinero no se compra")
	main.shop.tabs[main.shop.MACHINES].pressed.emit()
	check(main.shop.buttons.excavator.disabled and main.shop.buttons.excavator.text == "En la etapa 2", "la excavadora se ve en la etapa 1, bloqueada")
	await press(KEY_ESCAPE)
	check(not main.shop.visible and not paused and not main.menu.visible, "Esc cierra la tienda, sin abrir la pausa")
	state.money = 200.0
	for id in ["shovel", "wide_shovel"]:
		await shop(id)
	for id in ["barrow", "motor"]:
		await shop(id)
	check(state.levels.barrow == 1 and state.levels.motor == 1, "se compran las mejoras")
	await wait(0.05)
	check(not main.hud.guide.visible, "con una mejora, la guía se retira")
	await aim(kiosk(), Vector3(0, 0, -2.5))
	await press(KEY_E)
	main.shop.tabs["Cavar"].pressed.emit()
	check(not main.shop.buttons.has("shovel") and main.shop.buttons.has("wide_shovel"), "la pala sustituida ya no se ofrece")
	check(not main.shop.tabs.has(main.shop.SELL), "la tienda ya no vende lo tuyo")
	await press(KEY_ESCAPE)
	await aim(find(BIN)[0], Vector3(0, 0, -2.5))
	check("vender" in main.hud.prompt.text, "el contenedor de reciclaje está junto al kiosko")
	await press(KEY_E)
	var money: float = state.money
	main.shop.buttons["sell:shovel"].pressed.emit()
	check(absf(state.money - money - 0.75) < 0.01 and not main.shop.buttons.has("sell:shovel") and state.stat("shovel") == 7.5, "allí se vende la pala vieja al 30 %")
	await press(KEY_ESCAPE)
	for id in ["prop", "panel", "turbine"]:
		await shop(id)
	check(state.stock == {prop = 1, panel = 1, turbine = 1, lamp = 0, vibrator = 0, belt = 0, reflector = 0, pump = 0, turbo_pump = 0, ship_motor = 0, ship_turbo = 0, charge = 0}, "se compran puntal, panel y molino")
	await look(Vector3(15, 0, 9), Vector3(0, 0, 3))
	check(slots_shown() == ["prop", "panel", "turbine"], "el inventario muestra solo lo comprado")
	await press(KEY_1)
	check(main.player.selected == "prop" and "no cabe" in main.hud.prompt.text, "el puntal no cabe al aire libre, y se avisa")
	var dug_before: int = state.digs
	await click()
	check(state.placed.is_empty() and state.digs == dug_before, "con él elegido, el clic ni lo pone ni cava")
	await press(KEY_1)
	check(main.player.selected == "", "el mismo número vuelve a la pala")
	await press(KEY_3)
	check(main.placed.ghost.visible and "Clic: poner molino" in main.hud.prompt.text, "se ve la silueta del molino")
	await click()
	check(state.placed.size() == 1 and state.placed[0].kind == "turbine" and main.player.selected == "", "el clic lo pone, y sin más molinos vuelve la pala")
	await wait(0.05)
	check(slots_shown() == ["prop", "panel"], "y su hueco desaparece")
	await look(Vector3(-17.5, 0, 9), Vector3(0, 0, 3))
	await wheel(MOUSE_BUTTON_WHEEL_DOWN)
	await wheel(MOUSE_BUTTON_WHEEL_DOWN)
	check(main.player.selected == "panel", "la rueda pasa por lo que se lleva")
	await click()
	check(state.placed.size() == 2 and state.placed[1].kind == "panel" and "Genera:" in main.hud.power.text and "Gasta:" in main.hud.power.text, "se pone el panel, y se ve lo que genera y gasta")
	await look(main.placed.get_child(1).global_position, Vector3(0, 0, 2.5))
	await press(KEY_E)
	check(state.placed.size() == 1 and state.stock.panel == 1, "E lo recoge")

	await check_weather()
	await check_burial()
	await check_tools()
	await check_pack()
	await check_relic()

	state.removed = 1999.0
	main._physics_process(0.0)
	check(not main.was_done, "la etapa no acaba antes de tiempo")
	state.removed = 2000.0
	await wait(0.1)
	check(main.was_done and "Fin de la etapa 1" in main.hud.message.text, "al llegar a 2.000 kg acaba la etapa")
	await check_box_open()
	await check_next_stage()

	await check_pause()
	clean()
	quit(1 if failed else 0)


func start_game() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await wait(0.3)


func check_empty_title() -> void:
	await start_game()
	check(main.title.visible and paused and not main.title.continue_button.visible, "sin partida, la pantalla principal no ofrece continuar")
	check(not main.inventory.visible, "ni muestra el inventario")
	await press(KEY_ESCAPE)
	check(main.title.visible and not main.menu.visible, "Esc no abre la pausa en la pantalla principal")
	main.title.new_button.pressed.emit()
	await wait(0.4)
	main = current_scene
	check(not main.title.visible and not paused and main.player.camera.current, "Partida nueva entra al juego")
	check(main.inventory.visible and slots_shown().is_empty(), "y el inventario empieza vacío")


func check_next_stage() -> void:
	var money: float = main.state.money
	await aim(kiosk(), Vector3(0, 0, -2.5))
	await press(KEY_E)
	check(main.shop.category == main.shop.NEXT and main.shop.buttons.has("stage"), "el kiosko ofrece la etapa 2")
	main.shop.buttons.stage.pressed.emit()
	await wait(1.0)
	main = current_scene
	var state = main.state
	check(state.stage == 2 and not main.title.visible and not paused and not main.shop.visible, "se entra directamente a la etapa 2")
	check(state.money == money and "ETAPA 2: LA CUBIERTA" in main.hud.goal.text, "con el mismo dinero y la meta nueva")
	await look(Vector3(3, 0, -30), Vector3(0, 0, 3))
	await wait(0.4)
	check(main.player.is_on_floor() and absf(main.player.position.y) < 0.3, "se puede andar sobre la proa")
	state.barrow_pos = Vector3(6, 0, -30)
	state.load_kg = 0.0
	var digs: int = state.digs
	await click()
	check(state.digs == digs + 1 and state.load_kg > 0.0, "y cavar")
	state.field.dig(Vector3(0, -2.5, -28), 90000.0)
	main.player.position = Vector3(0, -4.0, -28)
	await wait(1.5)
	check(main.player.position.y > -5.2, "la cubierta sostiene al jugador")
	var copy = load("res://model/game_state.gd").new()
	check(SaveFile.load_into(copy) == SaveFile.Result.OK and copy.stage == 2, "la etapa 2 queda guardada")
	await aim(kiosk(), Vector3(0, 0, -2.5))
	await press(KEY_E)
	check(not main.shop.tabs[main.shop.NEXT].visible, "ya no ofrece pasar de etapa")
	await press(KEY_ESCAPE)
	await check_belt()
	await check_deck()
	await check_turn()
	await check_excavator()


func check_belt() -> void:
	var state = main.state
	var player = main.player
	state.weather.wet = 0.0
	await look(Vector3(-22, 0, 8), Vector3(0, 0, 3))
	check("no cuenta" in main.hud.prompt.text, "avisa de la arena que no cuenta")
	await look(Vector3(8, 0, 8), Vector3(0, 0, 3))
	check("Mantén clic" in main.hud.prompt.text and not "no cuenta" in main.hud.prompt.text, "y junto al barco no")
	state.money = 100.0
	await shop("belt")
	await shop("belt")
	check(state.stock.belt == 2, "se compran tramos de cinta")
	player.selected = "belt"
	await look(Vector3(8, 0, 15), Vector3(0, 0, 3))
	await click()
	await look(Vector3(13, 0, 12), Vector3(0, 0, 3))
	await click()
	await wait(0.1)
	check(state.belt().size() == 2 and find(FUNNEL).size() == 1 and player.selected == "", "se ponen, con la tolva en la punta")
	state.battery = 5000.0
	state.levels.vacuum = 1
	state.pack_kg = 48.0
	var money: float = state.money
	await aim(find(FUNNEL)[0], Vector3(0, 0, 3))
	check("E: echar" in main.hud.prompt.text, "la tolva ofrece descargar")
	await press(KEY_E)
	check(state.pack_kg == 0.0 and state.belt_kg > 0.0 and "Cinta: quedan" in main.hud.power.text, "E descarga la bolsa")
	await wait(0.6)
	check(state.belt_kg == 0.0 and absf(state.money - money - 48.0 * 0.0625 * (2.0 if state.money > money + 4.0 else 1.0)) < 0.01, "y la cinta la vende sola")
	state.pack_kg = 5000.0 # tarda en llevarla: da tiempo a mirar
	money = state.money
	await aim(main.conveyor.sections[0], Vector3(0, 0, 2.5))
	check("E: echar" in main.hud.prompt.text, "también se descarga en mitad de la cinta")
	await press(KEY_E)
	await press(KEY_E)
	await wait(0.1)
	check(state.pack_kg == 0.0 and state.belt_kg > 4000.0 and state.belt().size() == 2, "sin recoger el tramo, aunque se pulse dos veces")
	check(main.conveyor.far < 6.0 and main.conveyor.heap.position.distance_to(main.conveyor.sections[0].position) < 3.1, "y la arena queda ahí")
	check(state.money > money, "y desde ahí se vende")
	player.pushing = true
	state.load_kg = 20.0
	await aim(main.conveyor.sections[0], Vector3(0, 0, 2.5))
	await press(KEY_E)
	check(state.load_kg == 0.0 and player.pushing, "con la carretilla también")
	await wait(0.1)
	await press(KEY_E)
	check(not player.pushing, "y vacía, E la suelta")
	state.belt_kg = 0.0
	state.belt_value = 0.0
	await wait(0.1)
	await aim(main.conveyor.sections[1], Vector3(0, 0, 2.5))
	await press(KEY_E)
	await wait(0.1)
	check(state.belt().size() == 1 and state.stock.belt == 1, "E en un tramo recoge el último")
	state.take_belt()


func check_turn() -> void:
	var state = main.state
	var player = main.player
	state.stock.reflector = 1
	player.select("reflector")
	await look(Vector3(10, 0, 12), Vector3(0, 0, 3.5))
	check("R: girar" in main.hud.prompt.text, "al poner un reflector se avisa de que gira")
	await press(KEY_R)
	await press(KEY_R)
	check(is_equal_approx(wrapf(main.placed.ghost.rotation.y - player.rotation.y, 0.0, TAU), PI / 2), "R gira la silueta")
	await click()
	await wait(0.1)
	var thing: Dictionary = state.placed[-1]
	check(thing.kind == "reflector" and is_equal_approx(wrapf(thing.yaw - player.rotation.y, 0.0, TAU), PI / 2), "y queda puesto así")
	await look(thing.pos + Vector3(0, 1, 0), Vector3(0, 0, 2.5))
	var yaw: float = thing.yaw
	await press(KEY_R)
	check(is_equal_approx(wrapf(thing.yaw - yaw, 0.0, TAU), PI / 4) and is_equal_approx(wrapf(main.placed.get_child(-1).rotation.y - thing.yaw, -PI, PI), 0.0), "R también gira lo ya puesto")
	state.take(thing)
	state.stock.reflector = 0


func check_deck() -> void:
	var state = main.state
	check(find(HATCH).size() == 4 and main.deck.arm != null, "en la cubierta hay cuatro escotillas y una grúa")
	state.field.dig(Vector3(0, -3, -24), 90000.0)
	state.field.dig(Vector3(4.5, -3, -20), 90000.0)
	await wait(0.6)
	await aim(find(HATCH)[2], Vector3(0, 0, 2.2))
	check("abrir" in main.hud.prompt.text, "al destaparla, se puede abrir")
	await press(KEY_E)
	check(state.hatches.size() == 1 and state.GIFTS[state.hatches[2]].gives in main.hud.message.text, "E la abre y explica lo que da")
	main.player.position = Vector3(3.4, -4.9, -20)
	main.player.rotation.y = -PI / 2
	main.player.camera.rotation.x = 0.0
	state.parts = 2
	await wait(0.2)
	check("necesita 5 piezas y tienes 2" in main.hud.prompt.text, "la grúa dice cuántas piezas faltan")
	state.parts = 5
	await press(KEY_E)
	check(state.crane and state.parts == 0, "E la repara")
	state.hatches = {}


func check_excavator() -> void:
	var state = main.state
	var player = main.player
	check(not main.excavator.visible, "sin comprarla no se ve")
	state.weather.wet = 0.0 # mojada, la palada saca menos
	state.money = 40.0
	await shop("excavator")
	check(state.levels.excavator == 1 and main.excavator.visible, "se compra la excavadora")
	await aim(main.excavator.body, Vector3(0, 0, 4))
	await press(KEY_E)
	check(player.driving, "E sube a la excavadora")
	player.rotation.y = 0.0
	player.camera.rotation.x = -0.45
	key(KEY_W, true)
	await wait(2.0)
	key(KEY_W, false)
	check(player.position.z < 11.5 and state.excavator_pos.distance_to(player.position) < 0.2, "se conduce, y la máquina va con el jugador")
	await click()
	check(absf(state.hopper_kg - 150.0) < 0.1 and "Tolva: 150 kg de 1.200 kg" in main.hud.stats.text, "el clic llena la tolva")
	await press(KEY_E)
	check(not player.driving and player.position.distance_to(state.excavator_pos) > 1.5 and player.capsule.radius < 0.4, "E baja, a un lado")
	await wait(0.3)
	check(player.is_on_floor(), "y se queda de pie")
	await aim(main.excavator.body, Vector3(3.5, 0, 0))
	await press(KEY_E)
	player.position = Vector3(0, 0.1, 15.5)
	player.rotation.y = PI
	player.camera.rotation.x = -0.2
	await wait(0.2)
	var money: float = state.money
	await press(KEY_E)
	check(state.hopper_kg == 0.0 and absf(state.money - money - 9.375) < 0.01 and player.driving, "en el kiosko se vende sin bajarse")
	state.field.pile(Vector3(0, 0, 8), 60000.0)
	player.position = Vector3(0, 0.0, 8)
	await wait(1.3)
	check(not player.driving and player.position.distance_to(player.CAMP) < 0.3 and state.excavator_pos.distance_to(state.EXCAVATOR_START) < 0.3, "sepultada, el jugador reaparece con ella en el campamento")
	await aim(main.excavator.body, Vector3(-3.5, 0, 0))
	await press(KEY_E)
	check(player.driving, "y se puede volver a subir")
	player.respawn()


func clean() -> void:
	for path in [SaveFile.path, Settings.path]:
		DirAccess.remove_absolute(path)


func check_save_and_reload() -> void:
	var saved: Dictionary = main.state.to_dict().duplicate(true)
	check(main._save(), "se guarda la partida")
	main.free()
	await start_game()
	var time: float = main.state.time
	check(main.title.visible and main.title.continue_button.visible, "con partida, se puede continuar")
	await wait(0.3)
	check(main.state.time == time, "la pantalla principal detiene el juego")
	main.title.continue_button.pressed.emit()
	await wait(0.2)
	check(not paused and main.hud.visible, "Continuar entra al juego")
	check(main.state.removed == saved.removed and main.state.load_kg == saved.load_kg and main.state.money == saved.money, "al volver, sigue todo igual")
	check(find(BARROW)[0].position.distance_to(saved.barrow_pos) < 0.6, "la carretilla sigue en su sitio")


func check_weather() -> void:
	var state = main.state
	state.field.replace(state.field._untouched.duplicate())
	state.removed = 0.0
	state.load_kg = 0.0
	state.barrow_pos = Vector3(3, 0, 9)
	state.levels.barrow = 7
	state.levels.shovel = 7
	for i in 6:
		state.dig(at(1, 4))
		await wait(0.1)
	await look(Vector3(1, 0, 4), Vector3(0, 0, 3.5))

	state._start_weather("rain")
	await wait(0.4)
	check(main.weather.rain.emitting and "LLUVIA" in main.hud.weather.text, "se ve y se anuncia la lluvia")
	state.weather.left = 0.0
	await wait(0.1)
	check(state.weather.kind == "clear", "la lluvia termina")

	var removed: float = state.removed
	var crates: int = find(CRATE).size()
	state._start_weather("warning")
	state.weather.left = 0.1
	await wait(1.0)
	check(state.weather.kind == "storm" and main.weather.dust.emitting, "tras el aviso llega la tormenta")
	check(state.removed < removed, "la tormenta devuelve arena")
	state.weather.left = 0.0
	await wait(0.2)
	check(state.weather.kind == "clear" and find(CRATE).size() == crates + state.loose.size(), "si destapa un contenedor, aparece")


func check_box_closed() -> void:
	check(find(CRATE).size() == 5 and not main.stowaway.crab.visible, "el contenedor de los golpes está ahí, cerrado")
	await aim(main.stowaway.box, Vector3(0, 0, 2.5))
	check("golpea" in main.hud.prompt.text, "y avisa de que algo golpea")
	await click()
	check(not main.state.box_open and "atrancado" in main.hud.message.text, "no se deja abrir")
	main.stowaway.knock_wait = 0.0
	var moved := 0.0
	for i in 8:
		await wait(0.03)
		moved = maxf(moved, absf(main.stowaway.look.rotation.z))
	check(moved > 0.02 and main.effects.sounds.thump.volume_linear > 0.5, "golpea y tiembla")
	await wait(1.0) # que caiga la arena del golpe: después se cuenta la que cae


func check_box_open() -> void:
	check("ya se puede abrir" in main.hud.message.text, "al acabar la etapa se avisa de que se puede abrir")
	var money: float = main.state.money
	main.state.field.replace(main.state.field._untouched.duplicate()) # las pruebas de antes cavaron y amontonaron ahí
	main.state.box_pos = main.state.BOX_SPOT
	await wait(1.0)
	await aim(main.stowaway.box, Vector3(0, 0, 2.5))
	await click()
	check(main.state.box_open and main.stowaway.crab.visible and "cangrejo" in main.hud.message.text and main.state.money == money, "sale el cangrejo, y no da dinero")
	await wait(1.5)
	var far: float = main.stowaway.crab.position.distance_to(main.stowaway.HOME)
	await wait(0.6)
	check(main.stowaway.crab.position.distance_to(main.stowaway.HOME) < far - 0.5, "y se va andando al campamento")


## Las teclas se eligen en la pausa, sin que la que se pulsa haga nada más.
func check_controls() -> void:
	var controls = main.menu.panel.controls
	controls.open()
	await press(KEY_ESCAPE)
	check(not controls.visible and main.menu.visible and paused, "Esc cierra los controles, no la pausa")
	controls.open()
	controls.buttons.use.pressed.emit()
	await press(KEY_ESCAPE)
	check(controls.visible and controls.waiting == "" and main.settings.keys.use == KEY_E, "y mientras se espera una tecla, solo la cancela")
	controls.buttons.use.pressed.emit()
	await press(KEY_3)
	check(controls.waiting == "use", "un número no vale")
	await press(KEY_F)
	check(main.settings.keys.use == KEY_F and controls.buttons.use.text == "F", "se elige otra tecla")
	controls.buttons.forward.pressed.emit()
	await press(KEY_UP)
	controls.invert.button_pressed = true
	controls.close()
	await press(KEY_ESCAPE)
	main.player.respawn()
	await aim(kiosk(), Vector3(0, 0, -2.5))
	check("F: " in main.hud.prompt.text and not "E: " in main.hud.prompt.text, "la ayuda muestra la tecla nueva")
	await press(KEY_E)
	check(not main.shop.visible, "la vieja ya no hace nada")
	await press(KEY_F)
	check(main.shop.visible and "(F o Esc)" in main.shop.close_button.text, "la nueva abre la tienda")
	await press(KEY_F)
	check(not main.shop.visible, "y la cierra")
	main.player.respawn()
	main.player.rotation.y = PI / 2
	var x: float = main.player.position.x
	key(KEY_UP, true)
	await wait(0.3)
	key(KEY_UP, false)
	check(main.player.position.x < x - 0.5, "se anda con la tecla nueva")
	main.player.camera.rotation.x = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(0, 40)
	main.player._unhandled_input(motion)
	check(main.player.camera.rotation.x > 0.0 or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "el ratón se invierte")


func check_pause() -> void:
	await press(KEY_ESCAPE)
	await check_controls()
	hold(true)
	await press(KEY_ESCAPE)
	var time: float = main.state.time
	hold(false)
	await wait(0.3)
	check(paused and main.menu.visible and main.state.time == time, "la pausa detiene el juego")
	main.settings.sensitivity = 1.5
	main.menu.panel.music.value = 0.25
	var panel = main.menu.panel
	panel.language.item_selected.emit(Settings.LANGUAGES.keys().find("en"))
	check(main.menu.resume.atr(main.menu.resume.text) == "Continue" and main.tr("Pala") == "Shovel" and main.hud.weight(1234567.0) == "1,234,567 kg", "el idioma se cambia al momento")
	main.shop.show_category("Cavar")
	check(main.shop.list.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with("Wide shovel")), "y la tienda también")
	panel.language.item_selected.emit(0)
	check(main.tr("Pala") == "Pala" and main.hud.weight(1234567.0) == "1.234.567 kg", "y se vuelve al español")
	panel.language.item_selected.emit(Settings.LANGUAGES.keys().find("fr"))
	main.menu.panel.quality.select(0)
	main.menu.panel.quality.item_selected.emit(0)
	check(root.msaa_3d == Viewport.MSAA_DISABLED and root.scaling_3d_scale < 1.0 and main.weather.sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL, "la calidad baja se aplica al momento")
	main.menu.panel.fullscreen.button_pressed = true
	check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(&"Música")), 0.25), "el ajuste de la música cambia solo la música")
	await press(KEY_ESCAPE)
	await wait(0.2)
	check(not paused and main.state.time > time and not main.player.digging, "Esc continúa sin seguir cavando")

	await press(KEY_ESCAPE)
	main.menu.title_requested.emit()
	await wait(0.2)
	check(not main.inventory.visible, "al volver a la pantalla principal, el inventario se oculta")
	check(main.title.visible and paused and FileAccess.file_exists(SaveFile.path), "la pausa lleva a la pantalla principal y guarda")
	main.title.new_button.pressed.emit()
	await wait(0.1)
	check(main.title.confirm.visible, "con partida, empezar de nuevo pide confirmación")
	main.title.confirm.confirmed.emit()
	await wait(0.4)
	main = current_scene
	check(not paused and main.state.removed == 0.0 and main.state.money == 0.0, "partida nueva empieza de cero")
	check(main.settings.sensitivity == 1.5 and is_equal_approx(main.settings.music, 0.25) and main.settings.quality == 0 and main.settings.fullscreen and main.settings.keys.use == KEY_F and main.settings.invert and main.settings.language == "fr" and main.tr("Pala") == "Pelle", "partida nueva conserva los ajustes")


func push_and_sell() -> void:
	await aim(find(BARROW)[0], Vector3(0, 0, 2.5))
	await press(KEY_E)
	check(main.player.pushing, "se empuja la carretilla")
	await aim(kiosk(), Vector3(0, 0, -2.8))
	await press(KEY_E)


## Punto de la superficie de la arena.
func at(x: float, z: float) -> Vector3:
	return Vector3(x, main.state.field.surface(Vector3(x, 0, z)), z)


func check_tools() -> void:
	var state = main.state
	state.money = 100.0
	var crates: int = find(CRATE).size()
	await shop("detector")
	check(find(CRATE).size() == crates + 4, "el detector revela cuatro contenedores")
	main.player.position = Vector3(state.loose[-1].pos.x, 0.05, state.loose[-1].pos.z)
	await press(KEY_T)
	await wait(0.2)
	check(main.player.detecting and "■" in main.hud.power.text, "T enciende el detector, y hay señal encima de uno")
	await press(KEY_T)
	for id in ["lamp", "vibrator"]:
		await shop(id)
	state.stock.merge({prop = 0, panel = 0, turbine = 0}, true)
	state.battery = state.battery_size()
	await look(Vector3(-17.5, 0, 9), Vector3(0, 0, 3))
	await press(KEY_1)
	await click()
	await look(Vector3(-16.6, 0, 9), Vector3(0, 0, 3))
	await press(KEY_1)
	await click()
	check(state.placed.size() == 3 and main.placed.get_child(1).get_meta("model").has_meta("light") and state.vibrating(state.placed[2]), "se ponen la lámpara y el vibrador, que sacude")


func check_pack() -> void:
	var state = main.state
	var player = main.player
	state.weather.wet = 0.0
	state.money = 50.0
	state.load_kg = 0.0
	state.barrow_pos = Vector3(3, 0, 13)
	await look(Vector3(-12, 0, -10), Vector3(0, 0, 3))
	check("aspiradora" in main.hud.prompt.text, "lejos de la carretilla se propone la aspiradora")
	await shop("vacuum")
	check(state.levels.vacuum == 1, "se compra la aspiradora con su bolsa")
	await look(Vector3(-12, 0, -10), Vector3(0, 0, 3))
	await click()
	check(state.pack_kg > 3.0 and state.load_kg == 0.0 and "Bolsa:" in main.hud.stats.text, "la palada va a la bolsa")
	await press(KEY_1)
	check(player.selected == "vacuum" and player.hand_tools.vacuum.visible and not player.shovel.visible and "aspirar" in main.hud.prompt.text, "la aspiradora se elige en el inventario")
	state.battery = state.battery_size()
	var kg: float = state.pack_kg
	hold(true)
	await wait(0.5)
	check(player.sucking and state.using() >= 300.0, "aspira mientras se mantiene el clic")
	hold(false)
	await wait(0.1)
	check(state.pack_kg > kg + 3.0 and not player.sucking, "y llena la bolsa")
	await press(KEY_1)
	check(player.selected == "", "el mismo número vuelve a la pala")
	await aim(kiosk(), Vector3(0, 0, -2.5))
	await press(KEY_E)
	check(state.pack_kg == 0.0 and not main.shop.visible, "en el kiosko se vende la bolsa sin abrir la tienda")
	await press(KEY_E)
	check(main.shop.visible, "y sin arena, la abre")
	await press(KEY_ESCAPE)


func check_relic() -> void:
	var state = main.state
	var kg: float = state.removed
	var count := find(ITEM).size()
	state.removed = 500.0
	state.load_kg = 0.0
	state.barrow_pos = Vector3(3, 0, 9)
	await look(Vector3(5, 0, 3), Vector3(0, 0, 3))
	await click()
	await wait(0.4)
	check(find(ITEM).size() == count + 1 and "asoma" in main.hud.message.text, "a los 500 kg asoma algo del barco")
	var relic: Node3D = find(ITEM)[-1]
	await aim(relic, Vector3(0, 0, 2.5))
	await press(KEY_E)
	await wait(0.1)
	check(state.perks.size() == 1 and state.held_item == "" and find(ITEM).size() == count and state.RELICS[state.perks[0]].gives in main.hud.message.text, "se recoge con E y explica su ayuda")
	state.perks = state.RELICS.keys() # que no salgan más en las pruebas siguientes
	state.double_sales = 0 # si tocó la brújula
	state.removed = kg


func check_burial() -> void:
	var state = main.state
	var player = main.player
	state.money = 10.0
	player.position = Vector3(10, 0.05, 9)
	await wait(0.4)
	check(state.field.surface(Vector3(10, 0, 9)) < 0.0 or state.field.changed.has(state.field.column(Vector3(10.12, 0, 9))), "al pisar queda huella")
	state.field.pile(Vector3(10, 0, 9), 12.0)
	await wait(0.8)
	check(state.money == 10.0 and player.position.y > 0.15, "de un poco de arena encima se sale")
	state.field.pile(Vector3(10, 0, 9), 400.0)
	await wait(1.2)
	check(state.money == 8.0 and player.position.distance_to(player.CAMP) < 0.3, "sepultado, reaparece en el campamento y paga")
	check("sepultó" in main.hud.message.text, "y se avisa")
	main.menu.rescue_requested.emit()
	check(is_equal_approx(state.money, 6.4), "pedir rescate cuesta lo mismo")

	# Un túnel de verdad: dentro se choca con el techo y las paredes, y se puede cavar.
	state.field.replace(state.field._untouched.duplicate())
	state.weather.wet = 1.0 # mojada, para que aguante mientras se prueba
	state.field.wetness = 1.0
	for i in 14:
		for y in [-2.6, -2.2, -1.8]:
			for z in [8.6, 9.0, 9.4]:
				state.field.dig(Vector3(7.5 + i * 0.25, y, z), 0.7)
	await wait(1.5)
	key(KEY_CTRL, true)
	await wait(0.3)
	player.position = Vector3(9.4, -2.7, 9)
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	key(KEY_W, true) # contra la pared
	await wait(0.8)
	key(KEY_W, false)
	var above: float = state.field.surface(player.position)
	check(player.position.y < -2.0 and above > -0.6 and player.position.z > 7.5, "el túnel tiene suelo, pared y techo (%s, arena hasta %.1f)" % [player.position, above])
	state.barrow_pos = Vector3(9, 0, 12)
	state.load_kg = 0.0
	state.battery = state.battery_size()
	var digs: int = state.digs
	await click()
	check(state.digs == digs + 1 and state.battery < state.battery_size(), "y dentro se puede seguir cavando, con el motor")
	state.stock.prop = 1
	await wait(0.1)
	await press(KEY_1)
	check("Clic: poner puntal" in main.hud.prompt.text, "dentro se ofrece poner un puntal")
	await click()
	check(state.placed.size() == 2 and state.stock.prop == 0 and main.placed.get_child_count() == 2, "el clic pone un puntal")
	var prop: Node3D = main.placed.get_child(1)
	var toward: Vector3 = prop.global_position - player.camera.global_position
	player.rotation.y = atan2(-toward.x, -toward.z)
	player.camera.rotation.x = atan2(toward.y, Vector2(toward.x, toward.z).length())
	await wait(0.1)
	await press(KEY_E)
	check(state.placed.size() == 1 and state.stock.prop == 1, "E lo quita")
	key(KEY_CTRL, false)
	await wait(0.2)
	player.respawn()


## Lado despejado desde el que mirar algo junto al puente: hacia fuera.
func side(target: Node3D) -> Vector3:
	var p := target.global_position
	if absf(p.x) > 2.75:
		return Vector3(signf(p.x) * 2.5, 0, 0)
	return Vector3(0, 0, signf(p.z) * 2.5)


func kiosk() -> Node3D:
	return find(COUNTER)[0]


## Abre la tienda, busca la categoría de id, pulsa su botón y cierra.
func shop(id: String) -> void:
	await aim(kiosk(), Vector3(0, 0, -2.5))
	await press(KEY_E)
	for category: String in main.shop.CATEGORIES:
		if id in main.shop.CATEGORIES[category]:
			main.shop.tabs[category].pressed.emit()
	if main.shop.buttons.has(id) and not main.shop.buttons[id].disabled:
		main.shop.buttons[id].pressed.emit()
	await press(KEY_E)


func find(size: Vector3) -> Array:
	return main.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool:
		var shape := n.get_child(0) as CollisionShape3D
		return shape.shape is BoxShape3D and shape.shape.size == size)


## Coloca al jugador junto al objeto, mirándolo.
func aim(target: Node3D, offset: Vector3) -> void:
	await look(target.global_position, offset)


func look(at: Vector3, offset: Vector3) -> void:
	var field = main.state.field
	if at.y == 0.0:
		at.y = field.surface(at)
	var feet := Vector3(at.x, 0, at.z) + offset
	feet.y = field.surface(feet) + 0.05
	main.player.velocity = Vector3.ZERO
	main.player.position = feet
	main.player.rotation.y = atan2(offset.x, offset.z)
	main.player.camera.rotation.x = atan2(at.y - feet.y - 1.65, Vector2(offset.x, offset.z).length())
	await wait(0.1)


func click() -> void:
	hold(true)
	await wait(0.05)
	hold(false)
	await wait(0.4) # lo que tarda la pala


func slots_shown() -> Array:
	return main.inventory.slots.keys().filter(func(kind: String) -> bool: return main.inventory.slots[kind].visible)


func wheel(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	Input.parse_input_event(event)
	await wait(0.05)


func hold(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)


func press(code: Key) -> void:
	key(code, true)
	await wait(0.05)
	key(code, false)
	await wait(0.05)


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout
