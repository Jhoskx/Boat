extends CanvasLayer
## Tienda del kiosko y, con la misma ventana, el contenedor de reciclaje. La tienda: categorías a la izquierda y lo que se puede comprar a la derecha. El juego espera mientras está abierta.

const GameState = preload("res://model/game_state.gd")
const Player = preload("res://view/player.gd")
const Effects = preload("res://view/effects.gd")
const Hud = preload("res://view/hud.gd")
const Pictures = preload("res://view/pictures.gd")
const Ui = preload("res://support/ui.gd")
const NAVY := Color(0.1, 0.12, 0.18, 0.97)
const ROW := Color(0.17, 0.2, 0.28)
const ORANGE := Color(0.95, 0.62, 0.22)
const DIM := Color(0.72, 0.75, 0.82)
const ICON := 80
const ENERGY := "Energía y luz"
const GREEN := Color(0.55, 0.9, 0.5)
const MACHINES := "Máquinas" # se ven desde el principio y se venden desde su etapa
const SELL := "Vender" # no es una categoría de la tienda: se abre desde el contenedor de reciclaje
const NEXT := "Siguiente etapa" # solo se ve al acabar la etapa
const CATEGORIES := {
	"Cavar": ["shovel", "wide_shovel", "motor", "vacuum", "turbo_vacuum", "cannon"],
	"Llevar": ["barrow"],
	ENERGY: ["panel", "turbine", "grid", "lamp", "reflector"],
	"Arena y túneles": ["prop", "vibrator", "quaker"],
	MACHINES: GameState.MACHINES,
	"Bombas": GameState.PUMP_GOODS,
	"Canal": GameState.CANAL_GOODS,
	"Buscar": ["detector"],
	NEXT: [],
}
const ABOUT_STAGE := {
	2: "Bajo el puente hay 44 m de cubierta. El terreno crece\ny abajo la arena está más apretada: cada palada abulta menos.\nConservas el dinero, las mejoras y todo lo que has puesto.",
	3: "Falta el casco: 13 m más de hondo, con 4 bodegas llenas de arena.\nAbajo la arena pesa como la de verdad: a mano es imposible.\nTendrás bombas, los conductos del barco y herramientas nuevas.",
	4: "El canal hasta el mar: 170 m de largo, 48 de ancho y 24 de hondo.\nTendrás explosivos, un cañón de agua y una draga.\nCuando esté abierto, volarás la última pared y entrará el mar.",
}
const ABOUT := {
	shovel = "Más arena en cada palada.",
	vacuum = "Llega a 9 m. Con la arena mojada se atasca.\nTrae bolsa; cada mejora aspira más rápido y la agranda.",
	wide_shovel = "Hoja más grande: sustituye a la pala.",
	barrow = "Menos viajes al kiosko.",
	motor = "Cavas más rápido mientras haya batería.",
	prop = "Sostiene el techo de un túnel.",
	panel = "A pleno sol. De noche, nada.",
	lamp = "Se enciende sola de noche y en los túneles.",
	reflector = "Ilumina una zona grande, hacia donde apunte la flecha.\nSe gira con [R] y se enciende solo de noche.",
	vibrator = "Sacude 5 s: tira las cuestas, y también los túneles.",
	detector = "Pita cerca de lo enterrado. Cada nivel revela 4 contenedores.",
	excavator = "Se conduce: [E] para subir, clic para cavar.\nEmpieza floja: con sus 5 mejoras cava casi 15 veces más.",
	hopper = "Más arena en la excavadora antes de ir a vender.",
	belt = "Lleva la arena al kiosko sin viajes. Cada tramo la alarga\nhasta 6 m, y puedes descargar en cualquier punto.",
	belt_motor = "La cinta lleva más arena por segundo y su tolva es más grande.",
	tracks = "La excavadora va más rápido.",
	turbo_vacuum = "Sustituye a la aspiradora: 40 veces más rápida.\nTrae una bolsa enorme. También se atasca con arena mojada.",
	cannon = "Lanza la arena al desierto desde 30 m.\nRápido, pero esa arena no se vende.",
	quaker = "Golpea el suelo y las cuestas de alrededor se vienen abajo,\nhacia tus bombas o tu excavadora. Cuidado con los túneles.",
	auger = "Taladro en espiral: perfora los pozos donde van las bombas.\nCada mejora perfora más rápido.",
	pump = "Chupa sola la arena de 10 m alrededor y la vende por un tubo.\nVa sobre un pozo hecho con la barrena. A veces se atasca.",
	turbo_pump = "Como la normal, pero saca el triple.",
	pump_power = "Todas tus bombas de arena sacan más por segundo.",
	ship_motor = "Hace falta uno por bodega: instálalo en su toma y baja\nla palanca. La arena sale por la chimenea. 1.000 kg/s.",
	ship_turbo = "Como el normal, pero con el triple de presión: 3.000 kg/s.\nSi ya había uno normal, te lo devuelve.",
	drone = "Desatasca las bombas y aparta la arena de la cinta.\nCada mejora trabaja más rápido.",
	grid = "Pone la energía que te falte, de día y de noche. Primero se usa\nla tuya: con más paneles y molinos pagas menos.\nCada amanecer cobran $ 1.000 fijos más lo gastado; si no pagas, te cortan la luz.",
	hose = "Deshace la arena a 45 m con un chorro a presión.\nEsa arena se la lleva el agua: cuenta, pero no se vende.",
	charge = "Haz un hoyo con la barrena, ponla, enciéndela con [E] y aléjate 16 m.\nSi hay otra cerca, explota detrás. Esa arena no se vende.",
	blast_power = "Cada carga se lleva más arena.",
	dredge = "Barco que saca y vende la arena que esté a la altura del agua.\nSolo avanza por donde tú la hayas bajado.",
	pipeline = "Tus bombas mandan la arena también al mar y sacan mucha más.\nTe siguen pagando lo mismo: lo que va al mar no se vende.",
	turbine = "A todo viento, también de noche.",
}

