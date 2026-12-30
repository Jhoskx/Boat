extends Node3D
## La vía, el tren que carga y vende solo, y el dron que lo repara.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Grains = preload("res://view/grains.gd")
const Hud = preload("res://view/hud.gd")
const Conveyor = preload("res://view/conveyor.gd")
const LOCOMOTIVE := Vector3(1.5, 1.9, 2.6)
const STATION := Vector3(1.2, 3.0, 1.2)
const WAGON_GAP := 2.7
const SAND := Color(0.93, 0.78, 0.5)
const STEEL := Color(0.55, 0.58, 0.62)
const GREEN := Color(0.2, 0.5, 0.35)
const DARK := Color(0.2, 0.21, 0.24)
const WOOD := Color(0.5, 0.35, 0.22)

var state: GameState
var player: Player
var effects: Effects
var grains: Grains
var points: Array[Vector3] = []
var sections: Array[Interactable] = []
var track := Node3D.new()
var station: Interactable
var locomotive: Interactable
var wagons: Array[Node3D] = []
var drone := build_drone()
var rumble: AudioStreamPlayer
var spray := 0.0


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_grains: Grains) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	grains = the_grains
	rumble = effects.loop(0.5, 0.04)
	add_child(track)
	locomotive = Interactable.new(self, LOCOMOTIVE, Vector3.ZERO)
	locomotive.collision_layer = 4 # se puede apuntar, pero no atropella
	locomotive.works_pushing = true
	locomotive.prompt = _train_prompt
	locomotive.interact = func() -> void:
		if state.train.broken:
			state.fix_train()
			effects.play("clang")
	build_locomotive(locomotive)
	for i in GameState.UPGRADES.wagons.max + 1:
		var wagon := build_wagon()
		add_child(wagon)
		wagons.append(wagon)
	add_child(drone)


func _ready() -> void:
	_process(0.0) # la pantalla principal está en pausa


func _process(delta: float) -> void:
	var now := state.chain_points("rail")
	if now != points:
		if now.size() != points.size() and points and player.is_inside_tree():
			effects.play("knock")
		points = now
		_lay()
	var shown := state.has("train") and points.size() > 1
	var running := shown and state.train_running()
	locomotive.visible = shown
	locomotive.shape.disabled = not shown
	for i in wagons.size():
		wagons[i].visible = shown and i <= state.levels.wagons
	if shown:
		_put(locomotive, state.train.at, 0.95)
		var share: float = state.train.kg / state.stat("wagons")
		for i in wagons.size():
			_put(wagons[i], state.train.at - (i + 1) * WAGON_GAP, 0.7)
			var heap: Node3D = wagons[i].get_meta("heap")
			heap.visible = share > 0.02
			heap.scale = Vector3(1.0, 0.2 + share * 0.8, 1.5)
	rumble.volume_linear = move_toward(rumble.volume_linear, clampf(0.5 - locomotive.position.distance_to(player.position) * 0.012, 0.0, 0.4) if running else 0.0, delta)
	spray -= delta
	if running and state.train.way == 0 and spray <= 0.0: # el cargador lanza la arena al tren
		spray = 0.5
		if state.load_at != GameState.NOWHERE:
			grains.throw(state.load_at, locomotive.position + Vector3(0, 1, 0))
	_fly(delta)


func _lay() -> void:
	sections.clear()
	station = null
	for old in track.get_children():
		track.remove_child(old)
		old.queue_free()
	for i in range(1, points.size()):
		var from := points[i]
		var to := points[i - 1]
		var body := Interactable.new(track, Vector3(1.6, 0.4, from.distance_to(to)), Vector3.ZERO)
		body.collision_layer = 4
		body.prompt = _section_prompt
		body.interact = _take_last
		var made := section(from.distance_to(to))
		body.add_child(made)
		Conveyor.lay(body, from, to)
		sections.append(body)
		Build.box(track, Vector3(0.9, 1.1, 0.3), from - Vector3(0, 0.6, 0), STEEL.darkened(0.2))
	if points.size() > 1:
		station = Interactable.new(track, STATION, points[-1] + Vector3(1.8, 0.6, 0))
		station.collision_layer = 4
		station.works_pushing = true
		station.prompt = _train_prompt
		build_loader(station)


## Un punto a at metros del kiosko; antes del kiosko, la vía sigue recta.
func _put(node: Node3D, at: float, up: float) -> void:
	var i := 0
	while i < points.size() - 2 and at > points[i].distance_to(points[i + 1]):
		at -= points[i].distance_to(points[i + 1])
		i += 1
	var way := (points[i + 1] - points[i]).normalized()
	node.transform = Transform3D(Basis.looking_at(way), points[i] + way * at + Vector3(0, up, 0))


