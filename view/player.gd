extends CharacterBody3D
## Jugador: moverse, mirar, usar lo que apunta y lo que lleva en la mano.

const GameState = preload("res://model/game_state.gd")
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
const FLOAT := 1.1 # m de agua en los que deja de hacer pie
const SWIM_UP := 0.6
const STEP := 0.45 # m entre pisadas
const PRINT := 0.075 # m que se hunde cada pisada
const WIDE := 1.6 # ancho de la hoja de la pala ancha

const RADIUS := 0.35
const CAB_TALL := 2.1 # subido a la excavadora
const CAB_RADIUS := 0.85
const CAB_REACH := 8.5
const TOOL_REACH := {vacuum = 9.0, cannon = 30.0, quaker = 9.0, hose = 45.0} # para sacar arena sin meterse debajo
const SAND_COLOR := Color(0.92, 0.72, 0.38)
const STRIDE := 1.5 # m entre pasos que se oyen
const TURN := PI / 4 # lo que gira cada pulsación
const SUCK_SECONDS := 0.1 # entre tirones de la aspiradora

signal buried
signal blasted # le alcanzó una carga
signal stepped(on: Node) # pisó, y sobre qué
signal tossed(from: Vector3) # la pala lanza la arena que llevaba
signal scooped(seconds: float) # palada de la excavadora

var state: GameState
var settings: Settings
var camera := Camera3D.new()
var ray := RayCast3D.new()
var hand := Node3D.new() # lo que sostiene: se mece al andar y se retrasa al girar
var shovel := Node3D.new()
var scoop: MeshInstance3D # la arena que lleva la pala
var capsule := CapsuleShape3D.new()
var capsule_node := CollisionShape3D.new()
var pushing := false # lleva la carretilla
var driving := false # conduce la excavadora
var aboard: Node3D # el barco, cuando navega en él
var seat := Vector3.ZERO
var digging := false # mantiene el clic
var cooldown := 0.0
var blocked := false # el último intento de usar la pala no sirvió
var shake := 0.0
var kick := 0.0 # sacudida de la cámara al cavar o caer
var walked := 0.0 # m andados, para mecer la cámara y oír los pasos
var held := "" # lo que se ve en la mano
var sunk := 0.0 # segundos con la cabeza bajo la arena
var last_step := CAMP
var swing: Tween
var turn := 0.0 # lo que se ha girado con R lo que se va a poner
var detecting := false # detector encendido, con T
var selected := "" # lo elegido en el inventario; vacío es la pala; también puede ser una de HAND_TOOLS
var motor: MeshInstance3D
var hand_tools := {} # herramienta del inventario -> su modelo en la mano
var sucking := false # la aspiradora o la barrena están trabajando
var foot := 0.12 # pie que toca, a un lado u otro


func _init(game_state: GameState, the_settings: Settings) -> void:
	state = game_state
	settings = the_settings
	position = CAMP
	collision_mask = 3 # la arena está en la capa 2
	ray.collision_mask = 7 # los puntales están en la capa 3
	capsule.radius = RADIUS
	capsule_node.shape = capsule
	add_child(capsule_node)
	_set_height(STAND)
	camera.far = 600.0
	add_child(camera)
	ray.target_position = Vector3(0.002, 0, -REACH) # alineado justo con la rejilla de arena, el rayo puede atravesarla
	ray.add_exception(self)
	camera.add_child(ray)
	camera.add_child(hand)
	shovel.position = SHOVEL_REST
	hand.add_child(shovel)
	motor = build_shovel(shovel)
	scoop = Build.ball(blade(shovel), 0.13, Vector3(0, 0.01, -0.02), SAND_COLOR)
	scoop.scale = Vector3(0.9, 0.55, 1.15)
	scoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scoop.visible = false
	for id: String in GameState.HAND_TOOLS:
		hand_tools[id] = build_tool(id)
		hand_tools[id].visible = false
		hand.add_child(hand_tools[id])
	for holder: Node3D in [shovel] + hand_tools.values():
		for part: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Devuelve el motor, que solo se ve si se ha comprado.
