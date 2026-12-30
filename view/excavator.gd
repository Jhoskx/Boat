extends Node3D
## La excavadora: se conduce desde la cabina, cava con clic y guarda la arena en su tolva.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const SIZE := Vector3(1.65, 2.4, 2.4)
const PAINT := Color(0.75, 0.2, 0.18)
const DARK := Color(0.2, 0.21, 0.24)
const STEEL := Color(0.6, 0.63, 0.68)
const YELLOW := Color(0.95, 0.75, 0.15)
const ARM_REST := 0.5
const STICK_REST := -1.7

var state: GameState
var player: Player
var effects: Effects
var body: Interactable
var made: Node3D
var heap: MeshInstance3D
var rumble: AudioStreamPlayer
var swing: Tween


func _init(game_state: GameState, the_player: Player, the_effects: Effects) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	body = Interactable.new(self, SIZE, Vector3.ZERO)
	body.prompt = _prompt
	body.interact = func() -> void:
		if not player.hands_busy() and not state.excavator_buried():
			player.drive()
	made = model()
	made.position.y = -SIZE.y / 2
	body.add_child(made)
	heap = Build.ball(made, 0.48, Vector3(0, 1.05, 0.62), Color(0.93, 0.78, 0.5))
	rumble = effects.loop(0.5, 0.03)
	player.scooped.connect(_scoop)


func _ready() -> void:
	_process(0.0) # la pantalla principal está en pausa


func _physics_process(_delta: float) -> void:
	if player.driving:
		state.excavator_pos = player.position
		state.excavator_yaw = player.rotation.y


func _process(delta: float) -> void:
	visible = state.has("excavator")
	body.shape.disabled = player.driving or not visible
	body.position = (player.position if player.driving else state.excavator_pos) + Vector3(0, SIZE.y / 2, 0)
	body.rotation.y = state.excavator_yaw if not player.driving else player.rotation.y
	var fill := state.hopper_kg / state.hopper_size()
	heap.visible = fill > 0.0
	heap.scale = Vector3(1.1, 0.15 + fill * 0.75, 0.6)
	_set_rams(made)
	rumble.volume_linear = move_toward(rumble.volume_linear, 0.0 if not player.driving else 0.5 if player.velocity.length() > 1.0 else 0.3, delta)


func _prompt() -> String:
	if player.hands_busy():
		return "Tienes las manos ocupadas"
	return "Está enterrada: quítale la arena" if state.excavator_buried() else "E: subir a la excavadora"


## El brazo baja, recoge y vuelve en lo que tarda la palada.
func _scoop(seconds: float) -> void:
	if swing:
		swing.kill()
	var arm: Node3D = made.get_meta("arm")
	var stick: Node3D = made.get_meta("stick")
	swing = create_tween()
	swing.tween_property(arm, "rotation:x", -0.35, seconds * 0.3)
	swing.parallel().tween_property(stick, "rotation:x", -0.5, seconds * 0.3)
	swing.tween_property(stick, "rotation:x", -1.9, seconds * 0.25)
	swing.tween_property(arm, "rotation:x", ARM_REST, seconds * 0.35)
	swing.parallel().tween_property(stick, "rotation:x", STICK_REST, seconds * 0.35)


