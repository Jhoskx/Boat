extends CharacterBody3D
## Jugador: moverse, mirar, usar lo que apunta y lo que lleva en la mano.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")
const Settings = preload("res://model/settings.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const SPEED := 6.0
const REACH := 6.0
const SHOVEL_REST := Vector3(0.45, -0.45, -0.8)
const JUMP_SPEED := 4.7 # algo más de 1 m
const STAND := 1.8
const CROUCH := 1.0
const CROUCH_SPEED := 0.5 # parte de la velocidad normal
const CAMP := Vector3(0, 0.05, 14.5) # donde se empieza y se reaparece, sobre suelo que no se puede cavar
const BURY_SECONDS := 0.8 # con la cabeza bajo la arena
const CLIMB_SPEED := 1.5 # al salir de la arena que cae encima
const STEP := 0.45 # m entre pisadas
const PRINT := 0.3 # hondura de una pisada, en bloques de arena
const DIG_SECONDS := 0.35 # entre paladas

signal buried

var state: GameState
var settings: Settings
var camera := Camera3D.new()
var ray := RayCast3D.new()
var shovel := Node3D.new()
var capsule := CapsuleShape3D.new()
var capsule_node := CollisionShape3D.new()
var pushing := false # lleva la carretilla
var digging := false # mantiene el clic
var cooldown := 0.0
var blocked := false # el último intento de usar la pala no sirvió
var shake := 0.0
var sunk := 0.0 # segundos con la cabeza bajo la arena
var last_step := CAMP
var swing: Tween
var detecting := false # detector encendido, con T
var selected := "" # lo elegido en el inventario; vacío es la pala
var motor: MeshInstance3D
var foot := 0.12 # pie que toca, a un lado u otro


func _init(game_state: GameState, the_settings: Settings) -> void:
	state = game_state
	settings = the_settings
	position = CAMP
	collision_mask = 3 # la arena está en la capa 2
	ray.collision_mask = 7 # los puntales están en la capa 3
	capsule.radius = 0.35
	capsule_node.shape = capsule
	add_child(capsule_node)
	_set_height(STAND)
	camera.far = 600.0
	add_child(camera)
	ray.target_position = Vector3(0.002, 0, -REACH) # alineado justo con la rejilla de arena, el rayo puede atravesarla
	ray.add_exception(self)
	camera.add_child(ray)
	shovel.position = SHOVEL_REST
	camera.add_child(shovel)
	Build.box(shovel, Vector3(0.05, 0.05, 0.9), Vector3.ZERO, Color(0.55, 0.38, 0.22), false).rotation = Vector3(0.35, 0.2, 0)
	Build.box(shovel, Vector3(0.26, 0.03, 0.32), Vector3(-0.1, 0.2, -0.55), Color(0.7, 0.72, 0.76), false).rotation = Vector3(0.35, 0.2, 0)
	motor = Build.box(shovel, Vector3(0.09, 0.09, 0.16), Vector3(-0.05, 0.1, -0.24), Color(0.85, 0.35, 0.2), false)
	for part: MeshInstance3D in shovel.get_children():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	shake = move_toward(shake, 0.0, delta * 0.12)
	camera.h_offset = randf_range(-shake, shake)
	camera.v_offset = randf_range(-shake, shake)
	shovel.visible = not hands_busy() and selected == ""
	motor.visible = state.levels.motor > 0


func _physics_process(delta: float) -> void:
	var input := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).normalized()
	_crouch(delta)
	var speed := state.stat("wheel") if pushing else SPEED
	if capsule.height < STAND - 0.05:
		speed *= CROUCH_SPEED
	var dir := basis * Vector3(input.x, 0, input.y)
	var jumping := Input.is_physical_key_pressed(KEY_SPACE) and is_on_floor() and not pushing
	velocity = Vector3(dir.x * speed, velocity.y - 9.8 * delta if not jumping else JUMP_SPEED, dir.z * speed)
	if state.field.inside(position + Vector3.UP * (capsule.height - 0.2)) or position.y < SandField.ORIGIN.y - 1.0:
		sunk += delta
		if sunk > BURY_SECONDS:
			buried.emit()
		return
	sunk = 0.0
	if state.field.inside(position + Vector3.UP * 0.3): # con arena hasta las rodillas, sale poco a poco
		velocity = Vector3.UP * CLIMB_SPEED
	var falling := -velocity.y
	var airborne := not is_on_floor()
	move_and_slide()
	if is_on_floor():
		_tread(falling if airborne else 0.0)
	cooldown -= delta
	if input or digging:
		state.touch()
	if cooldown < -1.0:
		blocked = false
	if digging and cooldown <= 0.0:
		_use_tool()