static func build_shovel(parent: Node3D) -> MeshInstance3D:
	var wood := Color(0.55, 0.38, 0.22)
	var steel := Color(0.62, 0.65, 0.7)
	var tilt := Vector3(0.35, 0.2, 0)
	var handle := _rod(parent, 0.022, 0.9, Vector3.ZERO, wood)
	handle.rotation = tilt + Vector3(PI / 2, 0, 0)
	var plate := Build.box(parent, Vector3.ONE, Vector3(-0.1, 0.2, -0.55), steel)
	var paint: StandardMaterial3D = plate.mesh.material
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	plate.mesh = _blade_mesh()
	plate.material_override = paint
	plate.rotation = tilt
	var neck := _rod(handle, 0.03, 0.16, Vector3(0, -0.4, 0), steel) # une el mango y la hoja
	neck.name = "neck"
	var grip := _rod(handle, 0.02, 0.15, Vector3(0, 0.5, 0), wood)
	grip.rotation.z = PI / 2
	for x in [-0.07, 0.07]:
		_rod(handle, 0.012, 0.09, Vector3(x * 0.8, 0.46, 0), steel).rotation.z = -x * 6.0
	return Build.box(parent, Vector3(0.09, 0.09, 0.16), Vector3(-0.05, 0.1, -0.24), Color(0.85, 0.35, 0.2))


