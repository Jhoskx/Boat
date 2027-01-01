extends Node3D
## Etapa 4 y el mar: el agua, el chorro del cañón, las explosiones, la draga, el detonador y el final, con el barco a flote.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Textures = preload("res://support/textures.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Ship = preload("res://view/ship.gd")
const Hud = preload("res://view/hud.gd")
const OCEAN := Rect2(-600, -800, 1200, 800 + SandField.SHORE) # x, z
const DETONATOR := Vector3(3.8, 0.6, 18.6)
const WHEEL := Vector3(0, 1.75, -1.9) # sobre el puente
const SEAT := Vector3(0, 1.0, -0.9)
const LIFT := 7.0 # m que sube el barco al flotar
const RISE_SPEED := 1.3 # m/s que sube el agua
const ARRIVAL := -330.0 # con la popa ya en mar abierto
const TOP_SPEED := 8.0
const WALL_SECONDS := 7.0 # lo que se mira la pared, y después el barco, cuando entra el mar
const SHIP_SECONDS := 9.0
const STEEL := Color(0.55, 0.58, 0.62)
const DARK := Color(0.2, 0.21, 0.24)

var state: GameState
var player: Player
var effects: Effects
var hud: Hud
var hulls: Array[Node3D] = [] # lo que se mueve con el barco
var water := StandardMaterial3D.new()
var ocean: Array[MeshInstance3D] = []
var pond: Array[MeshInstance3D] = []
var level := GameState.WATER
var fall: MeshInstance3D # el mar cayendo al canal, mientras se llena
var jet: MeshInstance3D
var splash := CPUParticles3D.new()
var dredge := build_dredge()
var churn: AudioStreamPlayer
var bow := Node3D.new()
var eye := Camera3D.new() # la que mira el final
var scene_left := 0.0
var speed := 0.0
var sailing := false
var arrived := false


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_hud: Hud, ship: Array[Node3D]) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	hud = the_hud
	hulls = ship
	churn = effects.loop(0.6, 0.05)
	water.albedo_color = Color(0.12, 0.45, 0.58, 0.88)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.12
	water.normal_enabled = true
	water.normal_texture = Textures.relief("waves", 0.012, 5.0, 3)
	water.normal_scale = 0.6
	Textures.wrap(water, Vector3.ONE * 0.06, true)
	water.metallic_specular = 0.6
	for i in 4:
		ocean.append(_sheet())
		pond.append(_sheet())


## Hasta aquí no se sabe la etapa: la partida se carga después de crear las vistas.
func _ready() -> void:
	set_process(state.stage >= 4)
	if state.stage < 4:
		_lay(ocean, OCEAN, GameState.SEA)
		return
	level = state.water_level()
	add_child(dredge)
	add_child(eye)
	eye.far = 600.0
	var deck := SandField.DECK
	var bed := state.field.origin.y # el lecho donde descansa el barco, que se queda al irse
	Build.slab(self, Vector3(16, SandField.KEEL - bed, deck.size.y), Vector3(0, (SandField.KEEL + bed) / 2, deck.get_center().y), Color(0.78, 0.65, 0.42))
	fall = Build.box(self, Vector3(SandField.CANAL.size.x, 1, 1.5), Vector3.ZERO, Color(0.75, 0.9, 0.95))
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_jet()
	_build_detonator()
	_build_wheel()
	_process(0.0)


func _process(delta: float) -> void:
	level = move_toward(level, state.water_level(), delta * RISE_SPEED)
	water.uv1_offset += Vector3(0.012, 0, 0.02) * delta
	_show_booms()
	_show_jet()
	_show_dredge(delta)
	if state.sailed:
		_float(delta)
	var drop := GameState.SEA - level
	fall.visible = state.sailed and drop > 0.05
	if fall.visible:
		fall.position = Vector3(0, level + drop / 2, SandField.SHORE)
		fall.scale.y = drop
	_lay(ocean, OCEAN, GameState.SEA)
	var origin := state.field.origin
	_lay(pond, Rect2(origin.x, SandField.SHORE, -origin.x * 2, 14.0 - SandField.SHORE), level)


# --- Agua ---

func _sheet() -> MeshInstance3D:
	var made := MeshInstance3D.new()
	made.mesh = PlaneMesh.new()
	made.mesh.size = Vector2.ONE
	made.material_override = water
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)
	return made


