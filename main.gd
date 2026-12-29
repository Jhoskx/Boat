extends Node3D

const GameState = preload("res://game_state.gd")
const SPEED := 6.0
const TENSE_SECONDS := 2.5
const REACH := 4.5
const POST_Z := 20.0
const HITS_TO_OPEN := 3
const ITEM_COLORS := [Color(1, 0.85, 0.15), Color(0.75, 0.3, 0.35), Color(0.55, 0.58, 0.6), Color(0.3, 0.5, 0.75), Color(0.5, 0.32, 0.2)]
const CRATE_COLORS := [Color(0.85, 0.35, 0.2), Color(0.2, 0.55, 0.7), Color(0.9, 0.7, 0.25), Color(0.35, 0.6, 0.35)]
const SIDE_NAMES := ["izquierdo", "derecho"]

var state := GameState.new()
var outline := StandardMaterial3D.new()
var player := CharacterBody3D.new()
var camera := Camera3D.new()
var ray := RayCast3D.new()

var ship := Node3D.new()
var mounds: Array[MeshInstance3D] = []
var hooks: Array[Node3D] = []
var drums: Array[Node3D] = []
var cables: Array[MeshInstance3D] = []
var water: MeshInstance3D
var lever: Node3D
var signs: Array[Label3D] = []
var shovel := Node3D.new()
var held_view: MeshInstance3D
var dust := CPUParticles3D.new()

var held_cable := -1 # lado del cable en la mano
var held_item := -1
var tension := -1.0 # < 0: no se está tensando
var shake := 0.0

var stats := Label.new()
var formula := Label.new()
var prompt := Label.new()
var message := Label.new()
var tide_bar := ProgressBar.new()
var gauge := ColorRect.new()
var gauge_red := ColorRect.new()
var gauge_fill := ColorRect.new()
var sounds := {}


func _ready() -> void:
	state.rng.randomize()
	outline.albedo_color = Color(0.08, 0.07, 0.1)
	outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outline.cull_mode = BaseMaterial3D.CULL_FRONT
	outline.grow = true
	outline.grow_amount = 0.02
	_build_world()
	_build_ship()
	_build_stations()
	_build_player()
	_build_hud()
	sounds.dig = _sound(0.16, func(t: float) -> float: return randf_range(-1, 1) * exp(-t * 28) * 0.5)
	sounds.clang = _sound(0.5, func(t: float) -> float: return (sin(t * 3300) + sin(t * 5170) * 0.6) * exp(-t * 11) * 0.3)
	sounds.groan = _sound(1.8, func(t: float) -> float: return signf(sin(t * (330 + 50 * sin(t * 9)))) * sin(t / 1.8 * PI) * 0.22 + randf_range(-1, 1) * 0.06)
	sounds.coin = _sound(0.3, func(t: float) -> float: return sin(t * (5500 if t < 0.08 else 8300)) * exp(-t * 9) * 0.25)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_say("Un carguero bloquea el canal. Tienes una pala y dos cuerdas.\nCava la arena de la proa, engancha los cables y tira de la palanca.", 12.0)


func _process(delta: float) -> void:
	state.tick(delta)
	water.position.y = -2.2 + (state.tide() - 1.0) * 1.4
	if tension >= 0.0:
		if Input.is_physical_key_pressed(KEY_E):
			tension = minf(1.0, tension + delta / TENSE_SECONDS)
			shake = maxf(shake, tension * 0.03)
			if tension > state.safe_tension() + 0.02:
				_release()
		else:
			_release()
	lever.rotation.x = lerpf(-0.5, 0.7, maxf(0.0, tension))
	shake = move_toward(shake, 0.0, delta * 0.12)
	camera.h_offset = randf_range(-shake, shake)
	camera.v_offset = randf_range(-shake, shake)
	_update_cables()
	_update_hud()


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if tension < 0.0:
		input = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).normalized()
	var dir := player.basis * Vector3(input.x, 0, input.y)
	player.velocity = Vector3(dir.x * SPEED, player.velocity.y - 9.8 * delta, dir.z * SPEED)
	player.move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * 0.0025)
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.0025, -1.4, 1.4)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_use_tool()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event.physical_keycode == KEY_E and tension < 0.0:
			_interact()


