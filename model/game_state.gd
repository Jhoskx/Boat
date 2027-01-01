extends RefCounted
## Modelo: reglas y datos de la partida, sin nada visual.
## Con el juego quieto no cambia el avance ni el dinero, y no empieza ningún evento del clima.

const SandField = preload("res://model/sand_field.gd")

const SAVE_VERSION := 25 # la 1 era el juego de los tirones y no se puede convertir; las demás, en _upgraded()
## Lo que se guarda. Si cambia el formato, sube SAVE_VERSION y convierte las partidas viejas en _upgraded().
## stage y gates van primero: deciden el terreno y el casco en los que se carga la arena.
const SAVED := ["stage", "gates", "time", "removed", "money", "parts", "digs", "trips", "levels", "sand", "loose", "held_item", "load_kg", "barrow_pos", "barrow_yaw", "weather", "placed", "stock", "battery", "excavator_pos", "excavator_yaw", "hopper_kg", "pack_kg", "detector_seen", "perks", "double_sales", "belt_kg", "belt_value", "hatches", "crane", "engine", "hold_motors", "hold_levers", "wells", "grid_joules", "grid_debt", "dredge_pos", "sailed", "box_pos", "box_open"]

const TOTAL_KG := 1_000_000_000.0 # todo el juego
## goal: kg quitados en toda la partida con los que acaba cada etapa.
const STAGES := [
	{name = "El mástil", goal = 2000.0},
	{name = "La cubierta", goal = 500_000.0},
	{name = "El casco", goal = 50_000_000.0},
	{name = "El camino al mar", goal = 1_000_000_000.0},
]
const PRICE := 0.0625 # $ por kg: la primera palada (4 kg) vale 25 centavos
const BARROW_REACH := 12.0 # distancia a la que la pala alcanza la carretilla
const HITS_TO_OPEN := 3
const RESCUE_SHARE := 0.2 # parte del dinero que cuesta reaparecer
const DIG_SECONDS := 0.35 # entre paladas a mano
const SCOOP_SECONDS := 1.2
const SCOOP_SECONDS_FLAT := 4.0 # sin batería
const BATTERY_SECONDS := 200.0 # segundos de potencia máxima que guarda la batería: lo del día tiene que alcanzar para trabajar de noche
const GRID_RESERVE := 20_000.0 # julios que la red mantiene siempre en la batería: más de lo que gasta de golpe cualquier cosa
const GRID_FEE := 1000.0 # cargo fijo al día por estar conectado: la factura nunca sale en cero (decisión del usuario)
const GRID_BILL_HOUR := 0.25 # la factura llega al amanecer
const DARK := 0.15 # con menos luz que esta se encienden las lámparas
const TURNS := ["panel", "turbine", "reflector"] # los que tienen un frente y se giran
const LIGHTS := ["lamp", "reflector"]
const VIBRATOR_SECONDS := 5.0 # lo que sacude cada vez que se clava
const CRATES_PER_DETECTOR := 4
const CAMP_Z := 18.5 # desde aquí está el kiosko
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
const STORM_MAX := 300_000.0 # kg
const STORM_CRATE_CHANCE := 0.5

