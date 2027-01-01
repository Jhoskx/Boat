extends VBoxContainer
## Controles de idioma, sensibilidad, sonido y pantalla, para la pantalla principal y la pausa.

const Settings = preload("res://model/settings.gd")
const Music = preload("res://view/music.gd")
const Ui = preload("res://support/ui.gd")
const ControlsPanel = preload("res://view/controls_panel.gd")

## scale: parte de los puntos de la pantalla que se dibujan en 3D; lo escrito se ve siempre nítido.
const QUALITY: Array[Dictionary] = [
	{name = "Calidad gráfica: baja", scale = 0.7, smooth = Viewport.MSAA_DISABLED, shadows = 2048},
	{name = "Calidad gráfica: media", scale = 1.0, smooth = Viewport.MSAA_2X, shadows = 4096},
	{name = "Calidad gráfica: alta", scale = 1.0, smooth = Viewport.MSAA_4X, shadows = 8192},
]

var settings: Settings
var sensitivity: HSlider
var volume: HSlider
var music: HSlider
var controls: ControlsPanel
var fullscreen := CheckButton.new()
var guide := CheckButton.new()
var quality := OptionButton.new()
var language := OptionButton.new()


func _init(the_settings: Settings) -> void:
	settings = the_settings
	controls = ControlsPanel.new(settings)
	add_theme_constant_override("separation", 12)
	language.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED # cada idioma, con su propio nombre
	for code: String in Settings.LANGUAGES:
		language.add_item(Settings.LANGUAGES[code])
	language.item_selected.connect(func(i: int) -> void:
		settings.language = Settings.LANGUAGES.keys()[i]
		_apply_language())
	_row("Idioma", language)
	sensitivity = _slider("Sensibilidad del ratón", 0.2, 3.0, func(v: float) -> void: settings.sensitivity = v)
	volume = _slider("Volumen", 0.0, 1.0, func(v: float) -> void:
		settings.volume = v
		AudioServer.set_bus_volume_linear(0, v))
	music = _slider("Música", 0.0, 1.0, func(v: float) -> void:
		settings.music = v
		AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(Music.BUS), v))
	fullscreen.text = "Pantalla completa"
	fullscreen.toggled.connect(func(on: bool) -> void:
		settings.fullscreen = on
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED))
	for level in QUALITY:
		quality.add_item(level.name)
	quality.item_selected.connect(func(i: int) -> void:
		settings.quality = i
		_apply_quality())
	add_child(fullscreen)
	add_child(quality)
	guide.text = "Mostrar la guía"
	guide.toggled.connect(func(on: bool) -> void: settings.guide = on)
	add_child(guide)
	Ui.button(self, "Controles", controls.open)
	add_child(controls)
	for control: Control in [fullscreen, guide, quality, language]:
		control.add_theme_font_size_override("font_size", 22)
	for list: OptionButton in [quality, language]:
		list.get_popup().add_theme_font_size_override("font_size", 22)


## Muestra los valores actuales: pudieron cambiar desde el otro menú.
func refresh() -> void:
	sensitivity.value = settings.sensitivity
	volume.value = settings.volume
	music.value = settings.music
	fullscreen.set_pressed_no_signal(settings.fullscreen)
	guide.set_pressed_no_signal(settings.guide)
	quality.select(settings.quality)
	_apply_quality()
	language.select(Settings.LANGUAGES.keys().find(settings.language))
	_apply_language()


func _apply_language() -> void:
	var code := settings.language
	if code != "es" and code not in TranslationServer.get_loaded_locales():
		TranslationServer.add_translation(load("res://translations/%s.po" % code))
	TranslationServer.set_locale(code)


func _apply_quality() -> void:
	var level := QUALITY[settings.quality]
	var screen := get_tree().root
	screen.scaling_3d_scale = level.scale
	screen.msaa_3d = level.smooth
	RenderingServer.directional_shadow_atlas_set_size(level.shadows, true)
	for light: DirectionalLight3D in get_tree().get_nodes_in_group("shadows"): # sin sombras, el sol se suma de otra forma y los colores se apagan
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if settings.quality == 0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS


func _slider(text: String, low: float, high: float, changed: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.set_value_no_signal(high)
	slider.value_changed.connect(changed)
	_row(text, slider)
	return slider


## El nombre y su control, en la misma línea: en una pantalla de 16:9 no cabe todo en vertical.
func _row(text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	Ui.label(row, text).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.custom_minimum_size.x = 190
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(control)