# --- Acciones ---

func _target() -> Dictionary:
	var hit := ray.get_collider() as Node
	return {kind = hit.get_meta("kind"), i = hit.get_meta("i", 0), node = hit} if hit and hit.has_meta("kind") else {kind = "", i = -1, node = null}


func _hands_busy() -> bool:
	return held_cable >= 0 or held_item >= 0


func _use_tool() -> void:
	var t := _target()
	if _hands_busy() or tension >= 0.0 or t.kind not in ["sand", "crate"]:
		return
	var swing := create_tween()
	swing.tween_property(shovel, "rotation:x", -0.9, 0.07)
	swing.tween_property(shovel, "rotation:x", 0.0, 0.16)
	if t.kind == "sand":
		state.dig(t.i)
		_play("dig")
		_burst(ray.get_collision_point(), Color(0.93, 0.78, 0.5))
		_refresh_mound(t.i)
		return
	_play("clang")
	_burst(ray.get_collision_point(), Color(0.8, 0.8, 0.8))
	var hits: int = t.node.get_meta("hits") - 1
	t.node.set_meta("hits", hits)
	if hits <= 0:
		_spawn_item(t.i, t.node.global_position)
		t.node.queue_free()


func _interact() -> void:
	var t := _target()
	match t.kind:
		"winch":
			if held_cable == t.i:
				held_cable = -1
			elif not _hands_busy() and not state.attached[t.i]:
				held_cable = t.i
		"hook":
			if held_cable == t.i:
				state.attached[t.i] = true
				held_cable = -1
				_play("clang")
		"lever":
			if not _hands_busy() and state.force() > 0.0:
				tension = 0.0
		"item":
			if not _hands_busy():
				held_item = t.i
				t.node.queue_free()
		"sell":
			if held_item >= 0:
				_say("Vendido: %s  +$ %s" % [GameState.ITEMS[held_item].name, _money(state.value(held_item))], 3.0)
				state.sell(held_item)
				held_item = -1
				_play("coin")
		"keep":
			if held_item >= 0 and state.keep(held_item):
				_say("%s desmontado: +%d piezas" % [GameState.ITEMS[held_item].name, GameState.ITEMS[held_item].parts], 3.0)
				held_item = -1
				_play("clang")
		"upgrade":
			if state.buy(t.i):
				_play("coin")


func _release() -> void:
	var from := state.distance
	var result := state.tug(tension)
	tension = -1.0
	if result.snapped:
		_play("clang")
		shake = 0.08
		var names: Array = result.snapped.map(func(i: int) -> String: return SIDE_NAMES[i])
		_say("¡Se rompió el cable %s! Suelta la palanca antes de la zona roja, o mejora los cables." % " y el ".join(names), 6.0)
		return
	_play("groan")
	shake = 0.12
	for i in GameState.MOUNDS:
		_refresh_mound(i)
	_burst(Vector3(0, 0.5, from / 100.0 + 0.5), Color(0.93, 0.78, 0.5))
	create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(ship, "position:z", state.distance / 100.0, 1.5)
	for item: int in result.drops:
		_spawn_crate(item)
	if state.won():
		_say("¡10 metros! Fin del prototipo.\n%d tirones en %d minutos." % [state.tugs, int(state.time) / 60], 60.0)
	else:
		_say("El barco avanza %s" % _length(result.cm) + ("" if result.drops else "\nFue un tirón flojo: no cayó ningún contenedor."), 5.0)


func _refresh_mound(i: int) -> void:
	var amount: float = state.sand[i]
	mounds[i].visible = amount > 0.0
	mounds[i].scale = Vector3(0.6 + 0.4 * amount, maxf(0.05, amount), 0.6 + 0.4 * amount)
	mounds[i].get_meta("shape").disabled = amount <= 0.0


