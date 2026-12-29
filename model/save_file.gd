extends RefCounted
## Guarda y carga la partida en disco.

const GameState = preload("res://model/game_state.gd")

enum Result {OK, MISSING, DAMAGED, OUTDATED}

## Estático para que siga igual al recargar la escena. Las pruebas lo cambian para no tocar la partida real.
static var path := "user://partida.save"


## Escribe primero en un archivo aparte: si algo falla a medias, la partida anterior sigue entera.
static func save(state: GameState) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	var ok := file.store_var(state.to_dict())
	file.close()
	return ok and DirAccess.rename_absolute(path + ".tmp", path) == OK


## Si el archivo no sirve o es de una versión anterior, lo aparta en lugar de dejar que el próximo guardado lo borre.
static func load_into(state: GameState) -> Result:
	if not FileAccess.file_exists(path):
		return Result.MISSING
	var file := FileAccess.open(path, FileAccess.READ)
	if file:
		# Con menos de 8 bytes no hay ni cabecera, y get_var() daría un error.
		var data: Variant = file.get_var() if file.get_length() >= 8 else null
		file.close()
		if data is Dictionary and state.from_dict(data):
			return Result.OK
		if data is Dictionary and data.get("version") is int and data.version < GameState.SAVE_VERSION:
			DirAccess.rename_absolute(path, path + ".anterior")
			return Result.OUTDATED
	DirAccess.rename_absolute(path, path + ".danada")
	return Result.DAMAGED


static func erase() -> bool:
	return not FileAccess.file_exists(path) or DirAccess.remove_absolute(path) == OK