## Economía, en este orden (decisión del usuario): primero lo manual, después la maquinaria y al final las bombas.
## Las claves de UPGRADES e ITEMS identifican cada cosa en la partida: no las renombres.
## El efecto de cada nivel es base × factor^nivel.
## Cada herramienta admite 3 mejoras, y después hace falta otra; la excavadora es una sola, con 5. replaces: a cuál sustituye. energy: julios por palada, que suben con energy_growth.
## watts: lo que gasta si trabaja sin parar. parts: piezas que cuesta comprarla; mejorarla, no.
## upgrade: precio de la primera mejora, si no sigue al de compra.
const FROM_NOTHING := ["vacuum", "wide_shovel", "motor", "detector", "excavator", "turbo_vacuum", "cannon", "quaker", "auger", "drone", "grid", "hose", "dredge", "pipeline"] # en el nivel 0 no se tienen: comprarlas es el nivel 1
const UPGRADES := {
	shovel = {name = "Pala", unit = "kg", base = 4.0, factor = 1.18, cost = 2.5, growth = 1.35, parts = 0, max = 3},
	wide_shovel = {name = "Pala ancha", unit = "kg", base = 7.5, factor = 1.14, cost = 12.0, upgrade = 7.0, growth = 1.3, parts = 0, max = 4, replaces = "shovel"},
	motor = {name = "Pala a motor", unit = "×", base = 1.15, factor = 1.1, cost = 14.0, growth = 1.4, parts = 0, max = 4, energy = 150.0},
	vacuum = {name = "Aspiradora", unit = "kg/s", base = 14.0, factor = 1.15, cost = 22.0, upgrade = 22.4, growth = 1.4, parts = 0, max = 4, watts = 300.0, bag = 40.0 * 1.15 * 1.15 * 1.15}, # la bolsa empieza como la carretilla con todas sus mejoras
	turbo_vacuum = {name = "Aspiradora industrial", unit = "kg/s", base = 600.0, factor = 1.3, cost = 3000.0, growth = 2.0, parts = 0, max = 4, watts = 900.0, bag = 9000.0, replaces = "vacuum"},
	cannon = {name = "Cañón de aire", unit = "kg", base = 3000.0, factor = 1.35, cost = 4000.0, growth = 2.0, parts = 0, max = 4, energy = 3000.0},
	quaker = {name = "Martillo sísmico", unit = "m", base = 6.0, factor = 1.25, cost = 1500.0, growth = 2.0, parts = 0, max = 4, energy = 4000.0},
	hose = {name = "Cañón de agua", unit = "kg/s", base = 60_000.0, factor = 1.5, cost = 150_000.0, growth = 2.5, parts = 0, max = 4, watts = 3000.0},
	blast_power = {name = "Potencia de las cargas", unit = "kg", base = 2_000_000.0, factor = 1.4, cost = 120_000.0, growth = 2.5, parts = 0, max = 3},
	dredge = {name = "Draga", unit = "kg/s", base = 30_000.0, factor = 1.5, cost = 400_000.0, growth = 2.0, parts = 0, max = 4, watts = 6000.0},
	pipeline = {name = "Tubería al mar", unit = "×", base = 2.0, factor = 1.35, cost = 300_000.0, growth = 2.5, parts = 0, max = 4},
	barrow = {name = "Carretilla", unit = "kg", base = 40.0, factor = 1.15, cost = 4.0, growth = 1.35, parts = 0, max = 3},
	detector = {name = "Detector de metales", unit = "m", base = 5.0, factor = 1.3, cost = 12.0, growth = 1.8, parts = 0, max = 4},
	excavator = {name = "Excavadora", unit = "kg", base = 150.0, factor = 1.71, cost = 40.0, upgrade = 150.0, growth = 2.8, parts = 0, max = 6, energy = 400.0, energy_growth = 1.22},
	hopper = {name = "Tolva", unit = "paladas", base = 8.0, factor = 1.12, cost = 60.0, growth = 3.0, parts = 0, max = 3},
	tracks = {name = "Orugas", unit = "m/s", base = 3.5, factor = 1.25, cost = 60.0, growth = 3.0, parts = 0, max = 3},
	belt_motor = {name = "Motor de la cinta", unit = "kg/s", base = 120.0, factor = 2.2, cost = 200.0, growth = 4.0, parts = 0, max = 3},
	auger = {name = "Barrena", unit = "m/s", base = 0.5, factor = 1.35, cost = 12_000.0, growth = 1.6, parts = 0, max = 4, watts = 1500.0},
	pump_power = {name = "Potencia de las bombas", unit = "kg/s", base = 1000.0, factor = 1.5, cost = 50_000.0, growth = 3.0, parts = 0, max = 3},
	grid = {name = "Conexión a la red eléctrica", unit = "$/s por cada 1.000 W", base = 10.0, factor = 1.0, cost = 1500.0, growth = 1.0, parts = 0, max = 1},
	drone = {name = "Dron reparador", unit = "×", base = 1.0, factor = 1.4, cost = 15_000.0, growth = 2.5, parts = 0, max = 4, watts = 200.0},
}
const CLOG_WET := 0.4 # humedad con la que la aspiradora se atasca
const RESALE := 0.3 # parte de lo pagado que dan en el reciclaje, sin la placa; los objetos encontrados valen su precio entero
const PUSH_SPEED := 3.0 # m/s con la carretilla
## La cinta sale de al lado del kiosko y crece por tramos de hasta length metros. En su tolva cabe lo que lleva en FUNNEL_SECONDS.
const CHAINS := {
	belt = {start = Vector3(2.7, 1.2, 19.0), length = 6.0},
}
const FUNNEL_SECONDS := 60.0
const MACHINES := ["excavator", "hopper", "tracks", "belt", "belt_motor"]
const PUMP_GOODS := ["auger", "pump", "turbo_pump", "pump_power", "ship_motor", "ship_turbo", "drone"]
const CANAL_GOODS := ["hose", "charge", "blast_power", "dredge", "pipeline"]
const FROM_STAGE := {hose = 4, charge = 4, blast_power = 4, dredge = 4, pipeline = 4, grid = 3, auger = 3, turbo_pump = 3, excavator = 2, hopper = 2, tracks = 2, belt = 2, belt_motor = 2, pump = 3, pump_power = 3, ship_motor = 3, ship_turbo = 3, drone = 3, turbo_vacuum = 3, cannon = 3, quaker = 3} # antes de esa etapa se ven, pero no se venden
const HAND_TOOLS := ["vacuum", "cannon", "quaker", "auger", "hose"] # se eligen en el inventario; la pala, no
const CANNON_SECONDS := 2.5
const QUAKE_SECONDS := 4.0
## Una bomba chupa lo más alto a menos de PUMP_ZONE, y baja con la arena hasta el fondo. Se atasca de media cada CLOG_SECONDS.
const PUMPS := {pump = 1.0, turbo_pump = 3.0} # cuántas veces la fuerza de pump_power
const PUMP_ZONE := 10.0
const ON_WELL := ["pump", "turbo_pump", "charge"] # van sobre un pozo
## El canal: agua del mar que se filtra a WATER m de altura, y la marea cuando se abra la última pared.
const WATER := -11.0
const SEA := -0.4
const DREDGE_REACH := 14.0
const DREDGE_TALL := 3.0 # m sobre el agua a los que aún llega: lo de más arriba lo tiene que bajar el jugador
const DREDGE_SPEED := 6.0
const FUSE_SECONDS := 8.0
const CAMP_EDGE := 6.0 # al norte de aquí, en z, están el barco y el canal
const BLAST_REACH := 16.0 # m a los que sacude la arena, enciende otras cargas y alcanza al jugador
const WELL_DEPTH := 6.0 # m que hay que perforar para poner una bomba
const PUMP_SECONDS := 1.0 # entre tirones
const CLOG_SECONDS := 400.0
## Motores para las bombas de las bodegas, de menos a más: kg/s y vatios. Hace falta uno por bodega.
const SHIP_MOTORS := {ship_motor = {rate = 1000.0, uses = 800.0}, ship_turbo = {rate = 3000.0, uses = 2000.0}}
const DRONE_FIX_SECONDS := 30.0
const DRONE_CLEAR := 2000.0 # kg/s que aparta de la cinta
const NOWHERE := Vector3.INF
## Lo que hay en el casco.
const GATE_DEPTH := -8.0 # hasta dónde hay que cavar delante de una compuerta para que se mueva
const ENGINE := Vector3(7.0, -9.0, 2.0)
const ENGINE_PARTS := 8
const ENGINE_WATTS := 4000.0
const HOLD_CRATES := [["engine", Vector3(3.5, -15.5, -8)], ["engine", Vector3(-3.5, -15.5, -16)], ["engine", Vector3(3.5, -15.5, -24)], ["scrap", Vector3(-3.5, -15.5, -32)], ["shoe", Vector3(-3.5, -15.5, -8)], ["sofa", Vector3(3.5, -15.5, -32)]]
## Se compran por unidades y se colocan donde se quiera. watts es la potencia máxima que da; uses, la que gasta encendido.
const BUILDABLES := {
	prop = {name = "Puntal", many = "Puntales", cost = 1.0, growth = 1.0, watts = 0.0, tall = 0.0},
	panel = {name = "Panel solar", many = "Paneles", cost = 6.0, growth = 1.5, watts = 60.0, tall = 0.9},
	turbine = {name = "Molino de viento", many = "Molinos", cost = 18.0, growth = 1.5, watts = 90.0, tall = 3.0},
	lamp = {name = "Lámpara", many = "Lámparas", cost = 2.0, growth = 1.0, watts = 0.0, tall = 0.8, uses = 5.0},
	reflector = {name = "Reflector LED", many = "Reflectores LED", cost = 15.0, growth = 1.0, watts = 0.0, tall = 2.2, uses = 15.0},
	vibrator = {name = "Vibrador", many = "Vibradores", cost = 10.0, growth = 1.5, watts = 0.0, tall = 1.1, uses = 120.0},
	belt = {name = "Tramo de cinta", many = "Tramos de cinta", cost = 25.0, growth = 1.12, watts = 0.0, tall = 0.9, uses = 25.0},
	pump = {name = "Bomba de arena", many = "Bombas de arena", cost = 20_000.0, growth = 1.6, watts = 0.0, tall = 1.6, uses = 400.0},
	turbo_pump = {name = "Bomba de arena turbo", many = "Bombas turbo", cost = 90_000.0, growth = 1.6, watts = 0.0, tall = 1.6, uses = 1000.0},
	charge = {name = "Carga explosiva", many = "Cargas explosivas", cost = 15_000.0, growth = 1.0, watts = 0.0, tall = 1.0},
	ship_motor = {name = "Motor de bomba", many = "Motores de bomba", cost = 12_000.0, growth = 1.0, watts = 0.0, tall = 0.9, uses = 800.0},
	ship_turbo = {name = "Motor de bomba turbo", many = "Motores de bomba turbo", cost = 45_000.0, growth = 1.0, watts = 0.0, tall = 0.9, uses = 2000.0},
}
## parts = piezas que da si lo desmontas en vez de venderlo.
const ITEMS := {
	ducks = {name = "Patitos de goma", value = 6.0, parts = 0},
	sofa = {name = "Sofá", value = 9.0, parts = 0},
	scrap = {name = "Chatarra", value = 3.0, parts = 1},
	engine = {name = "Motor", value = 12.0, parts = 3},
	shoe = {name = "Zapato tibio", value = 20.0, parts = 0},
}
## Hallazgos del barco: asoman donde se cava al llegar a cada cantidad de RELIC_KG, en orden al azar. No dan dinero, sino una ayuda.
const RELIC_KG := [500.0, 1000.0, 1500.0]
const RELICS := {
	plate = {name = "Placa de bronce", gives = "El reciclaje te paga el 50 % en vez del 30 %, para siempre."},
	compass = {name = "Brújula del capitán", gives = "Tus próximas 10 ventas de arena valen el doble."},
	dynamo = {name = "Dinamo del barco", gives = "Tus herramientas y máquinas gastan la mitad de energía, para siempre."},
}
const PLATE_RESALE := 0.5
const COMPASS_SALES := 10 # en ventas y no en kg, para que valga la pena en cualquier etapa
const DYNAMO_SAVING := 0.5
## Lo que hay sobre la cubierta. Cada escotilla da uno de GIFTS, al azar y sin repetir.
const HATCHES: Array[Vector3] = [Vector3(0, -4.9, -8), Vector3(0, -4.9, -16), Vector3(0, -4.9, -24), Vector3(0, -4.9, -32)]
const GIFTS := {
	batteries = {name = "Baterías de emergencia", gives = "Tu batería guarda el doble, para siempre."},
	pump = {name = "Bomba de achique", gives = "La arena mojada ya no te frena ni atasca la aspiradora."},
	oil = {name = "Aceite de la sala de máquinas", gives = "La excavadora va un 25 % más rápida, para siempre."},
	spares = {name = "Caja de repuestos", gives = "Son 3 piezas: sirven para reparar la grúa de la cubierta."},
}
const OIL_SPEED := 1.25
const SPARES := 3
const CRANE := Vector3(5.8, -5.0, -20.0)
const CRANE_TALL := 6.4 # asoma por encima de la arena
const CRANE_PARTS := 5
const CRANE_SHELTER := 0.5 # parte de la tormenta que deja pasar
const DECK_CRATES := {engine = Vector3(-5.8, -4.55, -12), scrap = Vector3(5.8, -4.55, -9), shoe = Vector3(-5.8, -4.55, -27), ducks = Vector3(5.8, -4.55, -34)}
## Centro de cada contenedor enterrado. Hay uno por objeto.
const CRATE_SPOTS := [Vector3(3.9, 0.45, 1.2), Vector3(-3.9, 0.45, -1.4), Vector3(0.8, 0.45, 3.6), Vector3(-1.2, 0.45, -3.7), Vector3(1.6, 1.45, 1.0)]

var stage := 1:
	set(value):
		if value != stage:
			stage = value
			field = SandField.new(stage)
var gates := []: # compuertas abiertas
	set(value):
		gates = value
		for i: int in gates:
			field.open_gate(i)
var time := 0.0
var removed := 0.0 # kg
var money := 0.0
var parts := 0
var digs := 0
var trips := 0
var levels := _no_levels()
## Contenedores y objetos: {item, hits, pos}. Con hits > 0 es un contenedor cerrado.
var loose: Array[Dictionary] = []
var perks := [] # hallazgos recogidos
var double_sales := 0 # ventas de arena que quedan al doble
var held_item := "" # vacío: nada en la mano
var load_kg := 0.0 # arena en la carretilla
const BARROW_START := Vector3(3.0, 0.0, 9.0)
const BARROW_CAMP := Vector3(2.5, 0.0, 15.5) # donde la dejan al rescatar: ahí el suelo no se puede cavar ni se tapa
var barrow_pos := BARROW_START
var barrow_yaw := 0.0
## kind: clear, rain, warning (se acerca una tormenta) o storm. left: segundos que quedan, o de descanso si no pasa nada.
## kg y drifts: arena que le falta por devolver a la tormenta y dónde la amontona.
## clouds va hacia goal, que cambia cuando shift llega a 0. wet: humedad de la arena. Todo de 0 a 1.
var weather := {kind = "clear", left = 0.0, kg = 0.0, drifts = [], clouds = 0.1, goal = 0.1, shift = 40.0, wet = 0.0}
var placed: Array[Dictionary] = [] # {kind, pos, tall, yaw}, con pos en el suelo. Un vibrador lleva left: segundos que le quedan. Una bomba, broken, wait, fix (lo que lleva el dron) y dry: si ya no le queda arena
var stock := {prop = 0, panel = 0, turbine = 0, lamp = 0, vibrator = 0, belt = 0, reflector = 0, pump = 0, turbo_pump = 0, ship_motor = 0, ship_turbo = 0, charge = 0} # lo que lleva el jugador sin colocar
const EXCAVATOR_START := Vector3(7.0, 0.0, 16.5) # se entrega junto al kiosko
var excavator_pos := EXCAVATOR_START
var excavator_yaw := 0.0
const BOX_SPOT := Vector3(-3.4, 0.2, 9.6)
const BOX_REST := 0.2 # m del centro al suelo: está medio enterrado
var box_pos := BOX_SPOT # el contenedor que golpea desde dentro
var box_open := false
var hopper_kg := 0.0 # arena en la tolva
var pack_kg := 0.0 # arena en la bolsa de la aspiradora
var hatches := {} # escotillas abiertas: número -> lo que dio
var crane := false # reparada
var engine := false # el motor del barco, reparado
var hold_motors := ["", "", "", ""] # motor puesto en cada bodega
var hold_levers := [false, false, false, false] # palancas bajadas
var hold_wait := 0.0
var dredge_pos := Vector3(0, WATER, -46) # junto a la proa
var dredge_goal := NOWHERE # lo que está sacando
var dredge_wait := 0.0
var booms: Array[Vector3] = [] # explosiones, para la vista
var sailed := false # el mar entró y el barco flota
var wells: Array[Dictionary] = [] # pozos sin bomba: pos y depth, los m perforados
var quake := {pos = Vector3.ZERO, left = 0.0} # sacudida del martillo sísmico
var belt_kg := 0.0 # arena que la cinta aún no ha llevado
var belt_value := 0.0 # lo que pagarán por ella
var detector_seen := 0 # mayor nivel de detector que se ha tenido: venderlo y recomprarlo no entierra más contenedores
var breeze := FastNoiseLite.new()
var battery := 0.0 # julios
var grid_joules := 0.0 # lo que ha puesto la red desde la última factura
var grid_debt := 0.0 # facturas sin pagar
var last_bill := 0.0 # para anunciarla
var tool_watts := 0.0 # lo que gasta la última palada a motor, durante tool_left segundos
var tool_left := 0.0
var active := 0.0 # segundos hasta considerar quieto al jugador
var field := SandField.new(stage)
var sand: PackedByteArray: # comprimida, para guardarla
	get:
		return field.fill.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)
	set(value):
		field.replace(_unpacked(value))


