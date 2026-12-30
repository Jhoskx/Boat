extends CanvasLayer
## Interfaz: datos de la partida, ayuda y mensajes.

const GameState = preload("res://model/game_state.gd")
const Player = preload("res://view/player.gd")
const WEATHER := {
	clear = "",
	rain = "LLUVIA\nLa arena se empapa: pesa más, pero no se desmorona",
	warning = "SE ACERCA UNA TORMENTA DE ARENA",
	storm = "TORMENTA DE ARENA\nEstá rellenando lo que cavaste",
}

var state: GameState
var player: Player
var stats := Label.new()
var power := Label.new()
var goal := Label.new()
var weather := Label.new()
var prompt := Label.new()
var message := Label.new()
var barrow_bar := ProgressBar.new()
var goal_bar := ProgressBar.new()


func _init(game_state: GameState, the_player: Player) -> void:
	state = game_state
	player = the_player


func _ready() -> void:
	var dot := Label.new()
	dot.text = "·"
	stats.position = Vector2(24, 18)
	power.position = Vector2(24, 106)
	for l: Label in [stats, power, goal, weather, prompt, message, dot]:
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.07, 0.1))
		add_child(l)
	goal.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	goal.offset_left = -400
	goal.offset_top = 18
	weather.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	weather.offset_top = 150
	weather.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	weather.modulate = Color(1.0, 0.8, 0.45)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	for l: Label in [prompt, message]:
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.offset_top = -155
	message.offset_top = -270
	for bar: ProgressBar in [barrow_bar, goal_bar]:
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.001
		bar.modulate = Color(1.0, 0.85, 0.4)
		add_child(bar)
	barrow_bar.position = Vector2(24, 88)
	barrow_bar.size = Vector2(240, 14)
	goal_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	goal_bar.offset_left = -400
	goal_bar.offset_right = -40
	goal_bar.offset_top = 88
	goal_bar.offset_bottom = 102


func _process(_delta: float) -> void:
	var load_kg := state.hopper_kg if player.driving else state.load_kg
	var room := state.hopper_size() if player.driving else state.stat("barrow")
	stats.text = "$ %s\n%s: %s de %s" % [money(state.money), "Tolva" if player.driving else "Carretilla", weight(load_kg), weight(room)]
	if state.has("vacuum") and not player.driving:
		stats.text += "    Bolsa: %s de %s" % [weight(state.pack_kg), weight(state.pack_size())]
	barrow_bar.value = load_kg / room
	power.text = ""
	if state.battery_size() > 0.0:
		power.text = "Batería: %d %%    Sol: %d %%    Viento: %d %%\nGenera: %d W    Gasta: %d W%s" % [
			100.0 * state.battery / state.battery_size(), 100.0 * state.sunlight(), 100.0 * state.wind(),
			roundi(state.power()), roundi(state.using()), "    (en pausa: estás quieto)" if state.active <= 0.0 and state.stage == 1 else ""]
	if state.grid_debt > 0.0:
		power.text += "\n¡Te cortaron la luz! Debes $ %s" % money(state.grid_debt)
	elif state.has("grid"):
		power.text += "\nRed eléctrica: hoy llevas $ %s" % money(state.grid_bill())
	if state.levels.detector > 0:
		var bars := ceili(state.metal_near(player.position) * 8.0)
		power.text += "\nT: detector  " + ("■".repeat(bars) + "□".repeat(8 - bars) if player.detecting else "apagado")
	if state.double_sales > 0:
		power.text += "\nArena al doble: quedan %d ventas" % state.double_sales
	if state.belt_kg > 0.0:
		var trouble := state.belt_trouble()
		power.text += "\nCinta: quedan %s%s" % [weight(state.belt_kg), "    ¡Parada! " + trouble if trouble else ""]
	if state.placed.any(func(thing: Dictionary) -> bool: return thing.kind in GameState.PUMPS) or state.hold_motors.any(func(motor: String) -> bool: return motor != ""):
		var clogged := state.placed.filter(func(thing: Dictionary) -> bool: return thing.kind in GameState.PUMPS and thing.broken).size()
		var dry := state.placed.filter(func(thing: Dictionary) -> bool: return thing.kind in GameState.PUMPS and thing.dry and not thing.broken).size()
		power.text += "\nBombeas %s por segundo%s%s" % [weight(state.pumping()), "    Atascadas: %d" % clogged if clogged else "", "    Sin arena: %d" % dry if dry else ""]
	if state.has("dredge") and not state.sailed:
		var stopped := state.dredge_trouble()
		power.text += "\n" + (stopped if stopped else "La draga saca %s por segundo" % weight(state.stat("dredge")))
	power.text = power.text.strip_edges()
	goal.text = "ETAPA %d: %s\n%s de %s\n\nPara llegar al mar faltan\n%s" % [
		state.stage, GameState.STAGES[state.stage - 1].name.to_upper(),
		weight(state.removed), weight(state.goal()), weight(maxf(0.0, GameState.TOTAL_KG - state.removed))]
	if state.sailed:
		goal.text = "EL BARCO FLOTA\n%s quitados" % weight(state.removed)
	goal_bar.value = state.removed / state.goal()
	weather.text = WEATHER[state.weather.kind]
	prompt.text = _prompt_text()
	prompt.modulate = Color(1.0, 0.6, 0.25) if player.blocked else Color.WHITE


