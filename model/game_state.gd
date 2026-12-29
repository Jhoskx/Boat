extends RefCounted
## Modelo: reglas y datos de la partida, sin nada visual.
## Con el juego quieto no cambia el avance ni el dinero, y no empieza ningún evento del clima.

const SandField = preload("res://model/sand_field.gd")

const SAVE_VERSION := 6 # la 1 era el juego de los tirones y no se puede convertir; las demás, en _upgraded()
## Lo que se guarda. Si cambia el formato, sube SAVE_VERSION y convierte las partidas viejas en _upgraded().
const SAVED := ["time", "removed", "money", "parts", "digs", "trips", "levels", "sand", "loose", "held_item", "load_kg", "barrow_pos", "barrow_yaw", "weather", "tarp_pos", "tarp_on", "props", "prop_stock"]

const TOTAL_KG := 1_000_000_000.0 # todo el juego
const GOAL_KG := 2000.0 # etapa 1
const DUNE_KG := 2200.0 # sobra un poco para no tener que buscar los últimos granos
const PRICE := 0.0625 # $ por kg: la primera palada (4 kg) vale 25 centavos
const BARROW_REACH := 12.0 # distancia a la que la pala alcanza la carretilla
const HITS_TO_OPEN := 3
const RESCUE_SHARE := 0.2 # parte del dinero que cuesta reaparecer
const PROP_PRICE := 1.0
const PROP_TALL := Vector2(0.7, 3.0) # m que puede medir un puntal
const CRATE_HALF := 0.45 # media altura de un contenedor

const DAY_SECONDS := 600.0
const START_HOUR := 0.36 # se empieza por la mañana
const SKY_SECONDS := Vector2(20, 70) # cada cuánto cambian de rumbo las nubes

## Clima. Tras cada evento hay un descanso de duración desconocida; después, en cada instante hay la misma
## probabilidad de que empiece otro. Las esperas son medias, no plazos.
const COOLDOWN := Vector2(120, 240)
const RAIN_WAIT := 60.0 # solo cuenta con el cielo cubierto
const STORM_WAIT := 240.0
const RAIN_CLOUDS := 0.7
const WET_SECONDS := 12.0
const DRY_SECONDS := 80.0
const CALM_DIGS := 20 # las primeras paladas de la partida son tranquilas
const ACTIVE_SECONDS := 8.0 # tras la última acción, el jugador se considera quieto
const RAIN_SECONDS := Vector2(30, 70)
const WARNING_SECONDS := Vector2(10, 20)
const STORM_SECONDS := Vector2(30, 70)
const RAIN_DIG := 0.6 # parte de la palada que se saca con la arena empapada
const STORM_SHARE := Vector2(0.05, 0.12) # parte de lo quitado que devuelve una tormenta, al azar
const STORM_CRATE_CHANCE := 0.5

## Las claves de UPGRADES e ITEMS identifican cada cosa en la partida: no las renombres.
## El efecto de cada nivel es base × factor^nivel.
const UPGRADES := {
	shovel = {name = "Pala", unit = "kg", base = 4.0, factor = 1.35, cost = 3.0, growth = 1.7, parts = 0, max = 7},
	barrow = {name = "Carretilla", unit = "kg", base = 40.0, factor = 1.4, cost = 5.0, growth = 1.7, parts = 0, max = 7},
	wheel = {name = "Rueda", unit = "m/s", base = 3.0, factor = 1.25, cost = 5.0, growth = 1.7, parts = 1, max = 4},
	tarp = {name = "Lona", unit = "m", base = 1.6, factor = 1.25, cost = 3.0, growth = 1.7, parts = 0, max = 4},
}
## parts = piezas que da si lo desmontas en vez de venderlo.
const ITEMS := {
	ducks = {name = "Patitos de goma", value = 6.0, parts = 0},
	sofa = {name = "Sofá", value = 9.0, parts = 0},
	scrap = {name = "Chatarra", value = 3.0, parts = 1},
	engine = {name = "Motor", value = 12.0, parts = 3},
	shoe = {name = "Zapato tibio", value = 20.0, parts = 0},
}
## Centro de cada contenedor enterrado. Hay uno por objeto.
const CRATE_SPOTS := [Vector3(3.9, 0.45, 1.2), Vector3(-3.9, 0.45, -1.4), Vector3(0.8, 0.45, 3.6), Vector3(-1.2, 0.45, -3.7), Vector3(1.6, 1.45, 1.0)]