func _init() -> void:
	breeze.seed = randi()
	breeze.frequency = 0.02 # cambia en cosa de un minuto
	var items := ITEMS.keys()
	items.shuffle()
	for i in CRATE_SPOTS.size():
		loose.append({item = items[i], hits = HITS_TO_OPEN, pos = CRATE_SPOTS[i]})


static func _no_levels() -> Dictionary:
	var none := {}
	for id: String in UPGRADES:
		none[id] = 0
	return none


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
	if data.stage < 1 or data.stage > STAGES.size():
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
		if not (drop is Dictionary and (ITEMS.has(drop.get("item")) or RELICS.has(drop.get("item"))) and drop.get("hits") is int and drop.get("pos") is Vector3):
			return false
	if not RELICS.has_all(data.perks):
		return false
	if not GIFTS.has_all(data.hatches.values()):
		return false
	for i: Variant in data.gates:
		if not (i is int and i >= 0 and i < SandField.GATES.size() and data.stage >= 3):
			return false
	if data.hold_motors.size() != 4 or data.hold_levers.size() != 4:
		return false
	for i in 4:
		if not (data.hold_motors[i] is String and (data.hold_motors[i] == "" or data.hold_motors[i] in SHIP_MOTORS) and data.hold_levers[i] is bool):
			return false
	for well: Variant in data.wells:
		if not (well is Dictionary and well.get("pos") is Vector3 and well.get("depth") is float):
			return false
	for kind: String in BUILDABLES:
		if not data.stock.get(kind) is int:
			return false
	for thing: Variant in data.placed:
		if not (thing is Dictionary and BUILDABLES.has(thing.get("kind")) and thing.get("pos") is Vector3 and thing.get("tall") is float and thing.get("yaw") is float):
			return false
		if thing.kind in PUMPS and not (thing.get("broken") is bool and thing.get("dry") is bool and thing.get("wait") is float and thing.get("fix") is float):
			return false
		if thing.kind == "charge" and not thing.get("fuse") is float:
			return false
	for key: String in SAVED:
		if key in ["loose", "placed", "wells"]:
			get(key).assign(data[key])
		else:
			set(key, data[key])
	for thing in placed:
		if thing.kind == "reflector": # los primeros medían 5 m y no se veía el panel
			thing.tall = BUILDABLES.reflector.tall
	_set_posts()
	_drop_box(INF) # en una partida vieja, ahí ya se pudo haber cavado
	return true


## Convierte las partidas de versiones anteriores que se pueden aprovechar.
func _upgraded(data: Dictionary) -> Dictionary:
	if data.get("version") == 2 and data.get("levels") is Dictionary: # sin clima
		data = data.merged({version = 3, weather = weather}, true)
	if data.get("version") == 3 and data.get("weather") is Dictionary: # sin nubes
		data = data.merged({version = 4, weather = weather.merged(data.weather, true)}, true)
	if data.get("version") == 4: # la arena era una rejilla de alturas, de 35 o 69 puntos de lado
		var old: Variant = data.get("sand")
		if old is PackedFloat32Array and old.size() in [35 * 35, 69 * 69] and data.get("removed") is float:
			var blocks := field.from_heights(old, roundi(sqrt(old.size())), SandField.DUNE_KG - data.removed)
			data = data.merged({version = 5, sand = blocks.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)}, true)
	if data.get("version") == 5: # sin puntales
		data = data.merged({version = 6, props = [], prop_stock = 0}, true)
	if data.get("version") == 6 and data.get("levels") is Dictionary: # sin energía
		data = data.merged({version = 7, battery = 0.0, levels = data.levels.merged({panel = 0, motor = 0})}, true)
	if data.get("version") == 7 and data.get("levels") is Dictionary and data.get("props") is Array: # el panel era una mejora fija
		var old_levels: Dictionary = data.levels.duplicate()
		var things := []
		for prop: Variant in data.props:
			things.append(prop.merged({kind = "prop"}) if prop is Dictionary else prop)
		data = data.merged({version = 8, placed = things, stock = {prop = data.get("prop_stock"), panel = old_levels.get("panel", 0), turbine = 0}}, true)
		old_levels.erase("panel")
		data.levels = old_levels
	if data.get("version") == 8 and data.get("levels") is Dictionary and data.get("stock") is Dictionary: # sin lámparas, vibradores ni detector
		data = data.merged({version = 9, levels = data.levels.merged({detector = 0}), stock = data.stock.merged({lamp = 0, vibrator = 0})}, true)
	if data.get("version") == 9: # sin etapas
		data = data.merged({version = 10, stage = 1}, true)
	if data.get("version") == 10 and data.get("levels") is Dictionary: # sin excavadora
		data = data.merged({version = 11, excavator_pos = excavator_pos, excavator_yaw = excavator_yaw, hopper_kg = hopper_kg,
			levels = data.levels.merged({excavator = 0, hopper = 0, tracks = 0})}, true)
	if data.get("version") == 11 and data.get("levels") is Dictionary: # una herramienta tenía muchos niveles; ahora, 3 mejoras y otra mejor
		var had: Dictionary = data.levels
		var now := _no_levels()
		for id: String in had:
			if id in now: # la rueda ya no existe: cada carretilla tiene su velocidad
				now[id] = mini(had[id], UPGRADES[id].max)
		_match_tool(now, "shovel", 4.0 * pow(1.35, had.get("shovel", 0)))
		_match_tool(now, "barrow", 40.0 * pow(1.4, had.get("barrow", 0)))
		if had.get("excavator", 0) > 0:
			_match_tool(now, "excavator", 150.0 * pow(1.45, had.excavator - 1))
		data = data.merged({version = 12, levels = now}, true)
	if data.get("version") == 12 and data.get("levels") is Dictionary: # sin mochila ni aspiradora
		data = data.merged({version = 13, pack_kg = pack_kg, levels = data.levels.merged({backpack = 0, vacuum = 0})}, true)
	if data.get("version") == 13 and data.get("levels") is Dictionary: # no se podían vender las herramientas
		data = data.merged({version = 14, detector_seen = data.levels.get("detector", 0)}, true)
	if data.get("version") == 14 and data.get("levels") is Dictionary and data.get("money") is float and data.get("parts") is int and data.get("pack_kg") is float: # había mochila, carretilla doble y carro: se devuelve lo pagado
		var kept: Dictionary = data.levels.duplicate()
		var back := 0.0
		for gone: Array in [["backpack", 6.0, 8.1, 1.35], ["double_barrow", 18.0, 9.0, 1.3], ["cart", 45.0, 15.0, 1.3]]: # precio, primera mejora y subida
			for level: int in kept.get(gone[0], 0):
				back += gone[1] if level == 0 else gone[2] * pow(gone[3], level - 1)
		if kept.get("vacuum", 0) > 0 and kept.get("backpack", 0) > 0:
			back -= 6.0 # la bolsa ya va en el precio de la aspiradora
		var bag: float = data.pack_kg
		if kept.get("vacuum", 0) == 0: # sin bolsa, su arena se vende
			back += bag * PRICE
			bag = 0.0
		data = data.merged({version = 15, money = data.money + back, parts = data.parts + (2 if kept.get("cart", 0) > 0 else 0), pack_kg = bag}, true)
		for id in ["backpack", "double_barrow", "cart"]:
			kept.erase(id)
		data.levels = kept
	if data.get("version") == 15: # sin hallazgos del barco
		data = data.merged({version = 16, perks = [], double_sales = 0}, true)
	if data.get("version") == 16 and data.get("levels") is Dictionary and data.get("money") is float: # había tres excavadoras: queda una, que cava al menos lo mismo
		var kept: Dictionary = data.levels.duplicate()
		var digs_kg := 0.0
		var back := 0.0
		for old: Array in [["excavator", 150.0, 1.25, 40.0, 1.6], ["excavator_medium", 400.0, 1.25, 300.0, 1.5], ["excavator_large", 1000.0, 1.3, 1800.0, 1.5]]: # kg, factor, precio y subida
			if kept.has("excavator_large") and kept.get(old[0], 0) > 0:
				if digs_kg > 0.0: # la anterior se recicla
					data = data.merged({money = data.money + back}, true)
				digs_kg = old[1] * pow(old[2], kept[old[0]] - 1)
				back = 0.0
				for level: int in kept[old[0]]:
					back += old[3] * pow(old[4], level) * RESALE
		if digs_kg > 0.0:
			_match_tool(kept, "excavator", digs_kg)
		kept.erase("excavator_medium")
		kept.erase("excavator_large")
		data = data.merged({version = 17, levels = kept}, true)
	if data.get("version") == 17 and data.get("levels") is Dictionary and data.get("stock") is Dictionary: # sin cinta
		data = data.merged({version = 18, belt_kg = 0.0, belt_value = 0.0, levels = data.levels.merged({belt_motor = 0}), stock = data.stock.merged({belt = 0})}, true)
	if data.get("version") == 18 and data.get("loose") is Array: # la cubierta estaba vacía
		data = data.merged({version = 19, hatches = {}, crane = false, loose = data.loose + (_deck_crates() if data.get("stage") == 2 else [])}, true)
	if data.get("version") == 19 and data.get("stock") is Dictionary: # sin reflectores
		data = data.merged({version = 20, stock = data.stock.merged({reflector = 0})}, true)
	if data.get("version") == 20 and data.get("stock") is Dictionary and data.get("levels") is Dictionary: # sin casco
		data = data.merged({version = 21, gates = [], engine = false, stock = data.stock.merged({rail = 0}), levels = data.levels.merged({turbo_vacuum = 0, cannon = 0, quaker = 0, train = 0, wagons = 0, loader = 0, drone = 0})}, true)
	if data.get("version") == 21 and data.get("stock") is Dictionary and data.get("levels") is Dictionary and data.get("placed") is Array and data.get("money") is float: # había un tren: se devuelve lo pagado
		var kept: Dictionary = data.levels.duplicate()
		var bag: Dictionary = data.stock.duplicate()
		var rails: Array = data.placed.filter(func(thing: Variant) -> bool: return thing is Dictionary and thing.get("kind") == "rail")
		var back: float = 250.0 * (rails.size() + bag.get("rail", 0)) + 6000.0 * kept.get("train", 0)
		for gone: Array in [["wagons", 20_000.0], ["loader", 15_000.0]]:
			for level: int in kept.get(gone[0], 0):
				back += gone[1] * pow(5.0, level)
		for id in ["train", "wagons", "loader"]:
			kept.erase(id)
		bag.erase("rail")
		data = data.merged({version = 22, money = data.money + back, levels = kept.merged({pump_power = 0, auger = 0}), stock = bag.merged({pump = 0, turbo_pump = 0, ship_motor = 0, ship_turbo = 0}),
			placed = data.placed.filter(func(thing: Variant) -> bool: return not (thing in rails)), hold_motors = hold_motors, hold_levers = hold_levers, wells = []}, true)
	if data.get("version") == 22 and data.get("levels") is Dictionary and data.get("money") is float: # sin red eléctrica
		var kept: Dictionary = data.levels.merged({grid = 0})
		for level: int in kept.get("tarp", 0): # había una lona: se devuelve lo pagado
			data.money += 3.0 * pow(1.7, level)
		kept.erase("tarp")
		data = data.merged({version = 23, levels = kept, grid_joules = 0.0, grid_debt = 0.0}, true)
	if data.get("version") == 23 and data.get("levels") is Dictionary and data.get("stock") is Dictionary: # sin etapa 4
		data = data.merged({version = 24, levels = data.levels.merged({hose = 0, blast_power = 0, dredge = 0, pipeline = 0}), stock = data.stock.merged({charge = 0}), dredge_pos = dredge_pos, sailed = false}, true)
	if data.get("version") == 24 and data.get("stage") is int: # sin el contenedor que golpea
		data = data.merged({version = 25, box_pos = BOX_SPOT, box_open = data.stage > 1}, true)
	return data


