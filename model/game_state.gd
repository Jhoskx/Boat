extends RefCounted
## Modelo: reglas y datos de la partida, sin nada visual.
## El tiempo solo mueve la marea: el barco y el dinero cambian únicamente con acciones del jugador.

const GOAL_CM := 1000.0
const TIDE_PERIOD := 100.0
const MOUNDS := 6
const BASE_FORCE := 4.0 # cm por cable, sin mejoras
const FORCE_GROWTH := 1.25 # por nivel de cabrestante o de cables

const SAVE_VERSION := 1
## Lo que se guarda. Si cambia el formato, sube SAVE_VERSION y convierte las partidas viejas en from_dict().
const SAVED := ["time", "distance", "money", "parts", "tugs", "levels", "sand", "attached", "loose", "held_item"]
const HITS_TO_OPEN := 3
const SIDE_NAMES := ["izquierdo", "derecho"]
const WINCHES := ["winch_l", "winch_r"] # mejora de cada lado

## Las claves de UPGRADES e ITEMS identifican cada cosa en la partida: no las renombres.
const UPGRADES := {
	shovel = {name = "Pala", desc = "Cavas más por palada", cost = 4.0, growth = 2.2, parts = 0, max = 4},
	cable = {name = "Cables", desc = "Aguantan más tensión", cost = 3.0, growth = 1.65, parts = 1, max = 9},
	winch_l = {name = "Cabrestante izq.", desc = "Más fuerza a la izquierda", cost = 4.0, growth = 1.65, parts = 1, max = 9},
	winch_r = {name = "Cabrestante der.", desc = "Más fuerza a la derecha", cost = 4.0, growth = 1.65, parts = 1, max = 9},
}
## parts = piezas que da si la guardas en vez de venderla.
const ITEMS := {
	ducks = {name = "Patitos de goma", value = 4.0, parts = 0, weight = 30},
	sofa = {name = "Sofá", value = 7.0, parts = 0, weight = 20},
	scrap = {name = "Chatarra", value = 2.0, parts = 1, weight = 30},
	engine = {name = "Motor", value = 8.0, parts = 3, weight = 15},
	shoe = {name = "Zapato tibio", value = 15.0, parts = 0, weight = 5},
}

var time := 0.0
var distance := 0.0 # cm
var money := 0.0
var parts := 0
var tugs := 0
var levels := {shovel = 0, cable = 0, winch_l = 0, winch_r = 0}
var sand := []
var attached := [false, false]
## Lo que hay por el suelo: {item, hits, pos}. Con hits > 0 es un contenedor cerrado. La vista pone pos al colocarlo.
var loose: Array[Dictionary] = []
var held_item := "" # vacío: nada en la mano
var rng := RandomNumberGenerator.new()


func _init() -> void:
	sand.resize(MOUNDS)
	sand.fill(1.0)


func to_dict() -> Dictionary:
	var data := {version = SAVE_VERSION}
	for key: String in SAVED:
		data[key] = get(key)
	return data


## Devuelve false, sin cambiar nada, si los datos no son de una partida válida.
func from_dict(data: Dictionary) -> bool:
	if data.get("version") != SAVE_VERSION:
		return false
	for key: String in SAVED:
		if typeof(data.get(key)) != typeof(get(key)):
			return false
	if data.sand.size() != MOUNDS or data.attached.size() != 2 or not data.levels.has_all(levels.keys()):
		return false
	if data.held_item and not ITEMS.has(data.held_item):
		return false
	for drop: Variant in data.loose:
		if not (drop is Dictionary and ITEMS.has(drop.get("item")) and drop.get("hits") is int and drop.get("pos") is Vector3):
			return false
	for key: String in SAVED:
		if key == "loose":
			loose.assign(data.loose)
		else:
			set(key, data[key])
	return true


func tick(delta: float) -> void:
	time += delta


func tide() -> float:
	return 1.5 - 0.5 * cos(time / TIDE_PERIOD * TAU)


func dig(i: int) -> void:
	sand[i] = maxf(0.0, sand[i] - 0.2 * pow(1.4, levels.shovel))
	if sand[i] < 0.01:
		sand[i] = 0.0


func cleared() -> float:
	var left := 0.0
	for s: float in sand:
		left += s
	return maxf(0.1, 1.0 - left / MOUNDS)


func side_force(side: int) -> float:
	return BASE_FORCE * pow(FORCE_GROWTH, levels[WINCHES[side]]) if attached[side] else 0.0


func force() -> float:
	return side_force(0) + side_force(1)


func balance() -> float:
	var top := maxf(side_force(0), side_force(1))
	return 0.5 + 0.5 * minf(side_force(0), side_force(1)) / top if top > 0.0 else 0.0


func cable_strength() -> float:
	return 1.3 * BASE_FORCE * pow(FORCE_GROWTH, levels.cable)


## Tensión (0 a 1) a partir de la cual se rompe algún cable.
func safe_tension() -> float:
	return minf(1.0, cable_strength() / maxf(0.001, maxf(side_force(0), side_force(1))))


func expected_cm(tension := 1.0) -> float:
	return force() * tension * cleared() * tide() * balance()


## Da el tirón. Devuelve {snapped, cm, drops}: cables rotos, avance y contenedores que caen.
func tug(tension: float) -> Dictionary:
	var result := {snapped = [], cm = 0.0, drops = []}
	for side in 2:
		if attached[side] and side_force(side) * tension > cable_strength() + 0.0001:
			result.snapped.append(side)
	if result.snapped:
		for side: int in result.snapped:
			attached[side] = false
		return result
	if force() == 0.0:
		return result
	result.cm = minf(expected_cm(tension), GOAL_CM - distance)
	# Los contenedores premian la preparación, no la fuerza: dar tironcitos seguidos no da nada.
	var quality := tension * cleared() * balance() * tide() / 2.0
	for limit: float in [0.35, 0.7]:
		if quality >= limit:
			result.drops.append({item = _random_item(), hits = HITS_TO_OPEN, pos = Vector3.ZERO})
	loose.append_array(result.drops)
	distance += result.cm
	tugs += 1
	sand.fill(1.0)
	attached.fill(false)
	return result


func _random_item() -> String:
	return ITEMS.keys()[rng.rand_weighted(PackedFloat32Array(ITEMS.values().map(func(i: Dictionary) -> float: return i.weight)))]


## Golpea un contenedor. Devuelve true si se abre.
func hit_crate(crate: Dictionary) -> bool:
	crate.hits -= 1
	return crate.hits <= 0


func pick_up(drop: Dictionary) -> void:
	loose.erase(drop)
	held_item = drop.item


func value(item: String) -> float:
	return ITEMS[item].value * (1.0 + distance / 100.0)


func sell(item: String) -> void:
	money += value(item)


func keep(item: String) -> bool:
	parts += ITEMS[item].parts
	return ITEMS[item].parts > 0


func cost(id: String) -> float:
	return UPGRADES[id].cost * pow(UPGRADES[id].growth, levels[id])


func can_buy(id: String) -> bool:
	return levels[id] < UPGRADES[id].max and money >= cost(id) and parts >= UPGRADES[id].parts


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	money -= cost(id)
	parts -= UPGRADES[id].parts
	levels[id] += 1
	return true


func won() -> bool:
	return distance >= GOAL_CM - 0.001
