extends Node3D
## Coordinador: crea el modelo, las vistas y el escenario, y lleva la pantalla principal, la pausa y el guardado.

const GameState = preload("res://model/game_state.gd")
const SaveFile = preload("res://model/save_file.gd")
const Settings = preload("res://model/settings.gd")
const Build = preload("res://support/build.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Hud = preload("res://view/hud.gd")
const Ship = preload("res://view/ship.gd")
const Sand = preload("res://view/sand.gd")
const Barrow = preload("res://view/barrow.gd")
const Excavator = preload("res://view/excavator.gd")
const Conveyor = preload("res://view/conveyor.gd")
const Deck = preload("res://view/deck.gd")
const Hull = preload("res://view/hull.gd")
const Pumps = preload("res://view/pumps.gd")
const Loot = preload("res://view/loot.gd")
const Stowaway = preload("res://view/stowaway.gd")
const Inventory = preload("res://view/inventory.gd")
const Shop = preload("res://view/shop.gd")
const Camp = preload("res://view/camp.gd")
const Music = preload("res://view/music.gd")
const Grains = preload("res://view/grains.gd")
const Scenery = preload("res://view/scenery.gd")
const Canal = preload("res://view/canal.gd")
const Placed = preload("res://view/placed.gd")
const Weather = preload("res://view/weather.gd")
const PauseMenu = preload("res://view/pause_menu.gd")
const TitleScreen = preload("res://view/title_screen.gd")
const AUTOSAVE_SECONDS := 10.0
const WARNINGS := {
	SaveFile.Result.DAMAGED: "No se pudo leer la partida guardada.\nLa aparté y puedes empezar otra.",
	SaveFile.Result.OUTDATED: "Tu partida era de la versión anterior del juego.\nLa aparté y puedes empezar otra.",
}

const WELCOME := {
	2: "Etapa 2. El puente solo era la popa: la cubierta sigue hacia el mar, 5 metros más abajo.\nHay cosas enterradas en ella: busca la grúa que asoma.",
	3: "Etapa 3. Las bodegas están abiertas y llenas de arena, y el casco baja 13 metros más.\nFuera, perfora un pozo con la barrena y pon una bomba. Para vaciar las bodegas, compra un motor de bomba para cada una: la arena saldrá por la chimenea.",
	4: "Etapa 4. Solo queda el camino al mar, desde la proa hasta la última pared.\nHaz hoyos con la barrena y vuela la arena con cargas. Abajo hay agua: donde la arena llegue a ella, trabaja la draga.",
}

## Al empezar de nuevo se recarga la escena y se entra directamente al juego.
static var skip_title := false
static var next_game := {} # la partida que pasa de etapa: el terreno y las vistas se crean de nuevo

var state := GameState.new()
var settings := Settings.new()
var effects := Effects.new()
var music := Music.new(state)
var player := Player.new(state, settings)
var hud := Hud.new(state, player)
var ship := Ship.new(state)
var grains := Grains.new(state)
var sand := Sand.new(state, player, effects, grains)
var barrow := Barrow.new(state, player)
var excavator := Excavator.new(state, player, effects)
var loot := Loot.new(state, player, effects, hud)
var stowaway := Stowaway.new(state, player, effects, hud)
var inventory := Inventory.new(state, player)
var shop := Shop.new(state, player, effects)
var camp := Camp.new(state, player, effects, hud, shop)
var placed := Placed.new(state, player, effects)
var conveyor := Conveyor.new(state, player, effects, hud)
var deck := Deck.new(state, player, effects, hud)
var hull := Hull.new(state, player, effects, hud)
var pumps := Pumps.new(state, player, effects)
var canal := Canal.new(state, player, effects, hud, [ship, deck, hull] as Array[Node3D])
var weather := Weather.new(state, player, effects)
var menu := PauseMenu.new(settings, player)
var title := TitleScreen.new(settings)
var was_done := false


func _ready() -> void:
	get_tree().auto_accept_quit = false # al cerrar la ventana, primero se guarda
	settings.load_file()
	var advanced := state.from_dict(next_game) if next_game else false
	next_game = {}
	var loaded := SaveFile.Result.OK if advanced else SaveFile.load_into(state)
	_build_world()
	for part: Node in [effects, music, ship, grains, sand, placed, conveyor, deck, hull, canal, pumps, weather, loot, stowaway, camp, player, barrow, excavator, hud, inventory, shop, menu, title]:
		add_child(part)
	menu.panel.refresh() # también al cambiar de etapa, que no pasa por la pantalla principal
	if settings.fullscreen and DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	was_done = state.stage_done()
	loot.restore()
	barrow.restore()
	menu.title_requested.connect(_save_and.bind(_show_title.bind(true)))
	menu.rescue_requested.connect(_rescue.bind(tr("Te sacaron de ahí.")))
	player.buried.connect(_rescue.bind(tr("¡Te sepultó la arena!")))
	player.blasted.connect(_rescue.bind(tr("¡Te alcanzó la explosión!")))
	player.stepped.connect(_step)
	menu.quit_requested.connect(_save_and.bind(_quit))
	title.continue_requested.connect(_play)
	title.new_game_requested.connect(_new_game)
	title.quit_requested.connect(_quit)
	shop.stage_requested.connect(_next_stage, CONNECT_DEFERRED) # cuando la tienda termine lo suyo
	var autosave := Timer.new()
	autosave.timeout.connect(_save)
	add_child(autosave)
	autosave.start(AUTOSAVE_SECONDS)
	if advanced:
		_play()
		hud.say(WELCOME[state.stage], 14.0)
		_save()
	elif skip_title:
		skip_title = false
		_play()
		hud.say(tr("Bajo esta duna hay un carguero entero. Tienes una pala.\nCava junto a la carretilla y llévala al kiosko cuando se llene."), 12.0)
	else:
		_show_title(loaded == SaveFile.Result.OK, WARNINGS.get(loaded, ""))


func _physics_process(delta: float) -> void:
	var crates := state.loose.size()
	match state.tick(delta):
		"rain_over":
			hud.say(tr("Dejó de llover: la arena se seca y vuelve a desmoronarse."), 4.0)
		"warning":
			hud.say(tr("¡Viene una tormenta! Traerá arena a lo que has cavado."), 8.0)
		"bill":
			effects.play("coin")
			hud.say(tr("Factura de la luz: $ %s.%s") % [Hud.money(state.last_bill), tr(" No te alcanza: te cortan la luz hasta que la pagues.") if state.grid_debt > 0.0 else ""], 8.0)
		"storm_over":
			var found := state.loose.size() > crates
			if found:
				loot.add_crate(state.loose.back())
			hud.say(tr("Pasó la tormenta.") + (tr(" El viento destapó un contenedor cerca de la duna.") if found else ""), 6.0)
	if state.stage_done() and not was_done:
		was_done = true
		effects.play("groan")
		player.shake = 0.12
		hud.say(tr("%s Fin de la etapa %d.\n%d paladas y %d viajes. %s%s") % [
			[tr("¡Apareció el puente del barco!"), tr("¡La cubierta está a la vista!"), tr("¡El casco entero al aire!"), tr("¡El canal está abierto!")][state.stage - 1], state.stage,
			state.digs, state.trips, tr("Solo faltan %s.") % Hud.weight(GameState.TOTAL_KG - state.removed) if state.can_advance() else "",
			tr("\nCuando quieras seguir, abre el kiosko.") if state.can_advance() else tr("\nVe al detonador, junto al kiosko, y vuela la última pared.") if state.can_sail() else ""] + (tr("\nAlgo ha cedido en el contenedor de los golpes: ya se puede abrir.") if state.stage == 1 and not state.box_open else ""), 60.0)


func _step(on: Node) -> void:
	var metal := on and on.get_parent() in [ship, deck, hull]
	effects.play("splash" if state.water_at(player.position) > player.position.y else "metal_step" if metal else "step")


func _next_stage() -> void:
	state.next_stage()
	next_game = state.to_dict()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _rescue(reason: String) -> void:
	hud.say(tr("%s Reapareces en el campamento con todo: pagas $ %s.") % [reason, Hud.money(state.rescue())], 6.0)
	player.respawn()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not title.visible: # en la pantalla principal ya está guardada, o aún no hay partida
			_save()
		_quit()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		title.show_progress(Hud.weight(state.removed)) # los números también cambian de un idioma a otro


func _show_title(has_game: bool, warning := "") -> void:
	menu.visible = false
	menu.set_process_unhandled_input(false)
	hud.visible = false
	inventory.visible = false
	player.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title.open(Hud.weight(state.removed) if has_game else "", warning)


func _play() -> void:
	title.visible = false
	menu.set_process_unhandled_input(true)
	hud.visible = true
	inventory.visible = true
	player.visible = true
	player.camera.make_current()
	menu.close()


func _save() -> bool:
	var ok := SaveFile.save(state)
	if not ok:
		hud.say(tr("No se pudo guardar la partida."), 8.0)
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
		_show_title(true, tr("No se pudo borrar la partida guardada."))
		return
	skip_title = true
	get_tree().paused = false
	get_tree().reload_current_scene()


func _build_world() -> void:
	var env := Environment.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color(0.25, 0.55, 0.9)
	sky.sky_horizon_color = Color(0.8, 0.9, 0.95)
	sky.ground_horizon_color = sky.sky_horizon_color
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32 # cambia a menudo y casi no se refleja
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.8, 0.95)
	env.ambient_light_energy = 0.45
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	env.fog_enabled = true # cuánta hay lo decide el clima
	weather.env = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color(1, 0.95, 0.85)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	sun.add_to_group("shadows") # la calidad gráfica las simplifica
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	weather.sun = sun

	var side := -state.field.origin.x + 4.0
	var sea := state.field.origin.z
	var long := 24.0 - sea
	for wall: Array in [[Vector3(side * 2, 8, 1), Vector3(0, 4, sea)], [Vector3(side * 2, 8, 1), Vector3(0, 4, 24)],
			[Vector3(1, 8, long), Vector3(-side, 4, 24.0 - long / 2)], [Vector3(1, 8, long), Vector3(side, 4, 24.0 - long / 2)]]:
		Build.collider(self, wall[0], wall[1])
	add_child(Scenery.new(state, sand.material))