## El dron espera sobre el kiosko y vuela hasta lo que haya que arreglar.
func _fly(delta: float) -> void:
	drone.visible = state.has("drone")
	if not drone.visible:
		return
	var job := state.drone_job()
	var goal := Vector3(-4, 5.5, 20)
	if job == "train":
		goal = locomotive.position + Vector3(0, 2.2, 0)
	elif job:
		goal = state.chain_block(job) + Vector3(0, 3.0, 0)
	if drone.position == Vector3.ZERO:
		drone.position = goal
	drone.position = drone.position.move_toward(goal + Vector3(0, sin(state.time * 2.0) * 0.2, 0), delta * 14.0)
	for blade: Node3D in drone.get_meta("blades"):
		blade.rotation.y += delta * 30.0
	drone.get_meta("eye").mesh.material.albedo_color = Color(1.0, 0.6, 0.1) if job else Color(0.3, 1.0, 0.4)


func _train_prompt() -> String:
	if not state.has("train"):
		return "Aquí parará el tren: se compra en Máquinas"
	var trouble := state.train_trouble()
	if trouble:
		return "E: arreglar el tren" if state.train.broken else trouble
	return "%s con %s de %s" % [{1: "Va a cargar", 0: "Cargando", -1: "Lleva la arena a vender"}[state.train.way], Hud.weight(state.train.kg), Hud.weight(state.stat("wagons"))]


func _section_prompt() -> String:
	return "Tienes las manos ocupadas" if player.hands_busy() else "E: recoger el último tramo de vía"


func _take_last() -> void:
	if not player.hands_busy():
		state.take(state.chain("rail")[-1])


# --- Modelos ---

static func section(long: float) -> Node3D:
	var made := Node3D.new()
	for x in [-0.5, 0.5]:
		Build.box(made, Vector3(0.1, 0.14, long), Vector3(x, 0.05, 0), STEEL)
	var ties := maxi(2, int(long / 0.9))
	for i in ties:
		Build.box(made, Vector3(1.5, 0.1, 0.25), Vector3(0, -0.07, (i + 0.5 - ties / 2.0) * long / ties), WOOD, false)
	return made


static func build_locomotive(parent: Node3D) -> void:
	Build.box(parent, Vector3(1.3, 0.4, 2.6), Vector3(0, -0.45, 0), DARK)
	Build.box(parent, Vector3(1.1, 0.8, 1.6), Vector3(0, 0.1, -0.45), GREEN)
	Build.box(parent, Vector3(1.3, 1.4, 0.9), Vector3(0, 0.35, 0.8), GREEN.darkened(0.15))
	Build.box(parent, Vector3(1.1, 0.4, 0.5), Vector3(0, 0.65, 0.4), Color(0.6, 0.8, 0.9), false)
	Build.box(parent, Vector3(0.3, 0.5, 0.3), Vector3(0, 0.7, -0.8), DARK)
	for x in [-0.6, 0.6]:
		for z in [-0.8, 0.0, 0.8]:
			_wheel(parent, Vector3(x, -0.65, z))


static func build_wagon() -> Node3D:
	var made := Node3D.new()
	var paint := Color(0.75, 0.45, 0.2)
	Build.box(made, Vector3(1.3, 0.15, 2.2), Vector3(0, -0.2, 0), DARK)
	for x in [-0.65, 0.65]:
		Build.box(made, Vector3(0.1, 0.8, 2.2), Vector3(x, 0.2, 0), paint)
	for z in [-1.05, 1.05]:
		Build.box(made, Vector3(1.3, 0.8, 0.1), Vector3(0, 0.2, z), paint)
	for x in [-0.6, 0.6]:
		for z in [-0.7, 0.7]:
			_wheel(made, Vector3(x, -0.4, z))
	made.set_meta("heap", Build.ball(made, 0.62, Vector3(0, 0.4, 0), SAND, false))
	return made


static func _wheel(parent: Node3D, pos: Vector3) -> void:
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.25
	wheel.bottom_radius = 0.25
	wheel.height = 0.12
	Build.mesh(parent, wheel, pos, STEEL.darkened(0.3), false).rotation.z = PI / 2


static func build_loader(parent: Node3D) -> void:
	Build.box(parent, Vector3(1.0, 0.4, 1.0), Vector3(0, -1.3, 0), DARK)
	Build.box(parent, Vector3(0.4, 2.6, 0.4), Vector3(0, 0, 0), Color(0.92, 0.7, 0.2))
	Build.box(parent, Vector3(2.4, 0.3, 0.3), Vector3(-0.8, 1.3, 0), Color(0.92, 0.7, 0.2))
	Build.box(parent, Vector3(0.7, 0.5, 0.7), Vector3(-1.8, 1.05, 0), STEEL)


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
