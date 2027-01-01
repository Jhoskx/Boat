extends Node3D
## Lo que el jugador coloca, menos la cinta (conveyor.gd): puntales, paneles, molinos, lámparas, reflectores, vibradores, bombas de arena y cargas explosivas. Lo muestra donde dicen las reglas y deja recogerlo.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Hud = preload("res://view/hud.gd")
const Conveyor = preload("res://view/conveyor.gd")
const Player = preload("res://view/player.gd")
const WOOD := Color(0.6, 0.42, 0.24)
const STEEL := Color(0.55, 0.58, 0.62)

var state: GameState
var player: Player
var effects: Effects
var shaker_sound: AudioStreamPlayer
var ghost: Node3D
var ghost_kind := ""
var ghost_tall := 0.0
var ghost_material := StandardMaterial3D.new()


func _init(game_state: GameState, the_player: Player, the_effects: Effects) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shaker_sound = effects.loop(0.5, 0.05)


func _ready() -> void:
	_process(0.0) # la pantalla principal está en pausa


func _process(delta: float) -> void:
	var things := state.placed.filter(func(thing: Dictionary) -> bool: return thing.kind not in GameState.CHAINS)
	if get_child_count() != things.size():
		if player.is_inside_tree(): # al cargar la partida no suena
			effects.play("knock")
		for old in get_children():
			remove_child(old)
			old.queue_free()
		for thing: Dictionary in things:
			_build(thing)
	var shaking := false
	for i in get_child_count():
		var body := get_child(i)
		body.position.y = things[i].pos.y + things[i].tall / 2 # caen si se cava debajo
		body.rotation.y = things[i].yaw
		var made: Node3D = body.get_meta("model")
		if made.has_meta("blades"):
			made.get_meta("blades").rotation.z += delta * state.wind() * 9.0
		elif made.has_meta("light"):
			var on := state.lit(things[i])
			made.get_meta("light").visible = on
			made.get_meta("bulb").mesh.material.emission_enabled = on
		elif made.has_meta("shaker"):
			var on := state.vibrating(things[i])
			made.get_meta("shaker").position = Vector3(randf_range(-0.03, 0.03), 0, randf_range(-0.03, 0.03)) if on else Vector3.ZERO
			shaking = shaking or on
		elif made.has_meta("fuse"):
			var lit: bool = things[i].fuse > 0.0
			var blink: bool = lit and fmod(things[i].fuse, 0.5) < 0.25
			if blink and not made.get_meta("fuse").visible:
				effects.play("beep")
			made.get_meta("fuse").visible = blink
		elif made.has_meta("rotor"):
			var on := state.pump_trouble(things[i]) == ""
			body.works_pushing = things[i].broken # se desatasca también desde la excavadora
			made.get_meta("rotor").rotation.y += delta * 12.0 if on else 0.0
			made.get_meta("eye").mesh.material.albedo_color = Color(0.3, 1.0, 0.4) if on else Color(1.0, 0.25, 0.15)
	shaker_sound.volume_linear = move_toward(shaker_sound.volume_linear, 0.7 if shaking else 0.0, delta * 4.0)
	if player.is_inside_tree():
		_show_ghost()


func _build(thing: Dictionary) -> void:
	var tall: float = thing.tall
	var size: Vector3 = {prop = Vector3(0.3, tall, 0.3), panel = Vector3(1.6, tall, 1.0), turbine = Vector3(0.5, tall, 0.5), lamp = Vector3(0.35, tall, 0.35), reflector = Vector3(0.5, tall, 0.5), vibrator = Vector3(0.45, tall, 0.45), pump = Vector3(1.6, tall, 1.6), turbo_pump = Vector3(1.6, tall, 1.6), charge = Vector3(0.8, tall, 0.8)}[thing.kind]
	var body := Interactable.new(self, size, thing.pos + Vector3(0, tall / 2, 0))
	if thing.kind in ["prop", "lamp", "reflector"]:
		body.collision_layer = 4 # se puede apuntar, pero no estorba al pasar por un túnel estrecho
	body.rotation.y = thing.yaw
	body.prompt = _prompt.bind(thing)
	if thing.kind == "charge": # E la enciende, y se recoge con clic
		body.use_tool = func(_point: Vector3) -> bool:
			if thing.fuse > 0.0:
				return false
			state.take(thing)
			return true
	body.interact = func() -> void:
		if thing.kind == "charge":
			if thing.fuse <= 0.0:
				state.light_fuse(thing)
				effects.play("creak")
		elif thing.get("broken", false):
			state.unclog(thing)
			effects.play("clang")
		elif not player.hands_busy():
			state.take(thing)
	var made := model(thing.kind, tall)
	body.add_child(made)
	body.set_meta("model", made)
	if thing.kind in GameState.TURNS:
		body.set_meta("thing", thing)