var time := 0.0
var removed := 0.0 # kg
var money := 0.0
var parts := 0
var digs := 0
var trips := 0
var levels := {shovel = 0, barrow = 0, wheel = 0, tarp = 0}
## Contenedores y objetos: {item, hits, pos}. Con hits > 0 es un contenedor cerrado.
var loose: Array[Dictionary] = []
var held_item := "" # vacío: nada en la mano
var load_kg := 0.0 # arena en la carretilla
var barrow_pos := Vector3(3.0, 0.0, 9.0)
var barrow_yaw := 0.0
## kind: clear, rain, warning (se acerca una tormenta) o storm. left: segundos que quedan, o de descanso si no pasa nada.
## kg y drifts: arena que le falta por devolver a la tormenta y dónde la amontona.
## clouds va hacia goal, que cambia cuando shift llega a 0. wet: humedad de la arena. Todo de 0 a 1.
var weather := {kind = "clear", left = 0.0, kg = 0.0, drifts = [], clouds = 0.1, goal = 0.1, shift = 40.0, wet = 0.0}
var tarp_pos := Vector3.ZERO
var tarp_on := false
var props: Array[Dictionary] = [] # puntales puestos: {pos, tall, yaw}, con pos en el suelo
var prop_stock := 0 # los que lleva el jugador
var active := 0.0 # segundos hasta considerar quieto al jugador
var field := SandField.new(DUNE_KG)
var sand: PackedByteArray: # comprimida, para guardarla
	get:
		return field.fill.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)
	set(value):
		field.replace(_unpacked(value))


func _init() -> void:
	var items := ITEMS.keys()
	items.shuffle()
	for i in CRATE_SPOTS.size():
		loose.append({item = items[i], hits = HITS_TO_OPEN, pos = CRATE_SPOTS[i]})


func to_dict() -> Dictionary:
	var data := {version = SAVE_VERSION}
	for key: String in SAVED:
		data[key] = get(key)
	return data


## Devuelve false, sin cambiar nada, si los datos no son de una partida válida.
func from_dict(data: Dictionary) -> bool:
	data = _upgraded(data)
	if data.get("version") != SAVE_VERSION:
		return false
	for key: String in SAVED:
		if typeof(data.get(key)) != typeof(get(key)):
			return false
	if _unpacked(data.sand).size() != field.fill.size() or not data.levels.has_all(levels.keys()):
		return false
	if not (data.weather.get("kind") in ["clear", "rain", "warning", "storm"] and data.weather.get("left") is float and data.weather.get("kg") is float and data.weather.get("drifts") is Array):
		return false
	for key in ["clouds", "goal", "shift", "wet"]:
		if not data.weather.get(key) is float:
			return false
	if data.held_item and not ITEMS.has(data.held_item):
		return false
	for drop: Variant in data.loose:
		if not (drop is Dictionary and ITEMS.has(drop.get("item")) and drop.get("hits") is int and drop.get("pos") is Vector3):
			return false
	for prop: Variant in data.props:
		if not (prop is Dictionary and prop.get("pos") is Vector3 and prop.get("tall") is float and prop.get("yaw") is float):
			return false
	for key: String in SAVED:
		if key in ["loose", "props"]:
			get(key).assign(data[key])
		else:
			set(key, data[key])
	_set_posts()
	return true


