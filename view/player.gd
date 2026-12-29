extends CharacterBody3D
## Jugador: moverse, mirar, usar lo que apunta y lo que lleva en la mano.

const GameState = preload("res://model/game_state.gd")
const Settings = preload("res://model/settings.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const SPEED := 6.0
const REACH := 6.0
const SHOVEL_REST := Vector3(0.45, -0.45, -0.8)
const DIG_SECONDS := 0.35 # entre paladas

var state: GameState
var settings: Settings
var camera := Camera3D.new()
var ray := RayCast3D.new()
var shovel := Node3D.new()
var pushing := false # lleva la carretilla
var digging := false # mantiene el clic
var cooldown := 0.0
var blocked := false # el último intento de usar la pala no sirvió
var shake := 0.0


func _init(game_state: GameState, the_settings: Settings) -> void:
	state = game_state
	settings = the_settings
	position = Vector3(0, 0.05, 13)
	collision_mask = 3 # la arena está en la capa 2
	ray.collision_mask = 3
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	camera.position.y = 1.65
	camera.far = 600.0
	add_child(camera)
	ray.target_position = Vector3(0.002, 0, -REACH) # alineado justo con la rejilla de arena, el rayo puede atravesarla
	ray.add_exception(self)
	camera.add_child(ray)
	shovel.position = SHOVEL_REST
	camera.add_child(shovel)
	Build.box(shovel, Vector3(0.05, 0.05, 0.9), Vector3.ZERO, Color(0.55, 0.38, 0.22), false).rotation = Vector3(0.35, 0.2, 0)
	Build.box(shovel, Vector3(0.26, 0.03, 0.32), Vector3(-0.1, 0.2, -0.55), Color(0.7, 0.72, 0.76), false).rotation = Vector3(0.35, 0.2, 0)
	for part: MeshInstance3D in shovel.get_children():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	shake = move_toward(shake, 0.0, delta * 0.12)
	camera.h_offset = randf_range(-shake, shake)
	camera.v_offset = randf_range(-shake, shake)
	shovel.visible = not hands_busy()


func _physics_process(delta: float) -> void:
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).normalized()
	var speed := state.stat("wheel") if pushing else SPEED
	var dir := basis * Vector3(input.x, 0, input.y)
	velocity = Vector3(dir.x * speed, velocity.y - 9.8 * delta, dir.z * speed)
	move_and_slide()
	# La arena que se desmorona encima no debe dejar al jugador debajo.
	var ground := state.field.surface(position)
	if position.y < ground - 0.4:
		position.y = ground
	cooldown -= delta
	if cooldown < -1.0:
		blocked = false
	if digging and cooldown <= 0.0:
		_use_tool()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * 0.0025 * settings.sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.0025 * settings.sensitivity, -1.4, 1.4)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		digging = event.pressed
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			_interact()


func target() -> Interactable:
	return ray.get_collider() as Interactable


func hands_busy() -> bool:
	return pushing or state.held_item != ""


func _use_tool() -> void:
	var t := target()
	if not t or not t.use_tool.is_valid() or hands_busy():
		return
	cooldown = DIG_SECONDS
	var point := ray.get_collision_point()
	blocked = not t.use_tool.call(point)
	if not blocked:
		_swing(point)


## La pala llega hasta donde golpea y vuelve.
func _swing(point: Vector3) -> void:
	var tip := Vector3(-0.1, 0.0, -0.9) # punta de la pala respecto a su centro
	var swing := create_tween()
	swing.tween_property(shovel, "position", camera.to_local(point) - tip, 0.1)
	swing.parallel().tween_property(shovel, "rotation:x", -0.5, 0.1)
	swing.tween_property(shovel, "position", SHOVEL_REST, 0.18)
	swing.parallel().tween_property(shovel, "rotation:x", 0.0, 0.18)


func _interact() -> void:
	var t := target()
	if pushing and not (t and t.works_pushing):
		pushing = false
	elif t and t.interact.is_valid():
		t.interact.call()