## Pone en into la primera herramienta de la línea de id que llega a value, y las anteriores al máximo.
func _match_tool(into: Dictionary, id: String, value: float) -> void:
	while true:
		for level in range(1 if id in FROM_NOTHING else 0, UPGRADES[id].max + 1):
			into[id] = level
			if effect(id, level) >= value * 0.99:
				return
		id = _next(id)
		if not id:
			return


## Vacía si los datos no son válidos.
func _unpacked(data: PackedByteArray) -> PackedFloat32Array:
	if data.is_empty():
		return PackedFloat32Array()
	return data.decompress(field.fill.size() * 4, FileAccess.COMPRESSION_ZSTD).to_float32_array()


## Devuelve el cambio de clima de este instante: rain, warning, storm, rain_over, storm_over, o vacío.
func tick(delta: float) -> String:
	time += delta
	active -= delta
	tool_left -= delta
	_tick_sky(delta)
	if active > 0.0 or stage > 1: # en la etapa 1, con el jugador quieto nada avanza; después hay máquinas que gastan sin él
		battery = clampf(battery + (power() - _lamps_use()) * delta, 0.0, battery_size())
	var event := _tick_weather(delta)
	if _run_grid(delta) and not event:
		event = "bill"
	if absf(field.wetness - weather.wet) > 0.03 or weather.wet in [0.0, 1.0] and field.wetness != weather.wet:
		field.wetness = weather.wet
	_run_vibrators(delta)
	_run_belt(delta)
	_run_pumps(delta)
	_run_charges(delta)
	_run_dredge(delta)
	_run_drone(delta)
	if quake.left > 0.0:
		quake.left -= delta
		if field.step % 5 == 0: # cada sacudida dura 10 pasos
			field.shake(quake.pos, stat("quaker"))
	field.settle()
	_drop_loose(delta)
	_drop_placed(delta)
	_drop_excavator(delta)
	_drop_box(delta)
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


## Luz que llega al suelo, de 0 a 1. Carga la batería.
func sunlight() -> float:
	return maxf(0.0, sun_height()) * (1.0 - 0.75 * weather.clouds) * (0.4 if weather.kind == "storm" else 1.0)


## Viento, de 0 a 1. Va y viene sin horario, de día y de noche; en la tormenta sopla del todo.
func wind() -> float:
	if weather.kind == "storm":
		return 1.0
	return clampf(0.45 + breeze.get_noise_1d(time) * 0.9 + (0.2 if weather.kind != "clear" else 0.0), 0.0, 1.0)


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
			weather.kg = (removed - _stage_start()) * randf_range(STORM_SHARE.x, STORM_SHARE.y) * (CRANE_SHELTER if crane else 1.0)
			weather.kg = minf(weather.kg, STORM_MAX)
			weather.drifts = field.dug_spots(6)
	return kind


## La tormenta devuelve arena a lo cavado.
func _blow(seconds: float) -> void:
	if weather.left <= 0.0:
		return
	var kg: float = weather.kg * seconds / weather.left
	weather.kg -= kg
	for spot: Vector3 in weather.drifts:
		removed = maxf(_stage_start(), removed - field.pile(spot, kg / weather.drifts.size()))


## El viento deja a la vista un contenedor en el suelo, alrededor de la duna.
func _uncover_crate() -> void:
	for attempt in 20:
		var angle := randf() * TAU
		var pos := Vector3(sin(angle), 0, cos(angle)) * randf_range(9.5, 11.5)
		pos.y = field.surface(pos) + CRATE_HALF
		var free := Vector2(pos.x - barrow_pos.x, pos.z - barrow_pos.z).length() > 2.5 and pos.distance_to(box_pos) > 2.5
		for drop in loose:
			free = free and drop.pos.distance_to(pos) > 2.0
		if free:
			loose.append({item = ITEMS.keys().pick_random(), hits = HITS_TO_OPEN, pos = pos})
			return


## Contenedores hondos, fuera de la duna: sin el detector no hay forma de saber dónde están.
func _bury_crates() -> void:
	var left := CRATES_PER_DETECTOR
	for attempt in 400:
		var pos := field.origin + Vector3(randf_range(1.5, SandField.NX * field.cell - 1.5), 0, randf_range(1.5, SandField.NZ * field.cell - 1.5))
		var free := Vector2(pos.x, pos.z).length() > SandField.RADIUS + 1.0 and field.surface(pos) > -0.3
		for drop in loose:
			free = free and Vector2(drop.pos.x - pos.x, drop.pos.z - pos.z).length() > 2.5
		if free:
			pos.y = -randf_range(1.0, 2.6)
			loose.append({item = ITEMS.keys().pick_random(), hits = HITS_TO_OPEN, pos = pos})
			left -= 1
			if left == 0:
				return


## Señal del detector, de 0 a 1, según lo cerca que esté un contenedor enterrado. No dice a qué hondura.
func metal_near(point: Vector3) -> float:
	var best := 0.0
	for drop in loose:
		if drop.hits > 0 and field.surface(drop.pos) > drop.pos.y + CRATE_HALF and stat("detector") > 0.0:
			best = maxf(best, 1.0 - Vector2(drop.pos.x - point.x, drop.pos.z - point.z).length() / stat("detector"))
	return best


# --- Cavar y llevar arena ---

## Efecto de una mejora, en la unidad que indica UPGRADES.
func effect(id: String, level: int) -> float:
	if id in FROM_NOTHING:
		return UPGRADES[id].base * pow(UPGRADES[id].factor, level - 1) if level > 0 else 0.0
	return UPGRADES[id].base * pow(UPGRADES[id].factor, level)


## La herramienta que sustituye a id, o vacío.
func _next(id: String) -> String:
	for other: String in UPGRADES:
		if UPGRADES[other].get("replaces") == id:
			return other
	return ""


## La mejor que se tiene en la línea de id, o id si no se tiene ninguna. Se puede tener una sin las anteriores.
func best(id: String) -> String:
	var found := id
	var next := _next(id)
	while next:
		if levels[next] > 0:
			found = next
		next = _next(next)
	return found


func has(id: String) -> bool:
	return stat(id) > 0.0


## Efecto actual de la línea de id: stat("shovel") son los kg de la mejor pala.
func stat(id: String) -> float:
	id = best(id)
	return effect(id, levels[id])


## Qué lugar ocupa en su línea la herramienta que se usa: 0, 1 o 2.
func tier(id: String) -> int:
	var used := best(id)
	var place := 0
	while id != used:
		id = _next(id)
		place += 1
	return place


## Kg por palada ahora mismo: mojada, la arena pesa más.
func shovel_kg() -> float:
	return stat("shovel") * _wet_share()


## Parte de la palada que se saca, según lo mojada que esté la arena.
func _wet_share() -> float:
	return 1.0 if has_gift("pump") else lerpf(1.0, RAIN_DIG, weather.wet)


## Vatios que darían todos los paneles, los molinos y el motor del barco a plena potencia.
func power_size() -> float:
	var total := ENGINE_WATTS if engine else 0.0
	for thing in placed:
		total += BUILDABLES[thing.kind].watts
	return total


