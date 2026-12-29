extends CanvasLayer
## Menú de pausa: se abre y se cierra con Esc.

signal new_game_requested
signal quit_requested

const Settings = preload("res://model/settings.gd")
const Player = preload("res://view/player.gd")

var settings: Settings
var player: Player
var resume := Button.new()
var confirm := ConfirmationDialog.new()


func _init(the_settings: Settings, the_player: Player) -> void:
	settings = the_settings
	player = the_player
	layer = 2 # por encima de la interfaz
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.05, 0.1, 0.65)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 360
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	var title := _label("PAUSA")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_button(box, resume, "Continuar", close)
	_slider(box, "Sensibilidad del ratón", 0.2, 3.0, settings.sensitivity, func(v: float) -> void: settings.sensitivity = v)
	_slider(box, "Volumen", 0.0, 1.0, settings.volume, func(v: float) -> void:
		settings.volume = v
		_apply_volume())
	_button(box, Button.new(), "Partida nueva", _ask_new_game)
	_button(box, Button.new(), "Guardar y salir", quit_requested.emit)

	confirm.title = "Partida nueva"
	confirm.dialog_text = "Se borrará la partida guardada. ¿Empezar de nuevo?"
	confirm.ok_button_text = "Borrar y empezar"
	confirm.cancel_button_text = "Cancelar"
	confirm.confirmed.connect(new_game_requested.emit)
	add_child(confirm)
	_apply_volume()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if visible:
			close()
		else:
			open()


func open() -> void:
	player.tension = -1.0 # soltar E durante la pausa no debe dar un tirón
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume.grab_focus()


func close() -> void:
	settings.save_file()
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _ask_new_game() -> void:
	confirm.popup_centered()
	confirm.get_cancel_button().grab_focus() # que un Enter de más no borre la partida


func _apply_volume() -> void:
	AudioServer.set_bus_volume_linear(0, settings.volume)


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 22)
	return label


func _button(parent: Node, button: Button, text: String, action: Callable) -> void:
	button.text = text
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(action)
	parent.add_child(button)


func _slider(parent: Node, text: String, low: float, high: float, value: float, changed: Callable) -> void:
	parent.add_child(_label(text))
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = value
	slider.value_changed.connect(changed)
	parent.add_child(slider)