func _spawn_crate(item: int) -> void:
	var side := -1.0 if randf() < 0.5 else 1.0
	var pos := Vector3(side * randf_range(6.0, 11.0), 0.8, randf_range(11.0, 17.0))
	var crate := _body(self, Vector3(2.6, 1.6, 1.6), pos, "crate", item)
	crate.set_meta("hits", HITS_TO_OPEN)
	crate.rotation.y = randf_range(-0.6, 0.6)
	_box(crate, Vector3(2.6, 1.6, 1.6), Vector3.ZERO, CRATE_COLORS.pick_random())
	for x in [-0.9, -0.3, 0.3, 0.9]:
		_box(crate, Vector3(0.12, 1.4, 1.68), Vector3(x, 0, 0), Color(0.95, 0.93, 0.88), false)
	crate.position.y = 22.0
	var fall := create_tween()
	fall.tween_property(crate, "position:y", pos.y, 1.1).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fall.tween_callback(_play.bind("clang"))


func _spawn_item(item: int, pos: Vector3) -> void:
	var body := _body(self, Vector3(1.1, 1.1, 1.1), Vector3(pos.x, 0.55, pos.z), "item", item)
	_make_item(body, item)
	var label := Label3D.new()
	label.text = GameState.ITEMS[item].name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.0
	label.pixel_size = 0.006
	label.outline_size = 12
	body.add_child(label)


func _make_item(parent: Node3D, item: int) -> void:
	var c: Color = ITEM_COLORS[item]
	match item:
		0:
			for x in [-0.35, 0.1, 0.45]:
				_ball(parent, 0.22, Vector3(x, -0.3, x * 0.4), c)
				_ball(parent, 0.14, Vector3(x, -0.02, x * 0.4 + 0.1), c)
				_box(parent, Vector3(0.1, 0.05, 0.12), Vector3(x, -0.03, x * 0.4 + 0.27), Color(1, 0.5, 0.1))
		1:
			_box(parent, Vector3(1.4, 0.35, 0.6), Vector3(0, -0.3, 0), c)
			_box(parent, Vector3(1.4, 0.6, 0.2), Vector3(0, 0.05, -0.3), c)
			for x in [-0.7, 0.7]:
				_box(parent, Vector3(0.2, 0.55, 0.65), Vector3(x, -0.2, 0), c.darkened(0.15))
		2:
			for i in 4:
				_box(parent, Vector3(0.8, 0.08, 0.3), Vector3(0, -0.45 + i * 0.15, 0), c.darkened(i * 0.1)).rotation = Vector3(i * 0.2, i * 0.9, 0.1)
		3:
			_box(parent, Vector3(0.8, 0.5, 0.5), Vector3(0, -0.25, 0), c)
			for x in [-0.25, 0.0, 0.25]:
				_box(parent, Vector3(0.16, 0.25, 0.3), Vector3(x, 0.1, 0), Color(0.75, 0.75, 0.78))
		4:
			_box(parent, Vector3(0.28, 0.16, 0.7), Vector3(0, -0.45, 0), c)
			_box(parent, Vector3(0.26, 0.25, 0.3), Vector3(0, -0.28, -0.18), c)


# --- Construcción del mundo ---