## Convierte las partidas de versiones anteriores que se pueden aprovechar.
func _upgraded(data: Dictionary) -> Dictionary:
	if data.get("version") == 2 and data.get("levels") is Dictionary: # sin clima ni lona
		data = data.merged({version = 3, weather = weather, tarp_pos = tarp_pos, tarp_on = tarp_on,
			levels = data.levels.merged({tarp = 0})}, true)
	if data.get("version") == 3 and data.get("weather") is Dictionary: # sin nubes
		data = data.merged({version = 4, weather = weather.merged(data.weather, true)}, true)
	if data.get("version") == 4: # la arena era una rejilla de alturas, de 35 o 69 puntos de lado
		var old: Variant = data.get("sand")
		if old is PackedFloat32Array and old.size() in [35 * 35, 69 * 69] and data.get("removed") is float:
			var blocks := field.from_heights(old, roundi(sqrt(old.size())), DUNE_KG - data.removed)
			data = data.merged({version = 5, sand = blocks.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)}, true)
	if data.get("version") == 5: # sin puntales
		data = data.merged({version = 6, props = [], prop_stock = 0}, true)
	return data


## Vacía si los datos no son válidos.
func _unpacked(data: PackedByteArray) -> PackedFloat32Array:
	if data.is_empty():
		return PackedFloat32Array()
	return data.decompress(field.fill.size() * 4, FileAccess.COMPRESSION_ZSTD).to_float32_array()


## Devuelve el cambio de clima de este instante: rain, warning, storm, rain_over, storm_over, o vacío.
func tick(delta: float) -> String:
	time += delta
	active -= delta
	_tick_sky(delta)
	var event := _tick_weather(delta)
	if absf(field.wetness - weather.wet) > 0.03 or weather.wet in [0.0, 1.0] and field.wetness != weather.wet:
		field.wetness = weather.wet
	field.settle()
	_drop_loose(delta)
	_drop_props(delta)
	return event


## El jugador está haciendo algo.
func touch() -> void:
	active = ACTIVE_SECONDS


# --- Cielo y clima ---

## Hora del día, de 0 a 1: 0,25 amanece, 0,5 mediodía, 0,75 anochece.
func day_time() -> float:
	return fposmod(START_HOUR + time / DAY_SECONDS, 1.0)


## Altura del sol: 1 en lo más alto, 0 en el horizonte y negativa de noche.
func sun_height() -> float:
	return -cos(day_time() * TAU)


## Luz que llega al suelo, de 0 a 1. De aquí saldrá la energía solar de las herramientas futuras.
func sunlight() -> float:
	return maxf(0.0, sun_height()) * (1.0 - 0.75 * weather.clouds)


func raining() -> bool:
	return weather.kind == "rain"


## Las nubes van y vienen por su cuenta: que se nuble no quiere decir que vaya a llover.
func _tick_sky(delta: float) -> void:
	weather.shift -= delta
	if weather.shift <= 0.0:
		weather.shift = randf_range(SKY_SECONDS.x, SKY_SECONDS.y)
		var roll := randf()
		weather.goal = randf_range(0.0, 0.2) if roll < 0.4 else randf_range(0.3, 0.6) if roll < 0.7 else randf_range(0.8, 1.0)
	weather.clouds = move_toward(weather.clouds, maxf(weather.goal, 0.85) if raining() else weather.goal, delta / 25.0)
	if raining():
		weather.wet = move_toward(weather.wet, 1.0, delta / WET_SECONDS)
	else: # al sol se seca antes
		weather.wet = move_toward(weather.wet, 0.0, delta / lerpf(DRY_SECONDS, DRY_SECONDS / 2.0, sunlight()))


