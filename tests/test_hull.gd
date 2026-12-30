extends "res://tests/test_main.gd"
## godot --headless --path . -s tests/test_hull.gd
## Juega lo propio de la etapa 3 con teclado y ratón simulados: compuertas, motor, tren y herramientas nuevas.

const GameState = preload("res://model/game_state.gd")
const DOOR := Vector3(2.0, 10.5, 4.0)
const ENGINE := Vector3(0.5, 2.6, 3.0)
const LADDER := Vector3(0.3, 11.0, 1.2)
const LOCOMOTIVE := Vector3(1.5, 1.9, 2.6)


func _run() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		printerr("FALLA: la prueba no terminó")
		quit(1))
	SaveFile.path = "user://prueba_casco_%d.save" % OS.get_process_id()
	Settings.path = "user://prueba_casco_%d.cfg" % OS.get_process_id()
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
	check(absf(player.position.y + 5.0) < 0.3, "se camina por la cubierta entre las bodegas")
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

	state.money = 100_000.0
	await shop("train")
	for i in 3:
		await shop("rail")
	check(state.levels.train == 1 and state.stock.rail == 3, "se compran el tren y la vía")
	player.selected = "rail"
	for spot: Vector3 in [Vector3(-11, 0, 15.5), Vector3(-16, 0, 12)]:
		await look(spot, Vector3(0, 0, 3))
		check("poner tramo de vía" in main.hud.prompt.text, "cabe un tramo")
		await click()
	await wait(0.1)
	check(state.chain("rail").size() == 2 and find(LOCOMOTIVE)[0].visible, "se pone la vía y sale el tren")
	player.select("")
	for i in 16:
		state.train.broken = false
		await wait(0.5)
	check(state.train.kg > 1000.0 and "Tren:" in main.hud.power.text, "el tren carga solo")
	state.train.broken = true
	var engine_: Node3D = find(LOCOMOTIVE)[0]
	await look(engine_.position, Vector3(0, 0, 3.2))
	check("arreglar" in main.hud.prompt.text, "averiado, pide ayuda")
	await press(KEY_E)
	check(not state.train.broken, "y E lo arregla")

	for id in ["turbo_vacuum", "cannon", "quaker", "drone"]:
		await shop(id)
	check(player.carried().slice(0, 3) == ["vacuum", "cannon", "quaker"] and main.railway.drone.visible, "las herramientas nuevas están en el inventario, y el dron vuela")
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
	check(main.state.stage == 3 and main.state.gates == [1] and main.state.engine and main.hull.doors[1].shape.disabled, "y se carga igual")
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