## Apoyada en y = 0 y mirando hacia −Z. Los metadatos arm y stick son las dos partes del brazo, y rams, sus pistones.
static func model() -> Node3D:
	var it := Node3D.new()
	var paint := PAINT
	var shade := PAINT.darkened(0.25)
	for x in [-0.62, 0.62]:
		build_track(it, Vector3(x, 0.29, 0))
	Build.box(it, Vector3(0.9, 0.2, 0.9), Vector3(0, 0.38, 0), DARK)
	_drum(it, 0.42, 0.14, Vector3(0, 0.56, 0), STEEL) # corona sobre la que gira
	Build.box(it, Vector3(1.45, 0.16, 2.1), Vector3(0, 0.71, 0.2), paint)
	Build.box(it, Vector3(1.49, 0.05, 2.14), Vector3(0, 0.64, 0.2), DARK, false)

	var tray := Node3D.new()
	tray.position = Vector3(0, 1.1, 0.62)
	tray.scale = Vector3.ONE * 0.68
	it.add_child(tray)
	build_hopper(tray, Vector3.ZERO, paint)

	# Motor y contrapeso, detrás.
	Build.box(it, Vector3(1.45, 0.62, 0.3), Vector3(0, 1.08, 1.17), paint)
	Build.box(it, Vector3(1.3, 0.08, 0.32), Vector3(0, 1.42, 1.17), shade)
	for y in [1.05, 1.13, 1.21, 1.29]: # rejillas
		Build.box(it, Vector3(0.8, 0.035, 0.03), Vector3(0, y, 1.33), DARK, false)
	for i in 8: # franjas de aviso
		Build.box(it, Vector3(1.4 / 8, 0.12, 0.02), Vector3(-0.6125 + i * 0.175, 0.86, 1.33), YELLOW if i % 2 == 0 else DARK, false)
	for x in [-0.6, 0.6]: # pilotos
		Build.box(it, Vector3(0.12, 0.08, 0.03), Vector3(x, 1.25, 1.33), Color(0.9, 0.35, 0.15), false)
	_drum(it, 0.05, 0.5, Vector3(-0.5, 1.68, 1.17), STEEL)
	_drum(it, 0.07, 0.06, Vector3(-0.5, 1.95, 1.17), DARK)

	# Cabina, abierta para ver bien.
	for x in [-0.45, 0.45]:
		for z in [-0.75, 0.18]:
			Build.box(it, Vector3(0.06, 1.55, 0.06), Vector3(x, 1.56, z), DARK, false)
		Build.box(it, Vector3(0.05, 0.36, 0.87), Vector3(x, 0.97, -0.28), paint)
		Build.box(it, Vector3(0.03, 0.03, 0.87), Vector3(x, 1.18, -0.28), STEEL, false)
		_drum(it, 0.07, 0.07, Vector3(x * 0.8, 2.36, -0.84), Color(0.85, 0.87, 0.8), Vector3(PI / 2, 0, 0)) # faros, de adorno
	Build.box(it, Vector3(1.0, 0.08, 1.08), Vector3(0, 2.38, -0.28), paint)
	Build.box(it, Vector3(0.7, 0.04, 0.7), Vector3(0, 2.44, -0.28), shade, false)
	_drum(it, 0.06, 0.1, Vector3(0.3, 2.5, 0.05), Color(1.0, 0.55, 0.1))
	Build.box(it, Vector3(0.84, 0.3, 0.05), Vector3(0, 0.94, -0.75), paint)
	Build.box(it, Vector3(0.42, 0.12, 0.42), Vector3(0, 1.0, -0.05), DARK) # asiento
	Build.box(it, Vector3(0.42, 0.55, 0.09), Vector3(0, 1.32, 0.14), DARK)
	Build.box(it, Vector3(0.5, 0.16, 0.12), Vector3(0, 1.16, -0.66), DARK) # tablero
	for x in [-0.14, 0.0, 0.14]:
		_drum(it, 0.045, 0.02, Vector3(x, 1.25, -0.66), Color(0.9, 0.92, 0.85))
	for x in [-0.28, 0.28]: # palancas
		Build.box(it, Vector3(0.03, 0.36, 0.03), Vector3(x, 1.12, -0.38), STEEL, false).rotation.x = -0.2
		Build.ball(it, 0.045, Vector3(x, 1.31, -0.42), Color(0.1, 0.1, 0.12), false)
	Build.box(it, Vector3(0.24, 0.3, 0.7), Vector3(-0.6, 0.94, -0.42), shade) # caja de herramientas
	Build.box(it, Vector3(0.02, 0.05, 0.16), Vector3(-0.73, 0.98, -0.42), STEEL, false)
	Build.box(it, Vector3(0.2, 0.04, 0.34), Vector3(-0.72, 0.6, 0.0), STEEL, false) # estribo
	Build.box(it, Vector3(0.16, 0.03, 0.03), Vector3(-0.54, 1.9, -0.78), DARK, false) # retrovisor
	Build.box(it, Vector3(0.1, 0.15, 0.03), Vector3(-0.66, 1.9, -0.78), DARK)

	# Brazo, a la derecha: dos piezas en ángulo, el balancín y la cuchara.
	for x in [0.49, 0.71]:
		Build.box(it, Vector3(0.04, 0.4, 0.34), Vector3(x, 0.95, -0.76), shade)
	var arm := Node3D.new()
	arm.position = Vector3(0.6, 1.0, -0.76)
	arm.rotation.x = ARM_REST
	it.add_child(arm)
	Build.box(arm, Vector3(0.15, 0.22, 0.98), Vector3(0, 0.165, -0.43), paint).rotation.x = 0.36
	Build.box(arm, Vector3(0.15, 0.2, 0.92), Vector3(0, 0.165, -1.26), paint).rotation.x = -0.4
	var stick := Node3D.new()
	stick.position.z = -1.65
	stick.rotation.x = STICK_REST
	arm.add_child(stick)
	Build.box(stick, Vector3(0.12, 0.16, 1.1), Vector3(0, 0, -0.38), shade)
	for joint: Array in [[arm, Vector3.ZERO], [arm, Vector3(0, 0.33, -0.86)], [stick, Vector3.ZERO], [stick, Vector3(0, 0, -0.9)]]:
		_drum(joint[0], 0.07, 0.24, joint[1], STEEL, Vector3(0, 0, PI / 2))
	var steel := DARK.lightened(0.15)
	Build.box(stick, Vector3(0.6, 0.05, 0.42), Vector3(0, 0.1, -1.12), steel) # cuchara, abierta hacia la cabina
	Build.box(stick, Vector3(0.6, 0.36, 0.05), Vector3(0, -0.06, -1.33), steel)
	Build.box(stick, Vector3(0.6, 0.22, 0.05), Vector3(0, 0.01, -0.92), steel)
	for x in [-0.29, 0.29]:
		Build.box(stick, Vector3(0.03, 0.32, 0.42), Vector3(x, -0.04, -1.12), steel)
	for x in [-0.24, -0.08, 0.08, 0.24]: # dientes
		Build.box(stick, Vector3(0.07, 0.17, 0.05), Vector3(x, -0.3, -1.33), STEEL, false)
	it.set_meta("arm", arm)
	it.set_meta("stick", stick)
	it.set_meta("rams", [
		_ram(it, it, Vector3(0.6, 0.78, -0.98), arm, Vector3(0, 0.12, -0.8), 0.4),
		_ram(it, arm, Vector3(0, 0.4, -0.65), stick, Vector3(0, 0.12, 0.14), 0.6),
		_ram(it, stick, Vector3(0, 0.15, -0.1), stick, Vector3(0, 0.14, -0.95), 0.45)])
	_set_rams(it)
	return it


