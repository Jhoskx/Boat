extends "res://tests/test_hull.gd"
## godot --headless --path . -s tests/test_canal.gd
## Juega la etapa 4 con teclado y ratón simulados: cañón de agua, cargas, draga y el final, hasta el mar.
## Con -- final, solo el final; con -- herramientas, solo lo demás. Se pueden lanzar a la vez.

const DETONATOR := Vector3(0.9, 1.2, 0.7)
const CHARGE := Vector3(0.8, 1.0, 0.8)


func _run() -> void:
	create_timer(58.0 if OS.get_cmdline_user_args() else 110.0, true, false, true).timeout.connect(func() -> void:
		printerr("FALLA: la prueba no terminó")
		quit(1))
	SaveFile.path = "user://prueba_canal_%d.save" % OS.get_process_id()
	Settings.path = "user://prueba_canal_%d.cfg" % OS.get_process_id()
	Settings.system_language = "es"
	clean()
	var s := GameState.new()
	s.removed = 2000.0
	s.next_stage()
	dig_out(s, Rect2(-9, -40, 18, 48), -5.0)
	s.next_stage()
	dig_out(s, Rect2(-14, -42, 28, 50), -14.0)
	s.removed = 50_000_000.0
	s.money = 5_000_000.0
	s.levels.auger = 4
	s.levels.grid = 1
	s.perks.assign(GameState.RELICS.keys())
	SaveFile.save(s)
	await start_game()
	main.title.continue_button.pressed.emit()
	await wait(0.3)
	await aim(kiosk(), Vector3(0, 0, -2.5))
	await press(KEY_E)
	main.shop.buttons.stage.pressed.emit()
	for i in 200:
		await wait(0.05)
		if current_scene and current_scene != main and current_scene.get("state") and current_scene.state.stage == 4:
			main = current_scene
			break
	var state = main.state
	var player = main.player
	check(state.stage == 4 and "Etapa 4" in main.hud.message.text and find(DETONATOR).size() == 1, "se pasa a la etapa 4")
	state.weather.shift = 999.0
	var only := OS.get_cmdline_user_args()
	if not "final" in only:
		await _tools(state, player)
	if not "herramientas" in only:
		await _ending(state, player)
	main.free()
	clean()
	quit(1 if failed else 0)


