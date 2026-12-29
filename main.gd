extends Node3D
## Coordinador: crea el modelo, las vistas y el escenario, y responde al resultado de cada tirón.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Hud = preload("res://view/hud.gd")
const Ship = preload("res://view/ship.gd")
const Loot = preload("res://view/loot.gd")
const Camp = preload("res://view/camp.gd")

var state := GameState.new()
var effects := Effects.new()
var player := Player.new(state)
var hud := Hud.new(state, player)
var ship := Ship.new(state, player, effects)
var loot := Loot.new(state, player, effects)
var camp := Camp.new(state, player, effects, ship, hud)
var water: MeshInstance3D


func _ready() -> void:
	state.rng.randomize()
	_build_world()
	# El orden importa: cada fotograma, el campamento actualiza la tensión antes que el jugador y la interfaz.
	for part: Node in [effects, ship, loot, camp, player, hud]:
		add_child(part)
	camp.tugged.connect(_on_tugged)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.say("Un carguero bloquea el canal. Tienes una pala y dos cuerdas.\nCava la arena de la proa, engancha los cables y tira de la palanca.", 12.0)


func _process(delta: float) -> void:
	state.tick(delta)
	water.position.y = -2.2 + (state.tide() - 1.0) * 1.4


func _on_tugged(result: Dictionary) -> void:
	if result.snapped:
		effects.play("clang")
		player.shake = 0.08
		var names: Array = result.snapped.map(func(i: int) -> String: return GameState.SIDE_NAMES[i])
		hud.say("¡Se rompió el cable %s! Suelta la palanca antes de la zona roja, o mejora los cables." % " y el ".join(names), 6.0)
		return
	effects.play("groan")
	player.shake = 0.12
	effects.burst(Vector3(0, 0.5, ship.position.z + 0.5), Color(0.93, 0.78, 0.5))
	ship.advance()
	for drop: Dictionary in result.drops:
		loot.drop_crate(drop)
	if state.won():
		hud.say("¡10 metros! Fin del prototipo.\n%d tirones en %d minutos." % [state.tugs, int(state.time) / 60], 60.0)
	else:
		hud.say("El barco avanza %s" % Hud.length(result.cm) + ("" if result.drops else "\nFue un tirón flojo: no cayó ningún contenedor."), 5.0)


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
	Build.box(self, Vector3(50, 4, 54), Vector3(0, -2, 15), sand, false)
	Build.collider(self, Vector3(50, 4, 54), Vector3(0, -2, 15))
	for x in [-125.0, 125.0]: # orillas del canal
		Build.box(self, Vector3(200, 4, 500), Vector3(x, -2, -100), sand, false)
	water = Build.box(self, Vector3(60, 1, 500), Vector3(0, -2.2, -150), Color(0.15, 0.5, 0.62), false)
	for wall: Array in [[Vector3(50, 8, 1), Vector3(0, 4, -11)], [Vector3(50, 8, 1), Vector3(0, 4, 32)],
			[Vector3(1, 8, 46), Vector3(-18, 4, 11)], [Vector3(1, 8, 46), Vector3(18, 4, 11)]]:
		Build.collider(self, wall[0], wall[1])
	for i in 7: # dunas de fondo
		Build.ball(self, 14.0, Vector3(-60 + i * 20, -9, 58 + (i % 3) * 6), sand.darkened(0.06 * (i % 2)), false)