## Vuelve al campamento.
func respawn() -> void:
	position = CAMP
	rotation.y = 0.0
	velocity = Vector3.ZERO
	pushing = false
	digging = false
	sunk = 0.0


## Deja huella en la arena; al caer de un salto, más honda.
func _tread(falling: float) -> void:
	if falling < 1.0 and position.distance_to(last_step) < STEP:
		return
	last_step = position
	foot = -foot
	state.field.press(position + basis.x * foot, PRINT * (1.0 + minf(falling, 8.0) * 0.25))


## Ctrl o C. Para levantarse tiene que haber sitio encima.
func _crouch(delta: float) -> void:
	var down := Input.is_physical_key_pressed(KEY_CTRL) or Input.is_physical_key_pressed(KEY_C)
	var goal := CROUCH if down else STAND
	if goal > capsule.height and test_move(transform, Vector3.UP * 0.1):
		return
	if capsule.height != goal:
		_set_height(move_toward(capsule.height, goal, delta * 5.0))


func _set_height(height: float) -> void:
	capsule.height = height
	capsule_node.position.y = height / 2.0
	camera.position.y = height - 0.15


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * 0.0025 * settings.sensitivity)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.0025 * settings.sensitivity, -1.4, 1.4)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		digging = event.pressed and selected == ""
		if event.pressed and selected:
			_place()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_E:
			state.touch()
			_interact()
		elif event.physical_keycode == KEY_Q and aims_at_dune():
			state.toggle_tarp(ray.get_collision_point())
		elif event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + carried().size():
			select(carried()[event.physical_keycode - KEY_1])
		elif event.physical_keycode == KEY_T and state.levels.detector > 0:
			detecting = not detecting


## Lo que lleva para colocar, en el orden del inventario.
func carried() -> Array[String]:
	var kinds: Array[String] = []
	for kind: String in state.stock:
		if state.stock[kind] > 0:
			kinds.append(kind)
	return kinds


## Elige algo del inventario; elegirlo otra vez, o elegir vacío, vuelve a la pala.
func select(kind: String) -> void:
	selected = "" if kind == selected else kind
	digging = false


## Pasa a lo siguiente o lo anterior; la pala va antes de lo primero.
func _scroll(way: int) -> void:
	var kinds := carried()
	var i := posmod(kinds.find(selected) + 1 + way, kinds.size() + 1)
	selected = "" if i == 0 else kinds[i - 1]
	digging = false


## Si apunta a un sitio donde tiene sentido probar a colocar lo elegido.
func can_aim_placement() -> bool:
	return selected != "" and not hands_busy() and ray.is_colliding() and not (target() and target().interact.is_valid())


## Cómo quedaría lo elegido donde apunta, o vacío si no cabe.
func placement() -> Dictionary:
	if not can_aim_placement():
		return {}
	var point := _place_point()
	if selected != "prop" and position.distance_to(point) < 1.3: # no encima del jugador
		return {}
	return state.fit(selected, point)


func _place() -> void:
	if placement():
		state.touch()
		state.place(selected, _place_point(), rotation.y)
		if state.stock[selected] == 0:
			selected = ""


## Un poco separado de la pared, el suelo o el techo que señala.
func _place_point() -> Vector3:
	return ray.get_collision_point() + ray.get_collision_normal() * 0.3


## Si apunta a la zona de la duna, donde se puede poner la lona.
func aims_at_dune() -> bool:
	var point := ray.get_collision_point()
	return ray.is_colliding() and Vector2(point.x, point.z).length() < SandField.RADIUS


func target() -> Interactable:
	return ray.get_collider() as Interactable


func hands_busy() -> bool:
	return pushing or state.held_item != ""


func _use_tool() -> void:
	var t := target()
	if not t or not t.use_tool.is_valid() or hands_busy():
		return
	var speed := state.dig_speed()
	cooldown = DIG_SECONDS / speed
	var point := ray.get_collision_point()
	blocked = not t.use_tool.call(point)
	if not blocked:
		_swing(point, speed)


## La pala llega hasta donde golpea y vuelve.
func _swing(point: Vector3, speed: float) -> void:
	var tip := Vector3(-0.1, 0.0, -0.9) # punta de la pala respecto a su centro
	if swing: # a motor, una palada empieza antes de acabar la anterior
		swing.kill()
	swing = create_tween().set_speed_scale(speed)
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