func _tools(state, player) -> void:
	check(main.canal.pond[0].visible and is_equal_approx(main.canal.level, -11.0), "hay agua en el fondo")

	for x: float in [7.5, -7.5]: # el borde de la cubierta, donde la arena se queda a 1 m del casco
		player.position = Vector3(x, -4.8, -14)
		await wait(0.6)
		check(absf(player.position.y + 5.0) < 0.3, "no hay hueco entre el casco y la arena: %s" % player.position)

	for id in ["hose", "charge", "charge", "dredge", "pipeline", "blast_power"]:
		await shop(id)
	check(state.stock.charge == 2 and state.has("hose") and state.has("dredge") and state.has("pipeline") and state.levels.blast_power == 1, "se compra todo en la tienda")
	state.battery = 1_000_000.0
	player.selected = "hose"
	await look(Vector3(0, 0, -100), Vector3(0, 0, 20))
	check("deshacer la arena con agua" in main.hud.prompt.text, "el cañón apunta de lejos: %s" % main.hud.prompt.text)
	var before: float = state.removed
	hold(true)
	await wait(1.0)
	check(state.removed > before + 30_000.0 and main.canal.jet.visible and player.hand_tools.hose.visible, "y el chorro deshace la arena: %.0f kg" % (state.removed - before))
	hold(false)
	await wait(0.2)
	check(not main.canal.jet.visible, "al soltar, se corta")

	player.selected = "auger"
	await look(Vector3(-10, 0, -130), Vector3(0, 0, 4))
	hold(true)
	for i in 200:
		await wait(0.1)
		if state.wells and state.wells[0].depth >= 6.0:
			break
	hold(false)
	player.selected = "charge"
	await wait(0.1)
	check("poner carga explosiva" in main.hud.prompt.text, "en el hoyo cabe la carga: %s" % main.hud.prompt.text)
	await click()
	await wait(0.2)
	player.selected = ""
	check(find(CHARGE).size() == 1, "y se pone")
	await aim(find(CHARGE)[0], Vector3(0, 0, 3.2))
	check("encender la mecha" in main.hud.prompt.text, "se puede encender: %s" % main.hud.prompt.text)
	await click()
	await wait(0.2)
	check(state.stock.charge == 2 and state.wells.size() == 1, "con clic se recoge")
	state.place("charge", state.wells[0].pos, 0.0)
	await wait(0.2)
	await aim(find(CHARGE)[0], Vector3(0, 0, 3.2))
	await press(KEY_E)
	await wait(0.1)
	check(state.placed[-1].fuse > 7.0 and "Aléjate" in main.hud.prompt.text, "con E se enciende")
	player.position = Vector3(-10, 0.2, -90)
	before = state.removed
	state.placed[-1].fuse = 0.3
	await wait(0.6)
	check(state.removed > before + 2_000_000.0 and player.position.z < -80.0, "explota lejos del jugador sin tocarlo")
	state.placed.append({kind = "charge", pos = player.position, tall = 1.0, yaw = 0.0, fuse = 0.1})
	await wait(0.6)
	check(player.position.z > 10.0 and "explosión" in main.hud.message.text, "y si está cerca, lo devuelve al campamento")

	dig_out(state, Rect2(-20, -200, 40, 20), -13.0)
	state.dredge_pos.z = -190.0
	state.battery = 1_000_000.0
	before = state.removed
	await wait(2.5)
	check(main.canal.dredge.visible and state.removed > before + 20_000.0 and "La draga saca" in main.hud.power.text, "la draga trabaja donde llega el agua: %.0f kg, %s, %s" % [state.removed - before, state.dredge_goal, main.hud.power.text])
	player.position = Vector3(0, -12.0, -190)
	await wait(3.0)
	check(player.position.y > -12.9 and player.position.y < -11.0, "y el jugador flota: %.1f" % player.position.y)
	player.respawn()


func _ending(state, player) -> void:
	await aim(find(DETONATOR)[0], Vector3(0, 0, -2.5))
	check("primero abre el canal" in main.hud.prompt.text, "el detonador espera")
	state.removed = 1_000_000_000.0
	await wait(0.2)
	check("detonador" in main.hud.message.text and "última pared" in main.hud.prompt.text, "con el canal abierto, avisa")
	await press(KEY_E)
	await wait(0.5)
	check(state.sailed and main.canal.eye.current and main.sand.last_wall.is_empty(), "cae la pared y se ve entrar el mar")
	Engine.time_scale = 4.0 # el resto son 80 s de mirar
	await wait(17.0)
	check(player.camera.current and is_equal_approx(main.canal.level, state.SEA) and absf(main.ship.position.y - 7.0) < 0.3, "el barco flota")
	check(main._save() and not SaveFile.load_into(GameState.new()), "se guarda a flote")
	await aim(find(DETONATOR)[0], Vector3(0, 0, -2.5))
	await press(KEY_E)
	await wait(0.4)
	check(player.aboard and player.position.y > 7.0, "se sube al puente")
	player.camera.rotation.x = -0.35
	await wait(0.4)
	check("zarpar" in main.hud.prompt.text, "el timón está delante: %s" % main.hud.prompt.text)
	await press(KEY_E)
	await wait(6.0)
	check(main.ship.position.z < -5.0 and absf(player.position.z - main.ship.position.z + 0.9) < 0.5, "la bocina suena y el barco zarpa con el jugador")
	for i in 100:
		await wait(1.0)
		if main.canal.arrived:
			break
	check(main.canal.arrived and "LLEGÓ AL MAR" in main.hud.message.text, "y llega al mar")
	main._rescue("Prueba.")
	await wait(0.2)
	check(not player.aboard and player.position.z > 10.0, "se puede volver a tierra")
	Engine.time_scale = 1.0
	main.free()
	await start_game()
	main._play()
	await wait(0.3)
	check(main.state.sailed and main.ship.position.y > 6.0 and main.canal.scene_left == 0.0, "al cargar sigue a flote")
