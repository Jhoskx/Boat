extends CanvasLayer
## Interfaz: datos de la partida, ayuda y mensajes.

const GameState = preload("res://model/game_state.gd")
const Ui = preload("res://support/ui.gd")
const Player = preload("res://view/player.gd")
const POPUP_SECONDS := 0.3 # lo que se junta antes de mostrarlo, para la aspiradora
const NAVY := Color(0.07, 0.1, 0.19)
const YELLOW := Color(1.0, 0.82, 0.24)
const WEATHER := {
	clear = "",
	rain = "LLUVIA\nLa arena se empapa: pesa más, pero no se desmorona",
	warning = "SE ACERCA UNA TORMENTA DE ARENA",
	storm = "TORMENTA DE ARENA\nEstá rellenando lo que cavaste",
}

var state: GameState
var player: Player
var cash := Label.new()
var stats := Label.new()
var power := Label.new()
var goal := Label.new()
var remaining := Label.new()
var guide := Label.new() # los primeros pasos
var dot := Panel.new() # la mira
var weather := Label.new()
var prompt := Label.new()
var message := Label.new()
var barrow_bar := ProgressBar.new()
var goal_bar := ProgressBar.new()
var had_kg := -1.0 # lo que llevaba y los viajes, para ver lo que acaba de ganar
var had_trips := 0
var had_money := 0.0
var gained := 0.0
var gain_wait := 0.0


func _init(game_state: GameState, the_player: Player) -> void:
	state = game_state
	player = the_player


func _ready() -> void:
	var left := _panel(Control.PRESET_TOP_LEFT, Vector2(16, 14))
	cash.add_theme_font_size_override("font_size", 38)
	cash.add_theme_color_override("font_color", YELLOW)
	barrow_bar.custom_minimum_size = Vector2(250, 10)
	for part: Control in [cash, stats, barrow_bar, power]:
		left.add_child(part)
	var right := _panel(Control.PRESET_TOP_RIGHT, Vector2(-16, 14))
	goal_bar.custom_minimum_size = Vector2(330, 10)
	for part: Control in [goal, goal_bar, remaining, guide]:
		right.add_child(part)
	remaining.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	remaining.modulate = Color(1, 1, 1, 0.8)
	for bar: ProgressBar in [barrow_bar, goal_bar]:
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.step = 0.001
		bar.add_theme_stylebox_override("background", _bar_look(Color(1, 1, 1, 0.15)))
		bar.add_theme_stylebox_override("fill", _bar_look(YELLOW))
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD
	guide.add_theme_color_override("font_color", YELLOW)
	for l: Label in [stats, power, remaining, guide]:
		l.add_theme_font_size_override("font_size", 18)
	goal.add_theme_font_size_override("font_size", 22)
	dot.add_theme_stylebox_override("panel", _look(Color(1, 1, 1, 0.9), 4, 0))
	dot.size = Vector2.ONE * 6
	add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	for l: Label in [weather, message]:
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", NAVY)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
	weather.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	weather.offset_top = 165
	weather.modulate = Color(1.0, 0.8, 0.45)
	message.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	message.offset_top = -270
	message.autowrap_mode = TextServer.AUTOWRAP_WORD # en algunos idiomas los avisos son más largos
	var row := CenterContainer.new() # la ayuda, en una placa del tamaño del texto
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -165
	row.offset_bottom = -115
	prompt.add_theme_font_size_override("font_size", 20)
	prompt.add_theme_stylebox_override("normal", _look(Color(NAVY, 0.72), 8, 8))
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(prompt)


## Placa oscura en una esquina, que crece con lo que lleva dentro.
func _panel(corner: Control.LayoutPreset, margin: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _look(Color(NAVY, 0.72), 12, 14))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	panel.set_anchors_and_offsets_preset(corner)
	if margin.x < 0.0:
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.position += margin
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)
	return column


static func _look(color: Color, corner: int, margin: int) -> StyleBoxFlat:
	var look := StyleBoxFlat.new()
	look.bg_color = color
	look.set_corner_radius_all(corner)
	look.content_margin_left = margin * 1.3
	look.content_margin_right = margin * 1.3
	look.content_margin_top = margin * 0.7
	look.content_margin_bottom = margin * 0.7
	return look


static func _bar_look(color: Color) -> StyleBoxFlat:
	return _look(color, 5, 0)


