extends CanvasLayer
## Menú de pausa: se abre y se cierra con Esc.

signal title_requested
signal rescue_requested
signal quit_requested

const Settings = preload("res://model/settings.gd")
const Player = preload("res://view/player.gd")
const SettingsPanel = preload("res://view/settings_panel.gd")
const Ui = preload("res://support/ui.gd")

var settings: Settings
var player: Player
var panel: SettingsPanel
var resume: Button


func _init(the_settings: Settings, the_player: Player) -> void:
	settings = the_settings
	player = the_player
	panel = SettingsPanel.new(settings)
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

	Ui.label(box, "PAUSA").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resume = Ui.button(box, "Continuar", close)
	box.add_child(panel)
	Ui.button(box, "Volver con todo al campamento (20 % de tu dinero)", func() -> void:
		close()
		rescue_requested.emit())
	Ui.button(box, "Pantalla principal", title_requested.emit)
	Ui.button(box, "Guardar y salir", quit_requested.emit)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if visible:
			close()
		else:
			open()


func open() -> void:
	player.digging = false # el clic puede soltarse durante la pausa
	panel.refresh()
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume.grab_focus()


func close() -> void:
	settings.save_file()
	visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
