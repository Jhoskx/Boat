extends SceneTree
## godot --headless --path . -s tests/test_main.gd
## Juega un ciclo completo con teclado y ratón simulados. Busca los objetos por el tamaño de su colisión.

const MOUND := Vector3(2.8, 1.9, 2.8)
const WINCH := Vector3(1.6, 1.8, 1.6)
const HOOK_OR_ITEM := Vector3(1.1, 1.1, 1.1)
const LEVER := Vector3(1.2, 1.8, 1.2)
const CRATE := Vector3(2.6, 1.6, 1.6)
const COUNTER := Vector3(3.2, 2.8, 0.9)

var failed := false
var main: Node3D


func _initialize() -> void:
	_run()


func check(ok: bool, what: String) -> void:
	print("ok: " if ok else "FALLA: ", what)
	failed = failed or not ok


func _run() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		printerr("FALLA: la prueba no terminó")
		quit(1))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await wait(0.3)
	var state = main.state
	state.rng.seed = 1

	for mound in find(MOUND):
		await aim(mound, Vector3(signf(mound.global_position.x) * 1.5, 0, 3))
		for i in 5:
			await click()
	check(state.cleared() == 1.0, "se cavan los seis montones")

	await hook_cables()
	check(state.attached == [true, true], "se enganchan los dos cables")

	state.time = 50.0 # marea alta
	await pull()
	check(state.tugs == 1 and state.distance > 3.9, "el tirón mueve el barco")
	check(state.cleared() < 0.2 and state.attached == [false, false], "hay que preparar otra vez")
	await wait(2.0)
	check(is_equal_approx(main.ship.position.z, state.distance / 100.0), "el barco se ve donde dicen las reglas")
	check(find(MOUND).size() == 6, "vuelven los seis montones")

	check(find(CRATE).size() == 2, "caen dos contenedores")
	# Caen al azar y uno puede tapar al otro: se prueba por ambos lados.
	for attempt in 6:
		if find(CRATE).is_empty():
			break
		await aim(find(CRATE)[0], Vector3(0, 0, 3 if attempt % 2 == 0 else -3))
		for i in 3:
			await click()
	await wait(0.2)
	check(find(CRATE).is_empty(), "los contenedores se abren")

	var before: float = state.money
	for sale in 2:
		await aim(find(HOOK_OR_ITEM).filter(func(n: Node3D) -> bool: return n.global_position.z > 5.0)[0], Vector3(0, 0, 2.5))
		await press_e()
		await aim(find(COUNTER)[0], Vector3(0, 0, -2.5))
		await press_e()
		check(state.money > before, "se vende lo recogido")
		before = state.money
	check(before > 0.0, "vender da dinero")

	state.money = 100.0
	state.parts = 5
	for counter in find(COUNTER).slice(2):
		await aim(counter, Vector3(0, 0, -2.5))
		await press_e()
	check(state.levels.values() == [1, 1, 1, 1], "se compran las cuatro mejoras")

	for mound in find(MOUND):
		mound.get_child(0).disabled = true # ya se probó cavar
	state.levels.winch_l = 5
	await hook_cables()
	var distance: float = state.distance
	await pull()
	check(state.attached == [false, true] and state.distance == distance, "el cable flojo se rompe sin avanzar")

	quit(1 if failed else 0)


func hook_cables() -> void:
	var hooks := find(HOOK_OR_ITEM).filter(func(n: Node3D) -> bool: return n.global_position.z < 5.0)
	for side in 2:
		await aim(find(WINCH)[side], Vector3(0, 0, -2.5))
		await press_e()
		await aim(hooks[side], Vector3(0, 0, 2.8))
		await press_e()


func pull() -> void:
	await aim(find(LEVER)[0], Vector3(0, 0, -2.5))
	key_e(true)
	await wait(2.8)
	key_e(false)
	await wait(0.2)


func find(size: Vector3) -> Array:
	return main.find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool:
		var shape := n.get_child(0) as CollisionShape3D
		return shape.shape is BoxShape3D and shape.shape.size == size)


## Coloca al jugador junto al objeto, mirándolo.
func aim(target: Node3D, offset: Vector3) -> void:
	var at := target.global_position
	main.player.global_position = Vector3(at.x, 0.05, at.z) + offset
	main.player.rotation.y = atan2(offset.x, offset.z)
	var camera := root.get_camera_3d()
	camera.rotation.x = atan2(at.y - 1.65, Vector2(offset.x, offset.z).length())
	await wait(0.1)


func click() -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await wait(0.04)


func press_e() -> void:
	key_e(true)
	await wait(0.05)
	key_e(false)
	await wait(0.05)


func key_e(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = pressed
	Input.parse_input_event(event)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout
