extends Node3D
## Los pozos y los tubos de las bombas de arena, su sonido y el dron que las desatasca. Las bombas las dibuja placed.gd.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const KIOSK := Vector3(-2.2, 0.6, 19.5)
const OUTLET := Vector3(32, 0.9, -231) # por aquí sale al mar la arena de la tubería
const PIECE := 4.0 # m de cada trozo de tubo
const STEEL := Color(0.55, 0.58, 0.62)
const DARK := Color(0.2, 0.21, 0.24)

var state: GameState
var player: Player
var pipes := MultiMeshInstance3D.new()
var drone := build_drone()
var outlet := build_outlet()
var spill := CPUParticles3D.new()
var hum: AudioStreamPlayer
var holes: Array[Node3D] = []
var wait := 0.0


func _init(game_state: GameState, the_player: Player, effects: Effects) -> void:
	state = game_state
	player = the_player
	hum = effects.loop(0.5, 0.06)
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.14
	pipe.bottom_radius = 0.14
	pipe.height = 1.0
	pipe.radial_segments = 8
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.2, 0.5, 0.6)
	pipe.material = paint
	pipes.multimesh = MultiMesh.new()
	pipes.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	pipes.multimesh.mesh = pipe
	add_child(pipes)
	add_child(drone)
	outlet.position = OUTLET
	add_child(outlet)
	spill.position = OUTLET + Vector3(0, 0, -2.2)
	spill.amount = 200
	spill.lifetime = 1.6
	spill.direction = Vector3(0, 0.2, -1)
	spill.spread = 8.0
	spill.initial_velocity_min = 6.0
	spill.initial_velocity_max = 9.0
	var clod := BoxMesh.new()
	clod.size = Vector3.ONE * 0.3
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.93, 0.78, 0.5)
	clod.material = sand
	spill.mesh = clod
	add_child(spill)


func _ready() -> void:
	_process(0.0) # la pantalla principal está en pausa


func _process(delta: float) -> void:
	wait -= delta
	if wait <= 0.0: # la arena baja despacio: basta con recolocar los tubos de vez en cuando
		wait = 0.5
		_lay_pipes()
	_show_wells()
	var near := 0.0
	for thing in state.placed:
		if thing.kind in GameState.PUMPS and state.pump_trouble(thing) == "":
			near = maxf(near, 0.35 - thing.pos.distance_to(player.position) * 0.015)
	outlet.visible = state.has("pipeline")
	spill.emitting = outlet.visible and state.placed.any(func(thing: Dictionary) -> bool: return thing.kind in GameState.PUMPS and state.pump_trouble(thing) == "")
	hum.volume_linear = move_toward(hum.volume_linear, near, delta)
	_fly(delta)


## Cada pozo: un tubo de acero que asoma, oscuro por dentro, con la arena sacada alrededor.
func _show_wells() -> void:
	while holes.size() < state.wells.size():
		var hole := Node3D.new()
		var heap := TorusMesh.new()
		heap.inner_radius = 0.4
		heap.outer_radius = 1.0
		Build.mesh(hole, heap, Vector3.ZERO, Color(0.85, 0.69, 0.42))
		var casing := CylinderMesh.new()
		casing.top_radius = 0.45
		casing.bottom_radius = 0.45
		casing.height = 0.9
		Build.mesh(hole, casing, Vector3.ZERO, STEEL)
		var dark := CylinderMesh.new()
		dark.top_radius = 0.38
		dark.bottom_radius = 0.38
		dark.height = 0.02
		Build.mesh(hole, dark, Vector3(0, 0.45, 0), Color(0.05, 0.04, 0.03), false)
		add_child(hole)
		holes.append(hole)
	for i in holes.size():
		holes[i].visible = i < state.wells.size()
		if holes[i].visible:
			var done: float = state.wells[i].depth / GameState.WELL_DEPTH
			holes[i].position = state.wells[i].pos
			holes[i].get_child(0).scale = Vector3.ONE * (0.4 + 0.6 * done)
			for part in [1, 2]: # el tubo se pone al llegar abajo
				holes[i].get_child(part).visible = done >= 1.0


## Un tubo del kiosko a cada bomba, apoyado en lo que haya debajo.
func _lay_pipes() -> void:
	var pieces: Array[Transform3D] = []
	for thing in state.placed:
		if thing.kind not in GameState.PUMPS:
			continue
		_run_pipe(pieces, KIOSK, thing.pos + Vector3(0, 0.6, 0))
		if state.has("pipeline"):
			_run_pipe(pieces, thing.pos + Vector3(0, 0.6, 0), OUTLET)
	pipes.multimesh.instance_count = pieces.size()
	for i in pieces.size():
		pipes.multimesh.set_instance_transform(i, pieces[i])


func _run_pipe(pieces: Array[Transform3D], start: Vector3, end: Vector3) -> void:
	var count := maxi(1, ceili(start.distance_to(end) / PIECE))
	var from := start
	for i in range(1, count + 1):
		var to := start.lerp(end, i / float(count))
		if i < count:
			to.y = maxf(state.field.surface(to), state.water_at(to)) + 0.15
		var way := to - from
		var side := way.cross(Vector3.UP).normalized() if absf(way.normalized().y) < 0.99 else Vector3.RIGHT
		pieces.append(Transform3D(Basis(side, way, side.cross(way.normalized())), (from + to) / 2))
		from = to


## El dron espera sobre el kiosko y vuela hasta lo que haya que arreglar.
func _fly(delta: float) -> void:
	drone.visible = state.has("drone")
	if not drone.visible:
		return
	var job := state.drone_job()
	var busy := job != GameState.NOWHERE
	var goal := job + Vector3(0, 3.0, 0) if busy else Vector3(-4, 5.5, 20)
	if drone.position == Vector3.ZERO:
		drone.position = goal
	drone.position = drone.position.move_toward(goal + Vector3(0, sin(state.time * 2.0) * 0.2, 0), delta * 14.0)
	for blade: Node3D in drone.get_meta("blades"):
		blade.rotation.y += delta * 30.0
	drone.get_meta("eye").mesh.material.albedo_color = Color(1.0, 0.6, 0.1) if busy else Color(0.3, 1.0, 0.4)


## La boca de la tubería, hacia −Z.
static func build_outlet() -> Node3D:
	var made := Node3D.new()
	var paint := Color(0.2, 0.5, 0.6)
	for part: Array in [[0.55, 4.0, 0.0, paint], [0.7, 0.3, -1.9, STEEL], [0.7, 0.3, 0.6, STEEL], [0.46, 0.05, -2.06, Color(0.05, 0.04, 0.03)]]: # radio, largo, z y color
		var tube := CylinderMesh.new()
		tube.top_radius = part[0]
		tube.bottom_radius = part[0]
		tube.height = part[1]
		Build.mesh(made, tube, Vector3(0, 0, part[2]), part[3]).rotation.x = PI / 2
	for z in [-1.2, 1.2]:
		Build.box(made, Vector3(1.5, 0.9, 0.3), Vector3(0, -0.6, z), DARK)
	return made


static func build_drone() -> Node3D:
	var made := Node3D.new()
	var blades := []
	Build.box(made, Vector3(0.6, 0.25, 0.6), Vector3.ZERO, Color(0.92, 0.55, 0.15))
	made.set_meta("eye", Build.box(made, Vector3(0.25, 0.1, 0.05), Vector3(0, 0, -0.32), Color(0.3, 1.0, 0.4), false))
	for x in [-0.5, 0.5]:
		for z in [-0.5, 0.5]:
			Build.box(made, Vector3(0.12, 0.1, 0.12), Vector3(x, 0.05, z), DARK)
			blades.append(Build.box(made, Vector3(0.7, 0.02, 0.08), Vector3(x, 0.14, z), STEEL, false))
	for turn in [PI / 4, -PI / 4]:
		Build.box(made, Vector3(1.4, 0.06, 0.08), Vector3.ZERO, DARK).rotation.y = turn
	made.set_meta("blades", blades)
	return made
