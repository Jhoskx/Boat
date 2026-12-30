extends RefCounted
## La arena en 3D: bloques de 25 cm (50 en la etapa 2, 1 m en la 3 y 2 m en la 4), cada uno lleno de 0 a 1. Permite cavar en cualquier sitio y hacer túneles.
## Cavar quita arena; las avalanchas y los derrumbes solo la cambian de sitio.

const NX := 128
const NZ := 112
const NY := 32
## Lado de un bloque y esquina de abajo en cada etapa. El suelo está en y = 0 y la rejilla vieja encaja justo en la nueva.
const GRIDS := {
	1: {cell = 0.25, origin = Vector3(-16, -4.5, -14)},
	2: {cell = 0.5, origin = Vector3(-32, -9, -42)},
	3: {cell = 1.0, origin = Vector3(-64, -18, -98)},
	4: {cell = 2.0, origin = Vector3(-128, -36, -210)},
}
const GROUND := 18 # bloques por debajo del suelo
const CHUNK := 16 # la vista dibuja por trozos de este tamaño
const RADIUS := 8.0
const DUNE_KG := 2200.0 # sobra un poco sobre la meta para no tener que buscar los últimos granos
const DENSITY := {2: 116.0, 3: 1750.0, 4: 4000.0} # kg por m³: cada vez está más apretada
const HEIGHT := 3.2
## Arena real: aguanta quieta hasta unos 38°, y cuando se viene abajo no para hasta unos 34°.
const DRY_HOLD := 0.78
const DRY_REST := 0.67
const WET_HOLD := 4.0 # mojada se pega y aguanta casi vertical
const WET_REST := 3.4
const FLOW := 0.09 # parte del exceso que cae en cada paso
const TOPS_PER_STEP := {1: 400, 2: 400, 3: 200, 4: 200} # en la 3 siempre hay arena cayendo: con 400 no quedaba tiempo para dibujar
const ROOFS_PER_STEP := 40
const THIN := 3 # un techo de menos bloques cae sin avisar
const CREAK_STEPS := Vector2i(90, 240) # lo que cruje un techo antes de caer, a 60 pasos por segundo
const MAX_NEWS := 12
const SHAKEN := 0.3 # parte de su aguante que conserva la arena sacudida
const SHAKE_REACH := 3.0 # m alrededor de un vibrador
const POST_REACH := 1.5 # m de techo que sostiene un puntal a su alrededor
## Puente del barco, enterrado en el centro. Sigue hacia abajo hasta el fondo.
const HOUSE := Vector3(5.5, 1.0, 4.5)
## Cubierta, desde la popa hacia el mar (x, z), y su altura. Es la etapa 2.
const DECK := Rect2(-7, -38, 14, 44)
const DECK_Y := -5.0
const DECK_ZONE := Rect2(-15, -42, 30, 55) # la cubierta y las cuestas de alrededor
## El casco, en la etapa 3: 4 bodegas llenas de arena, abiertas por arriba, y una compuerta a babor en cada una.
const HOLDS: Array[Rect2] = [Rect2(-5, -11, 10, 6), Rect2(-5, -19, 10, 6), Rect2(-5, -27, 10, 6), Rect2(-5, -35, 10, 6)]
const GATES: Array[Rect2] = [Rect2(-7, -10, 2, 4), Rect2(-7, -18, 2, 4), Rect2(-7, -26, 2, 4), Rect2(-7, -34, 2, 4)]
const HOLD_FLOOR := -16.0
const HULL_ZONE := Rect2(-25, -62, 50, 75)
const CANAL := Rect2(-24, -210, 48, 172) # etapa 4: de la proa a la última pared
const CANAL_FLOOR := -24.0
const SHORE := -230.0 # donde empieza el mar; la última pared va de aquí al canal
const KEEL := -20.0 # lo más hondo del barco, en la etapa 4
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]

static var _starts := {} # etapa -> [arena sin tocar, bloque más alto de cada columna, bloques de la duna]

