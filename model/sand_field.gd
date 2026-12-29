extends RefCounted
## La arena de la duna: una rejilla de columnas con su altura en metros sobre lo que tapan.
## Cavar quita arena; las avalanchas solo la cambian de sitio.

const SIZE := 69 # columnas por lado
const CELL := 0.25 # metros entre columnas
const RADIUS := 8.0
const HEIGHT := 3.2
## Arena real: aguanta quieta hasta unos 38°, y cuando se viene abajo no para hasta unos 34°.
const DRY_HOLD := 0.78
const DRY_REST := 0.67
const WET_HOLD := 4.0 # mojada se pega y aguanta casi vertical
const WET_REST := 3.4
const FLOW := 0.09 # parte del exceso que cae en cada paso
const FILM := 0.01 # por debajo de esto no queda arena que cavar
const MAX_SLIDES := 12
## Techo del puente del barco, enterrado en el centro.
const HOUSE := Vector3(5.5, 1.0, 4.5)
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]

var heights := PackedFloat32Array()
var base := PackedFloat32Array()
var original := PackedFloat32Array() # alturas antes de cavar
var kg_per_meter: float # de una columna
var version := 0 # cambia cada vez que se mueve arena, para que la vista sepa cuándo redibujar
var awake := {} # columnas que podrían moverse
var flowing := PackedByteArray() # columnas que ya van cayendo
var slides: Array[Vector2i] = [] # caídas recientes (desde, hasta), para que la vista suelte terrones
var wetness := 0.0:
	set(value):
		if value < wetness: # al secarse aguanta menos
			wake_all()
		wetness = value


func _init(total_kg: float) -> void:
	heights.resize(SIZE * SIZE)
	base.resize(SIZE * SIZE)
	flowing.resize(SIZE * SIZE)
	var sum := 0.0
	for i in heights.size():
		var p := position_of(i)
		if absf(p.x) < HOUSE.x / 2 and absf(p.y) < HOUSE.z / 2:
			base[i] = HOUSE.y
		var dune := HEIGHT * pow(maxf(0.0, 1.0 - p.length_squared() / (RADIUS * RADIUS)), 2)
		heights[i] = maxf(0.0, dune - base[i])
		sum += heights[i]
	kg_per_meter = total_kg / sum
	original = heights.duplicate()


func position_of(i: int) -> Vector2:
	return Vector2(i % SIZE - SIZE / 2, i / SIZE - SIZE / 2) * CELL


func total_kg() -> float:
	var sum := 0.0
	for h in heights:
		sum += h
	return sum * kg_per_meter


## Altura de la arena en un punto; 0 si ahí ya no queda.
func surface(point: Vector3) -> float:
	var x := roundi(point.x / CELL) + SIZE / 2
	var z := roundi(point.z / CELL) + SIZE / 2
	if x < 0 or z < 0 or x >= SIZE or z >= SIZE:
		return 0.0
	var i := z * SIZE + x
	return base[i] + heights[i] if heights[i] > FILM else 0.0


## Altura de lo que se ve en una columna: arena, techo o suelo.
func top(i: int) -> float:
	return base[i] + (heights[i] if heights[i] > FILM else 0.0)


## Hasta count puntos al azar donde ya se ha cavado.
func dug_spots(count: int) -> Array[Vector3]:
	var dug := []
	for i in heights.size():
		if original[i] - heights[i] > 0.3:
			dug.append(i)
	dug.shuffle()
	var spots: Array[Vector3] = []
	for i: int in dug.slice(0, count):
		var p := position_of(i)
		spots.append(Vector3(p.x, 0, p.y))
	return spots


## Columnas a menos de radius del punto, con más peso cuanto más cerca.
func _near(point: Vector3, radius: float) -> Dictionary:
	var weights := {}
	var center := Vector2(point.x, point.z)
	var from := Vector2i(((center - Vector2.ONE * radius) / CELL).floor()) + Vector2i.ONE * (SIZE / 2)
	var to := Vector2i(((center + Vector2.ONE * radius) / CELL).ceil()) + Vector2i.ONE * (SIZE / 2)
	for z in range(maxi(0, from.y), mini(SIZE - 1, to.y) + 1):
		for x in range(maxi(0, from.x), mini(SIZE - 1, to.x) + 1):
			var i := z * SIZE + x
			var weight := 1.0 - center.distance_squared_to(position_of(i)) / (radius * radius)
			if weight > 0.0:
				weights[i] = weight
	return weights


