extends Node3D
## La excavadora: se conduce desde la cabina, cava con clic y guarda la arena en su tolva.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const SIZE := Vector3(2.4, 2.4, 2.9)
const YELLOW := Color(0.95, 0.68, 0.15)
const DARK := Color(0.2, 0.21, 0.24)
const ARM_REST := 0.5
const STICK_REST := -1.7

var state: GameState
var player: Player
var effects: Effects
var body: Interactable
var made: Node3D
var heap: MeshInstance3D
var tier := 0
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
	_dress()
	rumble = effects.loop(0.5, 0.03)
	player.scooped.connect(_scoop)


## El modelo de la que se tenga, y la arena de su tolva.
func _dress() -> void:
	tier = state.tier("excavator")
	if made:
		made.queue_free()
	made = model(tier)
	made.position.y = -SIZE.y / 2
	body.add_child(made)
	heap = Build.ball(made, 0.7, Vector3(0, 1.2, 0.85), Color(0.93, 0.78, 0.5))


func _ready() -> void:
	_process(0.0) # la pantalla principal está en pausa


func _physics_process(_delta: float) -> void:
	if player.driving:
		state.excavator_pos = player.position
		state.excavator_yaw = player.rotation.y


func _process(delta: float) -> void:
	visible = state.levels.excavator > 0
	if tier != state.tier("excavator"):
		_dress()
	body.shape.disabled = player.driving or not visible
	body.position = (player.position if player.driving else state.excavator_pos) + Vector3(0, SIZE.y / 2, 0)
	body.rotation.y = state.excavator_yaw if not player.driving else player.rotation.y
	var fill := state.hopper_kg / state.hopper_size()
	heap.visible = fill > 0.0
	heap.scale = Vector3(1.1, 0.15 + fill * 0.75, 0.6)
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


## Apoyada en y = 0 y mirando hacia −Z. Los metadatos arm y stick son las dos partes del brazo.
static func model(which := 0) -> Node3D:
	var it := Node3D.new()
	it.scale = Vector3.ONE * [1.0, 1.1, 1.2][which]
	var paint: Color = [YELLOW, Color(0.9, 0.45, 0.15), Color(0.75, 0.2, 0.18)][which]
	for x in [-0.95, 0.95]:
		build_track(it, Vector3(x, 0.33, 0))
	Build.box(it, Vector3(1.8, 0.3, 2.5), Vector3(0, 0.75, 0.1), paint)
	build_hopper(it, Vector3(0, 1.3, 0.85), paint)
	for x in [-0.72, 0.72]: # cabina, abierta para ver bien
		for z in [-0.95, 0.25]:
			Build.box(it, Vector3(0.08, 1.95, 0.08), Vector3(x, 1.85, z), DARK, false)
	Build.box(it, Vector3(1.6, 0.1, 1.4), Vector3(0, 2.85, -0.35), paint)
	Build.box(it, Vector3(1.4, 0.3, 0.08), Vector3(0, 1.05, -0.98), paint)
	var arm := Node3D.new()
	arm.position = Vector3(0.98, 1.2, -1.05)
	arm.rotation.x = ARM_REST
	it.add_child(arm)
	Build.box(arm, Vector3(0.22, 0.26, 2.4), Vector3(0, 0, -1.2), paint)
	var stick := Node3D.new()
	stick.position.z = -2.35
	stick.rotation.x = STICK_REST
	arm.add_child(stick)
	Build.box(stick, Vector3(0.18, 0.2, 1.4), Vector3(0, 0, -0.7), paint.darkened(0.1))
	Build.box(stick, Vector3(0.85, 0.5, 0.55), Vector3(0, -0.12, -1.55), DARK)
	for x in [-0.3, 0.0, 0.3]: # dientes
		Build.box(stick, Vector3(0.1, 0.08, 0.25), Vector3(x, -0.33, -1.9), Color(0.7, 0.72, 0.76), false)
	it.set_meta("arm", arm)
	it.set_meta("stick", stick)
	return it


static func build_hopper(parent: Node3D, pos: Vector3, paint := YELLOW) -> void:
	for x in [-0.9, 0.9]:
		Build.box(parent, Vector3(0.08, 0.85, 1.1), pos + Vector3(x, 0, 0), paint.darkened(0.15))
	for z in [-0.52, 0.52]:
		Build.box(parent, Vector3(1.8, 0.85, 0.08), pos + Vector3(0, 0, z), paint.darkened(0.15))
	Build.box(parent, Vector3(1.75, 0.08, 1.0), pos + Vector3(0, -0.38, 0), paint.darkened(0.3))


static func build_track(parent: Node3D, pos: Vector3) -> void:
	Build.box(parent, Vector3(0.48, 0.62, 2.3), pos, DARK)
	for z in [-1.15, 1.15]:
		var end := CylinderMesh.new()
		end.top_radius = 0.31
		end.bottom_radius = 0.31
		end.height = 0.48
		Build.mesh(parent, end, pos + Vector3(0, 0, z), DARK).rotation.z = PI / 2
	for z in [-0.8, -0.27, 0.27, 0.8]:
		Build.box(parent, Vector3(0.52, 0.26, 0.26), pos + Vector3(0, -0.05, z), Color(0.5, 0.52, 0.56), false)