static func _rod(parent: Node3D, radius: float, long: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = long
	shape.radial_segments = 10
	return Build.mesh(parent, shape, pos, color)


## Hoja cóncava, con los lados levantados y la punta estrecha hacia -z.
static func _blade_mesh() -> ArrayMesh:
	const ACROSS := 8
	const ALONG := 8
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ALONG + 1:
		for i in ACROSS + 1:
			var x := i * 2.0 / ACROSS - 1.0
			var z := float(j) / ALONG
			var wide := 0.13 * sqrt(1.0 - pow(maxf(0.0, z - 0.45) / 0.56, 2.0)) # se cierra en la punta
			tool.add_vertex(Vector3(x * wide, x * x * wide * 0.35 - sin(z * PI) * 0.02, 0.16 - z * 0.34))
	for j in ALONG:
		for i in ACROSS:
			var a := j * (ACROSS + 1) + i
			for k: int in [a, a + ACROSS + 1, a + 1, a + 1, a + ACROSS + 1, a + ACROSS + 2]:
				tool.add_index(k)
	tool.generate_normals()
	return tool.commit()


static func build_tool(id: String) -> Node3D:
	var made := Node3D.new()
	var dark := Color(0.2, 0.21, 0.24)
	match id:
		"vacuum", "turbo_vacuum":
			build_vacuum(made)
			if id == "turbo_vacuum":
				made.scale = Vector3(1.8, 1.8, 1.1)
		"cannon":
			var angle := Vector3(0.08, 0.12, 0)
			Build.box(made, Vector3(0.2, 0.2, 1.1), Vector3(-0.08, 0.05, -0.35), Color(0.35, 0.45, 0.35)).rotation = angle
			Build.box(made, Vector3(0.28, 0.28, 0.14), Vector3(-0.15, 0.09, -0.88), dark).rotation = angle
			Build.box(made, Vector3(0.18, 0.32, 0.3), Vector3(0, -0.12, 0.1), Color(0.9, 0.5, 0.15)).rotation = angle
		"quaker":
			Build.box(made, Vector3(0.12, 0.9, 0.12), Vector3(-0.1, 0.0, -0.4), Color(0.6, 0.63, 0.68))
			Build.box(made, Vector3(0.32, 0.34, 0.32), Vector3(-0.1, 0.2, -0.4), Color(0.9, 0.65, 0.15))
			Build.box(made, Vector3(0.6, 0.07, 0.07), Vector3(-0.1, 0.42, -0.4), dark)
			Build.box(made, Vector3(0.36, 0.06, 0.36), Vector3(-0.1, -0.45, -0.4), dark)
		"hose":
			var angle := Vector3(0.1, 0.12, 0)
			Build.box(made, Vector3(0.16, 0.16, 1.1), Vector3(-0.1, 0.06, -0.4), Color(0.85, 0.2, 0.15)).rotation = angle
			Build.box(made, Vector3(0.22, 0.22, 0.14), Vector3(-0.16, 0.12, -0.95), Color(0.9, 0.75, 0.3)).rotation = angle
			Build.box(made, Vector3(0.24, 0.24, 0.4), Vector3(-0.02, -0.02, 0.1), Color(0.2, 0.5, 0.65)).rotation = angle
			Build.box(made, Vector3(0.05, 0.3, 0.06), Vector3(-0.06, -0.12, -0.25), dark).rotation = angle
		"auger":
			var bit := Build.box(made, Vector3(0.05, 1.1, 0.05), Vector3(-0.1, -0.1, -0.5), Color(0.6, 0.63, 0.68))
			for i in 24: # la espiral
				Build.box(bit, Vector3(0.3, 0.02, 0.09), Vector3(0, -0.52 + i * 0.03, 0), Color(0.75, 0.77, 0.8)).rotation = Vector3(0.25, i * 0.42, 0)
			Build.box(made, Vector3(0.26, 0.24, 0.26), Vector3(-0.1, 0.42, -0.5), Color(0.9, 0.5, 0.15))
			Build.box(made, Vector3(0.75, 0.06, 0.06), Vector3(-0.1, 0.46, -0.5), dark)
	return made


static func build_vacuum(parent: Node3D) -> void:
	var tube := Build.box(parent, Vector3(0.09, 0.09, 1.0), Vector3(-0.08, 0.05, -0.25), Color(0.3, 0.32, 0.36))
	tube.rotation = Vector3(0.12, 0.15, 0)
	Build.box(parent, Vector3(0.3, 0.07, 0.14), Vector3(-0.16, 0.11, -0.78), Color(0.95, 0.62, 0.22)).rotation = tube.rotation
	Build.box(parent, Vector3(0.16, 0.18, 0.26), Vector3(-0.02, 0.0, 0.16), Color(0.2, 0.5, 0.6)).rotation = tube.rotation


static func blade(of: Node3D) -> Node3D:
	return of.get_child(1)


func _process(delta: float) -> void:
	shake = move_toward(shake, 0.0, delta * 0.12)
	kick = lerpf(kick, 0.0, 1.0 - exp(-delta * 11.0))
	var sway := sin(walked / STRIDE * PI)
	camera.h_offset = randf_range(-shake, shake) + sway * 0.012
	camera.v_offset = randf_range(-shake, shake) - absf(sway) * 0.025 - kick
	_hold(delta, sway)
	shovel.visible = not hands_busy() and selected == ""
	for id: String in hand_tools:
		var tool: Node3D = hand_tools[id]
		tool.visible = not hands_busy() and selected == id
		tool.position = tool.position.lerp(SHOVEL_REST, 1.0 - exp(-delta * 8.0)) # el retroceso del cañón
	if sucking and hand_tools.has(selected):
		if selected == "auger":
			hand_tools.auger.get_child(0).rotation.y -= delta * 14.0
		hand_tools[selected].position += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.004
	motor.visible = state.levels.motor > 0
	blade(shovel).scale.x = WIDE if state.tier("shovel") > 0 else 1.0


## La mano se mece al andar, vuelve a su sitio tras girar y sube desde abajo al cambiar de herramienta.
func _hold(delta: float, sway: float) -> void:
	var now := "-" if hands_busy() else selected
	if now != held:
		held = now
		hand.position.y = -0.5
	var back := 1.0 - exp(-delta * 9.0)
	hand.position = hand.position.lerp(Vector3(sway * 0.018, -absf(sway) * 0.02, 0), back)
	hand.rotation = hand.rotation.lerp(Vector3.ZERO, back)


func _physics_process(delta: float) -> void:
	if aboard:
		position = aboard.to_global(seat)
		state.touch()
		return
	ray.target_position.z = -(CAB_REACH if driving else TOOL_REACH.get(selected, REACH))
	var input := Vector2(
		float(Input.is_physical_key_pressed(settings.keys.right)) - float(Input.is_physical_key_pressed(settings.keys.left)),
		float(Input.is_physical_key_pressed(settings.keys.back)) - float(Input.is_physical_key_pressed(settings.keys.forward))).normalized()
	_crouch(delta)
	var speed := state.drive_speed() if driving else GameState.PUSH_SPEED if pushing else SPEED
	if capsule.height < STAND - 0.05:
		speed *= CROUCH_SPEED
	var dir := basis * Vector3(input.x, 0, input.y)
	var jumping := Input.is_physical_key_pressed(settings.keys.jump) and is_on_floor() and not pushing and not driving
	velocity = Vector3(dir.x * speed, velocity.y - 9.8 * delta if not jumping else JUMP_SPEED, dir.z * speed)
	if state.field.inside(position + Vector3.UP * (capsule.height - 0.2)) or position.y < state.field.origin.y - 1.0:
		sunk += delta
		if sunk > BURY_SECONDS:
			buried.emit()
		return
	sunk = 0.0
	if state.field.inside(position + Vector3.UP * 0.3): # con arena hasta las rodillas, sale poco a poco
		velocity = Vector3.UP * CLIMB_SPEED
	if not driving and state.water_at(position) - position.y > FLOAT: # nada
		velocity = Vector3(velocity.x * 0.6, minf(velocity.y + SWIM_UP, 1.5), velocity.z * 0.6)
	var falling := -velocity.y
	var airborne := not is_on_floor()
	move_and_slide()
	if is_on_floor():
		_tread(falling if airborne else 0.0)
		if not driving:
			_walk(Vector2(velocity.x, velocity.z).length() * delta, falling if airborne else 0.0)
	cooldown -= delta
	if input or digging:
		state.touch()
	if cooldown < -1.0:
		blocked = false
	if not digging:
		sucking = false
	elif cooldown <= 0.0:
		_use_tool()


## Vuelve al campamento.
func respawn() -> void:
	aboard = null
	if driving:
		_leave_cab()
	position = CAMP
	rotation.y = 0.0
	velocity = Vector3.ZERO
	pushing = false
	digging = false
	sunk = 0.0


## Sube al barco y va con él, en at.
func go_aboard(ship: Node3D, at: Vector3) -> void:
	aboard = ship
	seat = at
	selected = ""
	digging = false
	sucking = false
	rotation.y = 0.0
	camera.rotation.x = -0.3


## Sube a la excavadora: a partir de aquí se mueve con ella.
func drive() -> void:
	driving = true
	digging = false
	selected = ""
	position = state.excavator_pos + Vector3(0, 0.05, 0)
	rotation.y = state.excavator_yaw
	velocity = Vector3.ZERO
	capsule.radius = CAB_RADIUS
	_set_height(CAB_TALL)


func _leave_cab() -> void:
	driving = false
	digging = false
	capsule.radius = RADIUS
	_set_height(STAND)


## Baja por el primer lado que esté libre; si no hay ninguno, al techo.
func _get_off() -> void:
	var from := position
	_leave_cab()
	for side: Vector3 in [-basis.x, basis.x, basis.z, -basis.z]:
		var at := from + side * 1.9
		at.y = state.field.ground_at(at + Vector3(0, 1.0, 0)) + 0.1
		if absf(at.y - from.y) < 1.5 and not state.field.inside(at + Vector3(0, 0.3, 0)) and not test_move(Transform3D(basis, at), Vector3.UP * 0.05):
			position = at
			return
	position = from + Vector3(0, 3.0, 0)


## Deja huella en la arena; al caer de un salto, más honda.
func _tread(falling: float) -> void:
	if falling < 1.0 and position.distance_to(last_step) < STEP:
		return
	last_step = position
	foot = -foot
	state.field.press(position + basis.x * (foot * 5.0 if driving else foot), PRINT * (1.0 + minf(falling, 8.0) * 0.25))


## Pasos que se oyen, y el golpe al caer.
func _walk(moved: float, falling: float) -> void:
	var before := floori(walked / STRIDE)
	walked += moved
	if falling > 2.0:
		kick = minf(falling * 0.02, 0.15)
	if floori(walked / STRIDE) != before or falling > 2.0:
		stepped.emit(get_slide_collision(0).get_collider() if get_slide_collision_count() else null)


## Para levantarse tiene que haber sitio encima.
func _crouch(delta: float) -> void:
	if driving:
		return
	var goal := CROUCH if settings.crouching() else STAND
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
		hand.rotation.y = clampf(hand.rotation.y + event.relative.x * 0.0006, -0.12, 0.12)
		hand.rotation.x = clampf(hand.rotation.x + event.relative.y * 0.0006, -0.12, 0.12)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.0025 * settings.sensitivity * (-1.0 if settings.invert else 1.0), -1.4, 1.4)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		digging = event.pressed and not placing()
		if event.pressed and placing():
			_place()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == settings.keys.use:
			state.touch()
			_interact()
		elif event.physical_keycode >= KEY_1 and event.physical_keycode < KEY_1 + carried().size():
			select(carried()[event.physical_keycode - KEY_1])
		elif event.physical_keycode == settings.keys.turn:
			_turn()
		elif event.physical_keycode == settings.keys.detect and state.levels.detector > 0:
			detecting = not detecting