## Muestra junto a la mira los kilos de cada palada y el dinero de cada venta.
func _show_gains(delta: float) -> void:
	var kg := state.load_kg + state.pack_kg + state.hopper_kg
	if had_kg >= 0.0:
		gained += maxf(0.0, kg - had_kg)
		if state.trips > had_trips and state.money > had_money:
			_pop("+ $ " + money(state.money - had_money), Color(0.65, 1.0, 0.5), 34)
	had_kg = kg
	had_trips = state.trips
	had_money = state.money
	gain_wait -= delta
	if gained > 0.0 and gain_wait <= 0.0:
		_pop("+%s" % weight(gained), Color(1.0, 0.9, 0.6), 24)
		gained = 0.0
		gain_wait = POPUP_SECONDS


func _pop(text: String, color: Color, size: int) -> void:
	var label := Ui.label(self, text, size)
	label.modulate = color
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	label.position += Vector2(randf_range(50, 80), -40)
	var rise := label.create_tween()
	rise.tween_property(label, "position:y", label.position.y - 60.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	rise.parallel().tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.5)
	rise.tween_callback(label.queue_free)


func _process(delta: float) -> void:
	_show_gains(delta)
	var load_kg := state.hopper_kg if player.driving else state.load_kg
	var room := state.hopper_size() if player.driving else state.stat("barrow")
	cash.text = "$ " + money(state.money)
	stats.text = tr("%s: %s de %s") % [tr("Tolva") if player.driving else tr("Carretilla"), weight(load_kg), weight(room)]
	if state.has("vacuum") and not player.driving:
		stats.text += tr("    Bolsa: %s de %s") % [weight(state.pack_kg), weight(state.pack_size())]
	barrow_bar.value = load_kg / room
	power.text = ""
	if state.battery_size() > 0.0:
		power.text = tr("Batería: %d %%    Sol: %d %%    Viento: %d %%\nGenera: %d W    Gasta: %d W%s") % [
			100.0 * state.battery / state.battery_size(), 100.0 * state.sunlight(), 100.0 * state.wind(),
			roundi(state.power()), roundi(state.using()), tr("    (en pausa: estás quieto)") if state.active <= 0.0 and state.stage == 1 else ""]
	if state.grid_debt > 0.0:
		power.text += tr("\n¡Te cortaron la luz! Debes $ %s") % money(state.grid_debt)
	elif state.has("grid"):
		power.text += tr("\nRed eléctrica: hoy llevas $ %s") % money(state.grid_bill())
	if state.levels.detector > 0:
		var bars := ceili(state.metal_near(player.position) * 8.0)
		power.text += tr("\n[T]: detector  ") + ("■".repeat(bars) + "□".repeat(8 - bars) if player.detecting else tr("apagado"))
	if state.double_sales > 0:
		power.text += tr("\nArena al doble: quedan %d ventas") % state.double_sales
	if state.belt_kg > 0.0:
		var trouble := state.belt_trouble()
		power.text += tr("\nCinta: quedan %s%s") % [weight(state.belt_kg), tr("    ¡Parada! ") + trouble if trouble else ""]
	if state.placed.any(func(thing: Dictionary) -> bool: return thing.kind in GameState.PUMPS) or state.hold_motors.any(func(motor: String) -> bool: return motor != ""):
		var clogged := state.placed.filter(func(thing: Dictionary) -> bool: return thing.kind in GameState.PUMPS and thing.broken).size()
		var dry := state.placed.filter(func(thing: Dictionary) -> bool: return thing.kind in GameState.PUMPS and thing.dry and not thing.broken).size()
		power.text += tr("\nBombeas %s por segundo%s%s") % [weight(state.pumping()), tr("    Atascadas: %d") % clogged if clogged else "", tr("    Sin arena: %d") % dry if dry else ""]
	if state.has("dredge") and not state.sailed:
		var stopped := state.dredge_trouble()
		power.text += "\n" + (stopped if stopped else tr("La draga saca %s por segundo") % weight(state.stat("dredge")))
	power.text = player.settings.with_keys(power.text.strip_edges())
	power.visible = power.text != ""
	goal.text = tr("ETAPA %d: %s\n%s de %s") % [
		state.stage, tr(GameState.STAGES[state.stage - 1].name).to_upper(),
		weight(state.removed), weight(state.goal())]
	remaining.text = tr("Para llegar al mar faltan %s") % weight(maxf(0.0, GameState.TOTAL_KG - state.removed))
	remaining.visible = not state.sailed
	if state.sailed:
		goal.text = tr("EL BARCO FLOTA\n%s quitados") % weight(state.removed)
	goal_bar.value = state.removed / state.goal()
	guide.text = player.settings.with_keys(_guide_text()) if player.settings.guide else ""
	guide.visible = guide.text != ""
	weather.text = WEATHER[state.weather.kind]
	prompt.text = player.settings.with_keys(_prompt_text())
	prompt.visible = prompt.text != ""
	prompt.modulate = Color(1.0, 0.6, 0.25) if player.blocked else Color.WHITE


