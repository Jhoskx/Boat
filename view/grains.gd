extends Node3D
## La arena en el aire. Seca, es un chorro de granos finos; mojada, un pedazo compacto que no rueda. No cuenta kilos.

const GameState = preload("res://model/game_state.gd")
const DRY_COLOR := Color(0.9, 0.75, 0.48)
const WET_COLOR := Color(0.55, 0.43, 0.28)
const WET := 0.4 # humedad a partir de la cual se pega
const STREAMS := 6
const LUMPS := 6

signal landed # llegó lo lanzado

var state: GameState
var streams: Array[CPUParticles3D] = []
var lumps: Array[RigidBody3D] = []
var life := PackedFloat32Array()
var next_stream := 0
var next_lump := 0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _init(game_state: GameState) -> void:
	state = game_state
	var grain := BoxMesh.new()
	grain.size = Vector3.ONE * 0.022
	grain.material = _material(DRY_COLOR)
	grain.material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP # sin caras negras: parecían pimienta
	for i in STREAMS:
		var stream := CPUParticles3D.new()
		stream.emitting = false
		stream.one_shot = true
		stream.amount = 160
		stream.mesh = grain
		stream.gravity = Vector3.DOWN * gravity
		stream.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		streams.append(stream)
		add_child(stream)
	life.resize(LUMPS)
	for i in LUMPS:
		var body := RigidBody3D.new()
		body.mass = 3.0
		body.collision_layer = 0 # nadie choca con ellos
		body.collision_mask = 3 # ellos sí, con el suelo y la arena
		body.angular_damp = 8.0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.3, 0.1, 0.24)
		shape.shape = box
		body.add_child(shape)
		var view := MeshInstance3D.new()
		view.mesh = _lump_mesh(i)
		view.material_override = _material(WET_COLOR)
		body.add_child(view)
		body.freeze = true
		body.visible = false
		lumps.append(body)
		add_child(body)


## De la pala a la carretilla o a la tolva, con el arco que le toca por su peso.
func throw(from: Vector3, to: Vector3) -> void:
	var start := from + Vector3(0, 0.25, 0)
	var seconds := 0.45 + from.distance_to(to) * 0.05
	var velocity := (to - start) / seconds + Vector3.UP * gravity * seconds / 2.0
	get_tree().create_timer(seconds, false).timeout.connect(landed.emit)
	if state.weather.wet < WET:
		_pour(start, velocity, seconds, 0.16, 3.0)
		return
	var body := lumps[next_lump]
	body.position = start
	body.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
	body.freeze = false
	body.visible = true
	body.linear_velocity = velocity
	body.angular_velocity = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	life[next_lump] = seconds + 0.05
	next_lump = (next_lump + 1) % LUMPS


## Arena que cae de un techo.
func drop(from: Vector3) -> void:
	_pour(from, Vector3.DOWN * 0.5, 0.6, 0.2, 10.0)


func _physics_process(delta: float) -> void:
	var slides := state.field.slides
	if slides and state.weather.wet < WET and randf() < 0.3:
		var slide: PackedVector3Array = slides.pick_random()
		_pour(slide[0] + Vector3.UP * 0.1, (slide[1] - slide[0]).normalized() * 0.9, 0.5, 0.2, 25.0)
	slides.clear()
	for i in LUMPS:
		if life[i] > 0.0:
			life[i] -= delta
			if life[i] <= 0.0:
				lumps[i].visible = false
				lumps[i].freeze = true


func _pour(from: Vector3, velocity: Vector3, seconds: float, width: float, spread: float) -> void:
	var stream := streams[next_stream]
	next_stream = (next_stream + 1) % STREAMS
	stream.position = from
	stream.direction = velocity.normalized()
	stream.initial_velocity_min = velocity.length() * 0.96
	stream.initial_velocity_max = velocity.length() * 1.04
	stream.spread = spread
	stream.lifetime = seconds
	stream.explosiveness = 0.85
	stream.emission_sphere_radius = width
	stream.restart()


static func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material


## Pedazo aplanado de bordes rotos.
static func _lump_mesh(seed_: int) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 1.1
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 9
	ball.rings = 5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1) # caras planas, como arena partida
	var arrays := ball.get_mesh_arrays()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		var p: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		tool.add_vertex(p * (1.0 + noise.get_noise_3dv(p) * 0.9) * Vector3(0.2, 0.08, 0.16))
	tool.generate_normals()
	return tool.commit()
