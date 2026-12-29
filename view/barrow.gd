extends Node3D
## La carretilla: se llena al cavar cerca y se empuja hasta el kiosko.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Player = preload("res://view/player.gd")

var state: GameState
var player: Player
var body: Interactable
var heap: MeshInstance3D
var look: Node3D
var tier := 0


func _init(game_state: GameState, the_player: Player) -> void:
	state = game_state
	player = the_player
	body = Interactable.new(self, Vector3(1.0, 0.9, 1.4), Vector3.ZERO)
	body.prompt = func() -> String: return "Tienes las manos ocupadas" if player.hands_busy() else "E: empujar la carretilla" + (" y vaciar en ella la mochila" if state.pack_kg > 0.0 and not state.barrow_full() else "")
	body.interact = func() -> void:
		if not player.hands_busy():
			player.pushing = true
			state.pour_pack()
	_dress()


## El modelo de la carretilla que se tenga, y su montón de arena.
func _dress() -> void:
	tier = state.tier("barrow")
	if look:
		look.queue_free()
	look = build(tier)
	body.add_child(look)
	heap = Build.ball(look, 0.5, Vector3(0, -0.07, 0), Color(0.93, 0.78, 0.5))
	heap.mesh.is_hemisphere = true
	heap.mesh.height = 0.5


## which: carretilla, carretilla doble o carro.
static func build(which: int) -> Node3D:
	var parent := Node3D.new()
	parent.scale = [Vector3.ONE, Vector3(1.25, 1.1, 1.15), Vector3(1.4, 1.25, 1.5)][which]
	parent.position.y = 0.45 * (parent.scale.y - 1.0) # apoyada en el suelo
	var green: Color = [Color(0.25, 0.5, 0.35), Color(0.22, 0.42, 0.65), Color(0.8, 0.42, 0.18)][which]
	var wood := Color(0.55, 0.38, 0.22)
	Build.box(parent, Vector3(0.9, 0.08, 1.1), Vector3(0, -0.12, 0), green)
	for x in [-0.45, 0.45]:
		Build.box(parent, Vector3(0.06, 0.4, 1.1), Vector3(x, 0.08, 0), green)
		Build.box(parent, Vector3(0.07, 0.07, 0.9), Vector3(x * 0.8, -0.05, 0.9), wood)
		Build.box(parent, Vector3(0.07, 0.35, 0.07), Vector3(x * 0.8, -0.28, 0.4), wood)
	for z in [-0.55, 0.55]:
		Build.box(parent, Vector3(0.96, 0.4, 0.06), Vector3(0, 0.08, z), green)
	for x: float in [[0.0], [-0.3, 0.3], [-0.38, 0.38]][which]:
		build_wheel(parent, Vector3(x, -0.21, -0.6))
	return parent


static func build_wheel(parent: Node3D, pos: Vector3) -> void:
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.24
	wheel.bottom_radius = 0.24
	wheel.height = 0.14
	Build.mesh(parent, wheel, pos, Color(0.2, 0.2, 0.22)).rotation.z = PI / 2


func _physics_process(delta: float) -> void:
	body.shape.disabled = player.pushing # que no estorbe al jugador ni a lo que apunta
	if player.pushing:
		_follow_player()
	var ground := state.field.ground_at(state.barrow_pos + Vector3(0, 0.5, 0))
	state.barrow_pos.y = move_toward(state.barrow_pos.y, ground, delta * 6.0)
	restore()


## Muestra lo que dicen las reglas.
func restore() -> void:
	if tier != state.tier("barrow"):
		_dress()
	body.position = state.barrow_pos + Vector3(0, 0.45, 0)
	body.rotation.y = state.barrow_yaw
	var fill := state.load_kg / state.stat("barrow")
	heap.visible = fill > 0.0
	heap.scale = Vector3(0.85, maxf(0.05, fill), 1.05)


## Va delante del jugador, más cerca si hay una pared.
func _follow_player() -> void:
	var from := player.position + Vector3(0, 0.6, 0)
	var forward := -player.basis.z
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * 2.3, 1, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var distance := clampf(from.distance_to(hit.position) - 0.8, 0.2, 1.5) if hit else 1.5
	var pos := player.position + forward * distance
	# Una pared de arena también la para: si no, saldría por encima del túnel.
	while distance > 0.2 and state.field.ground_at(pos + Vector3(0, 0.5, 0)) > player.position.y + 1.0:
		distance -= 0.1
		pos = player.position + forward * distance
	state.barrow_pos = Vector3(pos.x, state.barrow_pos.y, pos.z)
	state.barrow_yaw = player.rotation.y