func battery_size() -> float:
	return power_size() * BATTERY_SECONDS * (2.0 if has_gift("batteries") else 1.0) + (GRID_RESERVE if has("grid") else 0.0)


## Vatios que da ahora mismo un panel o un molino.
func watts(thing: Dictionary) -> float:
	if thing.kind == "prop" or buried(thing):
		return 0.0
	return BUILDABLES[thing.kind].watts * (sunlight() if thing.kind == "panel" else wind())


func power() -> float:
	var total := ENGINE_WATTS if engine else 0.0
	for thing in placed:
		total += watts(thing)
	return total


## Vatios que se están gastando ahora mismo.
func using() -> float:
	var total := _lamps_use() + (tool_watts if tool_left > 0.0 else 0.0)
	for thing in placed:
		if vibrating(thing):
			total += BUILDABLES.vibrator.uses
	for thing in placed:
		total += BUILDABLES[thing.kind].uses * _saving() if thing.kind in PUMPS and pump_trouble(thing) == "" else 0.0
	for i in 4:
		total += SHIP_MOTORS[hold_motors[i]].uses * _saving() if hold_pumping(i) else 0.0
	total += tool_use("dredge") if dredge_goal != NOWHERE and dredge_trouble() == "" else 0.0
	total += tool_use("drone") if drone_job() != NOWHERE else 0.0
	return total + (belt_watts() if belt_running() else 0.0)


# --- Red eléctrica ---

func grid_on() -> bool:
	return has("grid") and grid_debt <= 0.0


## La próxima factura: el cargo fijo y lo gastado desde la última.
func grid_bill() -> float:
	return (GRID_FEE if grid_on() else 0.0) + grid_joules * UPGRADES.grid.base / 1000.0


## La red pone solo lo que falta: antes se gasta lo de los paneles y los molinos. Cobra una vez al día; si no alcanza
## el dinero, se corta hasta saldar la deuda. Devuelve true si ha llegado la factura.
func _run_grid(delta: float) -> bool:
	if grid_debt > 0.0:
		var paid := minf(money, grid_debt)
		money -= paid
		grid_debt -= paid
	if grid_on() and battery < GRID_RESERVE:
		grid_joules += GRID_RESERVE - battery
		battery = GRID_RESERVE
	var day := START_HOUR - GRID_BILL_HOUR + time / DAY_SECONDS
	if floori(day) == floori(day - delta / DAY_SECONDS) or grid_bill() <= 0.0:
		return false
	last_bill = grid_bill()
	grid_joules = 0.0
	var paid := minf(money, last_bill)
	money -= paid
	grid_debt += last_bill - paid
	return true


## Vatios que gasta una herramienta mientras cava, o 0.
func tool_use(id: String) -> float:
	if not UPGRADES[id].has("energy"):
		return UPGRADES[id].get("watts", 0.0) * _saving()
	return tool_energy(id) / (DIG_SECONDS / effect(id, maxi(1, levels[id])) if id == "motor" else {cannon = CANNON_SECONDS, quaker = QUAKE_SECONDS}.get(id, SCOOP_SECONDS))


## Julios por palada.
func tool_energy(id: String) -> float:
	return UPGRADES[id].energy * pow(UPGRADES[id].get("energy_growth", 1.0), maxi(0, levels[id] - 1)) * _saving()


func _saving() -> float:
	return DYNAMO_SAVING if "dynamo" in perks else 1.0


func _spend(id: String, seconds: float) -> void:
	battery -= tool_energy(id)
	tool_watts = tool_use(id)
	tool_left = seconds + 0.1


## Una lámpara o un reflector se enciende solo de noche o bajo techo, si queda batería.
func lit(thing: Dictionary) -> bool:
	return thing.kind in LIGHTS and battery > 0.0 and _in_the_dark(thing)


func dark() -> bool:
	return sunlight() < DARK


func _in_the_dark(thing: Dictionary) -> bool:
	return dark() or field.ceiling_above(thing.pos + Vector3(0, thing.tall, 0)) > -INF


func _lamps_use() -> float:
	var total := 0.0
	for thing in placed:
		if lit(thing):
			total += BUILDABLES[thing.kind].uses
	return total


func vibrating(thing: Dictionary) -> bool:
	return thing.get("left", 0.0) > 0.0 and battery > 0.0


func _run_vibrators(delta: float) -> void:
	for thing in placed:
		if vibrating(thing):
			thing.left -= delta
			battery = maxf(0.0, battery - BUILDABLES.vibrator.uses * delta)
			field.shake(thing.pos)


func buried(thing: Dictionary) -> bool:
	return field.surface(thing.pos) > thing.pos.y + thing.tall


## Cuántas veces más rápido se cava ahora mismo: con motor y carga, o a mano.
func dig_speed() -> float:
	return stat("motor") if levels.motor > 0 and battery >= tool_energy("motor") else 1.0


func barrow_full() -> bool:
	return load_kg >= stat("barrow") - 0.01


func barrow_near(point: Vector3) -> bool:
	return Vector2(point.x - barrow_pos.x, point.z - barrow_pos.z).length() <= BARROW_REACH


## La bolsa viene con la aspiradora y crece con sus mejoras.
func pack_size() -> float:
	var id := best("vacuum")
	return bag_size(id, levels[id])


func bag_size(id: String, level: int) -> float:
	return UPGRADES[id].bag * pow(UPGRADES[id].factor, level - 1) if level > 0 else 0.0


func pack_full() -> bool:
	return pack_kg >= pack_size() - 0.01


## Adónde va lo que se cave en ese punto: "barrow" si está cerca y le cabe, si no "pack", la bolsa, o vacío.
func store_for(point: Vector3) -> String:
	if barrow_near(point) and not barrow_full():
		return "barrow"
	return "" if pack_full() else "pack"


## Saca hasta kg de arena y la guarda donde toque. Devuelve los kg.
func _dig_into_store(point: Vector3, kg: float) -> float:
	var store := store_for(point)
	if not store:
		return 0.0
	if store == "barrow":
		kg = _take_out(point, minf(kg, stat("barrow") - load_kg))
		load_kg += kg
	else:
		kg = _take_out(point, minf(kg, pack_size() - pack_kg))
		pack_kg += kg
	return kg


## Vacía la bolsa en la carretilla, hasta donde quepa.
func pour_pack() -> void:
	var kg := clampf(stat("barrow") - load_kg, 0.0, pack_kg) # puede llevar de más si se vendieron sus mejoras
	pack_kg -= kg
	load_kg += kg


## Por qué no se puede aspirar ahora, o vacío.
func vacuum_trouble() -> String:
	if weather.wet > CLOG_WET and not has_gift("pump"):
		return tr("La arena mojada atasca la aspiradora")
	return tr("La aspiradora no tiene batería") if battery <= 0.0 else ""


## Aspira durante unos instantes. Devuelve los kg.
func suck(point: Vector3, seconds: float) -> float:
	if not has("vacuum") or vacuum_trouble():
		return 0.0
	var before := digs
	var kg := _dig_into_store(point, stat("vacuum") * seconds)
	digs = before # no son paladas
	if kg > 0.0:
		tool_watts = tool_use(best("vacuum"))
		tool_left = seconds + 0.1
		battery = maxf(0.0, battery - tool_watts * seconds)
	return kg


## Echa una palada a la carretilla o a la bolsa. Devuelve los kg.
func dig(point: Vector3) -> float:
	var kg := _dig_into_store(point, shovel_kg())
	if kg > 0.0 and dig_speed() > 1.0:
		_spend("motor", DIG_SECONDS)
	return kg


## Un cañonazo lanza la arena al desierto: cuenta para la etapa, pero no se vende. Devuelve los kg.
func blast(point: Vector3) -> float:
	if not has("cannon") or battery < tool_energy("cannon"):
		return 0.0
	var kg := _take_quietly(point, stat("cannon"))
	if kg > 0.0:
		_spend("cannon", CANNON_SECONDS)
	return kg


## Golpea el suelo: las cuestas de alrededor se desmoronan durante unos segundos.
func hammer(point: Vector3) -> bool:
	if not has("quaker") or battery < tool_energy("quaker"):
		return false
	quake = {pos = point, left = QUAKE_SECONDS}
	_spend("quaker", QUAKE_SECONDS)
	return true


## Como _take_out(), sin que cuente como palada del jugador.
func _take_quietly(point: Vector3, kg: float) -> float:
	var before := digs
	kg = _take_out(point, kg)
	digs = before
	return kg


func _take_out(point: Vector3, kg: float) -> float:
	var dug := field.dig(point, kg)
	if dug.x > 0.0:
		removed += dug.y # la arena de fuera de la zona se vende, pero no cuenta para la etapa
		digs += 1
		_reveal_relic(point)
	return dug.x


## Saca un hallazgo si toca, de uno en uno: el siguiente espera a que se recoja el anterior.
func _reveal_relic(point: Vector3) -> void:
	if perks.size() == RELIC_KG.size() or removed < RELIC_KG[perks.size()] or loose.any(func(drop: Dictionary) -> bool: return drop.item in RELICS):
		return
	var left := RELICS.keys().filter(func(id: String) -> bool: return id not in perks)
	loose.append({item = left.pick_random(), hits = 0, pos = point + Vector3(0, CRATE_HALF, 0)})


# --- Excavadora ---

## Kg que caben: la tolva se mide en paladas de la excavadora que se tenga.
func hopper_size() -> float:
	return stat("hopper") * maxf(1.0, stat("excavator"))


func hopper_full() -> bool:
	return hopper_kg >= hopper_size() - 0.01


func scoop_energy() -> float:
	return tool_energy("excavator")


## Una palada de la excavadora a su tolva. Devuelve los kg.
func scoop(point: Vector3) -> float:
	if not has("excavator") or hopper_full():
		return 0.0
	var kg := _take_out(point, minf(stat("excavator") * _wet_share(), hopper_size() - hopper_kg))
	if kg > 0.0 and battery >= scoop_energy():
		_spend("excavator", SCOOP_SECONDS)
	hopper_kg += kg
	return kg


