extends RefCounted
## Ajustes del jugador. Van aparte de la partida: empezar de nuevo no los borra.

static var path := "user://ajustes.cfg"

var sensitivity := 1.0
var volume := 1.0


func load_file() -> void:
	var file := ConfigFile.new()
	if file.load(path) == OK:
		sensitivity = clampf(float(file.get_value("ajustes", "sensitivity", 1.0)), 0.2, 3.0)
		volume = clampf(float(file.get_value("ajustes", "volume", 1.0)), 0.0, 1.0)


func save_file() -> void:
	var file := ConfigFile.new()
	file.set_value("ajustes", "sensitivity", sensitivity)
	file.set_value("ajustes", "volume", volume)
	file.save(path)
