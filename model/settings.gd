extends RefCounted
## Ajustes del jugador. Van aparte de la partida: empezar de nuevo no los borra.

## Los textos del código están en español; los demás idiomas, en translations/.
const LANGUAGES := {es = "Español", en = "English", pt = "Português", fr = "Français", de = "Deutsch", it = "Italiano"}

static var path := "user://ajustes.cfg"
static var system_language := OS.get_locale_language()

var sensitivity := 1.0
var volume := 1.0
var music := 0.6
var fullscreen := false
var quality := 1 # 0 baja, 1 media, 2 alta
var language: String = system_language if system_language in LANGUAGES else "en"


func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(path) == OK:
		sensitivity = clampf(float(file.get_value("ajustes", "sensitivity", 1.0)), 0.2, 3.0)
		volume = clampf(float(file.get_value("ajustes", "volume", 1.0)), 0.0, 1.0)
		music = clampf(float(file.get_value("ajustes", "music", music)), 0.0, 1.0)
		fullscreen = bool(file.get_value("ajustes", "fullscreen", fullscreen))
		var chosen := str(file.get_value("ajustes", "language", language))
		language = chosen if chosen in LANGUAGES else language
		quality = clampi(int(file.get_value("ajustes", "quality", quality)), 0, 2)


func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("ajustes", "sensitivity", sensitivity)
	file.set_value("ajustes", "volume", volume)
	file.set_value("ajustes", "music", music)
	file.set_value("ajustes", "fullscreen", fullscreen)
	file.set_value("ajustes", "quality", quality)
	file.set_value("ajustes", "language", language)
	file.save(path)