var stage: int
var cell: float
var origin: Vector3
var _untouched: PackedFloat32Array
var _untouched_tops: PackedByteArray
var fill := PackedFloat32Array() # índice: columna * NY + altura; columna: z * NX + x
var solid := PackedByteArray() # bloques macizos del barco en cada columna, desde el fondo
var base := PackedFloat32Array() # altura real de lo macizo, en m: con bloques de 2 m no cae justo en uno
var top_row := PackedByteArray() # bloque más alto con arena de cada columna
var kg_per_block: float
var changed := {} # columnas distintas de como empezaron
var dirty := {} # trozos que la vista debe redibujar
var version := 0
var awake := {} # bloques que podrían resbalar
var flowing := PackedByteArray() # columnas que ya van cayendo
var roofs := {} # bloque con hueco debajo -> paso en que cae, o -1 si aguanta
var posts := {} # columna con un puntal -> bloque del techo en el que se apoya
var shaken := {} # columna -> paso en que deja de vibrar
var step := 0
## Novedades para la vista: arena que resbala (desde, hasta), techos que caen y techos que crujen.
var slides: Array[PackedVector3Array] = []
var falls: Array[Vector3] = []
var creaks: Array[Vector3] = []
var wetness := 0.0:
	set(value):
		if value < wetness: # al secarse aguanta menos
			wake_changed()
		wetness = value


func _init(the_stage: int) -> void:
	stage = the_stage
	cell = GRIDS[stage].cell
	origin = GRIDS[stage].origin
	solid.resize(NX * NZ)
	flowing.resize(NX * NZ)
	base.resize(NX * NZ)
	base.fill(origin.y)
	for c in NX * NZ:
		var p := center_of(c)
		if absf(p.x) < HOUSE.x / 2 and absf(p.y) < HOUSE.z / 2:
			_set_solid(c, HOUSE.y)
		elif stage >= 2 and _on_ship(p):
			_set_solid(c, HOLD_FLOOR if in_hold(p) else DECK_Y)
	if not _starts.has(stage):
		_starts[stage] = _build_untouched()
	_untouched = _starts[stage][0]
	_untouched_tops = _starts[stage][1]
	fill = _untouched.duplicate()
	top_row = _untouched_tops.duplicate()
	kg_per_block = DUNE_KG / _starts[stage][2] if stage == 1 else DENSITY[stage] * pow(cell, 3)
	_dirty_all()


func _set_solid(c: int, height: float) -> void:
	base[c] = height
	solid[c] = floori((height - origin.y) / cell + 0.001)


## Con bloques de 2 m, los de los costados sobresalen 1 m por cada lado.
func _on_ship(p: Vector2) -> bool:
	return DECK.has_point(p) if stage < 4 else absf(p.x) < 8.0 and p.y > DECK.position.y and p.y < DECK.end.y


func _build_untouched() -> Array:
	var blocks := PackedFloat32Array()
	var tops := PackedByteArray()
	var dune_blocks := 0.0
	blocks.resize(NX * NZ * NY)
	tops.resize(NX * NZ)
	for c in NX * NZ:
		var dune := HEIGHT * pow(maxf(0.0, 1.0 - center_of(c).length_squared() / (RADIUS * RADIUS)), 2) / cell
		var top := GROUND + (dune if dune > 0.04 else 0.0)
		for y in range(solid[c], ceili(top)):
			blocks[c * NY + y] = minf(1.0, top - y)
			if y >= GROUND:
				dune_blocks += minf(1.0, top - y)
		tops[c] = maxi(ceili(top) - 1, 0)
	return [blocks, tops, dune_blocks]


## Pasa el terreno de la etapa anterior a este, más grande: cada bloque nuevo es la media de los 8 viejos que ocupa.
func grow(old: RefCounted) -> void:
	var offset := Vector3i(((old.origin - origin) / cell).round())
	var result := _untouched.duplicate()
	for z in NZ / 2:
		for x in NX / 2:
			var c := (z + offset.z) * NX + x + offset.x
			var from := (z * 2 * NX + x * 2) * NY
			var bottom := roundi((DECK_Y - origin.y) / cell) if stage == 3 and in_hold(center_of(c)) else solid[c] # la bodega estaba tapada
			for y in range(maxi(offset.y, bottom), offset.y + NY / 2):
				var sum := 0.0
				for side: int in [0, NY, NX * NY, (NX + 1) * NY]:
					var v := from + side + (y - offset.y) * 2
					sum += old.fill[v] + old.fill[v + 1]
				var to := c * NY + y
				result[to] = sum / 8.0
				if y > solid[c] and result[to - 1] > 0.0: # sin bloques a medio llenar unos sobre otros
					var down := minf(result[to], 1.0 - result[to - 1])
					result[to - 1] += down
					result[to] = result[to] - down if result[to] - down > 0.00001 else 0.0
	replace(result)