## Un pistón entre dos puntos de piezas distintas: la camisa mide siempre lo mismo y el vástago se estira.
static func _ram(it: Node3D, from: Node3D, at: Vector3, to: Node3D, end: Vector3, long: float) -> Dictionary:
	return {from = from, at = at, to = to, end = end, long = long, case = _drum(it, 0.05, 1.0, Vector3.ZERO, DARK), rod = _drum(it, 0.027, 1.0, Vector3.ZERO, Color(0.85, 0.87, 0.9))}


static func _set_rams(it: Node3D) -> void:
	var arm: Node3D = it.get_meta("arm")
	var stick: Node3D = it.get_meta("stick")
	var places := {it: Transform3D.IDENTITY, arm: arm.transform, stick: arm.transform * stick.transform}
	for ram: Dictionary in it.get_meta("rams"):
		var from: Vector3 = places[ram.from] * ram.at
		var way: Vector3 = places[ram.to] * ram.end - from
		var turn := Basis(Quaternion(Vector3.UP, way.normalized()))
		var long := minf(ram.long, way.length())
		ram.case.transform = Transform3D(turn * Basis.from_scale(Vector3(1, long, 1)), from + way.normalized() * long / 2)
		ram.rod.transform = Transform3D(turn * Basis.from_scale(Vector3(1, way.length(), 1)), from + way / 2)


static func _drum(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, turn := Vector3.ZERO) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = 20
	var node := Build.mesh(parent, shape, pos, color, false)
	node.rotation = turn
	return node


static func build_hopper(parent: Node3D, pos: Vector3, paint := PAINT) -> void:
	for x in [-0.9, 0.9]:
		Build.box(parent, Vector3(0.08, 0.85, 1.1), pos + Vector3(x, 0, 0), paint.darkened(0.15))
	for z in [-0.52, 0.52]:
		Build.box(parent, Vector3(1.8, 0.85, 0.08), pos + Vector3(0, 0, z), paint.darkened(0.15))
	Build.box(parent, Vector3(1.75, 0.08, 1.0), pos + Vector3(0, -0.38, 0), paint.darkened(0.3))


static func build_track(parent: Node3D, pos: Vector3) -> void:
	var across := Vector3(0, 0, PI / 2)
	var rubber := Color(0.13, 0.13, 0.15)
	Build.box(parent, Vector3(0.24, 0.2, 1.4), pos, PAINT.darkened(0.35))
	for y in [-0.23, 0.23]:
		Build.box(parent, Vector3(0.34, 0.05, 1.6), pos + Vector3(0, y, 0), rubber)
		for i in 9: # tacos
			Build.box(parent, Vector3(0.38, 0.04, 0.09), pos + Vector3(0, y * 1.17, -0.8 + i * 0.2), DARK, false)
	for z in [-0.8, 0.8]:
		_drum(parent, 0.25, 0.34, pos + Vector3(0, 0, z), rubber, across)
		_drum(parent, 0.18, 0.36, pos + Vector3(0, 0, z), STEEL, across)
		_drum(parent, 0.07, 0.4, pos + Vector3(0, 0, z), PAINT, across)
		for i in 4: # tacos de la curva
			var angle := (i + 0.5) * PI / 4 - PI / 2
			var out := Vector3(0, sin(angle), cos(angle) * signf(z))
			Build.box(parent, Vector3(0.38, 0.04, 0.09), pos + Vector3(0, 0, z) + out * 0.26, DARK, false).rotation.x = atan2(out.z, out.y)
	for z in [-0.45, -0.15, 0.15, 0.45]: # rodillos
		_drum(parent, 0.1, 0.32, pos + Vector3(0, -0.11, z), STEEL, across)