## Sin batería sigue cavando, pero mucho más despacio: nunca deja al jugador sin poder seguir.
func scoop_seconds() -> float:
	return SCOOP_SECONDS if battery >= scoop_energy() else SCOOP_SECONDS_FLAT


func excavator_buried() -> bool:
	return field.inside(excavator_pos + Vector3(0, 1.2, 0))


## Si se cava debajo, baja; si le cae arena encima, se queda enterrada.
func _drop_excavator(delta: float) -> void:
	var ground := field.ground_at(excavator_pos + Vector3(0, 0.3, 0))
	if excavator_pos.y > ground + 0.05:
		excavator_pos.y = move_toward(excavator_pos.y, ground, delta * 4.0)


func sell_hopper() -> float:
	var earned := _sell(hopper_kg)
	hopper_kg = 0.0
	return earned


## La arena sepultó al jugador, o pidió que lo saquen. Vuelve con la carretilla y la excavadora, y lo que llevaran:
## enterradas o en un hoyo, podría no haber forma de sacarlas. Devuelve lo que paga.
func rescue() -> float:
	barrow_pos = BARROW_CAMP
	barrow_yaw = 0.0
	excavator_pos = EXCAVATOR_START
	excavator_yaw = 0.0
	var fee := money * RESCUE_SHARE
	money -= fee
	return fee


func sell_pack() -> float:
	var earned := _sell(pack_kg)
	pack_kg = 0.0
	return earned


## Vende la arena de la carretilla y de la bolsa. Devuelve el dinero.
func sell_sand() -> float:
	var earned := _sell(load_kg + pack_kg)
	load_kg = 0.0
	pack_kg = 0.0
	return earned


func _sell(kg: float) -> float:
	var earned := _price(kg)
	money += earned
	return earned


## Cierra una venta y devuelve lo que vale. El dinero llega ahora o, por la cinta, poco a poco.
func _price(kg: float) -> float:
	var earned := sand_value(kg)
	if kg > 0.0:
		trips += 1
		double_sales = maxi(0, double_sales - 1)
	return earned


## Lo que pagarían ahora por esa arena.
func sand_value(kg: float) -> float:
	return kg * PRICE * (2.0 if double_sales > 0 else 1.0)


func goal() -> float:
	return STAGES[stage - 1].goal


## Kg quitados con los que empezó esta etapa.
func _stage_start() -> float:
	return STAGES[stage - 2].goal if stage > 1 else 0.0


func stage_done() -> bool:
	return removed >= goal()


## Lo siguiente que aprender, o vacío si ya no hace falta guía. Sale de la partida, así que da igual el orden.
func guide_step() -> String:
	if stage > 1 or stage_done() or levels.values().any(func(level: int) -> bool: return level > 0):
		return ""
	if digs == 0:
		return "dig"
	if trips == 0:
		return "sell" if barrow_full() else "fill"
	return "buy" if UPGRADES.keys().any(can_buy) else "save"


## Lo que cuesta la mejora más barata.
func cheapest() -> float:
	return UPGRADES.keys().filter(func(id: String) -> bool: return not locked(id)).map(cost).min()


func can_advance() -> bool:
	return stage_done() and stage < STAGES.size()


## Amplía el terreno alrededor de lo ya cavado. Lo demás se conserva: dinero, mejoras, objetos y cosas colocadas.
func next_stage() -> void:
	var old := field
	stage += 1
	for i: int in gates:
		field.open_gate(i)
	field.grow(old)
	_set_posts()
	if stage == 2:
		loose.append_array(_deck_crates())
	elif stage == 3:
		for crate: Array in HOLD_CRATES:
			loose.append({item = crate[0], hits = HITS_TO_OPEN, pos = crate[1]})


# --- Cubierta ---

static func _deck_crates() -> Array[Dictionary]:
	var crates: Array[Dictionary] = []
	for item: String in DECK_CRATES:
		crates.append({item = item, hits = HITS_TO_OPEN, pos = DECK_CRATES[item]})
	return crates


## En la etapa 3 las bodegas quedan abiertas y las escotillas pasan a los pasillos que las separan.
func hatch_spot(i: int) -> Vector3:
	return HATCHES[i] + Vector3(0, 0, 4.0 if stage >= 3 else 0.0)


func has_gift(id: String) -> bool:
	return id in hatches.values()


## Abre una escotilla y devuelve lo que da, o vacío si ya estaba abierta.
func open_hatch(i: int) -> String:
	if hatches.has(i):
		return ""
	var gift: String = GIFTS.keys().filter(func(id: String) -> bool: return not has_gift(id)).pick_random()
	hatches[i] = gift
	if gift == "spares":
		parts += SPARES
	return gift


## Si se ha quitado la arena que tapa su base.
func crane_free() -> bool:
	return field.surface(CRANE - Vector3(1.2, 0, 0)) < CRANE.y + 2.0


func repair_crane() -> bool:
	if crane or not crane_free() or parts < CRANE_PARTS:
		return false
	parts -= CRANE_PARTS
	crane = true
	return true


func drive_speed() -> float:
	return stat("tracks") * (OIL_SPEED if has_gift("oil") else 1.0)


# --- Cinta ---

## Los tramos de la cinta, desde el kiosko hasta la punta.
func chain(kind: String) -> Array[Dictionary]:
	return placed.filter(func(thing: Dictionary) -> bool: return thing.kind == kind)


## Por dónde pasa, del kiosko a la punta.
func chain_points(kind: String) -> Array[Vector3]:
	var points: Array[Vector3] = [CHAINS[kind].start]
	for thing in chain(kind):
		points.append(thing.pos + Vector3(0, thing.tall, 0))
	return points


## Dónde la tapa la arena, empezando por el kiosko, o NOWHERE.
func chain_block(kind: String) -> Vector3:
	var points := chain_points(kind)
	for i in points.size() - 1:
		var block := _blocked(points[i], points[i + 1], false) # al bajar, un tramo puede rozar el barco: no hay nada que apartar
		if block != NOWHERE:
			return block
	return NOWHERE


func _blocked(from: Vector3, to: Vector3, by_ship := true) -> Vector3:
	var steps := maxi(5, ceili(from.distance_to(to)))
	for i in range(1, steps + 1):
		var point := from.lerp(to, i / float(steps))
		if field.covers(point) or by_ship and field.surface(point) > point.y:
			return point
	return NOWHERE


func belt() -> Array[Dictionary]:
	return chain("belt")


func belt_watts() -> float:
	return belt().size() * BUILDABLES.belt.uses * _saving()


func funnel_size() -> float:
	return stat("belt_motor") * FUNNEL_SECONDS


## Por qué está parada, o vacío.
func belt_trouble() -> String:
	if chain_block("belt") != NOWHERE:
		return tr("La arena tapa la cinta")
	return tr("La cinta no tiene batería") if battery <= 0.0 else ""


func belt_running() -> bool:
	return belt_kg > 0.0 and belt_trouble() == ""


## Lleva arena a vender. Sigue aunque el jugador esté quieto, mientras tenga carga, batería y el paso libre.
func _run_belt(delta: float) -> void:
	if not belt_running():
		return
	var kg := minf(belt_kg, stat("belt_motor") * delta)
	var earned := belt_value * kg / belt_kg
	money += earned
	belt_value -= earned
	belt_kg -= kg
	battery = maxf(0.0, battery - belt_watts() * kg / stat("belt_motor"))


## Arena que se puede descargar ahora: la de la excavadora; la de la carretilla y la bolsa; o la de la bolsa sola.
func carried_sand(driving: bool, pushing: bool) -> float:
	return hopper_kg if driving else pack_kg + (load_kg if pushing else 0.0)


## Descarga en la cinta lo que quepa, en la tolva o en cualquier tramo. Devuelve los kg.
func feed_belt(driving: bool, pushing: bool) -> float:
	var kg := minf(carried_sand(driving, pushing), funnel_size() - belt_kg)
	if kg <= 0.0:
		return 0.0
	if driving:
		hopper_kg -= kg
	else:
		var from_pack := minf(pack_kg, kg)
		pack_kg -= from_pack
		load_kg -= kg - from_pack
	belt_value += _price(kg)
	belt_kg += kg
	return kg


## Recoge el tramo de la punta. Con el último se cobra lo que quedara en la tolva.
func take_belt() -> void:
	take(belt()[-1])
	if belt().is_empty():
		money += belt_value
		belt_value = 0.0
		belt_kg = 0.0


# --- Bombas ---

## Por qué está parada una bomba de fuera, o vacío.
func pump_trouble(thing: Dictionary) -> String:
	if thing.broken:
		return tr("Bomba atascada")
	if battery <= 0.0:
		return tr("La bomba no tiene batería")
	return tr("Aquí ya no queda arena: ponla en otro sitio") if thing.dry else ""


func pump_rate(kind: String) -> float:
	return stat("pump_power") * PUMPS[kind] * pipe_share()


## Con la tubería al mar las bombas sacan más. Lo de más no se vende.
func pipe_share() -> float:
	return maxf(1.0, stat("pipeline"))


## Kg por segundo que sacan ahora mismo todas las bombas, las de fuera y las del barco.
func pumping() -> float:
	var total := 0.0
	for thing in placed:
		if thing.kind in PUMPS and pump_trouble(thing) == "":
			total += pump_rate(thing.kind)
	for i in 4:
		if hold_pumping(i):
			total += SHIP_MOTORS[hold_motors[i]].rate
	return total


## Lo más alto que alcanza una bomba y cuenta para la etapa, o NOWHERE. Lo de dentro del casco es de las bombas del barco.
func _pump_spot(from: Vector3) -> Vector3:
	var steps := int(PUMP_ZONE / field.cell)
	var high := field.origin.y + 1.0
	var spot := NOWHERE
	var home := field.column(from)
	if home < 0:
		return spot
	var cx := home % SandField.NX
	var cz := home / SandField.NX
	for z in range(maxi(0, cz - steps), mini(SandField.NZ, cz + steps + 1)):
		for x in range(maxi(0, cx - steps), mini(SandField.NX, cx + steps + 1)):
			var c := z * SandField.NX + x
			var top := field.top(c)
			if top <= high or (x - cx) * (x - cx) + (z - cz) * (z - cz) > steps * steps:
				continue
			var at := field.center_of(c)
			if field.in_zone(at) and not SandField.DECK.has_point(at):
				high = top
				spot = Vector3(at.x, top - 0.05, at.y)
	return spot