# --- Consultas ---

## Si lo que se saca de ahí cuenta para la etapa.
func in_zone(p: Vector2) -> bool:
	return p.length() < RADIUS if stage == 1 else (DECK_ZONE if stage == 2 else HULL_ZONE if stage == 3 else CANAL).has_point(p)


func in_hold(p: Vector2) -> bool:
	return stage >= 3 and HOLDS.any(func(hold: Rect2) -> bool: return (hold if stage == 3 else hold.grow(-0.5)).has_point(p))


func center_of(c: int) -> Vector2:
	return Vector2(origin.x + (c % NX + 0.5) * cell, origin.z + (c / NX + 0.5) * cell)


func position_of(v: int) -> Vector3:
	var p := center_of(v / NY)
	return Vector3(p.x, origin.y + (v % NY + 0.5) * cell, p.y)


## Columna de un punto, o -1 si está fuera.
func column(point: Vector3) -> int:
	var x := floori((point.x - origin.x) / cell)
	var z := floori((point.z - origin.z) / cell)
	return z * NX + x if x >= 0 and z >= 0 and x < NX and z < NZ else -1


## Si el punto está dentro de la arena.
func inside(point: Vector3) -> bool:
	var c := column(point)
	var y := floori((point.y - origin.y) / cell)
	if c < 0 or y < 0 or y >= NY:
		return false
	return origin.y + (y + fill[c * NY + y]) * cell > point.y


## Altura de lo más alto de la columna: arena, barco o fondo.
func top(c: int) -> float:
	var y := top_row[c]
	while y + 1 < NY and fill[c * NY + y + 1] > 0.0:
		y += 1
	while y > solid[c] and fill[c * NY + y] <= 0.0:
		y -= 1
	top_row[c] = y
	return maxf(origin.y + (y + fill[c * NY + y]) * cell, base[c])


func surface(point: Vector3) -> float:
	var c := column(point)
	return top(c) if c >= 0 else 0.0


## Si hay arena, y no solo barco, por encima de un punto.
func covers(point: Vector3) -> bool:
	var c := column(point)
	return c >= 0 and top(c) > maxf(point.y, base[c] + 0.001)


## Suelo que corresponde a un punto, también dentro de un túnel: si está en la arena, sube hasta salir de ella; si no, baja.
func ground_at(point: Vector3) -> float:
	var c := column(point)
	if c < 0:
		return 0.0
	var y := clampi(floori((point.y - origin.y) / cell), 0, NY - 1)
	if fill[c * NY + y] > 0.0:
		while y + 1 < NY and fill[c * NY + y + 1] > 0.0:
			y += 1
	else:
		while y > solid[c] and fill[c * NY + y] <= 0.0:
			y -= 1
	return maxf(origin.y + (y + fill[c * NY + y]) * cell, base[c])


## Altura del techo de arena que hay sobre un punto despejado, o -INF si encima está el cielo.
func ceiling_above(point: Vector3) -> float:
	var c := column(point)
	if c < 0:
		return -INF
	for y in range(maxi(0, floori((point.y - origin.y) / cell)), NY):
		if fill[c * NY + y] > 0.0:
			return origin.y + y * cell
	return -INF


func total_kg() -> float:
	var sum := 0.0
	for amount in fill:
		sum += amount
	return sum * kg_per_block


## Hasta count puntos al azar donde ya se ha cavado.
func dug_spots(count: int) -> Array[Vector3]:
	var dug := []
	for c: int in changed:
		if _untouched_tops[c] - top_row[c] > 1 and in_zone(center_of(c)):
			dug.append(c)
	dug.shuffle()
	var spots: Array[Vector3] = []
	for c: int in dug.slice(0, count):
		var p := center_of(c)
		spots.append(Vector3(p.x, 0, p.y))
	return spots