func _guide_text() -> String:
	match state.guide_step():
		"dig":
			return tr("Cava en la duna: mantén clic, cerca de la carretilla.")
		"fill":
			return tr("Llena la carretilla: lleva %s de %s.") % [weight(state.load_kg), weight(state.stat("barrow"))]
		"sell":
			return tr("Llévala al kiosko, en el campamento, y vende la arena con [E].") if player.pushing else tr("Carretilla llena: acércate y empújala con [E].")
		"save":
			return tr("Sigue cavando y vendiendo: tu primera mejora cuesta $ %s.") % money(state.cheapest())
		"buy":
			return tr("Ya puedes mejorar: suelta la carretilla con [E] y abre el kiosko.") if player.pushing else tr("Ya puedes mejorar: abre el kiosko con [E] y compra algo.")
	return ""


func _prompt_text() -> String:
	var target := player.target()
	if player.pushing and not (target and target.works_pushing):
		return tr("[E]: soltar la carretilla")
	if player.driving and not target:
		return tr("[E]: bajar de la excavadora")
	if player.can_aim_placement():
		return _place_text()
	if target:
		return target.prompt.call()
	if state.held_item:
		return tr("Llévalo al reciclaje, junto al kiosko")
	return ""


func _place_text() -> String:
	var thing := inside(tr(GameState.BUILDABLES[player.selected].name))
	if player.placement():
		return tr("Clic: poner %s%s    %d: volver a la pala") % [thing, tr("    [R]: girar") if player.selected in GameState.TURNS else "", player.carried().find(player.selected) + 1]
	if player.selected == "belt":
		return tr("Apunta al suelo cerca de la punta de la cinta") if state.belt() else tr("La cinta sale de la izquierda del kiosko: apunta cerca de ahí")
	if player.selected in GameState.PUMPS:
		return tr("La bomba va sobre un pozo: hazlo con la barrena") if state.has("auger") else tr("La bomba va sobre un pozo: compra la barrena para hacerlo")
	if player.selected == "charge":
		return tr("La carga va en un hoyo: hazlo con la barrena") if state.has("auger") else tr("La carga va en un hoyo: compra la barrena para hacerlo")
	if player.selected in GameState.SHIP_MOTORS:
		return tr("Llévalo a la toma de una bodega, en la cubierta, y pulsa [E]")
	return tr("Aquí no cabe: el puntal va dentro de un túnel") if player.selected == "prop" else tr("Aquí no cabe: %s") % thing


func say(text: String, seconds: float) -> void:
	message.text = player.settings.with_keys(text)
	message.modulate.a = 1.0
	if message.has_meta("tween"):
		message.get_meta("tween").kill()
	var fade := create_tween()
	fade.tween_interval(seconds)
	fade.tween_property(message, "modulate:a", 0.0, 0.5)
	message.set_meta("tween", fade)


## Un decimal solo si hace falta: 5, 6,8.
## Un nombre dentro de una frase: en minúscula, sin tocar las siglas. En alemán siempre van en mayúscula.
static func inside(name_: String) -> String:
	return name_ if TranslationServer.get_locale().begins_with("de") else name_[0].to_lower() + name_.substr(1)


## Los signos de miles y de decimales de cada idioma.
static func _marks() -> Array:
	return {en = [",", "."], fr = ["\u00a0", ","]}.get(TranslationServer.get_locale().left(2), [".", ","])


static func decimal(n: float, places := 1) -> String:
	return String.num(n, places).trim_suffix(".0").replace(".", _marks()[1])


static func money(n: float) -> String:
	var parts := ("%.2f" % n).split(".")
	return _thousands(parts[0]) + _marks()[1] + parts[1]


## 1.000.000.000 kg
static func weight(kg: float) -> String:
	return decimal(kg) + " kg" if kg < 100.0 else _thousands(str(int(kg))) + " kg"


static func _thousands(digits: String) -> String:
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, _marks()[0])
	return digits