func _build_world() -> void:
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.25, 0.55, 0.9)
	sky.sky_horizon_color = Color(0.8, 0.9, 0.95)
	sky.ground_horizon_color = sky.sky_horizon_color
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.ambient_light_energy = 0.45
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color(1, 0.95, 0.85)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)

	var sand := Color(0.9, 0.76, 0.5)
	_box(self, Vector3(50, 4, 54), Vector3(0, -2, 15), sand, false)
	_collider(self, Vector3(50, 4, 54), Vector3(0, -2, 15))
	for x in [-125.0, 125.0]: # orillas del canal
		_box(self, Vector3(200, 4, 500), Vector3(x, -2, -100), sand, false)
	water = _box(self, Vector3(60, 1, 500), Vector3(0, -2.2, -150), Color(0.15, 0.5, 0.62), false)
	for wall: Array in [[Vector3(50, 8, 1), Vector3(0, 4, -11)], [Vector3(50, 8, 1), Vector3(0, 4, 32)],
			[Vector3(1, 8, 46), Vector3(-18, 4, 11)], [Vector3(1, 8, 46), Vector3(18, 4, 11)]]:
		_collider(self, wall[0], wall[1])
	for i in 7: # dunas de fondo
		_ball(self, 14.0, Vector3(-60 + i * 20, -9, 58 + (i % 3) * 6), sand.darkened(0.06 * (i % 2)), false)

	dust.emitting = false
	dust.one_shot = true
	dust.amount = 18
	dust.lifetime = 0.6
	dust.explosiveness = 1.0
	dust.direction = Vector3.UP
	dust.spread = 50.0
	dust.initial_velocity_min = 2.0
	dust.initial_velocity_max = 5.0
	var grain := BoxMesh.new()
	grain.size = Vector3.ONE * 0.06
	var grain_mat := StandardMaterial3D.new()
	grain_mat.vertex_color_use_as_albedo = true
	grain.material = grain_mat
	dust.mesh = grain
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)


func _build_ship() -> void:
	add_child(ship)
	var red := Color(0.7, 0.2, 0.17)
	var navy := Color(0.16, 0.25, 0.4)
	# Punta de la proa en z = 0; el casco se extiende hacia -Z.
	for part: Array in [[7.0, 2.5, red], [15.0, 13.5, navy], [1.0, 21.5, Color(0.93, 0.93, 0.9)]]:
		var bow := PrismMesh.new()
		bow.size = Vector3(24, 12, part[0])
		_mesh(ship, bow, Vector3(0, part[1], -6), part[2]).rotation.x = PI / 2
		_box(ship, Vector3(24, part[0], 130), Vector3(0, part[1], -77), part[2])
	var hull := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var convex := ConvexPolygonShape3D.new()
	convex.points = PackedVector3Array([Vector3(0, -1, 0), Vector3(-12, -1, -12), Vector3(12, -1, -12), Vector3(0, 20, 0), Vector3(-12, 20, -12), Vector3(12, 20, -12)])
	shape.shape = convex
	hull.add_child(shape)
	ship.add_child(hull)
	for x in 4:
		for z in 9:
			for y in 1 + (x * 7 + z * 5) % 3:
				_box(ship, Vector3(5, 3, 9.4), Vector3(-8.4 + x * 5.6, 23.6 + y * 3.1, -20 - z * 10), CRATE_COLORS[(x + z * 3 + y) % 4])
	_box(ship, Vector3(20, 20, 8), Vector3(0, 32, -118), Color(0.93, 0.93, 0.9))
	for side in [-1.0, 1.0]:
		var ship_name := Label3D.new()
		ship_name.text = "LA INOPORTUNA"
		ship_name.font_size = 160
		ship_name.pixel_size = 0.012
		ship_name.outline_size = 0
		ship_name.position = Vector3(side * 6.05, 16, -5.95)
		ship_name.rotation.y = side * PI / 4
		ship.add_child(ship_name)

		var hook := _body(ship, Vector3(1.1, 1.1, 1.1), Vector3(side * 2.3, 2.7, -1.6), "hook", 0 if side < 0 else 1)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.25
		ring.outer_radius = 0.42
		_mesh(hook, ring, Vector3.ZERO, Color(1, 0.8, 0.1)).rotation.x = PI / 2
		hooks.append(hook)

	for i in GameState.MOUNDS:
		var side := -1.0 if i < 3 else 1.0
		var along := i % 3 * 3.3
		var pos := Vector3(side * (1.5 + along), 0, 0.5 - along)
		var mound := _ball(ship, 2.1, pos, Color(0.96, 0.8, 0.5))
		var body := _body(ship, Vector3(2.8, 1.9, 2.8), pos + Vector3(0, 0.95, 0), "sand", i)
		mound.set_meta("shape", body.get_child(0))
		mounds.append(mound)