## Silueta de lo elegido en el inventario, donde quedaría: verde si cabe y roja si no.
func _show_ghost() -> void:
	var kind := player.placing()
	var spot := player.placement()
	var tall: float = spot.get("tall", 1.2 if kind == "prop" else GameState.BUILDABLES[kind].tall if kind else 0.0)
	if ghost and (ghost_kind != kind or not is_equal_approx(ghost_tall, tall)):
		ghost.queue_free()
		ghost = null
	if not kind:
		return
	if not ghost:
		ghost = model(kind, tall)
		ghost_kind = kind
		ghost_tall = tall
		if ghost.has_meta("light"):
			ghost.get_meta("light").visible = false
		for mesh: MeshInstance3D in ghost.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = ghost_material
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "reflector":
			_add_arrow(ghost, tall)
		elif kind in GameState.PUMPS:
			_add_ring(ghost, tall, GameState.PUMP_ZONE)
		elif kind == "charge":
			_add_ring(ghost, tall, GameState.BLAST_REACH)
		player.add_sibling(ghost)
	ghost.visible = player.can_aim_placement()
	ghost_material.albedo_color = Color(0.3, 1.0, 0.45, 0.45) if spot else Color(1.0, 0.3, 0.2, 0.4)
	ghost.position = (spot.pos if spot else player.ray.get_collision_point()) + Vector3(0, tall / 2, 0)
	ghost.rotation = Vector3(0, player.rotation.y + player.turn, 0)
	if kind == "reflector": # de noche, la propia silueta enseña lo que alumbraría
		ghost.get_meta("light").visible = state.dark() and not spot.is_empty()
	if kind in GameState.CHAINS:
		var end: Vector3 = state.chain_points(kind)[-1]
		var top := ghost.position + Vector3(0, tall / 2, 0)
		if Vector2(top.x - end.x, top.z - end.z).length() > 0.1:
			Conveyor.lay(ghost, top, end)
			Conveyor.stretch(ghost, top.distance_to(end) if spot else 1.0)
			if not spot:
				ghost.position = top


## Flecha en el suelo hacia donde alumbrará.
func _add_arrow(to: Node3D, tall: float) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(1.0, 0.75, 0.15)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.no_depth_test = true # se ve aunque el suelo suba
	var point := PrismMesh.new()
	point.size = Vector3(1.1, 1.0, 0.05)
	var tip := Build.mesh(to, point, Vector3(0, 0.15 - tall / 2, -3.3), Color.WHITE)
	tip.rotation.x = -PI / 2
	var line := Build.box(to, Vector3(0.35, 0.05, 2.4), Vector3(0, 0.15 - tall / 2, -1.6), Color.WHITE)
	for part: MeshInstance3D in [tip, line]:
		part.material_override = paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Círculo con lo que alcanzará la bomba o la carga.