## Amontona arena alrededor del punto, salvo lo que caiga dentro de la lona. Devuelve los kg que quedan.
func pile(point: Vector3, kg: float, cover: Vector3, cover_radius: float) -> float:
	var weights := _near(point, 1.5)
	var sum := 0.0
	for i: int in weights:
		sum += weights[i]
	var piled := 0.0
	for i: int in weights:
		if position_of(i).distance_to(Vector2(cover.x, cover.z)) > cover_radius:
			var amount: float = weights[i] / sum * kg / kg_per_meter
			heights[i] += amount
			piled += amount
			awake[i] = true
	version += 1
	return piled * kg_per_meter


## Quita hasta kg de arena alrededor del punto. Devuelve lo que sacó de verdad.
func dig(point: Vector3, kg: float) -> float:
	var weights := _near(point, 0.55 * pow(kg, 1.0 / 3.0))
	for i: int in weights.keys():
		if heights[i] <= 0.0:
			weights.erase(i)
	var left := kg / kg_per_meter
	while left > 0.0001 and weights:
		var sum := 0.0
		for i: int in weights:
			sum += weights[i]
		var share := left / sum
		for i: int in weights.keys():
			var take := minf(heights[i], weights[i] * share)
			heights[i] -= take
			left -= take
			_wake_around(i)
			if heights[i] <= 0.0001:
				heights[i] = 0.0
				weights.erase(i)
	version += 1
	return kg - maxf(0.0, left) * kg_per_meter


func wake_all() -> void:
	for i in heights.size():
		if heights[i] > 0.0:
			awake[i] = true


func _wake_around(i: int) -> void:
	awake[i] = true
	var x := i % SIZE
	var z := i / SIZE
	for side in AROUND:
		var nx := x + side.x
		var nz := z + side.y
		if nx >= 0 and nz >= 0 and nx < SIZE and nz < SIZE:
			awake[nz * SIZE + nx] = true


## Un paso de avalancha: cada columna demasiado empinada deja caer arena a sus vecinas. No cambia el total.
func settle() -> void:
	if not awake:
		return
	var current := awake
	awake = {}
	var hold := lerpf(DRY_HOLD, WET_HOLD, wetness)
	var rest := lerpf(DRY_REST, WET_REST, wetness)
	var changed := false
	for i: int in current:
		var limit := rest if flowing[i] else hold
		var x := i % SIZE
		var z := i / SIZE
		var moved := false
		for side in AROUND:
			if heights[i] <= 0.0:
				break
			var nx := x + side.x
			var nz := z + side.y
			if nx < 0 or nz < 0 or nx >= SIZE or nz >= SIZE:
				continue
			var j := nz * SIZE + nx
			var run := CELL if side.x == 0 or side.y == 0 else CELL * 1.4142
			var fall := base[i] + heights[i] - base[j] - heights[j]
			if fall <= limit * run:
				continue
			var amount := minf(heights[i], (fall - rest * run) * FLOW)
			if amount < 0.0002:
				continue
			heights[i] -= amount
			heights[j] += amount
			flowing[j] = 1
			awake[j] = true
			moved = true
			if amount > 0.006 and slides.size() < MAX_SLIDES:
				slides.append(Vector2i(i, j))
		flowing[i] = 1 if moved else 0
		if moved:
			changed = true
			_wake_around(i)
	if changed:
		version += 1


## Pasa al detalle actual unas alturas guardadas con columnas cada 0,5 m, sin cambiar su peso.
func from_coarse(old: PackedFloat32Array, kg: float) -> PackedFloat32Array:
	var old_size := (SIZE + 1) / 2
	var fine := PackedFloat32Array()
	fine.resize(SIZE * SIZE)
	var sum := 0.0
	for i in fine.size():
		var x := i % SIZE
		var z := i / SIZE
		var a := z / 2 * old_size + x / 2
		var b := a + x % 2
		var down := z % 2 * old_size
		fine[i] = (old[a] + old[b] + old[a + down] + old[b + down]) / 4.0
		sum += fine[i]
	if sum > 0.0:
		for i in fine.size():
			fine[i] *= kg / kg_per_meter / sum
	return fine