# --- Cambios ---

## Quita hasta kg de arena, empezando por la más cercana al punto.
## Devuelve (kg en total, kg que eran de la zona de la etapa).
func dig(point: Vector3, kg: float) -> Vector2:
	var need := kg / kg_per_block
	var reach := 1.8 * pow(need * 0.2387, 1.0 / 3.0) + 1.0 # en bloques
	var at := (point - origin) / cell - Vector3.ONE * 0.5
	var shells := {} # por distancia, para no ordenar cientos de bloques
	for z in range(maxi(0, ceili(at.z - reach)), mini(NZ - 1, floori(at.z + reach)) + 1):
		for x in range(maxi(0, ceili(at.x - reach)), mini(NX - 1, floori(at.x + reach)) + 1):
			for y in range(maxi(0, ceili(at.y - reach)), mini(NY - 1, floori(at.y + reach)) + 1):
				var v := (z * NX + x) * NY + y
				if fill[v] > 0.0:
					var distance := at.distance_squared_to(Vector3(x, y, z))
					if distance <= reach * reach:
						shells.get_or_add(int(distance * 4.0), PackedInt32Array()).append(v)
	var order := shells.keys()
	order.sort()
	var taken := Vector2.ZERO
	for shell: int in order:
		for v: int in shells[shell]:
			var take := minf(fill[v], need - taken.x)
			fill[v] = fill[v] - take if take < fill[v] else 0.0
			taken.x += take
			if in_zone(center_of(v / NY)):
				taken.y += take
			_touch(v)
			_wake_around(v)
			if fill[v] <= 0.0:
				roofs.erase(v)
				if v % NY + 1 < NY and fill[v + 1] > 0.0:
					roofs[v + 1] = -1
			if taken.x >= need - 0.0001:
				return taken * kg_per_block
	return taken * kg_per_block


## Amontona arena en la superficie. Devuelve los kg que quedan.
func pile(point: Vector3, kg: float) -> float:
	var weights := {}
	var sum := 0.0
	var center := Vector2(point.x, point.z)
	for dz in range(-6, 7):
		for dx in range(-6, 7):
			var c := column(point + Vector3(dx, 0, dz) * cell)
			if c >= 0:
				var near := 1.0 - center.distance_squared_to(center_of(c)) / pow(6.0 * cell, 2)
				if near > 0.0:
					weights[c] = near
					sum += near
	var piled := 0.0
	for c: int in weights:
		top(c) # deja top_row al día
		var v := c * NY + maxi(top_row[c], solid[c])
		var amount: float = weights[c] / sum * kg / kg_per_block
		piled += _drop_on(v, amount)
		awake[v] = true
	return piled * kg_per_block


## Añade arena sobre el bloque v, que puede estar a medio llenar. Devuelve la que cupo.
func _drop_on(v: int, amount: float) -> float:
	var left := amount
	while left > 0.0:
		var room := minf(1.0 - fill[v], left)
		if room > 0.0:
			fill[v] = 1.0 if fill[v] + room > 0.99999 else fill[v] + room
			left -= room
			_touch(v)
		if left <= 0.0 or v % NY + 1 >= NY or fill[v + 1] >= 1.0:
			break
		v += 1
	return amount - left


## Abre una compuerta: el costado del casco deja de cerrar el paso y la arena de la bodega cae hacia fuera.
func open_gate(i: int) -> void:
	for c in NX * NZ:
		if GATES[i].has_point(center_of(c)):
			_set_solid(c, HOLD_FLOOR)
			for y in range(solid[c], NY):
				_touch(c * NY + y)
			for side in AROUND:
				var next := c + side.y * NX + side.x
				awake[next * NY + top_row[next]] = true


## El mar entra y se lleva lo que queda en mitad del canal.
func wash() -> void:
	var left := fill.duplicate()
	for c in NX * NZ:
		var p := center_of(c)
		if CANAL.has_point(p):
			var bed := CANAL_FLOOR + maxf(0.0, absf(p.x) - 12.0) * 1.5
			for y in range(maxi(solid[c], ceili((bed - origin.y) / cell)), NY):
				left[c * NY + y] = 0.0
	replace(left)


