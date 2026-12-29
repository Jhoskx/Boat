extends RefCounted
## La arena de la duna: una rejilla de columnas con su altura en metros sobre lo que tapan.
## Cavar quita arena; desmoronarse solo la cambia de sitio.

const SIZE := 35 # columnas por lado
const CELL := 0.5 # metros entre columnas
const RADIUS := 8.0
const HEIGHT := 3.2
const MAX_SLOPE := 0.9 # más empinado, se desmorona
const FILM := 0.01 # por debajo de esto no queda arena que cavar
## Techo del puente del barco, enterrado en el centro.
const HOUSE := Vector3(5.5, 1.0, 4.5)

var heights := PackedFloat32Array()
var base := PackedFloat32Array()
var kg_per_meter: float # de una columna
var version := 0 # cambia cada vez que se mueve arena, para que la vista sepa cuándo redibujar
var unstable := false


func _init(total_kg: float) -> void:
	heights.resize(SIZE * SIZE)
	base.resize(SIZE * SIZE)
	var sum := 0.0
	for i in heights.size():
		var p := position_of(i)
		if absf(p.x) < HOUSE.x / 2 and absf(p.y) < HOUSE.z / 2:
			base[i] = HOUSE.y
		var dune := HEIGHT * pow(maxf(0.0, 1.0 - p.length_squared() / (RADIUS * RADIUS)), 2)
		heights[i] = maxf(0.0, dune - base[i])
		sum += heights[i]
	kg_per_meter = total_kg / sum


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


## Quita hasta kg de arena alrededor del punto. Devuelve lo que sacó de verdad.
func dig(point: Vector3, kg: float) -> float:
	var center := Vector2(point.x, point.z)
	var radius := 0.55 * pow(kg, 1.0 / 3.0)
	var weights := {}
	for i in heights.size():
		var near := 1.0 - center.distance_squared_to(position_of(i)) / (radius * radius)
		if near > 0.0 and heights[i] > 0.0:
			weights[i] = near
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
			if heights[i] <= 0.0001:
				heights[i] = 0.0
				weights.erase(i)
	version += 1
	unstable = true
	return kg - maxf(0.0, left) * kg_per_meter


## Un paso de desmoronamiento: la arena resbala donde la pendiente es excesiva. No cambia el total.
func settle() -> void:
	if not unstable:
		return
	unstable = false
	for i in heights.size():
		if i % SIZE < SIZE - 1:
			_slide(i, i + 1)
		if i + SIZE < heights.size():
			_slide(i, i + SIZE)
	version += 1


func _slide(a: int, b: int) -> void:
	var diff := base[a] + heights[a] - base[b] - heights[b]
	var excess := absf(diff) - MAX_SLOPE * CELL
	if excess <= 0.01:
		return
	var from := a if diff > 0.0 else b
	var amount := minf(heights[from], excess * 0.3)
	if amount <= 0.0:
		return
	heights[from] -= amount
	heights[b if from == a else a] += amount
	unstable = true
