extends "res://tests/test_main.gd"
## godot --headless --path . -s tests/test_hull.gd
## Juega lo propio de la etapa 3 con teclado y ratón simulados: compuertas, motor, bombas y herramientas nuevas.

const GameState = preload("res://model/game_state.gd")
const DOOR := Vector3(2.0, 10.5, 4.0)
const ENGINE := Vector3(0.5, 2.6, 3.0)
const LADDER := Vector3(0.3, 11.0, 1.2)
const PUMP := Vector3(1.6, 1.6, 1.6)
const SOCKET := Vector3(1.2, 1.4, 1.3)


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		printerr("FALLA: la prueba no terminó")
		quit(1))
	SaveFile.path = "user://prueba_casco_%d.save" % OS.get_process_id()
	Settings.path = "user://prueba_casco_%d.cfg" % OS.get_process_id()
	Settings.system_language = "es"
	clean()
	var s := GameState.new()
	s.removed = 2000.0
	s.next_stage()
	dig_out(s, Rect2(-8, -39, 16, 46), -5.0)
	s.removed = 500_000.0
	SaveFile.save(s)
	await start_game()
	main.title.continue_button.pressed.emit()
	await wait(0.3)

	# El paso a la etapa 3 desde el kiosko.
	await aim(kiosk(), Vector3(0, 0, -2.5))
	await press(KEY_E)
	check(main.shop.category == main.shop.NEXT and "casco" in main.shop.list.get_child(0).find_children("*", "Label", true, false)[0].text, "el kiosko ofrece la etapa 3")
	main.shop.buttons.stage.pressed.emit()
	for i in 200:
		await wait(0.05)
		if current_scene and current_scene != main and current_scene.get("state") and current_scene.state.stage == 3:
			main = current_scene
			break
	var state = main.state
	var player = main.player
	check(state.stage == 3 and "Etapa 3" in main.hud.message.text and find(DOOR).size() == 4, "se pasa a la etapa 3, con 4 compuertas")
	state.weather.shift = 999.0

	await look(Vector3(6, 0, -14), Vector3(0, 0, 2.5))
	await wait(0.4)
	check(absf(player.position.y + 5.0) < 0.6, "se camina por la cubierta entre las bodegas: %s" % player.position)
	dig_out(state, Rect2(-5, -11, 10, 6), -16.0)
	await wait(1.0)
	player.position = Vector3(0, -8, -8)
	await wait(1.5)
	check(player.position.y < -15.5, "se baja al fondo de la bodega")
	await look(Vector3(4.8, -14.5, -8), Vector3(-3, 0, 0))
	check(player.target() in find(LADDER) and "subir" in main.hud.prompt.text, "hay una escalera")
	await press(KEY_E)
	await wait(0.2)
	check(player.position.y > -5.2, "que saca a la cubierta")

	dig_out(state, Rect2(-16, -34, 9, 36), -12.0)
	await wait(1.0)
	await look(Vector3(-7, -10.5, -16), Vector3(-3.5, 0, 0))
	check("abrir la compuerta" in main.hud.prompt.text, "la compuerta se puede abrir")
	await press(KEY_E)
	await wait(0.5)
	check(state.gates == [1] and main.hull.doors[1].shape.disabled, "y se abre")

	dig_out(state, Rect2(7, -4, 9, 12), -12.0)
	await wait(1.0)
	state.parts = 8
	await look(Vector3(7, -8.0, 2), Vector3(3.5, 0, 0))
	check("reparar el motor" in main.hud.prompt.text, "se llega al motor del barco")
	await press(KEY_E)
	check(state.engine and "Genera: 4000 W" in await power_text(), "y reparado da 4000 W")

	state.money = 200_000.0
	for id in ["auger", "pump", "ship_motor", "ship_turbo"]:
		await shop(id)
	check(state.stock.pump == 1 and state.stock.ship_motor == 1 and state.stock.ship_turbo == 1, "se compran bomba y motores")
	player.selected = "pump"
	await look(Vector3(-20, 0, 8), Vector3(0, 0, 4))
	check("va sobre un pozo" in main.hud.prompt.text, "la bomba pide un pozo")
	state.battery = 100_000.0
	player.selected = "auger"
	await wait(0.1)
	check("perforar un pozo" in main.hud.prompt.text, "se puede perforar")
	hold(true)
	for i in 200:
		await wait(0.1)
		if state.wells and state.wells[0].depth >= 6.0:
			break
	hold(false)
	await wait(0.1)
	check(state.wells.size() == 1 and "Pozo listo" in main.hud.prompt.text and main.pumps.holes[0].visible, "la barrena hace el pozo")
	player.selected = "pump"
	await wait(0.1)
	check("poner bomba de arena" in main.hud.prompt.text, "y ahí cabe la bomba")
	var before: float = state.removed
	await click()
	await wait(2.5)
	check(find(PUMP).size() == 1 and state.removed > before + 250.0 and "Bombeas" in main.hud.power.text and main.pumps.pipes.multimesh.instance_count > 3, "bombea sola por su tubo")
	state.placed[-1].broken = true
	await aim(find(PUMP)[0], Vector3(0, 0, 3.2))
	check("desatascar" in main.hud.prompt.text, "atascada, pide ayuda")
	await press(KEY_E)
	check(not state.placed[-1].broken, "y E la desatasca")

	var socket: Node3D = main.hull.sockets[2]
	dig_out(state, Rect2(3, socket.position.z - 6, 14, 12), -5.0) # las cuestas ya habían llegado a la cubierta
	for i in 100: # hasta que se redibuje: la superficie vieja empujaría al jugador
		await wait(0.1)
		if not main.sand.jobs and not state.field.dirty.keys().any(func(chunk: Vector3i) -> bool: return main.sand.chunks.has(chunk) and main.sand.chunks[chunk].get_child(1).get_aabb().has_point(socket.position)):
			break
	check(find(SOCKET).size() == 4, "hay una toma por bodega")
	await look(socket.position, Vector3(0, 0, -2.6)) # al otro lado está la grúa
	check("instalar el motor turbo en la bodega 3" in main.hud.prompt.text, "se puede instalar el turbo: %s %s" % [player.position - socket.position, player.ray.get_collider()])
	await press(KEY_E)
	await wait(0.1)
	check(state.hold_motors[2] == "ship_turbo" and "bajar la palanca" in main.hud.prompt.text, "instalado, pide la palanca: %s, %s" % [state.hold_motors, main.hud.prompt.text])
	before = state.hold_kg(2)
	await press(KEY_E)
	await wait(2.5)
	check(state.hold_levers[2] and main.hull.jet.emitting and state.hold_kg(2) < before - 1400.0 and "Bombeando" in main.hud.prompt.text, "la arena sale por la chimenea")

	await shop("grid")
	await wait(0.1)
	check(main.camp.pole.visible and "Red eléctrica: hoy llevas" in main.hud.power.text and state.battery >= GameState.GRID_RESERVE, "se contrata la red eléctrica")
	state.time += GameState.DAY_SECONDS * fposmod(GameState.GRID_BILL_HOUR - state.day_time(), 1.0) - 0.05
	await wait(0.2)
	check("Factura de la luz" in main.hud.message.text, "y al amanecer llega la factura: %s, %.3f, %.0f" % [main.hud.message.text, state.day_time(), state.last_bill])
	for id in ["turbo_vacuum", "cannon", "quaker", "drone"]:
		await shop(id)
	check(player.carried().slice(0, 3) == ["vacuum", "cannon", "quaker"] and main.pumps.drone.visible, "las herramientas nuevas están en el inventario, y el dron vuela")
	state.battery = 100_000.0
	for id in ["vacuum", "cannon", "quaker"]:
		player.selected = id
		var removed: float = state.removed
		await look(Vector3(20, 0, -20), Vector3(0, 0, 4))
		await click()
		check(player.hand_tools[id].visible and (state.quake.left > 0.0 if id == "quaker" else state.removed > removed), "se usa: " + id)
		await wait(2.2 if id == "cannon" else 0.2)
	check(main._save(), "se guarda")
	main.free()
	await start_game()
	check(main.state.stage == 3 and main.state.gates == [1] and main.state.hold_motors[2] == "ship_turbo" and main.state.engine and main.hull.doors[1].shape.disabled, "y se carga igual")
	main.free()
	clean()
	quit(1 if failed else 0)


func power_text() -> String:
	await wait(0.05)
	return main.hud.power.text


## Deja sin arena un rectángulo hasta una altura.
func dig_out(state: GameState, area: Rect2, bottom: float) -> void:
	var f := state.field
	for c in f.NX * f.NZ:
		if area.has_point(f.center_of(c)):
			for y in range(maxi(f.solid[c], roundi((bottom - f.origin.y) / f.cell)), f.NY):
				f.fill[c * f.NY + y] = 0.0
	f.replace(f.fill)