func _build_stations() -> void:
	var wood := Color(0.55, 0.38, 0.22)
	for side in 2:
		var x := -7.0 if side == 0 else 7.0
		var post := _body(self, Vector3(1.6, 1.8, 1.6), Vector3(x, 0.9, POST_Z), "winch", side)
		_box(post, Vector3(0.45, 1.8, 0.45), Vector3.ZERO, wood)
		var drum := Node3D.new()
		post.add_child(drum)
		var roll := CylinderMesh.new()
		roll.top_radius = 0.5
		roll.bottom_radius = 0.5
		roll.height = 1.3
		_mesh(drum, roll, Vector3(0, 0, -0.3), Color(0.85, 0.65, 0.15)).rotation.z = PI / 2
		_box(drum, Vector3(1.7, 0.3, 1.4), Vector3(0, -0.75, -0.1), Color(0.3, 0.32, 0.38))
		drums.append(drum)
		var rope := CylinderMesh.new()
		rope.top_radius = 0.05
		rope.bottom_radius = 0.05
		rope.height = 1.0
		cables.append(_mesh(self, rope, Vector3.ZERO, Color(0.75, 0.6, 0.35)))

	var stand := _body(self, Vector3(1.2, 1.8, 1.2), Vector3(0, 0.9, POST_Z), "lever", 0)
	_box(stand, Vector3(0.9, 0.8, 0.9), Vector3(0, -0.5, 0), Color(0.3, 0.32, 0.38))
	lever = Node3D.new()
	lever.position.y = -0.2
	stand.add_child(lever)
	_box(lever, Vector3(0.1, 1.1, 0.1), Vector3(0, 0.5, 0), Color(0.8, 0.8, 0.82))
	_ball(lever, 0.16, Vector3(0, 1.1, 0), Color(0.85, 0.2, 0.15))

	_counter("sell", "VENDER\nllévalo aquí", Vector3(-12, 0, 26), Color(0.3, 0.65, 0.4))
	_counter("keep", "DESMONTAR\nchatarra y motores\ndan piezas", Vector3(-7.5, 0, 27.5), Color(0.35, 0.45, 0.65))
	for i in GameState.UPGRADES.size():
		signs.append(_counter("upgrade", "", Vector3(9.3 - i * 3.6, 0, 28), Color(0.9, 0.6, 0.2), i))


func _counter(kind: String, text: String, pos: Vector3, color: Color, i := 0) -> Label3D:
	var body := _body(self, Vector3(3.2, 2.8, 0.9), pos + Vector3(0, 1.4, 0), kind, i)
	body.rotation.y = PI
	_box(body, Vector3(3.0, 1.0, 0.9), Vector3(0, -0.9, 0), color)
	_box(body, Vector3(3.2, 1.6, 0.12), Vector3(0, 0.6, -0.3), Color(0.15, 0.18, 0.25))
	var label := Label3D.new()
	label.text = text
	label.font_size = 44
	label.pixel_size = 0.005
	label.position = Vector3(0, 0.6, -0.2)
	body.add_child(label)
	return label


func _build_player() -> void:
	player.position = Vector3(0, 0.05, 16)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	player.add_child(shape)
	camera.position.y = 1.65
	camera.far = 600.0
	player.add_child(camera)
	ray.target_position = Vector3(0, 0, -REACH)
	ray.add_exception(player)
	camera.add_child(ray)
	shovel.position = Vector3(0.45, -0.45, -0.8)
	camera.add_child(shovel)
	_box(shovel, Vector3(0.05, 0.05, 0.9), Vector3.ZERO, Color(0.55, 0.38, 0.22), false).rotation = Vector3(0.35, 0.2, 0)
	_box(shovel, Vector3(0.26, 0.03, 0.32), Vector3(-0.1, 0.2, -0.55), Color(0.7, 0.72, 0.76), false).rotation = Vector3(0.35, 0.2, 0)
	for part: MeshInstance3D in shovel.get_children():
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	held_view = MeshInstance3D.new()
	held_view.position = Vector3(0, -0.5, -1.3)
	held_view.scale = Vector3.ONE * 0.6
	camera.add_child(held_view)
	add_child(player)