## Cubre area con cuatro piezas que rodean al barco: dentro de las bodegas no hay agua.
func _lay(sheets: Array[MeshInstance3D], area: Rect2, height: float) -> void:
	var ship := Rect2(SandField.DECK.position + Vector2(0, hulls[0].position.z), SandField.DECK.size)
	var hole := area.intersection(ship)
	if not hole.has_area():
		hole = Rect2(area.position, Vector2.ZERO)
	var parts: Array[Rect2] = [
		Rect2(area.position.x, area.position.y, hole.position.x - area.position.x, area.size.y),
		Rect2(hole.end.x, area.position.y, area.end.x - hole.end.x, area.size.y),
		Rect2(hole.position.x, area.position.y, hole.size.x, hole.position.y - area.position.y),
		Rect2(hole.position.x, hole.end.y, hole.size.x, area.end.y - hole.end.y)]
	for i in 4:
		sheets[i].visible = parts[i].has_area()
		if sheets[i].visible:
			sheets[i].position = Vector3(parts[i].get_center().x, height, parts[i].get_center().y)
			sheets[i].scale = Vector3(parts[i].size.x, 1, parts[i].size.y)


# --- Cañón de agua y cargas ---

func _build_jet() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = 0.22 # se abre hacia el final
	tube.bottom_radius = 0.05
	tube.height = 1.0
	tube.radial_segments = 8
	jet = Build.mesh(self, tube, Vector3.ZERO, Color.WHITE)
	var foam := StandardMaterial3D.new()
	foam.albedo_color = Color(0.75, 0.92, 1.0, 0.7)
	foam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jet.material_override = foam
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grains(splash, 120, 0.9, 0.14, Color(0.72, 0.68, 0.55))
	splash.initial_velocity_min = 3.0
	splash.initial_velocity_max = 8.0
	add_child(splash)


static func _grains(dust: CPUParticles3D, amount: int, seconds: float, size: float, color: Color) -> void:
	dust.emitting = false
	dust.amount = amount
	dust.lifetime = seconds
	dust.direction = Vector3.UP
	dust.spread = 60.0
	var grain := BoxMesh.new()
	grain.size = Vector3.ONE * size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	grain.material = paint
	dust.mesh = grain
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.8
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _show_jet() -> void:
	var on := player.sucking and player.selected == "hose" and player.ray.is_colliding()
	jet.visible = on
	splash.emitting = on
	if not on:
		return
	var from: Vector3 = player.hand_tools.hose.to_global(Vector3(-0.16, 0.12, -1.0))
	var to := player.ray.get_collision_point()
	splash.position = to
	var way := to - from
	if way.length() < 0.1:
		return
	var side := way.cross(Vector3.UP).normalized() if absf(way.normalized().y) < 0.99 else Vector3.RIGHT
	jet.global_transform = Transform3D(Basis(side, way, side.cross(way.normalized())), (from + to) / 2)


func _show_booms() -> void:
	for at in state.booms:
		_explode(at, 1.0)
		var away := at.distance_to(player.position)
		player.shake = maxf(player.shake, clampf(0.25 - away * 0.002, 0.03, 0.25))
		if away < GameState.BLAST_REACH and not player.aboard:
			player.blasted.emit()
	state.booms.clear()


func _explode(at: Vector3, big: float) -> void:
	effects.play("boom")
	var sand := CPUParticles3D.new()
	_grains(sand, 300, 3.0, 0.5 * big, Color(0.88, 0.73, 0.47))
	sand.one_shot = true
	sand.explosiveness = 0.95
	sand.spread = 40.0
	sand.initial_velocity_min = 8.0
	sand.initial_velocity_max = 24.0 * big
	sand.position = at
	add_child(sand)
	sand.emitting = true
	var flash := Build.ball(self, 1.0, at, Color(1.0, 0.75, 0.3))
	flash.mesh.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.mesh.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var fade := create_tween()
	fade.tween_property(flash, "scale", Vector3.ONE * 7.0 * big, 0.3)
	fade.parallel().tween_property(flash.mesh.material, "albedo_color:a", 0.0, 0.35)
	fade.tween_callback(flash.queue_free)
	fade.tween_interval(3.5)
	fade.tween_callback(sand.queue_free)