## Sacude la arena de alrededor: las cuestas caen con menos pendiente y los techos aguantan menos. radius, en m.
func shake(point: Vector3, radius := SHAKE_REACH) -> void:
	var center := column(point)
	if center < 0:
		return
	var reach := roundi(radius / cell)
	for dz in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var x := center % NX + dx
			var z := center / NX + dz
			if dx * dx + dz * dz <= reach * reach and x >= 0 and z >= 0 and x < NX and z < NZ:
				var c := z * NX + x
				shaken[c] = step + 10
				awake[c * NY + top_row[c]] = true


## Una pisada: hunde un poco la arena, la aparta a los lados, suelta las cuestas empinadas y puede romper un techo fino.
## Pisar otra vez el mismo hoyo no lo hunde más. depth, en m.
func press(point: Vector3, depth: float) -> void:
	var c := column(point)
	if c < 0:
		return
	var v := _top_from(c * NY + clampi(floori((point.y - origin.y) / cell), 0, NY - 1))
	if v < 0:
		return
	depth /= cell
	var level := v % NY + fill[v]
	var sides := PackedInt32Array()
	var mean := 0.0
	var steep := 0.0
	for side in AROUND:
		var nx := c % NX + side.x
		var nz := c / NX + side.y
		if nx < 0 or nz < 0 or nx >= NX or nz >= NZ:
			return
		var to := _top_from((nz * NX + nx) * NY + v % NY)
		if to < 0:
			continue
		var fall := level - to % NY - fill[to]
		steep = maxf(steep, fall)
		if absf(fall) < 1.5:
			sides.append(to)
			mean -= fall
	if sides and mean / sides.size() < depth:
		var left := depth
		while left > 0.0 and fill[v] > 0.0:
			var take := minf(fill[v], left)
			fill[v] -= take
			left -= take
			_touch(v)
			if fill[v] <= 0.0:
				v -= 1
		var each := (depth - left) / sides.size()
		for to in sides:
			var placed := _drop_on(to, each)
			if placed < each:
				fill[to] += each - placed # no se pierde arena aunque no quepa
	if steep > lerpf(DRY_REST, WET_REST, wetness):
		flowing[c] = 1
		_wake_around(v)
	# ¿Hay un hueco debajo?
	var thick := 1
	while thick < 9 and v % NY > solid[c] and fill[v - 1] > 0.0:
		v -= 1
		thick += 1
	if thick < 9 and v % NY > solid[c] and roofs.get(v, -1) < 0 and not _held(v, _roof_reach(thick) * 0.6):
		roofs[v] = step + randi_range(CREAK_STEPS.x, CREAK_STEPS.y) / 3
		creaks.append(position_of(v))


func _touch(v: int) -> void:
	var c := v / NY
	changed[c] = true
	version += 1
	var x := c % NX
	var z := c / NX
	var y := v % NY
	# Un trozo también usa los bloques vecinos de sus bordes.
	for cx in [(x - 1) / CHUNK if x > 0 else 0, mini((x + 1) / CHUNK, NX / CHUNK - 1)]:
		for cy in [(y - 1) / CHUNK if y > 0 else 0, mini((y + 1) / CHUNK, NY / CHUNK - 1)]:
			for cz in [(z - 1) / CHUNK if z > 0 else 0, mini((z + 1) / CHUNK, NZ / CHUNK - 1)]:
				dirty[Vector3i(cx, cy, cz)] = true


func _wake_around(v: int) -> void:
	awake[v] = true
	var x := v / NY % NX
	var z := v / NY / NX
	for side in AROUND:
		if x + side.x >= 0 and z + side.y >= 0 and x + side.x < NX and z + side.y < NZ:
			awake[v + (side.y * NX + side.x) * NY] = true


func wake_changed() -> void:
	for c: int in changed:
		awake[c * NY + top_row[c]] = true


