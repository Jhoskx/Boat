extends RefCounted
## Ajustes del jugador. Van aparte de la partida: empezar de nuevo no los borra.

## Los textos del código están en español; los demás idiomas, en translations/.
const LANGUAGES := {es = "Español", en = "English", pt = "Português", fr = "Français", de = "Deutsch", it = "Italiano"}

## Teclas que se pueden cambiar. Van por su sitio en el teclado, no por la letra. Esc y los números son fijos.
const KEYS := {forward = KEY_W, back = KEY_S, left = KEY_A, right = KEY_D, jump = KEY_SPACE, crouch = KEY_CTRL, use = KEY_E, turn = KEY_R, detect = KEY_T}
const MARKS := {"[E]": "use", "[R]": "turn", "[T]": "detect"} # cómo se escriben en los textos

static var path := "user://ajustes.cfg"
static var system_language := OS.get_locale_language()

var sensitivity := 1.0
var volume := 1.0
var music := 0.6
var fullscreen := false
var keys := KEYS.duplicate()
var invert := false # el ratón, en vertical
var guide := true # los primeros pasos, en pantalla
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
		invert = bool(file.get_value("ajustes", "invert", invert))
		guide = bool(file.get_value("ajustes", "guide", guide))
		for action: String in KEYS:
			keys[action] = int(file.get_value("teclas", action, KEYS[action]))
		var used := {}
		for code: int in keys.values():
			used[code] = true
		if used.size() < KEYS.size() or used.keys().any(func(code: int) -> bool: return not free_key(code)): # un archivo tocado a mano
			keys = KEYS.duplicate()
		quality = clampi(int(file.get_value("ajustes", "quality", quality)), 0, 2)


func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("ajustes", "sensitivity", sensitivity)
	file.set_value("ajustes", "volume", volume)
	file.set_value("ajustes", "music", music)
	file.set_value("ajustes", "fullscreen", fullscreen)
	file.set_value("ajustes", "quality", quality)
	file.set_value("ajustes", "language", language)
	file.set_value("ajustes", "invert", invert)
	file.set_value("ajustes", "guide", guide)
	for action: String in keys:
		file.set_value("teclas", action, keys[action])
	file.save(path)


static func free_key(code: int) -> bool:
	return code > 0 and code != KEY_ESCAPE and not (code >= KEY_0 and code <= KEY_9)


## Cambia una tecla. Si ya era de otra acción, se intercambian. Devuelve false si no se puede usar.
func set_key(action: String, code: int) -> bool:
	if not free_key(code):
		return false
	var other: Variant = keys.find_key(code)
	if other != null:
		keys[other] = keys[action]
	keys[action] = code
	return true


## Ctrl y C agachan, mientras no se cambien.
func crouching() -> bool:
	return Input.is_physical_key_pressed(keys.crouch) or keys.crouch == KEY_CTRL and keys.find_key(KEY_C) == null and Input.is_physical_key_pressed(KEY_C)


## La letra que hay en esa tecla del teclado del jugador.
func key_name(action: String) -> String:
	var code: Key = keys[action]
	if DisplayServer.get_name() != "headless":
		code = DisplayServer.keyboard_get_label_from_physical(code)
	return TranslationServer.translate("Espacio") if code == KEY_SPACE else OS.get_keycode_string(code)


## Traduce un texto y pone en él las teclas elegidas: [E], [R] y [T].
func with_keys(text: String) -> String:
	text = TranslationServer.translate(text) if text else ""
	for mark: String in MARKS:
		text = text.replace(mark, key_name(MARKS[mark]))
	return text