# --- Draga ---

func _show_dredge(delta: float) -> void:
	var on := state.has("dredge") and not state.sailed
	dredge.visible = on
	var working := on and state.dredge_goal != GameState.NOWHERE and state.battery > 0.0
	churn.volume_linear = move_toward(churn.volume_linear, clampf(0.4 - state.dredge_pos.distance_to(player.position) * 0.004, 0.0, 0.4) if working else 0.0, delta)
	if not on:
		return
	dredge.position = state.dredge_pos + Vector3(0, sin(state.time * 0.9) * 0.12, 0)
	if working:
		var way := state.dredge_goal - state.dredge_pos
		dredge.rotation.y = lerp_angle(dredge.rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-delta * 1.5))
		dredge.get_meta("cutter").rotation.z += delta * 6.0
	dredge.get_meta("arm").rotation.x = move_toward(dredge.get_meta("arm").rotation.x, -0.65 if working else 0.0, delta * 0.4)
	dredge.get_meta("mud").emitting = working


## Mira hacia −Z, con el cabezal por delante.
static func build_dredge() -> Node3D:
	var made := Node3D.new()
	var paint := Color(0.92, 0.6, 0.15)
	for x in [-2.0, 2.0]: # flotadores
		Build.box(made, Vector3(1.6, 1.3, 9.0), Vector3(x, 0.1, 0.5), Color(0.3, 0.33, 0.38))
	Build.box(made, Vector3(5.6, 0.3, 8.4), Vector3(0, 0.9, 0.6), STEEL)
	Build.box(made, Vector3(2.8, 2.4, 2.6), Vector3(0, 2.2, 2.6), paint)
	Build.box(made, Vector3(2.5, 0.8, 0.06), Vector3(0, 2.7, 1.28), Color(0.15, 0.3, 0.42))
	Build.box(made, Vector3(3.2, 0.2, 3.0), Vector3(0, 3.5, 2.6), Color(0.93, 0.93, 0.9))
	Build.box(made, Vector3(0.5, 1.6, 0.5), Vector3(1.8, 1.8, 3.6), DARK)
	for x in [-1.1, 1.1]: # pórtico que sostiene el brazo
		Build.box(made, Vector3(0.25, 3.6, 0.25), Vector3(x, 2.7, -2.4), paint)
	Build.box(made, Vector3(2.5, 0.25, 0.25), Vector3(0, 4.4, -2.4), paint)
	var arm := Node3D.new()
	arm.position = Vector3(0, 1.1, -1.0)
	made.add_child(arm)
	Build.box(arm, Vector3(0.7, 0.5, 9.0), Vector3(0, 0, -4.5), paint.darkened(0.15))
	Build.box(arm, Vector3(0.3, 0.3, 9.4), Vector3(0, 0.4, -4.4), STEEL)
	var cutter := Node3D.new()
	cutter.position = Vector3(0, 0, -9.4)
	arm.add_child(cutter)
	Build.ball(cutter, 0.75, Vector3.ZERO, STEEL)
	for i in 6: # cuchillas
		var tooth := Node3D.new()
		tooth.rotation.z = i * TAU / 6
		cutter.add_child(tooth)
		Build.box(tooth, Vector3(0.18, 0.5, 1.0), Vector3(0, 0.8, 0), DARK).rotation.y = 0.4
	var mud := CPUParticles3D.new() # la espuma alrededor del cabezal
	_grains(mud, 40, 1.2, 0.25, Color(0.75, 0.8, 0.75))
	mud.position = Vector3(0, 0.2, -8.0)
	mud.initial_velocity_min = 1.0
	mud.initial_velocity_max = 3.0
	made.add_child(mud)
	made.set_meta("arm", arm)
	made.set_meta("cutter", cutter)
	made.set_meta("mud", mud)
	return made


# --- El final ---

