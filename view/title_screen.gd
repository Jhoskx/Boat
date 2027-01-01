extends CanvasLayer
## Pantalla principal, con el barco de fondo y el juego detenido detrás.

signal continue_requested
signal new_game_requested
signal quit_requested

const Settings = preload("res://model/settings.gd")
const SettingsPanel = preload("res://view/settings_panel.gd")
const Ui = preload("res://support/ui.gd")

var panel: SettingsPanel
var camera := Camera3D.new()
var continue_button: Button
var new_button: Button
var notice: Label
var confirm := ConfirmationDialog.new()


func _init(settings: Settings) -> void:
	panel = SettingsPanel.new(settings)
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _ready() -> void:
	camera.far = 600.0
	add_child(camera)
	camera.look_at_from_position(Vector3(-3, 1.8, 15), Vector3(-4.5, 4.2, 0))

	var box := VBoxContainer.new()
	box.position = Vector2(80, 90)
	box.custom_minimum_size.x = 380
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	var heading := Ui.label(box, "EL BARCO\nATASCADO", 72)
	Ui.label(box, "Mil millones de kilos de arena. Una pala.")
	notice = Ui.label(box, "")
	continue_button = Ui.button(box, "", continue_requested.emit)
	new_button = Ui.button(box, "Partida nueva", _ask_new_game)
	Ui.button(box, "Ajustes", func() -> void:
		panel.visible = not panel.visible
		heading.visible = not panel.visible) # en una pantalla de 16:9 no cabe todo
	panel.visible = false
	box.add_child(panel)
	Ui.button(box, "Salir", quit_requested.emit)

	confirm.title = "Partida nueva"
	confirm.dialog_text = "Se borrará la partida guardada. ¿Empezar de nuevo?"
	confirm.ok_button_text = "Borrar y empezar"
	confirm.cancel_button_text = "Cancelar"
	confirm.confirmed.connect(new_game_requested.emit)
	add_child(confirm)


## progress: avance de la partida guardada; vacío si no hay ninguna.
func open(progress: String, warning := "") -> void:
	continue_button.visible = progress != ""
	show_progress(progress)
	notice.visible = warning != ""
	notice.text = warning
	panel.refresh()
	visible = true
	camera.make_current()
	(continue_button if continue_button.visible else new_button).grab_focus()


func show_progress(progress: String) -> void:
	continue_button.text = tr("Continuar  (%s)") % progress


func _ask_new_game() -> void:
	if not continue_button.visible:
		new_game_requested.emit()
		return
	confirm.popup_centered()
	confirm.get_cancel_button().grab_focus() # que un Enter de más no borre la partida
