extends Node3D
## Coordinador: crea el modelo, las vistas y el escenario, y responde al resultado de cada tirón.

const GameState = preload("res://model/game_state.gd")
const SaveFile = preload("res://model/save_file.gd")
const Settings = preload("res://model/settings.gd")
const Build = preload("res://support/build.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Hud = preload("res://view/hud.gd")
const Ship = preload("res://view/ship.gd")
const Loot = preload("res://view/loot.gd")
const Camp = preload("res://view/camp.gd")
const PauseMenu = preload("res://view/pause_menu.gd")
const TitleScreen = preload("res://view/title_screen.gd")
const AUTOSAVE_SECONDS := 10.0

## Al empezar de nuevo se recarga la escena y se entra directamente al juego.
static var skip_title := false

var state := GameState.new()
var settings := Settings.new()
var effects := Effects.new()
var player := Player.new(state, settings)
var hud := Hud.new(state, player)
var ship := Ship.new(state, player, effects)
var loot := Loot.new(state, player, effects)
var camp := Camp.new(state, player, effects, ship, hud)
var menu := PauseMenu.new(settings, player)
var title := TitleScreen.new(settings)
var water: MeshInstance3D


func _ready() -> void:
	get_tree().auto_accept_quit = false # al cerrar la ventana, primero se guarda
	settings.load_file()
	state.rng.randomize()
	var loaded := SaveFile.load_into(state)
	_build_world()
	# El orden importa: cada fotograma, el campamento actualiza la tensión antes que el jugador y la interfaz.
	for part: Node in [effects, ship, loot, camp, player, hud, menu, title]:
		add_child(part)
	ship.restore()
	loot.restore()
	camp.tugged.connect(_on_tugged)
	menu.title_requested.connect(_save_and.bind(_show_title.bind(true)))
	menu.quit_requested.connect(_save_and.bind(_quit))
	title.continue_requested.connect(_play)
	title.new_game_requested.connect(_new_game)
	title.quit_requested.connect(_quit)
	var autosave := Timer.new()
	autosave.timeout.connect(_save)
	add_child(autosave)
	autosave.start(AUTOSAVE_SECONDS)
	if skip_title:
		skip_title = false
		_play()
		hud.say("Un carguero bloquea el canal. Tienes una pala y dos cuerdas.\nCava la arena de la proa, engancha los cables y tira de la palanca.", 12.0)
	else:
		_show_title(loaded == SaveFile.Result.OK,
			"No se pudo leer la partida guardada.\nLa aparté y puedes empezar otra." if loaded == SaveFile.Result.DAMAGED else "")


func _process(delta: float) -> void:
	state.tick(delta)
	water.position.y = -2.2 + (state.tide() - 1.0) * 1.4


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not title.visible: # en la pantalla principal ya está guardada, o aún no hay partida
			_save()
		_quit()


func _show_title(has_game: bool, warning := "") -> void:
	menu.visible = false
	menu.set_process_unhandled_input(false)
	hud.visible = false
	player.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title.open(Hud.length(state.distance) if has_game else "", warning)


func _play() -> void:
	title.visible = false
	menu.set_process_unhandled_input(true)
	hud.visible = true
	player.visible = true
	player.camera.make_current()
	menu.close()


func _save() -> bool:
	var ok := SaveFile.save(state)
	if not ok:
		hud.say("No se pudo guardar la partida.", 8.0)
	return ok


## Guarda y sigue con la acción. Si falla, vuelve al juego para que se vea el aviso.
func _save_and(action: Callable) -> void:
	if _save():
		action.call()
	else:
		menu.close()


func _quit() -> void:
	settings.save_file()
	get_tree().quit()


func _new_game() -> void:
	settings.save_file()
	if not SaveFile.erase():
		_show_title(true, "No se pudo borrar la partida guardada.")
		return
	skip_title = true
	get_tree().paused = false
	get_tree().reload_current_scene()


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