## Sustituye toda la arena, por ejemplo al cargar una partida.
func replace(new_fill: PackedFloat32Array) -> void:
	fill = new_fill
	changed.clear()
	awake.clear()
	roofs.clear()
	for c in NX * NZ:
		if fill.slice(c * NY, c * NY + NY) != _untouched.slice(c * NY, c * NY + NY):
			changed[c] = true
			top_row[c] = NY - 1
			top(c)
			for y in range(solid[c] + 1, NY):
				if fill[c * NY + y] > 0.0 and fill[c * NY + y - 1] <= 0.0:
					roofs[c * NY + y] = -1
		else:
			top_row[c] = _untouched_tops[c]
	wake_changed()
	version += 1
	_dirty_all()


func _dirty_all() -> void:
	for x in NX / CHUNK:
		for y in NY / CHUNK:
			for z in NZ / CHUNK:
				dirty[Vector3i(x, y, z)] = true


## Arena a partir de la rejilla de alturas de las partidas viejas, de side × side puntos sobre 17 m, ajustada a kg.
func from_heights(heights: PackedFloat32Array, side: int, kg: float) -> PackedFloat32Array:
	var spacing := 17.0 / (side - 1)
	var tall := PackedFloat32Array()
	tall.resize(NX * NZ)
	var sum := 0.0
	for c in NX * NZ:
		var at := center_of(c) / spacing + Vector2.ONE * (side / 2)
		var x := floori(at.x)
		var z := floori(at.y)
		if x >= 0 and z >= 0 and x < side - 1 and z < side - 1:
			var i := z * side + x
			tall[c] = lerpf(lerpf(heights[i], heights[i + 1], at.x - x), lerpf(heights[i + side], heights[i + side + 1], at.x - x), at.y - z) / cell
			sum += tall[c]
	var scale := kg / kg_per_block / sum if sum > 0.0 else 0.0
	var result := _untouched.duplicate()
	for c in NX * NZ:
		var bottom := maxi(GROUND, solid[c])
		for y in range(bottom, NY):
			result[c * NY + y] = clampf(tall[c] * scale - (y - bottom), 0.0, 1.0)
	return result


# --- Física ---

func moving() -> bool:
	if awake:
		return true
	for v: int in roofs:
		if roofs[v] >= 0:
			return true
	return false


func settle() -> void:
	step += 1
	for c: int in shaken.keys():
		if shaken[c] < step:
			shaken.erase(c)
	_settle_tops()
	_settle_roofs()


## Bloque de la superficie que hay en v, por encima o por debajo; -1 si no hay arena.
func _top_from(v: int) -> int:
	var y := v % NY
	if fill[v] > 0.0:
		while y + 1 < NY and fill[v + 1] > 0.0:
			v += 1
			y += 1
		return v
	var bottom := solid[v / NY]
	while fill[v] <= 0.0:
		if y <= bottom:
			return -1
		v -= 1
		y -= 1
	return v


## Avalanchas: cada columna demasiado empinada deja caer arena a sus vecinas.
func _settle_tops() -> void:
	if not awake:
		return
	var current := awake
	awake = {}
	var hold := lerpf(DRY_HOLD, WET_HOLD, wetness)
	var rest := lerpf(DRY_REST, WET_REST, wetness)
	var budget: int = TOPS_PER_STEP[stage]
	var seen := {}
	var waiting := {} # los que no caben en este paso van los primeros en el siguiente, o no les llegaría el turno
	for start: int in current:
		if budget <= 0:
			waiting[start] = true
			continue
		var v := _top_from(start)
		if v < 0 or seen.has(v):
			continue
		seen[v] = true
		budget -= 1
		var c := v / NY
		var y := v % NY
		var x := c % NX
		var z := c / NX
		var limit := rest if flowing[c] else hold
		var goal := rest
		if shaken.has(c):
			goal = rest * SHAKEN
			limit = goal
		var moved := false
		for side in AROUND:
			if fill[v] <= 0.0:
				break
			var nx := x + side.x
			var nz := z + side.y
			if nx < 0 or nz < 0 or nx >= NX or nz >= NZ:
				continue
			var nc := nz * NX + nx
			var to := nc * NY + y
			var bottom := solid[nc]
			if y < bottom or fill[to] >= 1.0:
				continue # la vecina es más alta
			var low := y
			while low > bottom and fill[to] <= 0.0 and fill[to - 1] < 1.0:
				to -= 1
				low -= 1
			var run := 1.0 if side.x == 0 or side.y == 0 else 1.4142
			var fall := y + fill[v] - low - fill[to]
			if fall <= limit * run:
				continue
			var amount := minf(fill[v], (fall - goal * run) * FLOW)
			if amount < 0.001 and amount < fill[v]: # un resto así de pequeño sí cae entero
				continue
			amount = _drop_on(to, amount)
			fill[v] = fill[v] - amount if fill[v] - amount > 0.00001 else 0.0
			flowing[nc] = 1
			awake[to] = true
			moved = true
			if amount > 0.03 and slides.size() < MAX_NEWS:
				slides.append(PackedVector3Array([position_of(v), position_of(to)]))
		flowing[c] = 1 if moved else 0
		if moved:
			_touch(v)
			_wake_around(v)
	if waiting:
		waiting.merge(awake)
		awake = waiting