func _tick_weather(delta: float) -> String:
	if weather.kind == "clear":
		weather.left -= delta # descanso tras el último evento
		if weather.left > 0.0 or stage_done() or digs < CALM_DIGS or active <= 0.0:
			return ""
		if weather.clouds > RAIN_CLOUDS and randf() < delta / RAIN_WAIT:
			return _start_weather("rain")
		return _start_weather("warning") if randf() < delta / STORM_WAIT else ""
	if stage_done():
		_calm_down()
		return ""
	if weather.kind == "storm":
		_blow(minf(delta, weather.left))
	weather.left -= delta
	if weather.left > 0.0:
		return ""
	match weather.kind:
		"rain":
			_calm_down()
			return "rain_over"
		"warning":
			return _start_weather("storm")
	_calm_down()
	if randf() < STORM_CRATE_CHANCE:
		_uncover_crate()
	return "storm_over"


func _calm_down() -> void:
	weather.kind = "clear"
	weather.left = randf_range(COOLDOWN.x, COOLDOWN.y)


func _start_weather(kind: String) -> String:
	weather.kind = kind
	match kind:
		"rain":
			weather.left = randf_range(RAIN_SECONDS.x, RAIN_SECONDS.y)
		"warning":
			weather.left = randf_range(WARNING_SECONDS.x, WARNING_SECONDS.y)
		"storm":
			weather.left = randf_range(STORM_SECONDS.x, STORM_SECONDS.y)
			weather.kg = removed * randf_range(STORM_SHARE.x, STORM_SHARE.y)
			weather.drifts = field.dug_spots(6)
	return kind


## La tormenta devuelve arena a lo cavado, menos donde esté la lona.
func _blow(seconds: float) -> void:
	if weather.left <= 0.0:
		return
	var kg: float = weather.kg * seconds / weather.left
	weather.kg -= kg
	for spot: Vector3 in weather.drifts:
		removed = maxf(0.0, removed - field.pile(spot, kg / weather.drifts.size(), tarp_pos, stat("tarp") if tarp_on else 0.0))


## El viento deja a la vista un contenedor en el suelo, alrededor de la duna.
func _uncover_crate() -> void:
	for attempt in 20:
		var angle := randf() * TAU
		var pos := Vector3(sin(angle), 0, cos(angle)) * randf_range(9.5, 11.5)
		pos.y = field.surface(pos) + CRATE_HALF
		var free := Vector2(pos.x - barrow_pos.x, pos.z - barrow_pos.z).length() > 2.5
		for drop in loose:
			free = free and drop.pos.distance_to(pos) > 2.0
		if free:
			loose.append({item = ITEMS.keys().pick_random(), hits = HITS_TO_OPEN, pos = pos})
			return


func covered(point: Vector3) -> bool:
	return tarp_on and absf(point.y - field.surface(point)) < 0.6 and Vector2(point.x - tarp_pos.x, point.z - tarp_pos.z).length() <= stat("tarp")


## Pone la lona, la mueve o, si se señala la lona misma, la recoge.
func toggle_tarp(point: Vector3) -> bool:
	if levels.tarp == 0:
		return false
	tarp_on = not covered(point)
	if tarp_on:
		tarp_pos = point
	return true


# --- Cavar y llevar arena ---

## Efecto de una mejora: kg por palada, kg de la carretilla, velocidad al empujarla o radio de la lona.
func effect(id: String, level: int) -> float:
	if id == "tarp": # al empezar no hay lona
		return UPGRADES.tarp.base * pow(UPGRADES.tarp.factor, level - 1) if level > 0 else 0.0
	return UPGRADES[id].base * pow(UPGRADES[id].factor, level)


func stat(id: String) -> float:
	return effect(id, levels[id])


## Kg por palada ahora mismo: mojada, la arena pesa más.
func shovel_kg() -> float:
	return stat("shovel") * lerpf(1.0, RAIN_DIG, weather.wet)


func barrow_full() -> bool:
	return load_kg >= stat("barrow") - 0.01


func barrow_near(point: Vector3) -> bool:
	return Vector2(point.x - barrow_pos.x, point.z - barrow_pos.z).length() <= BARROW_REACH


