extends VBoxContainer
## Controles de sensibilidad y volumen, para la pantalla principal y la pausa.

const Settings = preload("res://model/settings.gd")
const Ui = preload("res://support/ui.gd")

var settings: Settings
var sensitivity: HSlider
var volume: HSlider


func _init(the_settings: Settings) -> void:
	settings = the_settings
	add_theme_constant_override("separation", 14)
	sensitivity = _slider("Sensibilidad del ratón", 0.2, 3.0, func(v: float) -> void: settings.sensitivity = v)
	volume = _slider("Volumen", 0.0, 1.0, func(v: float) -> void:
		settings.volume = v
		AudioServer.set_bus_volume_linear(0, v))


## Muestra los valores actuales: pudieron cambiar desde el otro menú.
func refresh() -> void:
	sensitivity.value = settings.sensitivity
	volume.value = settings.volume


func _slider(text: String, low: float, high: float, changed: Callable) -> HSlider:
	Ui.label(self, text)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.set_value_no_signal(high)
	slider.value_changed.connect(changed)
	add_child(slider)
	return slider