## Lo más alto de una bodega, o NOWHERE si está vacía.
func _hold_spot(i: int) -> Vector3:
	var hold := SandField.HOLDS[i]
	var high := SandField.HOLD_FLOOR + 0.2
	var spot := NOWHERE
	for z in int(hold.size.y):
		for x in int(hold.size.x):
			var at := Vector3(hold.position.x + x + 0.5, 0, hold.position.y + z + 0.5)
			var top := field.surface(at)
			if top > high:
				high = top
				spot = Vector3(at.x, top - 0.05, at.z)
	return spot


## Las bombas sacan arena y la venden. Siguen aunque el jugador esté quieto, mientras no les falte nada.
func _run_pumps(delta: float) -> void:
	for thing in placed:
		if thing.kind not in PUMPS:
			continue
		thing.wait -= delta
		if thing.wait > 0.0 or thing.broken or battery <= 0.0:
			continue
		thing.wait = PUMP_SECONDS
		var spot := _pump_spot(thing.pos)
		thing.dry = spot == NOWHERE
		if thing.dry:
			continue
		_pump_out(spot, pump_rate(thing.kind), BUILDABLES[thing.kind].uses, 1.0 / pipe_share())
		if randf() < PUMP_SECONDS / CLOG_SECONDS:
			thing.broken = true
	hold_wait -= delta
	if hold_wait > 0.0:
		return
	hold_wait = PUMP_SECONDS
	for i in 4:
		if hold_pumping(i):
			var spot := _hold_spot(i)
			if spot == NOWHERE:
				hold_levers[i] = false # vacía: la palanca salta sola
			else:
				_pump_out(spot, SHIP_MOTORS[hold_motors[i]].rate, SHIP_MOTORS[hold_motors[i]].uses)


## El pozo que hay junto a ese punto, o vacío.
func well_near(point: Vector3) -> Dictionary:
	for well in wells:
		if well.pos.distance_to(point) < 1.6:
			return well
	return {}


## Si ahí se puede empezar un pozo: al aire libre, fuera del barco y con sitio para la bomba.
func _well_spot(point: Vector3) -> Dictionary:
	var top := field.surface(point)
	return _fit_spot("pump", Vector3(point.x, top + 0.05, point.z)) if point.y > top - 1.0 and not SandField.DECK.has_point(Vector2(point.x, point.z)) else {}


## Por qué no se puede perforar ahí, o vacío.
func drill_trouble(point: Vector3) -> String:
	if battery <= 0.0:
		return tr("La barrena no tiene batería")
	var well := well_near(point)
	if well:
		return tr("Pozo listo: elige una bomba y ponla aquí") if well.depth >= WELL_DEPTH else ""
	return "" if _well_spot(point) else tr("Aquí no cabe un pozo")


## Perfora un rato. Al acabar los WELL_DEPTH metros, el pozo admite una bomba.
func drill(point: Vector3, seconds: float) -> bool:
	if not has("auger") or drill_trouble(point):
		return false
	var well := well_near(point)
	if not well:
		wells = wells.filter(func(old: Dictionary) -> bool: return old.depth >= WELL_DEPTH) # los que dejó a medias se cierran
		well = {pos = _well_spot(point).pos, depth = 0.0}
		wells.append(well)
	well.depth = minf(WELL_DEPTH, well.depth + stat("auger") * seconds)
	tool_watts = tool_use("auger")
	tool_left = seconds + 0.1
	battery = maxf(0.0, battery - tool_watts * seconds)
	return true


func _pump_out(spot: Vector3, rate: float, watts_: float, sold := 1.0) -> void:
	money += _take_quietly(spot, rate * PUMP_SECONDS) * PRICE * sold # no gasta las ventas al doble de la brújula
	battery = maxf(0.0, battery - watts_ * _saving() * PUMP_SECONDS)


func unclog(thing: Dictionary) -> void:
	thing.broken = false
	thing.fix = 0.0


func hold_pumping(i: int) -> bool:
	return hold_levers[i] and hold_motors[i] != "" and battery > 0.0


## Kg que le quedan a una bodega.
func hold_kg(i: int) -> float:
	var sum := 0.0
	for c in SandField.NX * SandField.NZ:
		if SandField.HOLDS[i].has_point(field.center_of(c)):
			for y in SandField.NY:
				sum += field.fill[c * SandField.NY + y]
	return sum * field.kg_per_block


## El mejor motor que lleva encima y mejora el de esa bodega, o vacío.
func motor_for(i: int) -> String:
	if stock.ship_turbo > 0 and hold_motors[i] != "ship_turbo":
		return "ship_turbo"
	return "ship_motor" if stock.ship_motor > 0 and hold_motors[i] == "" else ""


## Pone el motor; el que hubiera vuelve al inventario.
func install_motor(i: int) -> bool:
	var motor := motor_for(i)
	if not motor:
		return false
	stock[motor] -= 1
	if hold_motors[i]:
		stock[hold_motors[i]] += 1
	hold_motors[i] = motor
	return true


func pull_lever(i: int) -> void:
	if hold_motors[i]:
		hold_levers[i] = not hold_levers[i]


## Adónde tiene que ir el dron: una bomba atascada o la arena que tapa la cinta. NOWHERE si no hay nada.
func drone_job() -> Vector3:
	if not has("drone") or battery <= 0.0:
		return NOWHERE
	for thing in placed:
		if thing.kind in PUMPS and thing.broken:
			return thing.pos
	return chain_block("belt")


func _run_drone(delta: float) -> void:
	var job := drone_job()
	if job == NOWHERE:
		return
	battery = maxf(0.0, battery - tool_use("drone") * delta)
	for thing in placed:
		if thing.kind in PUMPS and thing.broken:
			thing.fix += delta * stat("drone")
			if thing.fix >= DRONE_FIX_SECONDS:
				unclog(thing)
			return
	_take_quietly(Vector3(job.x, field.surface(job) - 0.05, job.z), DRONE_CLEAR * stat("drone") * delta)


# --- Canal ---

func water_level() -> float:
	return SEA if sailed else WATER


## Altura del agua en ese punto, o -INF si no puede haberla.
func water_at(point: Vector3) -> float:
	var dry := stage < 4 or field.column(point) < 0 or not sailed and SandField.DECK.has_point(Vector2(point.x, point.z))
	return -INF if dry else water_level()


## El chorro deshace la arena de lejos y se la lleva: cuenta, pero no se vende.
func spray(point: Vector3, seconds: float) -> float:
	if not has("hose") or battery <= 0.0:
		return 0.0
	var kg := _take_quietly(point, stat("hose") * seconds)
	if kg > 0.0:
		tool_watts = tool_use("hose")
		tool_left = seconds + 0.1
		battery = maxf(0.0, battery - tool_watts * seconds)
		if randf() < seconds * 2.0:
			field.shake(point, 6.0)
	return kg


func light_fuse(thing: Dictionary) -> void:
	thing.fuse = FUSE_SECONDS


func _run_charges(delta: float) -> void:
	for thing: Dictionary in placed.filter(func(it: Dictionary) -> bool: return it.kind == "charge" and it.fuse > 0.0): # las que encienda una explosión, en el paso siguiente
		thing.fuse -= delta
		if thing.fuse > 0.0:
			continue
		placed.erase(thing)
		_take_quietly(thing.pos - Vector3(0, 5, 0), stat("blast_power"))
		field.shake(thing.pos, BLAST_REACH)
		booms.append(thing.pos)
		for other in placed: # las de al lado, detrás
			if other.kind == "charge" and other.pos.distance_to(thing.pos) < BLAST_REACH:
				other.fuse = minf(other.fuse, 0.4) if other.fuse > 0.0 else 0.4


## Por qué está parada la draga, o vacío.
func dredge_trouble() -> String:
	if battery <= 0.0:
		return tr("La draga no tiene batería")
	return tr("La draga espera: baja la arena hasta el agua") if dredge_goal == NOWHERE else ""


## Navega hasta la arena más cercana que ya esté a la altura del agua, y la saca y la vende.
func _run_dredge(delta: float) -> void:
	if stage < 4 or not has("dredge") or sailed:
		return
	dredge_wait -= delta
	if dredge_wait <= 0.0:
		dredge_wait = PUMP_SECONDS
		dredge_goal = _dredge_spot()
		if dredge_goal != NOWHERE and battery > 0.0 and _flat(dredge_goal).distance_to(_flat(dredge_pos)) < DREDGE_REACH:
			_pump_out(dredge_goal, stat("dredge"), UPGRADES.dredge.watts)
	if dredge_goal != NOWHERE and battery > 0.0:
		var to := Vector3(dredge_goal.x, WATER, dredge_goal.z)
		if dredge_pos.distance_to(to) > DREDGE_REACH * 0.7:
			dredge_pos = dredge_pos.move_toward(to, delta * DREDGE_SPEED)


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


func _dredge_spot() -> Vector3:
	var spot := NOWHERE
	var near := INF
	var here := _flat(dredge_pos)
	var from := field.column(Vector3(SandField.CANAL.position.x + 0.1, 0, SandField.CANAL.position.y + 0.1))
	for z in int(SandField.CANAL.size.y / field.cell):
		for x in int(SandField.CANAL.size.x / field.cell):
			var c := from + z * SandField.NX + x
			var top := field.top(c)
			if top > SandField.CANAL_FLOOR + 1.0 and top <= WATER + DREDGE_TALL:
				var at := field.center_of(c)
				var away := at.distance_squared_to(here)
				if away < near:
					near = away
					spot = Vector3(at.x, top - 0.05, at.y)
	return spot


func can_sail() -> bool:
	return stage == STAGES.size() and stage_done() and not sailed