func _build_detonator() -> void:
	var body := Interactable.new(self, Vector3(0.9, 1.2, 0.7), DETONATOR)
	Build.box(body, Vector3(0.8, 0.6, 0.55), Vector3(0, -0.3, 0), Color(0.75, 0.2, 0.18))
	Build.box(body, Vector3(0.6, 0.2, 0.03), Vector3(0, -0.3, -0.29), Color(0.95, 0.9, 0.7))
	Build.box(body, Vector3(0.08, 0.6, 0.08), Vector3(0, 0.25, 0), STEEL)
	Build.box(body, Vector3(0.6, 0.09, 0.09), Vector3(0, 0.55, 0), DARK)
	body.prompt = func() -> String:
		if state.can_sail():
			return tr("[E]: volar la última pared. ¡Entrará el mar!")
		if not state.sailed:
			return tr("Detonador de la última pared: primero abre el canal")
		return tr("[E]: subir al puente del barco") if _afloat() else tr("El barco está subiendo…")
	body.interact = func() -> void:
		if state.sail():
			_blow_wall()
		elif _afloat():
			player.go_aboard(hulls[0], SEAT)
			hud.say(tr("Estás en el puente. Toca la bocina para zarpar."), 10.0)


func _afloat() -> bool:
	return state.sailed and level >= GameState.SEA and scene_left <= 0.0


func _blow_wall() -> void:
	for i in 7:
		_explode(Vector3(-21 + i * 7, -3, SandField.SHORE + 8 + (i % 2) * 6), 2.0)
	player.shake = 0.1
	scene_left = WALL_SECONDS + SHIP_SECONDS
	eye.make_current()
	eye.look_at_from_position(Vector3(34, 20, -150), Vector3(0, -6, SandField.SHORE))
	hud.say(tr("¡Cayó la última pared! Entra el mar."), 7.0)


## El barco sube con el agua y, con el jugador en el puente, navega.
func _float(delta: float) -> void:
	if scene_left > 0.0:
		var before := scene_left
		scene_left -= delta
		if before > SHIP_SECONDS and scene_left <= SHIP_SECONDS:
			eye.look_at_from_position(Vector3(-38, 14, -52), Vector3(0, 0, -16))
			effects.play("groan")
			hud.say(tr("El barco cruje, se endereza… ¡y flota!"), 8.0)
		if scene_left <= 0.0:
			player.camera.make_current()
			hud.say(tr("Sube al barco: pulsa [E] otra vez en el detonador."), 20.0)
	if bow.get_child_count() == 0:
		_build_bow()
	sailing = sailing and player.aboard != null
	speed = move_toward(speed, TOP_SPEED if sailing else 0.0, delta * 0.6)
	var up := inverse_lerp(GameState.WATER, GameState.SEA, level)
	var z := maxf(hulls[0].position.z - speed * delta, ARRIVAL)
	for part in hulls:
		part.position = Vector3(0, LIFT * up + sin(state.time * 0.7) * 0.15 * up, z)
		part.rotation.z = sin(up * PI) * 0.03 # se ladea mientras sube
	if player.aboard: # aquí y no solo en su física: si se queda atrás, la cámara se mete en el mástil
		player.position = hulls[0].to_global(SEAT)
	if z <= ARRIVAL and not arrived:
		arrived = true
		sailing = false
		effects.play("horn")
		hud.say(tr("¡EL BARCO LLEGÓ AL MAR!\n%s de arena, %d paladas y %d viajes en %d h %d min.\nFin. Gracias por desenterrarlo.") % [
			Hud.weight(state.removed), state.digs, state.trips, int(state.time / 3600), int(state.time / 60) % 60], 120.0)


func _build_wheel() -> void:
	var body := Interactable.new(hulls[0], Vector3(0.9, 1.5, 0.4), WHEEL)
	body.prompt = func() -> String: return (tr("[E]: tocar la bocina") if sailing or arrived else tr("[E]: tocar la bocina y zarpar")) if player.aboard else ""
	body.interact = func() -> void:
		if player.aboard:
			effects.play("horn")
			if not arrived:
				sailing = true
	Build.box(body, Vector3(0.25, 1.2, 0.25), Vector3(0, -0.15, 0), Color(0.5, 0.33, 0.2))
	for i in 4: # timón
		Build.box(body, Vector3(0.6, 0.04, 0.04), Vector3(0, 0.3, 0.2), Color(0.6, 0.42, 0.24)).rotation.z = i * PI / 4


## La proa: hasta ahora la tapaba la arena.
func _build_bow() -> void:
	hulls[0].add_child(bow)
	Ship.build_bow(bow)