func _update_cables() -> void:
	for side in 2:
		drums[side].visible = state.levels[GameState.WINCH_L + side] > 0
		drums[side].scale = Vector3.ONE * (0.8 + 0.06 * state.levels[GameState.WINCH_L + side])
		cables[side].visible = state.attached[side] or held_cable == side
		if cables[side].visible:
			var a := Vector3(-7.0 if side == 0 else 7.0, 1.0, POST_Z)
			var b := hooks[side].global_position if state.attached[side] else camera.global_transform * Vector3(0.3, -0.35, -0.7)
			var along := b - a
			var up := along.normalized()
			var x := up.cross(Vector3.FORWARD).normalized()
			cables[side].global_transform = Transform3D(Basis(x, along, x.cross(up)), (a + b) / 2)
	shovel.visible = not _hands_busy()
	if held_view.get_meta("item", -1) != held_item:
		held_view.set_meta("item", held_item)
		for c in held_view.get_children():
			c.queue_free()
		if held_item >= 0:
			_make_item(held_view, held_item)


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, outlined := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent, mesh, pos, color, outlined)


func _ball(parent: Node3D, radius: float, pos: Vector3, color: Color, outlined := true) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	return _mesh(parent, mesh, pos, color, outlined)


func _mesh(parent: Node3D, mesh: PrimitiveMesh, pos: Vector3, color: Color, outlined := true) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	if outlined:
		mat.next_pass = outline
	mesh.material = mat
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	parent.add_child(node)
	return node