signal stage_requested

var close_button: Button
var state: GameState
var player: Player
var effects: Effects
var category: String = CATEGORIES.keys()[0]
var purse: Label
var heading_label: Label
var side := VBoxContainer.new() # categorías
var pictures := {} # lo que se compra o se vende -> Texture2D
var tabs := {} # categoría -> Button
var scroll := ScrollContainer.new()
var list := VBoxContainer.new()
var buttons := {} # lo que se compra, "sell" o "dismantle" -> Button


func _init(game_state: GameState, the_player: Player, the_effects: Effects) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	layer = 2 # por encima de la interfaz
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.1, 0.55)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(NAVY, 14, 24))
	center.add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 18)
	panel.add_child(page)

	var top := HBoxContainer.new()
	page.add_child(top)
	heading_label = Ui.label(top, "", 30)
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	purse = Ui.label(top, "", 24)
	purse.modulate = ORANGE

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 20)
	page.add_child(columns)
	side.custom_minimum_size.x = 210
	side.add_theme_constant_override("separation", 8)
	columns.add_child(side)
	for name_: String in CATEGORIES:
		var tab := Ui.button(side, name_, show_category.bind(name_))
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tabs[name_] = tab
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.custom_minimum_size = Vector2(740, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	columns.add_child(scroll)
	scroll.add_child(list)
	close_button = Ui.button(page, "", close)
	_paint(close_button, ROW)


func _picture(id: String) -> Texture2D:
	if not pictures.has(id):
		pictures[id] = Pictures.take(self, id, ICON * 2)
	return pictures[id]


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [player.settings.keys.use, KEY_ESCAPE]:
		get_viewport().set_input_as_handled()
		close()


## recycling: para vender en el contenedor en vez de comprar.
func open(recycling := false) -> void:
	player.digging = false
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show_category(SELL if recycling else NEXT if state.can_advance() else category if category not in [SELL, NEXT] else CATEGORIES.keys()[0])


func close() -> void:
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func show_category(name_: String) -> void:
	category = name_
	purse.text = "$ " + Hud.money(state.money)
	close_button.text = player.settings.with_keys("Cerrar ([E] o Esc)")
	side.visible = category != SELL
	heading_label.text = "KIOSKO" if category != SELL else tr("RECICLAJE (al %d %%)     ") % roundi(state.resale_share() * 100)
	tabs[NEXT].visible = state.can_advance()
	for key: String in tabs:
		_paint(tabs[key], ORANGE if key == category else ROW)
	for old in list.get_children():
		list.remove_child(old)
		old.queue_free()
	buttons.clear()
	if category == ENERGY:
		Ui.label(list, tr("Ahora generas %d W de %d W posibles y gastas %d W.") % [roundi(state.power()), roundi(state.power_size()), roundi(state.using())], 18)
	for id: String in CATEGORIES.get(category, []): # SELL no está
		if id in GameState.UPGRADES:
			_upgrade_row(id)
		else:
			_buildable_row(id)
	if category == SELL:
		_sell_rows()
	_fit_list.call_deferred()
	if category == NEXT and state.can_advance():
		var next := state.stage + 1
		_row("stage", tr("Etapa %d: %s") % [next, Hud.inside(tr(GameState.STAGES[next - 1].name))], ABOUT_STAGE[next], tr("Empezar"), true, stage_requested.emit)


func _upgrade_row(id: String) -> void:
	if state.outdated(id):
		return
	var data: Dictionary = GameState.UPGRADES[id]
	var level: int = state.levels[id]
	var first := 1 if id in GameState.FROM_NOTHING else 0 # nivel sin ninguna mejora
	var title: String = tr(data.name) + (tr("   mejora %d de %d") % [level - first, data.max - first] if level >= first and data.max > first else "")
	if level >= data.max and data.max == first: # se compra una vez
		_row(id, title, tr("%s\nPagas %s.") % [tr(ABOUT[id]), _amount(state.stat(id), data.unit)], tr("Ya la tienes"), false, Callable())
		return
	if level >= data.max:
		_row(id, title, tr("%s\nTienes %s%s.") % [tr(ABOUT[id]), _amount(state.stat(id), data.unit), tr(" y una bolsa de ") + Hud.weight(state.pack_size()) if data.has("bag") else ""], tr("Al máximo"), false, Callable())
		return
	var now := state.stat(data.get("replaces", id)) if level == 0 else state.effect(id, level)
	var next := state.effect(id, level + 1)
	var detail := "%s  →  %s  (+%d %%)" % [_amount(now, data.unit), _amount(next, data.unit), roundi((next / now - 1.0) * 100)] if now > 0.0 else _amount(next, data.unit)
	if data.has("bag"):
		detail += tr("\nBolsa: ") + (Hud.weight(state.pack_size()) + "  →  " if state.has("vacuum") else "") + Hud.weight(state.bag_size(id, level + 1))
	var price := "$ %s" % Hud.money(state.cost(id)) + (tr(" + %d piezas") % state.parts_cost(id) if state.parts_cost(id) else "")
	if state.locked(id):
		price = _wait(id)
	_row(id, title, "%s\n%s" % [tr(ABOUT[id]), detail], price, state.can_buy(id), state.buy.bind(id))


## Por qué no se vende todavía.
func _wait(id: String) -> String:
	var needed: int = GameState.FROM_STAGE.get(id, 1)
	return tr("En la etapa %d") % needed if state.stage < needed else {excavator = tr("Falta excavadora"), belt = tr("Falta la cinta"), pump = tr("Falta una bomba")}[state.missing(id)]


## Vatios que gasta mientras se usa.
func _uses(id: String) -> float:
	return state.tool_use(id) if id in GameState.UPGRADES else GameState.BUILDABLES[id].get("uses", 0.0) if id in GameState.BUILDABLES else 0.0


func _amount(n: float, unit: String) -> String:
	return Hud.weight(n) if unit == "kg" else "%s %s" % [Hud.decimal(n, 2), tr(unit)]


func _buildable_row(id: String) -> void:
	var placed := state.owned(id) - int(state.stock[id])
	var growth: float = GameState.BUILDABLES[id].growth
	var note := tr("El precio sube con cada uno: después, $ %s.") % Hud.money(state.buildable_cost(id) * growth) if growth > 1.0 else tr("Aparece en tu inventario.")
	var rate := tr("  Ahora, %s por segundo.") % Hud.weight(state.pump_rate(id)) if id in GameState.PUMPS else ""
	_row(id, GameState.BUILDABLES[id].name, tr("%s\nLlevas %d y has puesto %d. %s") % [tr(ABOUT[id]) + rate, state.stock[id], placed, note],
		_wait(id) if state.locked(id) else tr("Ya tienes 4") if state.sold_out(id) else "$ %s" % Hud.money(state.buildable_cost(id)), not state.locked(id) and not state.sold_out(id) and state.money >= state.buildable_cost(id), state.buy_buildable.bind(id))


## Todo lo que se puede vender: el objeto de la mano, las herramientas compradas y lo que se lleva sin colocar.
func _sell_rows() -> void:
	if state.held_item:
		var item: Dictionary = GameState.ITEMS[state.held_item]
		_row("sell", item.name, tr("Lo encontraste tú: te pagan su valor completo."), tr("Vender por $ %s") % Hud.money(item.value), true, state.sell_item, state.held_item)
		if item.parts > 0 and not (state.crane and state.engine):
			_row("dismantle", tr("Desmontar"), tr("Las piezas reparan la grúa de la cubierta (%d) y el motor del barco (%d).\nTienes %d.") % [GameState.CRANE_PARTS, GameState.ENGINE_PARTS, state.parts],
				(tr("+ %d piezas") if item.parts > 1 else tr("+ %d pieza")) % item.parts, true, state.dismantle, "scrap")
	for id: String in GameState.UPGRADES:
		if state.levels[id] > 0:
			var about := tr("Ya no la usas: tienes una mejor.") if state.outdated(id) else tr("La estás usando.")
			if id not in GameState.FROM_NOTHING:
				about += tr(" Vendes sus mejoras y te la quedas.")
			_row("sell:" + id, GameState.UPGRADES[id].name, about,
				tr("Vender por $ %s") % Hud.money(state.resale(id)), true, state.sell_tool.bind(id), id)
	for kind: String in state.stock:
		if state.stock[kind] > 0:
			_row("sell:" + kind, "%s   ×%d" % [tr(GameState.BUILDABLES[kind].name), state.stock[kind]], tr("Los que llevas encima. Los colocados, recógelos antes con [E]."),
				tr("Vender por $ %s") % Hud.money(state.buildable_resale(kind)), true, state.sell_buildable.bind(kind), kind)
	if list.get_child_count() == 0:
		Ui.label(list, tr("No tienes nada que vender. Aquí te compran tus herramientas,\ny los objetos de los contenedores enterrados por su valor completo."), 20).modulate = DIM


## picture: de qué es la imagen, si no es de id.
func _row(id: String, title: String, about: String, action: String, enabled: bool, run: Callable, picture := "") -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(ROW, 8, 8))
	list.add_child(panel)
	var line := HBoxContainer.new()
	panel.add_child(line)
	line.add_theme_constant_override("separation", 14)
	var image := TextureRect.new()
	image.custom_minimum_size = Vector2.ONE * ICON
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.texture = _picture(picture if picture else id)
	line.add_child(image)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(texts)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 16)
	texts.add_child(heading)
	Ui.label(heading, title, 22)
	var makes: float = GameState.BUILDABLES[id].watts if id in GameState.BUILDABLES else 0.0
	var uses := _uses(id)
	if makes > 0.0 or uses > 0.0:
		var energy := Ui.label(heading, tr("Produce hasta %d W") % makes if makes > 0.0 else tr("Gasta %d W") % roundi(uses), 18)
		energy.modulate = GREEN if makes > 0.0 else ORANGE
	Ui.label(texts, player.settings.with_keys(about), 16).modulate = DIM
	var button := Ui.button(line, action, func() -> void:
		run.call()
		effects.play("clang" if id == "dismantle" else "coin")
		show_category(category))
	button.custom_minimum_size.x = 190
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = not enabled
	_paint(button, ORANGE)
	buttons[id] = button


## La lista crece con lo que contiene y, si no cabe en la pantalla, se desplaza.
func _fit_list() -> void:
	scroll.custom_minimum_size.x = list.get_combined_minimum_size().x + 14
	scroll.custom_minimum_size.y = clampf(list.get_combined_minimum_size().y, 400, 560)


static func _paint(button: Button, color: Color) -> void:
	var dark := color == ORANGE
	button.add_theme_stylebox_override("normal", _box(color, 8, 10))
	button.add_theme_stylebox_override("hover", _box(color.lightened(0.15), 8, 10))
	button.add_theme_stylebox_override("pressed", _box(color.darkened(0.15), 8, 10))
	button.add_theme_stylebox_override("disabled", _box(Color(0.24, 0.26, 0.32), 8, 10))
	for kind in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(kind, Color(0.12, 0.09, 0.05) if dark else Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(0.6, 0.62, 0.68))


static func _box(color: Color, radius: int, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(margin)
	return box