## Echa una palada a la carretilla. Devuelve los kg.
func dig(point: Vector3) -> float:
	if barrow_full() or not barrow_near(point) or covered(point):
		return 0.0
	var dug := field.dig(point, minf(shovel_kg(), stat("barrow") - load_kg))
	if dug.x > 0.0:
		load_kg += dug.x
		removed += dug.y # la arena de fuera de la duna se vende, pero no cuenta para la etapa
		digs += 1
	return dug.x


## La arena sepultó al jugador, o pidió que lo saquen. Devuelve lo que paga por reaparecer.
func rescue() -> float:
	var fee := money * RESCUE_SHARE
	money -= fee
	return fee


## Vende la arena de la carretilla. Devuelve el dinero.
func sell_sand() -> float:
	var earned := load_kg * PRICE
	if load_kg > 0.0:
		trips += 1
	money += earned
	load_kg = 0.0
	return earned


func stage_done() -> bool:
	return removed >= GOAL_KG


# --- Contenedores y objetos ---

## Lo que se queda sin arena debajo, cae.
func _drop_loose(delta: float) -> void:
	for drop in loose:
		var ground := field.ground_at(drop.pos) + CRATE_HALF
		if drop.pos.y > ground + 0.01:
			drop.pos.y = move_toward(drop.pos.y, ground, delta * 4.0)


## Golpea un contenedor. Devuelve true si se abre.
func hit_crate(crate: Dictionary) -> bool:
	crate.hits -= 1
	return crate.hits <= 0


func pick_up(drop: Dictionary) -> void:
	loose.erase(drop)
	held_item = drop.item


func sell_item() -> void:
	if held_item:
		money += ITEMS[held_item].value
		held_item = ""


## Desmonta lo que llevas en la mano. Devuelve false si no da piezas.
func dismantle() -> bool:
	if not held_item or ITEMS[held_item].parts == 0:
		return false
	parts += ITEMS[held_item].parts
	held_item = ""
	return true


# --- Puntales ---

func buy_prop() -> bool:
	if money < PROP_PRICE:
		return false
	money -= PROP_PRICE
	prop_stock += 1
	return true


## El puntal que cabe en un punto despejado bajo un techo de arena, o vacío si no cabe.
func prop_at(point: Vector3) -> Dictionary:
	var foot := Vector3(point.x, field.ground_at(point), point.z)
	var tall := field.ceiling_above(point) - foot.y
	if foot.y > point.y or tall < PROP_TALL.x or tall > PROP_TALL.y:
		return {}
	for prop in props:
		if Vector2(prop.pos.x - foot.x, prop.pos.z - foot.z).length() < 0.5 and absf(prop.pos.y - foot.y) < 1.0:
			return {}
	return {pos = foot, tall = tall, yaw = 0.0}


func place_prop(point: Vector3, yaw: float) -> bool:
	var prop := prop_at(point)
	if prop_stock == 0 or not prop:
		return false
	prop.yaw = yaw
	prop_stock -= 1
	props.append(prop)
	_set_posts()
	return true


func take_prop(prop: Dictionary) -> void:
	props.erase(prop)
	prop_stock += 1
	_set_posts()


## Un puntal con el suelo cavado debajo baja, y deja de llegar al techo.
func _drop_props(delta: float) -> void:
	for prop in props:
		var ground := field.ground_at(prop.pos + Vector3(0, 0.3, 0))
		if prop.pos.y > ground + 0.15:
			prop.pos.y = move_toward(prop.pos.y, ground, delta * 4.0)
			_set_posts()


func _set_posts() -> void:
	field.posts.clear()
	for prop in props:
		field.posts[field.column(prop.pos)] = roundi((prop.pos.y + prop.tall - SandField.ORIGIN.y) / SandField.CELL)


# --- Mejoras ---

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