func _prompt_text() -> String:
	var target := player.target()
	if player.pushing and not (target and target.works_pushing):
		return "E: soltar la carretilla"
	if player.driving and not target:
		return "E: bajar de la excavadora"
	if player.can_aim_placement():
		return _place_text()
	if target:
		return target.prompt.call()
	if state.held_item:
		return "Llévalo al reciclaje, junto al kiosko"
	return ""


func _place_text() -> String:
	var thing: String = GameState.BUILDABLES[player.selected].name
	thing = thing[0].to_lower() + thing.substr(1) # sin tocar las siglas
	if player.placement():
		return "Clic: poner %s%s    %d: volver a la pala" % [thing, "    R: girar" if player.selected in GameState.TURNS else "", player.carried().find(player.selected) + 1]
	if player.selected == "belt":
		return "Apunta al suelo cerca de la punta de la cinta" if state.belt() else "La cinta sale de la izquierda del kiosko: apunta cerca de ahí"
	if player.selected in GameState.PUMPS:
		return "La bomba va sobre un pozo: hazlo con la barrena" if state.has("auger") else "La bomba va sobre un pozo: compra la barrena para hacerlo"
	if player.selected == "charge":
		return "La carga va en un hoyo: hazlo con la barrena" if state.has("auger") else "La carga va en un hoyo: compra la barrena para hacerlo"
	if player.selected in GameState.SHIP_MOTORS:
		return "Llévalo a la toma de una bodega, en la cubierta, y pulsa E"
	return "Aquí no cabe: el puntal va dentro de un túnel" if player.selected == "prop" else "Aquí no cabe: %s" % thing


func say(text: String, seconds: float) -> void:
	message.text = text
	message.modulate.a = 1.0
	if message.has_meta("tween"):
		message.get_meta("tween").kill()
	var fade := create_tween()
	fade.tween_interval(seconds)
	fade.tween_property(message, "modulate:a", 0.0, 0.5)
	message.set_meta("tween", fade)


## Un decimal solo si hace falta: 5, 6,8.
static func decimal(n: float, places := 1) -> String:
	return String.num(n, places).trim_suffix(".0").replace(".", ",")


static func money(n: float) -> String:
	var parts := ("%.2f" % n).split(".")
	return _thousands(parts[0]) + "," + parts[1]


## 1.000.000.000 kg
static func weight(kg: float) -> String:
	return decimal(kg) + " kg" if kg < 100.0 else _thousands(str(int(kg))) + " kg"


static func _thousands(digits: String) -> String:
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, ".")
	return digits
