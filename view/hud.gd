extends CanvasLayer
## Interfaz: datos de la partida, medidor de tensión, ayuda y mensajes.

const GameState = preload("res://model/game_state.gd")
const Player = preload("res://view/player.gd")

var state: GameState
var player: Player
var stats := Label.new()
var formula := Label.new()
var prompt := Label.new()
var message := Label.new()
var tide_bar := ProgressBar.new()
var gauge := ColorRect.new()
var gauge_red := ColorRect.new()
var gauge_fill := ColorRect.new()


func _init(game_state: GameState, the_player: Player) -> void:
	state = game_state
	player = the_player


func _ready() -> void:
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
	add_child(tide_bar)
	for bar: Array in [[gauge, Color(0.1, 0.1, 0.12, 0.8)], [gauge_red, Color(0.85, 0.2, 0.15)], [gauge_fill, Color(1, 0.85, 0.3)]]:
		bar[0].color = bar[1]
		add_child(bar[0])
	gauge.size = Vector2(400, 28)
	gauge.position = Vector2(440, 470)
	for l: Label in [stats, formula, prompt, message, dot]:
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0.08, 0.07, 0.1))
		add_child(l)
	formula.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	formula.offset_left = -330
	formula.offset_top = 18
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	for l: Label in [prompt, message]:
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.offset_top = -90
	message.offset_top = -220


func _process(_delta: float) -> void:
	var rising := fmod(state.time, GameState.TIDE_PERIOD) < GameState.TIDE_PERIOD / 2
	stats.text = "$ %s\nPiezas: %d\n%s de 10 m\nMarea ×%s %s" % [
		money(state.money), state.parts, length(state.distance), decimal(state.tide(), 1), "subiendo" if rising else "bajando"]
	tide_bar.value = state.tide()
	formula.text = "PRÓXIMO TIRÓN\nFuerza: %s\nArena quitada: %d %%\nEquilibrio: %d %%\nMarea: ×%s\n= hasta %s" % [
		decimal(state.force(), 1), state.cleared() * 100, state.balance() * 100, decimal(state.tide(), 1), length(state.expected_cm(state.safe_tension()))]
	for bar in [gauge, gauge_red, gauge_fill]:
		bar.visible = player.tension >= 0.0
	gauge_red.position = gauge.position + Vector2(400 * state.safe_tension(), 0)
	gauge_red.size = Vector2(400 * (1.0 - state.safe_tension()), 28)
	gauge_fill.position = gauge.position + Vector2(0, 6)
	gauge_fill.size = Vector2(400 * maxf(0.0, player.tension), 16)
	prompt.text = _prompt_text()


func _prompt_text() -> String:
	if player.tension >= 0.0:
		return "Suelta E para tirar"
	var target := player.target()
	if target:
		return target.prompt.call()
	if player.held_cable >= 0:
		return "Lleva el cable a la argolla amarilla de la proa, lado %s" % GameState.SIDE_NAMES[player.held_cable]
	return "Llévalo a VENDER o a DESMONTAR" if state.held_item else ""


func say(text: String, seconds: float) -> void:
	message.text = text
	message.modulate.a = 1.0
	if message.has_meta("tween"):
		message.get_meta("tween").kill()
	var fade := create_tween()
	fade.tween_interval(seconds)
	fade.tween_property(message, "modulate:a", 0.0, 0.5)
	message.set_meta("tween", fade)


static func decimal(n: float, digits: int) -> String:
	return String.num(n, digits).replace(".", ",")


static func money(n: float) -> String:
	return ("%.2f" % n).replace(".", ",")


static func length(cm: float) -> String:
	return ("%.1f cm" % cm if cm < 100.0 else "%.2f m" % (cm / 100.0)).replace(".", ",")