## Vuela la última pared: entra el mar, se lleva lo que quedaba en el canal y el barco flota.
func sail() -> bool:
	if not can_sail():
		return false
	sailed = true
	hold_levers = [false, false, false, false]
	for thing: Dictionary in placed.duplicate(): # lo que iba a quedar bajo el agua o en el barco vuelve al jugador
		if SandField.DECK.has_point(_flat(thing.pos)) or SandField.CANAL.has_point(_flat(thing.pos)):
			placed.erase(thing)
			stock[thing.kind] += 1
	loose = loose.filter(func(drop: Dictionary) -> bool: return not SandField.DECK.has_point(_flat(drop.pos)))
	if excavator_pos.z < CAMP_EDGE: # y las máquinas, al campamento
		excavator_pos = EXCAVATOR_START
	if barrow_pos.z < CAMP_EDGE:
		barrow_pos = BARROW_START
	wells.clear()
	field.wash()
	_set_posts()
	return true


# --- Casco ---

## Si se ha quitado la arena de delante lo bastante para que se mueva.
func gate_free(i: int) -> bool:
	var gate := SandField.GATES[i]
	return field.surface(Vector3(gate.position.x - 1.5, 0, gate.get_center().y)) < GATE_DEPTH


func open_gate(i: int) -> bool:
	if i in gates or not gate_free(i):
		return false
	gates.append(i)
	field.open_gate(i)
	return true


func engine_free() -> bool:
	return field.surface(ENGINE + Vector3(1.5, 0, 0)) < ENGINE.y


func repair_engine() -> bool:
	if engine or not engine_free() or parts < ENGINE_PARTS:
		return false
	parts -= ENGINE_PARTS
	engine = true
	return true


# --- El contenedor que golpea ---

## Lo que hay dentro no deja abrirlo hasta acabar la etapa 1.
func box_free() -> bool:
	return stage > 1 or stage_done()


func open_box() -> bool:
	if box_open or not box_free():
		return false
	box_open = true
	return true


func _drop_box(delta: float) -> void:
	var rest := field.ground_at(box_pos - Vector3(0, 0.3, 0)) + BOX_REST
	if box_pos.y > rest + 0.05:
		box_pos.y = move_toward(box_pos.y, rest, delta * 4.0)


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
	if drop.item in RELICS: # no se lleva en la mano: da su ayuda
		perks.append(drop.item)
		if drop.item == "compass":
			double_sales += COMPASS_SALES
	else:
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


# --- Cosas que se colocan ---

## Los que lleva, los que ha puesto y los instalados en el barco.
func owned(kind: String) -> int:
	return stock[kind] + hold_motors.count(kind) + placed.filter(func(thing: Dictionary) -> bool: return thing.kind == kind).size()


## Cada panel o molino que ya se tiene encarece el siguiente.
func buildable_cost(kind: String) -> float:
	return BUILDABLES[kind].cost * pow(BUILDABLES[kind].growth, owned(kind))


## Solo hay 4 bodegas.
func sold_out(kind: String) -> bool:
	return kind in SHIP_MOTORS and owned(kind) >= SandField.HOLDS.size()


func buy_buildable(kind: String) -> bool:
	if locked(kind) or sold_out(kind) or money < buildable_cost(kind):
		return false
	money -= buildable_cost(kind)
	stock[kind] += 1
	return true


## Cómo quedaría colocado en un punto despejado, o vacío si no cabe: los puntales van bajo un techo de arena y lo demás, al aire libre.
func fit(kind: String, point: Vector3) -> Dictionary:
	if kind in CHAINS:
		return _fit_chain(kind, point)
	if kind in SHIP_MOTORS: # van en la toma de cada bodega
		return {}
	if kind in ON_WELL: # solo sobre un pozo
		var well := well_near(point)
		return _fit_spot(kind, Vector3(well.pos.x, field.surface(well.pos) + 0.05, well.pos.z)) if well and well.depth >= WELL_DEPTH else {}
	return _fit_spot(kind, point)


func _fit_spot(kind: String, point: Vector3) -> Dictionary:
	var foot := Vector3(point.x, field.ground_at(point), point.z)
	if foot.y > point.y:
		return {}
	var tall: float = field.ceiling_above(point) - foot.y
	var room := 0.5
	if kind == "prop":
		if tall < PROP_TALL.x or tall > PROP_TALL.y:
			return {}
	elif point.z > CAMP_Z: # es el kiosko
		return {}
	elif kind in ["lamp", "vibrator"]: # también bajo tierra
		if tall > 0.0 and tall < BUILDABLES[kind].tall + 0.1:
			return {}
		tall = BUILDABLES[kind].tall
	elif tall > 0.0 or point.y - foot.y > 0.7: # hay techo o es una pared
		return {}
	else:
		tall = BUILDABLES[kind].tall
		room = 1.7
	for thing in placed:
		if Vector2(thing.pos.x - foot.x, thing.pos.z - foot.z).length() < room and absf(thing.pos.y - foot.y) < 1.0:
			return {}
	return {kind = kind, pos = foot, tall = tall, yaw = 0.0}


## El siguiente tramo sale de la punta hacia el punto, tan largo como pueda ser.
func _fit_chain(kind: String, point: Vector3) -> Dictionary:
	var end: Vector3 = chain_points(kind)[-1]
	var long: float = CHAINS[kind].length
	var way := Vector3(point.x - end.x, 0, point.z - end.z)
	if point.z > CAMP_Z or way.length() < 2.0 or way.length() > long + 4.0:
		return {}
	var foot := end + way.limit_length(long)
	foot.y = field.surface(foot)
	var top := foot + Vector3(0, BUILDABLES[kind].tall, 0)
	if absf(top.y - end.y) > long or _blocked(end, top) != NOWHERE:
		return {}
	return {kind = kind, pos = foot, tall = BUILDABLES[kind].tall, yaw = 0.0}


func place(kind: String, point: Vector3, yaw: float) -> bool:
	var thing := fit(kind, point)
	if stock[kind] == 0 or not thing:
		return false
	thing.yaw = yaw
	if kind == "vibrator":
		thing.left = VIBRATOR_SECONDS
	elif kind == "charge":
		wells.erase(well_near(point))
		thing.fuse = 0.0
	elif kind in PUMPS:
		wells.erase(well_near(point))
		thing.merge({broken = false, dry = false, wait = PUMP_SECONDS, fix = 0.0})
	stock[kind] -= 1
	placed.append(thing)
	_set_posts()
	return true


func take(thing: Dictionary) -> void:
	placed.erase(thing)
	stock[thing.kind] += 1
	if thing.kind in ON_WELL and not thing.get("dry", false): # queda su pozo
		wells.append({pos = thing.pos, depth = WELL_DEPTH})
	_set_posts()


## Si se cava debajo, lo colocado baja, y un puntal deja de llegar al techo.
func _drop_placed(delta: float) -> void:
	for well: Dictionary in wells.duplicate():
		var top := field.surface(well.pos)
		if top > well.pos.y + 1.0: # la arena lo ha cegado
			wells.erase(well)
		elif well.pos.y > top + 0.15:
			well.pos.y = move_toward(well.pos.y, top, delta * 4.0)
	for thing in placed:
		var ground := field.ground_at(thing.pos + Vector3(0, 0.3, 0))
		if thing.pos.y > ground + 0.15:
			thing.pos.y = move_toward(thing.pos.y, ground, delta * 4.0)
			_set_posts()


func _set_posts() -> void:
	field.posts.clear()
	for thing in placed:
		if thing.kind == "prop":
			field.posts[field.column(thing.pos)] = roundi((thing.pos.y + thing.tall - field.origin.y) / field.cell)


# --- Mejoras ---

func cost(id: String) -> float:
	return _cost_of(id, levels[id])


## Precio de pasar de un nivel al siguiente.
func _cost_of(id: String, level: int) -> float:
	var data: Dictionary = UPGRADES[id]
	if level > 0 and data.has("upgrade"):
		return data.upgrade * pow(data.growth, level - 1)
	return data.cost * pow(data.growth, level)


func resale_share() -> float:
	return PLATE_RESALE if "plate" in perks else RESALE


## Lo que dan por una herramienta: una parte de todo lo que se pagó por ella y sus mejoras.
func resale(id: String) -> float:
	var paid := 0.0
	for level: int in levels[id]:
		paid += _cost_of(id, level)
	return paid * resale_share()


## Vende una herramienta con sus mejoras. La pala y la carretilla del principio se quedan, sin mejorar.
func sell_tool(id: String) -> void:
	money += resale(id)
	levels[id] = 0


## Una parte de lo que costó el último de ese tipo.
func buildable_resale(kind: String) -> float:
	return buildable_cost(kind) / BUILDABLES[kind].growth * resale_share()


## Vende uno de los que se llevan encima.
func sell_buildable(kind: String) -> void:
	if stock[kind] > 0:
		money += buildable_resale(kind)
		stock[kind] -= 1


## Las máquinas esperan a su etapa, y sus mejoras, a que se tenga la máquina. Lo demás se compra cuando alcance el dinero.
func locked(id: String) -> bool:
	return stage < FROM_STAGE.get(id, 1) or missing(id) != ""


## Lo que hace falta tener antes, o vacío.
func missing(id: String) -> String:
	if id in ["hopper", "tracks"] and not has("excavator"):
		return "excavator"
	if id == "pump_power" and owned("pump") + owned("turbo_pump") == 0:
		return "pump"
	return "belt" if id == "belt_motor" and owned("belt") == 0 else ""


## Las que ya tienen otra mejor en su lugar no se muestran.
func outdated(id: String) -> bool:
	return best(id) != id


func parts_cost(id: String) -> int:
	return UPGRADES[id].parts if levels[id] == 0 else 0


func can_buy(id: String) -> bool:
	return not locked(id) and levels[id] < UPGRADES[id].max and money >= cost(id) and parts >= parts_cost(id)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	money -= cost(id)
	parts -= parts_cost(id)
	levels[id] += 1
	if id == "detector" and levels.detector > detector_seen:
		detector_seen = levels.detector
		_bury_crates()
	return true
