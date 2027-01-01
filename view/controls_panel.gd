extends CanvasLayer
## Pantalla para cambiar las teclas y el ratón. Se abre desde los ajustes, encima del menú que sea.

const Settings = preload("res://model/settings.gd")
const Ui = preload("res://support/ui.gd")
const NAMES := {forward = "Adelante", back = "Atrás", left = "Izquierda", right = "Derecha", jump = "Saltar", crouch = "Agacharse", use = "Usar", turn = "Girar lo que colocas", detect = "Detector de metales"}

var settings: Settings
var buttons := {} # acción -> su botón
var waiting := "" # acción que espera una tecla
var invert := CheckButton.new()
var back: Button


func _init(the_settings: Settings) -> void:
	settings = the_settings
	layer = 5
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.07, 0.08, 0.14, 0.97)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 480
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	Ui.label(box, "Controles", 30).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	box.add_child(grid)
	for action: String in NAMES:
		Ui.label(grid, NAMES[action]).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons[action] = Ui.button(grid, "", _wait_for.bind(action))
		buttons[action].custom_minimum_size.x = 210
		buttons[action].auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED # el nombre de una tecla no es un texto
	invert.text = "Invertir el ratón en vertical"
	invert.add_theme_font_size_override("font_size", 22)
	invert.toggled.connect(func(on: bool) -> void: settings.invert = on)
	box.add_child(invert)
	Ui.button(box, "Volver a las teclas originales", func() -> void:
		settings.keys = Settings.KEYS.duplicate()
		_refresh())
	back = Ui.button(box, "Volver", close)


func open() -> void:
	invert.set_pressed_no_signal(settings.invert)
	_refresh()
	visible = true
	back.grab_focus()


func close() -> void:
	settings.save_file()
	waiting = ""
	visible = false


func _refresh() -> void:
	waiting = ""
	for action: String in buttons:
		buttons[action].text = settings.key_name(action)


func _wait_for(action: String) -> void:
	_refresh()
	waiting = action
	buttons[action].text = tr("Pulsa una tecla")


## Antes que los botones y que la pausa: la tecla que se elige no debe hacer nada más.
func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if waiting:
			_refresh()
		else:
			close()
	elif waiting:
		get_viewport().set_input_as_handled()
		if settings.set_key(waiting, event.physical_keycode): # si no, sigue esperando otra
			_refresh()
