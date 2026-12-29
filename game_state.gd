extends RefCounted
## Reglas del juego, sin nada visual.
## El tiempo solo mueve la marea: el barco y el dinero cambian únicamente con acciones del jugador.

const GOAL_CM := 1000.0
const TIDE_PERIOD := 100.0
const MOUNDS := 6

enum {SHOVEL, CABLE, WINCH_L, WINCH_R}
const UPGRADES := [
	{name = "Pala", desc = "Cavas más por palada", cost = 4.0, growth = 2.2, parts = 0, max = 4},
	{name = "Cables", desc = "Aguantan más tensión", cost = 3.0, growth = 1.65, parts = 1, max = 9},
	{name = "Cabrestante izq.", desc = "Más fuerza a la izquierda", cost = 4.0, growth = 1.65, parts = 1, max = 9},
	{name = "Cabrestante der.", desc = "Más fuerza a la derecha", cost = 4.0, growth = 1.65, parts = 1, max = 9},
]
## parts = piezas que da si la guardas en vez de venderla.
const ITEMS := [
	{name = "Patitos de goma", value = 4.0, parts = 0, weight = 30},
	{name = "Sofá", value = 7.0, parts = 0, weight = 20},
	{name = "Chatarra", value = 2.0, parts = 1, weight = 30},
	{name = "Motor", value = 8.0, parts = 3, weight = 15},
	{name = "Zapato tibio", value = 15.0, parts = 0, weight = 5},
]

var time := 0.0
var distance := 0.0 # cm
var money := 0.0
var parts := 0
var tugs := 0
var levels := [0, 0, 0, 0]
var sand := []
var attached := [false, false]
var rng := RandomNumberGenerator.new()


func _init() -> void:
	sand.resize(MOUNDS)
	sand.fill(1.0)


func tick(delta: float) -> void:
	time += delta


func tide() -> float:
	return 1.5 - 0.5 * cos(time / TIDE_PERIOD * TAU)


func dig(i: int) -> void:
	sand[i] = maxf(0.0, sand[i] - 0.2 * pow(1.4, levels[SHOVEL]))
	if sand[i] < 0.01:
		sand[i] = 0.0


func cleared() -> float:
	var left := 0.0
	for s: float in sand:
		left += s
	return maxf(0.1, 1.0 - left / MOUNDS)


func side_force(side: int) -> float:
	return pow(1.6, levels[WINCH_L + side]) if attached[side] else 0.0


func force() -> float:
	return side_force(0) + side_force(1)


func balance() -> float:
	var top := maxf(side_force(0), side_force(1))
	return 0.5 + 0.5 * minf(side_force(0), side_force(1)) / top if top > 0.0 else 0.0


func cable_strength() -> float:
	return 1.3 * pow(1.6, levels[CABLE])


## Tensión (0 a 1) a partir de la cual se rompe algún cable.
func safe_tension() -> float:
	return minf(1.0, cable_strength() / maxf(0.001, maxf(side_force(0), side_force(1))))


func expected_cm(tension := 1.0) -> float:
	return force() * tension * cleared() * tide() * balance()


## Da el tirón. Devuelve {snapped, cm, drops}: cables rotos, avance y contenido de los contenedores que caen.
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
			result.drops.append(_random_item())
	distance += result.cm
	tugs += 1
	sand.fill(1.0)
	attached.fill(false)
	return result


func _random_item() -> int:
	return rng.rand_weighted(PackedFloat32Array(ITEMS.map(func(i: Dictionary) -> float: return i.weight)))


func value(item: int) -> float:
	return ITEMS[item].value * (1.0 + distance / 100.0)


func sell(item: int) -> void:
	money += value(item)


func keep(item: int) -> bool:
	parts += ITEMS[item].parts
	return ITEMS[item].parts > 0


func cost(i: int) -> float:
	return UPGRADES[i].cost * pow(UPGRADES[i].growth, levels[i])


func can_buy(i: int) -> bool:
	return levels[i] < UPGRADES[i].max and money >= cost(i) and parts >= UPGRADES[i].parts


func buy(i: int) -> bool:
	if not can_buy(i):
		return false
	money -= cost(i)
	parts -= UPGRADES[i].parts
	levels[i] += 1
	return true


func won() -> bool:
	return distance >= GOAL_CM - 0.001