## Derrumbes: un techo sin apoyo cerca cruje un rato y cae.
func _settle_roofs() -> void:
	if not roofs:
		return
	var count := 0
	for v: int in roofs.keys():
		count += 1
		if count > ROOFS_PER_STEP:
			break
		var state: int = roofs[v]
		roofs.erase(v) # se vuelve a poner al final de la cola
		if fill[v] <= 0.0 or fill[v - 1] > 0.5 or v % NY <= solid[v / NY]:
			continue
		var thick := 1
		while thick < 12 and v % NY + thick < NY and fill[v + thick] > 0.0:
			thick += 1
		var reach := _roof_reach(thick) * (SHAKEN if shaken.has(v / NY) else 1.0)
		if _held(v, reach if state < 0 else reach * 0.6):
			roofs[v] = -1
		elif state < 0:
			roofs[v] = step + (randi_range(CREAK_STEPS.x, CREAK_STEPS.y) if thick >= THIN else 0)
			if thick >= THIN and creaks.size() < MAX_NEWS:
				creaks.append(position_of(v))
		elif state > step:
			roofs[v] = state
		else:
			_fall(v)


## Bloques que puede separarse un techo de su apoyo: aguanta más cuanto más grueso y más mojado.
func _roof_reach(thick: int) -> float:
	return lerpf(minf(4.2, 1.0 + 0.5 * thick), minf(8.8, 1.6 + 1.5 * thick), wetness)


## Si hay apoyo a esa distancia o menos por dos lados opuestos, como en un arco. Mojada, también sobresale un poco.
func _held(v: int, reach: float) -> bool:
	var y := v % NY
	var x := v / NY % NX
	var z := v / NY / NX
	for c: int in posts:
		if absi(posts[c] - y) <= 2 and Vector2i(c % NX - x, c / NX - z).length() * cell <= POST_REACH:
			return true
	var overhang := reach / 3.0 * wetness
	for axis in 4:
		var sides := 0
		for k in 2:
			var way := AROUND[axis * 2 + k]
			var length := 1.0 if way.x == 0 or way.y == 0 else 1.4142
			var far := 1
			while far * length <= reach:
				var nx := x + way.x * far
				var nz := z + way.y * far
				var u := (nz * NX + nx) * NY + y
				if nx < 0 or nz < 0 or nx >= NX or nz >= NZ or _stands(u):
					sides += 1
					if far * length <= overhang:
						return true
					break
				far += 1
		if sides == 2:
			return true
	return false


## Si la columna sigue llena hacia abajo: otro trozo de techo no sirve de apoyo.
func _stands(u: int) -> bool:
	var y := u % NY
	for k in mini(8, y - solid[u / NY]):
		if fill[u - k] <= 0.5:
			return false
	return true


func _fall(v: int) -> void:
	var to := v - 1
	while to % NY > solid[to / NY] and fill[to] <= 0.0 and fill[to - 1] < 1.0:
		to -= 1
	var amount := fill[v]
	fill[v] = 0.0
	var landed := _drop_on(to, amount)
	if landed < amount: # no cupo: el hueco ya está lleno
		fill[v] = amount - landed
	_touch(v)
	_wake_around(v)
	_wake_around(to)
	if falls.size() < MAX_NEWS:
		falls.append(position_of(v))
	if v % NY + 1 < NY and fill[v + 1] > 0.0 and fill[v] <= 0.0:
		roofs[v + 1] = step + 3
