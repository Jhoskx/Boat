extends CharacterBody3D
## Jugador: moverse, mirar, usar lo que apunta y lo que lleva en la mano.

const GameState = preload("res://model/game_state.gd")
const Settings = preload("res://model/settings.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const SPEED := 6.0
const REACH := 4.5

var state: GameState
var settings: Settings
var camera := Camera3D.new()
var ray := RayCast3D.new()
var shovel := Node3D.new()
var held_cable := -1 # lado del cable en la mano
var tension := -1.0 # de la palanca; < 0: no se está tensando
var shake := 0.0


func _init(game_state: GameState, the_settings: Settings) -> void:
	state = game_state
	settings = the_settings
	position = Vector3(0, 0.05, 16)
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
	ray.target_position = Vector3(0, 0, -REACH)
	ray.add_exception(self)
	camera.add_child(ray)
	shovel.position = Vector3(0.45, -0.45, -0.8)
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
	var input := Vector2.ZERO
	if tension < 0.0:
		input = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).normalized()
	var dir := basis * Vector3(input.x, 0, input.y)
	velocity = Vector3(dir.x * SPEED, velocity.y - 9.8 * delta, dir.z * SPEED)
	move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * 0.0025 * settings.sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.0025 * settings.sensitivity, -1.4, 1.4)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_use_tool()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E and tension < 0.0:
			_interact()


func target() -> Interactable:
	return ray.get_collider() as Interactable


func hands_busy() -> bool:
	return held_cable >= 0 or state.held_item != ""


func _use_tool() -> void:
	var t := target()
	if not t or not t.use_tool.is_valid() or hands_busy() or tension >= 0.0:
		return
	var swing := create_tween()
	swing.tween_property(shovel, "rotation:x", -0.9, 0.07)
	swing.tween_property(shovel, "rotation:x", 0.0, 0.16)
	t.use_tool.call(ray.get_collision_point())


func _interact() -> void:
	var t := target()
	if t and t.interact.is_valid():
		t.interact.call()