func _collider(parent: Node3D, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = pos
	body.add_child(shape)
	parent.add_child(body)
	return body


func _body(parent: Node3D, size: Vector3, pos: Vector3, kind: String, i: int) -> StaticBody3D:
	var body := _collider(parent, size, pos)
	body.set_meta("kind", kind)
	body.set_meta("i", i)
	return body


func _burst(pos: Vector3, color: Color) -> void:
	dust.global_position = pos
	dust.color = color
	dust.restart()


func _sound(seconds: float, wave: Callable) -> AudioStreamPlayer:
	var rate := 22050
	var data := PackedByteArray()
	data.resize(int(seconds * rate) * 2)
	for i in data.size() / 2:
		data.encode_s16(i * 2, int(clampf(wave.call(i / float(rate)), -1, 1) * 32000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = data
	var out := AudioStreamPlayer.new()
	out.stream = stream
	add_child(out)
	return out


func _play(sound: String) -> void:
	sounds[sound].pitch_scale = randf_range(0.9, 1.1)
	sounds[sound].play()


# --- Interfaz ---

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var dot := Label.new()
	dot.text = "·"
	stats.position = Vector2(24, 18)
	tide_bar.position = Vector2(24, 170)
	tide_bar.size = Vector2(240, 14)
	tide_bar.min_value = 1.0
	tide_bar.max_value = 2.0
	tide_bar.step = 0.01
	tide_bar.show_percentage = false
	tide_bar.modulate = Color(0.4, 0.8, 1.0)
	layer.add_child(tide_bar)
	for bar: Array in [[gauge, Color(0.1, 0.1, 0.12, 0.8)], [gauge_red, Color(0.85, 0.2, 0.15)], [gauge_fill, Color(1, 0.85, 0.3)]]:
		bar[0].color = bar[1]
		layer.add_child(bar[0])
	gauge.size = Vector2(400, 28)
	gauge.position = Vector2(440, 470)
	for l: Label in [stats, formula, prompt, message, dot]:
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.07, 0.1))
		layer.add_child(l)
	formula.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	formula.offset_left = -330
	formula.offset_top = 18
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	for l: Label in [prompt, message]:
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.offset_top = -90
	message.offset_top = -220


func _update_hud() -> void:
	var rising := fmod(state.time, GameState.TIDE_PERIOD) < GameState.TIDE_PERIOD / 2
	stats.text = "$ %s\nPiezas: %d\n%s de 10 m\nMarea ×%s %s" % [
		_money(state.money), state.parts, _length(state.distance), _decimal(state.tide(), 1), "subiendo" if rising else "bajando"]
	tide_bar.value = state.tide()
	formula.text = "PRÓXIMO TIRÓN\nFuerza: %s\nArena quitada: %d %%\nEquilibrio: %d %%\nMarea: ×%s\n= hasta %s" % [
		_decimal(state.force(), 1), state.cleared() * 100, state.balance() * 100, _decimal(state.tide(), 1), _length(state.expected_cm(state.safe_tension()))]
	for i in signs.size():
		var u: Dictionary = GameState.UPGRADES[i]
		var price := "AL MÁXIMO" if state.levels[i] >= u.max else "$ %s%s" % [_money(state.cost(i)), "  y  1 pieza" if u.parts else ""]
		signs[i].text = "%s  nv. %d\n%s\n%s" % [u.name, state.levels[i], u.desc, price]
		signs[i].modulate = Color.WHITE if state.can_buy(i) else Color(0.6, 0.62, 0.68)

	for bar in [gauge, gauge_red, gauge_fill]:
		bar.visible = tension >= 0.0
	gauge_red.position = gauge.position + Vector2(400 * state.safe_tension(), 0)
	gauge_red.size = Vector2(400 * (1.0 - state.safe_tension()), 28)
	gauge_fill.position = gauge.position + Vector2(0, 6)
	gauge_fill.size = Vector2(400 * maxf(0.0, tension), 16)
	prompt.text = _prompt_text(_target())


func _prompt_text(t: Dictionary) -> String:
	if tension >= 0.0:
		return "Suelta E para tirar"
	match t.kind:
		"sand":
			return "" if _hands_busy() else "Clic: cavar"
		"crate":
			return "Clic: abrir el contenedor" if not _hands_busy() else ""
		"item":
			return "E: recoger" if not _hands_busy() else "Tienes las manos ocupadas"
		"winch":
			if held_cable == t.i:
				return "E: dejar el cable"
			if state.attached[t.i]:
				return "Cable enganchado"
			return "E: tomar el cable %s" % SIDE_NAMES[t.i] if not _hands_busy() else "Tienes las manos ocupadas"
		"hook":
			if held_cable == t.i:
				return "E: enganchar"
			return "Aquí va el cable %s" % SIDE_NAMES[t.i] if not state.attached[t.i] else "Cable enganchado"
		"lever":
			if _hands_busy():
				return "Tienes las manos ocupadas"
			return "Mantén E: tensar los cables" if state.force() > 0.0 else "Primero engancha un cable a la proa"
		"sell":
			return "E: vender por $ %s" % _money(state.value(held_item)) if held_item >= 0 else "Trae algo para vender"
		"keep":
			if held_item < 0:
				return "Trae chatarra o motores"
			var parts: int = GameState.ITEMS[held_item].parts
			return "E: desmontar por %d piezas" % parts if parts else "De esto no salen piezas: véndelo"
		"upgrade":
			if state.levels[t.i] >= GameState.UPGRADES[t.i].max:
				return "Ya está al máximo"
			return "E: comprar" if state.can_buy(t.i) else "Te falta dinero o piezas"
	if held_cable >= 0:
		return "Lleva el cable a la argolla amarilla de la proa, lado %s" % SIDE_NAMES[held_cable]
	if held_item >= 0:
		return "Llévalo a VENDER o a DESMONTAR"
	return ""


func _say(text: String, seconds: float) -> void:
	message.text = text
	message.modulate.a = 1.0
	if message.has_meta("tween"):
		message.get_meta("tween").kill()
	var fade := create_tween()
	fade.tween_interval(seconds)
	fade.tween_property(message, "modulate:a", 0.0, 0.5)
	message.set_meta("tween", fade)


func _decimal(n: float, digits: int) -> String:
	return String.num(n, digits).replace(".", ",")


func _money(n: float) -> String:
	return ("%.2f" % n).replace(".", ",")


func _length(cm: float) -> String:
	return ("%.1f cm" % cm if cm < 100.0 else "%.2f m" % (cm / 100.0)).replace(".", ",")