## Las herramientas de mano y lo que lleva para colocar, en el orden del inventario.
func carried() -> Array[String]:
	var kinds: Array[String] = []
	for id: String in GameState.HAND_TOOLS:
		if state.has(id):
			kinds.append(id)
	for kind: String in state.stock:
		if state.stock[kind] > 0:
			kinds.append(kind)
	return kinds


## Elige algo del inventario; elegirlo otra vez, o elegir vacío, vuelve a la pala.
func select(kind: String) -> void:
	if driving:
		return
	selected = "" if kind == selected else kind
	turn = 0.0
	digging = false


## Pasa a lo siguiente o lo anterior; la pala va antes de lo primero.
func _scroll(way: int) -> void:
	if driving:
		return
	var kinds := carried()
	var i := posmod(kinds.find(selected) + 1 + way, kinds.size() + 1)
	selected = "" if i == 0 else kinds[i - 1]
	turn = 0.0
	digging = false


## Lo elegido, si es para colocarlo; o vacío.
func placing() -> String:
	return selected if selected in GameState.BUILDABLES else ""


## Si apunta a un sitio donde tiene sentido probar a colocar lo elegido.
func can_aim_placement() -> bool:
	return placing() != "" and not hands_busy() and ray.is_colliding() and not (target() and target().interact.is_valid())