func _add_ring(to: Node3D, tall: float, reach: float) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(1.0, 0.75, 0.15)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.no_depth_test = true # se ve aunque el suelo suba
	var circle := TorusMesh.new()
	circle.inner_radius = reach - 0.15
	circle.outer_radius = reach
	var ring := Build.mesh(to, circle, Vector3(0, 0.15 - tall / 2, 0), Color.WHITE)
	ring.material_override = paint
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func model(kind: String, tall: float) -> Node3D:
	if kind == "belt":
		var section := Conveyor.section()
		Conveyor.stretch(section, 2.4)
		return section
	var made := Node3D.new()
	match kind:
		"prop":
			Build.box(made, Vector3(0.13, tall, 0.13), Vector3.ZERO, WOOD)
			Build.box(made, Vector3(1.0, 0.08, 0.26), Vector3(0, tall / 2 - 0.04, 0), WOOD.darkened(0.12))
			Build.box(made, Vector3(0.34, 0.06, 0.34), Vector3(0, 0.03 - tall / 2, 0), WOOD.darkened(0.2))
		"panel":
			for x in [-0.6, 0.6]:
				Build.box(made, Vector3(0.08, tall * 0.8, 0.08), Vector3(x, -tall * 0.1, 0), STEEL)
			var tilted := Node3D.new()
			tilted.position.y = tall * 0.28
			tilted.rotation.x = 0.45
			made.add_child(tilted)
			Build.box(tilted, Vector3(1.6, 0.06, 1.0), Vector3.ZERO, STEEL)
			for x in 3:
				for z in 2:
					Build.box(tilted, Vector3(0.48, 0.03, 0.44), Vector3((x - 1) * 0.51, 0.04, (z - 0.5) * 0.47), Color(0.1, 0.18, 0.42))
		"turbine":
			Build.box(made, Vector3(0.5, 0.12, 0.5), Vector3(0, 0.06 - tall / 2, 0), STEEL.darkened(0.2))
			Build.box(made, Vector3(0.12, tall, 0.12), Vector3.ZERO, Color(0.9, 0.9, 0.88))
			Build.box(made, Vector3(0.22, 0.22, 0.5), Vector3(0, tall / 2, 0.05), Color(0.9, 0.9, 0.88))
			var blades := Node3D.new()
			blades.position = Vector3(0, tall / 2, 0.36)
			made.add_child(blades)
			Build.ball(blades, 0.12, Vector3.ZERO, Color(0.85, 0.35, 0.2))
			for i in 3:
				var blade := Node3D.new()
				blade.rotation.z = i * TAU / 3
				blades.add_child(blade)
				Build.box(blade, Vector3(0.16, 1.0, 0.04), Vector3(0, 0.55, 0), Color(0.95, 0.95, 0.93))
			made.set_meta("blades", blades)


		"lamp":
			Build.box(made, Vector3(0.3, 0.05, 0.3), Vector3(0, 0.03 - tall / 2, 0), STEEL.darkened(0.3))
			Build.box(made, Vector3(0.06, tall * 0.8, 0.06), Vector3(0, -0.1, 0), STEEL.darkened(0.2))
			var bulb := Build.ball(made, 0.13, Vector3(0, tall / 2 - 0.12, 0), Color(1.0, 0.9, 0.65))
			bulb.mesh.material.emission = Color(1.0, 0.8, 0.45)
			bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var light := OmniLight3D.new()
			light.position.y = tall / 2 - 0.1
			light.light_color = Color(1.0, 0.82, 0.55)
			light.light_energy = 2.2
			light.omni_range = 11.0
			made.add_child(light)
			made.set_meta("light", light)
			made.set_meta("bulb", bulb)
		"reflector": # alumbra hacia −Z, donde miraba el jugador al ponerlo
			var white := Color(0.93, 0.97, 1.0)
			Build.box(made, Vector3(0.7, 0.1, 0.7), Vector3(0, 0.05 - tall / 2, 0), STEEL.darkened(0.3))
			Build.box(made, Vector3(0.12, tall, 0.12), Vector3.ZERO, STEEL.darkened(0.2))
			var head := Node3D.new()
			head.position.y = tall / 2
			head.rotation.x = -0.22
			made.add_child(head)
			Build.box(head, Vector3(1.8, 0.8, 0.16), Vector3.ZERO, STEEL.darkened(0.5))
			var leds := Build.box(head, Vector3(1.66, 0.66, 0.04), Vector3(0, 0, -0.09), white)
			leds.mesh.material.emission = white
			var beam := SpotLight3D.new()
			beam.position.z = -0.3
			beam.light_color = white
			beam.light_energy = 9.0
			beam.spot_range = 45.0
			beam.spot_angle = 65.0
			beam.spot_attenuation = 0.6
			beam.spot_angle_attenuation = 0.5
			head.add_child(beam)
			made.set_meta("light", beam)
			made.set_meta("bulb", leds)
		"pump", "turbo_pump":
			var paint := Color(0.2, 0.5, 0.6) if kind == "pump" else Color(0.75, 0.2, 0.18)
			Build.box(made, Vector3(1.6, 0.2, 1.6), Vector3(0, 0.1 - tall / 2, 0), STEEL.darkened(0.4))
			_drum(made, 0.55, 0.8, Vector3(0, 0.6 - tall / 2, 0), paint)
			if kind == "turbo_pump": # el caracol del turbo
				_drum(made, 0.36, 0.3, Vector3(0.6, 0.95 - tall / 2, 0), STEEL).rotation.z = PI / 2
			var rotor := Node3D.new()
			rotor.position.y = tall / 2 - 0.45
			made.add_child(rotor)
			for turn in [0.0, PI / 2]:
				Build.box(rotor, Vector3(1.0, 0.1, 0.14), Vector3.ZERO, Color(0.92, 0.7, 0.2)).rotation.y = turn
			Build.box(made, Vector3(0.35, 0.35, 0.35), Vector3(0, tall / 2 - 0.2, 0), STEEL)
			for side in [-0.65, 0.65]: # bocas
				_drum(made, 0.16, 0.7, Vector3(side, 0.4 - tall / 2, 0.45), STEEL.darkened(0.2))
			made.set_meta("eye", Build.box(made, Vector3(0.2, 0.12, 0.05), Vector3(0, 0.75 - tall / 2, -0.56), Color(0.3, 1.0, 0.4)))
			made.set_meta("rotor", rotor)
		"ship_motor", "ship_turbo":
			var turbo := kind == "ship_turbo"
			var paint := Color(0.75, 0.2, 0.18) if turbo else Color(0.3, 0.5, 0.42)
			Build.box(made, Vector3(0.9, 0.12, 0.7), Vector3(0, 0.06 - tall / 2, 0), STEEL.darkened(0.4))
			Build.box(made, Vector3(0.7, 0.45, 0.5), Vector3(0, -0.1, 0), paint)
			for x in [-0.2, 0.0, 0.2]:
				Build.box(made, Vector3(0.06, 0.52, 0.56), Vector3(x, -0.1, 0), paint.darkened(0.3))
			_drum(made, 0.12, 0.3, Vector3(-0.2, tall / 2 - 0.2, 0), STEEL)
			if turbo: # el caracol del turbo
				_drum(made, 0.27, 0.22, Vector3(0.48, 0.12, 0), STEEL).rotation.z = PI / 2
				_drum(made, 0.1, 0.4, Vector3(0.48, 0.42, 0), STEEL.darkened(0.2))
		"charge":
			for i in 7: # cartuchos
				var at := Vector3.ZERO if i == 6 else Vector3(cos(i * TAU / 6), 0, sin(i * TAU / 6)) * 0.21
				_drum(made, 0.1, tall * 0.75, at + Vector3(0, -tall * 0.12, 0), Color(0.8, 0.2, 0.15))
			for y in [-0.3, 0.05]:
				_drum(made, 0.33, 0.08, Vector3(0, y * tall, 0), Color(0.15, 0.15, 0.17))
			Build.box(made, Vector3(0.24, 0.16, 0.24), Vector3(0, tall * 0.32, 0), Color(0.9, 0.75, 0.2))
			Build.box(made, Vector3(0.03, 0.2, 0.03), Vector3(0, tall * 0.45, 0), Color(0.15, 0.15, 0.17))
			var spark := Build.ball(made, 0.12, Vector3(0, tall / 2 + 0.08, 0), Color(1.0, 0.35, 0.1))
			spark.mesh.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			spark.visible = false
			made.set_meta("fuse", spark)
		"vibrator":
			var shaker := Node3D.new()
			made.add_child(shaker)
			Build.box(shaker, Vector3(0.1, tall * 0.7, 0.1), Vector3(0, -tall * 0.15, 0), STEEL)
			Build.box(shaker, Vector3(0.4, 0.34, 0.34), Vector3(0, tall * 0.3, 0), Color(0.9, 0.65, 0.15))
			for x in [-0.3, 0.3]:
				Build.box(shaker, Vector3(0.22, 0.06, 0.06), Vector3(x, tall * 0.42, 0), STEEL.darkened(0.4))
			made.set_meta("shaker", shaker)
	return made