## Cómo quedaría lo elegido donde apunta, o vacío si no cabe.
func placement() -> Dictionary:
	if not can_aim_placement():
		return {}
	var point := _place_point()
	if selected != "prop" and position.distance_to(point) < 1.3: # no encima del jugador
		return {}
	return state.fit(selected, point)


## Gira lo que se va a poner o, si no hay nada elegido, lo ya puesto que señala.
func _turn() -> void:
	if can_aim_placement():
		turn = wrapf(turn + TURN, 0.0, TAU)
	elif target() and target().has_meta("thing") and not hands_busy():
		state.touch()
		var thing: Dictionary = target().get_meta("thing")
		thing.yaw = wrapf(thing.yaw + TURN, 0.0, TAU)


func _place() -> void:
	if placement():
		state.touch()
		state.place(selected, _place_point(), rotation.y + turn)
		if state.stock[selected] == 0:
			selected = ""


## Un poco separado de la pared, el suelo o el techo que señala.
func _place_point() -> Vector3:
	return ray.get_collision_point() + ray.get_collision_normal() * 0.3


func target() -> Interactable:
	return ray.get_collider() as Interactable


func hands_busy() -> bool:
	return pushing or driving or aboard != null or state.held_item != ""


func _use_tool() -> void:
	var t := target()
	sucking = false
	if not t or not t.use_tool.is_valid() or hands_busy() and not driving:
		return
	if driving:
		cooldown = state.scoop_seconds()
		blocked = not t.use_tool.call(ray.get_collision_point())
		if not blocked:
			scooped.emit(cooldown)
		return
	if selected in ["vacuum", "auger", "hose"] and t.collision_layer == 2: # solo en la arena
		cooldown = SUCK_SECONDS
		blocked = not t.use_tool.call(ray.get_collision_point())
		sucking = not blocked
		return
	if selected in GameState.HAND_TOOLS and t.collision_layer == 2:
		cooldown = GameState.CANNON_SECONDS if selected == "cannon" else GameState.QUAKE_SECONDS
		blocked = not t.use_tool.call(ray.get_collision_point())
		if blocked:
			cooldown = 0.5
		else:
			hand_tools[selected].position += Vector3(0, 0, 0.3) if selected == "cannon" else Vector3(0, -0.3, 0)
		return
	var speed := state.dig_speed()
	cooldown = GameState.DIG_SECONDS / speed
	var point := ray.get_collision_point()
	blocked = not t.use_tool.call(point)
	if not blocked:
		_swing(point, speed)


## La pala se clava donde golpea, sale cargada, lanza la arena y vuelve.
func _swing(point: Vector3, speed: float) -> void:
	var tip := Vector3(-0.1, 0.0, -0.9) # punta de la pala respecto a su centro
	if swing: # a motor, una palada empieza antes de acabar la anterior
		swing.kill()
	swing = create_tween().set_speed_scale(speed)
	var hit := hand.to_local(point) - tip
	scoop.visible = false
	swing.tween_property(shovel, "position", hit, 0.07).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	swing.parallel().tween_property(shovel, "rotation:x", -0.5, 0.07)
	swing.tween_callback(func() -> void:
		kick = 0.03
		scoop.visible = true)
	swing.tween_property(shovel, "position", hit.lerp(SHOVEL_REST, 0.5) + Vector3(0, 0.12, 0), 0.09)
	swing.parallel().tween_property(shovel, "rotation:x", 0.25, 0.09)
	swing.tween_callback(func() -> void:
		scoop.visible = false
		tossed.emit(blade(shovel).global_position))
	swing.tween_property(shovel, "position", SHOVEL_REST, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	swing.parallel().tween_property(shovel, "rotation:x", 0.0, 0.16)


func _interact() -> void:
	var t := target()
	if pushing and not (t and t.works_pushing):
		pushing = false
	elif driving and not (t and t.works_pushing):
		_get_off()
	elif t and t.interact.is_valid():
		t.interact.call()