static func _drum(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var drum := CylinderMesh.new()
	drum.top_radius = radius
	drum.bottom_radius = radius
	drum.height = height
	return Build.mesh(parent, drum, pos, color)


func _prompt(thing: Dictionary) -> String:
	if thing.kind == "charge":
		return tr("¡Aléjate a %d m! Explota en %d s") % [GameState.BLAST_REACH, ceili(thing.fuse)] if thing.fuse > 0.0 else tr("[E]: encender la mecha, de %d s    Clic: recoger") % GameState.FUSE_SECONDS
	if thing.get("broken", false):
		return tr("[E]: desatascar la bomba")
	if player.hands_busy():
		return tr("Tienes las manos ocupadas")
	var text := tr("[E]: recoger")
	if thing.kind in GameState.PUMPS:
		var trouble := state.pump_trouble(thing)
		return (trouble if trouble else tr("Bombeando %s por segundo") % Hud.weight(state.pump_rate(thing.kind))) + "    " + text
	if thing.kind == "vibrator":
		text = tr("Vibrando: aléjate") if state.vibrating(thing) else tr("[E]: recoger    Vuelve a clavarlo para sacudir otra vez")
	elif thing.kind in GameState.LIGHTS:
		text += "" if state.battery > 0.0 else tr("    Sin batería")
	elif thing.kind != "prop":
		text = tr("Tapado por la arena    ") + text if state.buried(thing) else "%d W ahora    " % state.watts(thing) + text
	if thing.kind in GameState.TURNS:
		text += tr("    [R]: girar")
	return text
