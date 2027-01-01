extends Node3D
## La arena: dibuja por trozos los bloques del modelo, en segundo plano, y deja cavarlos.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")
const Build = preload("res://support/build.gd")
const Textures = preload("res://support/textures.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Hud = preload("res://view/hud.gd")
const Grains = preload("res://view/grains.gd")
const COLOR := Color(1.0, 0.79, 0.4)
const DULL := 0.92 # a pleno sol, más clara se quema y no se ven las huellas
const MAX_JOBS := 6
const REDRAW_SECONDS := 0.05
const BIG_FALL := 40.0 # bloques caídos casi a la vez para que sea un derrumbe y no unos granos
const PAD := 2 # bloques de los trozos vecinos que hacen falta por cada lado
const N := SandField.CHUNK + PAD * 2
const SOLID := 2.0 # bloque del barco: apoya la arena, pero no se dibuja
## Las 12 aristas de un cubo, como pares de esquinas. Bits de una esquina: 1 = y, 2 = x, 4 = z.
const EDGES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7), Vector2i(0, 2), Vector2i(1, 3), Vector2i(4, 6), Vector2i(5, 7), Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7)]
const CORNERS: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(1, 1, 0), Vector3(0, 0, 1), Vector3(0, 1, 1), Vector3(1, 0, 1), Vector3(1, 1, 1)]

var state: GameState
var player: Player
var effects: Effects
var grains: Grains
var material := StandardMaterial3D.new()
var chunks := {} # trozo -> Interactable
var jobs := {} # trozo -> tarea en segundo plano
var results := {} # trozo -> malla calculada; se usa con el cerrojo
var lock := Mutex.new()
var wait := 0.0
var hum: AudioStreamPlayer # aspiradora
var last_wall: Array[Node] = [] # la costa que cierra el canal, hasta que se vuela
var rubble := 0.0 # bloques caídos hace poco
var toss_to := Vector3.ZERO # adónde va la arena que lleva la pala


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_grains: Grains) -> void:
	grains = the_grains
	state = game_state
	player = the_player
	effects = the_effects
	material.albedo_color = COLOR * DULL
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.albedo_texture = Textures.stains("sand", 0.02, Color(0.86, 0.84, 0.82), Color.WHITE, 0.2, 0.7)
	material.normal_enabled = true
	material.normal_scale = 0.6
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP # con el sol bajo, las ondas no se vuelven manchas negras
	material.metallic_specular = 0.2
	material.normal_texture = Textures.relief("sand_relief", 0.02, 9.0, 5)
	Textures.wrap(material, Vector3(0.1, 0.25, 0.3), true) # más estrechas en z: ondas como las del viento
	player.tossed.connect(func(from: Vector3) -> void: grains.throw(from, toss_to))
	grains.landed.connect(effects.play.bind("pour"))


## El suelo que rodea la arena que se puede cavar, y su fondo.
func _build_ground() -> void:
	var from := state.field.origin
	var to := from + Vector3(SandField.NX, SandField.NY, SandField.NZ) * state.field.cell
	var shore := SandField.SHORE
	var canal := SandField.CANAL
	for edges: Array in [[-600.0, from.x, shore, to.z, 0.0], [to.x, 600.0, shore, to.z, 0.0], [-600.0, 600.0, to.z, 550.0, 0.0], [from.x, canal.position.x, shore, from.z, 0.0], [canal.end.x, to.x, shore, from.z, 0.0],
			[canal.position.x, canal.end.x, shore, from.z, SandField.CANAL_FLOOR if state.sailed else 0.0], [from.x, to.x, from.z, to.z, from.y]]:
		if edges[1] <= edges[0]: # en las primeras etapas, el canal es más ancho que el terreno
			continue
		var thick: float = edges[4] - from.y + 6.0 # hasta el fondo, para que no se vea por debajo
		var size := Vector3(edges[1] - edges[0], thick, edges[3] - edges[2])
		var center := Vector3((edges[0] + edges[1]) / 2, edges[4] - thick / 2, (edges[2] + edges[3]) / 2)
		Build.slab(self, size, center, COLOR).mesh.material = material
		Build.collider(self, size, center)
		if edges[0] == canal.position.x and not state.sailed:
			last_wall = [get_child(-2), get_child(-1)]


func _ready() -> void:
	hum = effects.loop(0.5, 0.35)
	_build_ground()
	while state.field.dirty or jobs: # la pantalla principal está en pausa: se dibuja todo ya
		_start_jobs()
		for chunk: Vector3i in jobs.keys():
			_finish(chunk)


func _exit_tree() -> void:
	for chunk: Vector3i in jobs:
		WorkerThreadPool.wait_for_task_completion(jobs[chunk])


func _process(delta: float) -> void:
	material.albedo_color = COLOR * DULL * Color.WHITE.lerp(Color(0.62, 0.57, 0.53), state.weather.wet) # mojada, más oscura
	for chunk: Vector3i in jobs.keys():
		if WorkerThreadPool.is_task_completed(jobs[chunk]):
			_finish(chunk)
	if state.sailed and last_wall:
		for part in last_wall:
			part.queue_free()
		last_wall.clear()
	wait -= delta
	if wait <= 0.0:
		wait = REDRAW_SECONDS * (3.0 if state.stage >= 3 else 1.0) # bloques grandes y mucha arena en marcha
		_start_jobs()
	hum.volume_linear = move_toward(hum.volume_linear, 0.35 if player.sucking else 0.0, delta * 3.0)
	rubble = move_toward(rubble, 0.0, delta * BIG_FALL)
	_tell_news()


## Techos que crujen o caen.
func _tell_news() -> void:
	var field := state.field
	if field.creaks:
		effects.play("creak")
		grains.drop(field.creaks.pick_random())
		field.creaks.clear()
	if field.falls:
		grains.drop(field.falls.pick_random())
		rubble += field.falls.size()
		if rubble > BIG_FALL:
			if not effects.sounds.collapse.playing:
				effects.play("collapse")
			if field.falls[0].distance_to(player.position) < 6.0:
				player.shake = 0.03
		field.falls.clear()


func _dig(point: Vector3) -> bool:
	if player.selected == "vacuum" and not player.driving:
		return _suck(point)
	if not player.driving and player.selected == "hose":
		return state.spray(point, Player.SUCK_SECONDS) > 0.0
	if not player.driving and player.selected == "auger":
		if not state.drill(point, Player.SUCK_SECONDS):
			return false
		if randf() < 0.3:
			effects.burst(point, COLOR)
		if state.well_near(point).depth >= GameState.WELL_DEPTH:
			effects.play("clang")
		return true
	if not player.driving and player.selected == "cannon":
		if state.blast(point) == 0.0:
			return false
		effects.play("collapse")
		effects.burst(point, COLOR)
		grains.throw(point, point + (point - player.position).normalized() * 15.0 + Vector3(0, 8, 0))
		return true
	if not player.driving and player.selected == "quaker":
		if not state.hammer(point):
			return false
		effects.play("creak")
		effects.play("groan")
		player.shake = 0.04
		return true
	var powered := player.driving or state.dig_speed() > 1.0
	var to := _store_place(point)
	if (state.scoop(point) if player.driving else state.dig(point)) == 0.0:
		return false
	effects.play("dig")
	if powered:
		effects.play("motor")
	if state.weather.wet < Grains.WET: # mojada no levanta polvo
		effects.burst(point, COLOR)
	if player.driving:
		grains.throw(point, to)
	toss_to = to # la pala la lanza al acabar el gesto
	return true


func _suck(point: Vector3) -> bool:
	if state.suck(point, Player.SUCK_SECONDS) == 0.0:
		return false
	if randf() < 0.4:
		grains.throw(point, player.position + Vector3(0, 1.2, 0))
	return true


## Hacia dónde vuela la arena.
func _store_place(point: Vector3) -> Vector3:
	if player.driving:
		return state.excavator_pos + Vector3(0, 2.2, 0)
	return state.barrow_pos + Vector3(0, 0.9, 0) if state.store_for(point) == "barrow" else player.position + Vector3(0, 1.2, 0)


## Aviso de que lo que se saque de ahí se vende, pero no acerca al final de la etapa.
func _warning(point: Vector3) -> String:
	return "" if state.stage_done() or state.field.in_zone(Vector2(point.x, point.z)) else tr("    Aquí no cuenta para la etapa: solo se vende")


func _prompt() -> String:
	var point := player.ray.get_collision_point()
	if player.driving:
		if state.hopper_full():
			return tr("Tolva llena: llévala al kiosko    [E]: bajar")
		return tr("Mantén clic: cavar    [E]: bajar") + (tr("    Sin batería: va despacio") if state.battery < state.scoop_energy() else "") + _warning(point)
	if player.hands_busy():
		return tr("Tienes las manos ocupadas")
	if player.selected == "auger":
		var trouble := state.drill_trouble(point)
		return trouble if trouble else tr("Mantén clic: perforar un pozo    %s de %s m") % [Hud.decimal(state.well_near(point).get("depth", 0.0)), Hud.decimal(GameState.WELL_DEPTH)] + _warning(point)
	if player.selected == "hose":
		return tr("Mantén clic: deshacer la arena con agua. No se vende") + _warning(point) if state.battery > 0.0 else tr("El cañón de agua no tiene batería")
	if player.selected in ["cannon", "quaker"]:
		if state.battery < state.tool_energy(player.selected):
			return tr("Sin batería suficiente: gasta %d julios por golpe") % roundi(state.tool_energy(player.selected))
		return tr("Clic: disparar. Esta arena no se vende") + _warning(point) if player.selected == "cannon" else tr("Clic: sacudir %s m alrededor") % Hud.decimal(state.stat("quaker"))
	if not state.store_for(point):
		if state.has("vacuum"):
			return tr("Bolsa llena: vende la arena en el kiosko")
		return tr("Carretilla llena: llévala al kiosko") if state.barrow_near(point) else tr("Acerca la carretilla, o compra la aspiradora, que trae bolsa")
	if player.selected == "vacuum":
		var trouble := state.vacuum_trouble()
		return trouble + tr("    1: volver a la pala") if trouble else tr("Mantén clic: aspirar    1: volver a la pala") + _warning(point)
	return tr("Mantén clic: cavar") + _warning(point)


# --- Malla ---

func _start_jobs() -> void:
	var dirty := state.field.dirty
	for chunk: Vector3i in dirty.keys():
		if jobs.size() >= MAX_JOBS:
			return
		if not jobs.has(chunk):
			dirty.erase(chunk)
			var data := _sample(chunk)
			var cell := state.field.cell
			var origin := state.field.origin + (Vector3(chunk * SandField.CHUNK) - Vector3.ONE * (PAD - 0.5)) * cell
			jobs[chunk] = WorkerThreadPool.add_task(func() -> void:
				var result := _mesh(data, origin, cell)
				lock.lock()
				results[chunk] = result
				lock.unlock())


func _finish(chunk: Vector3i) -> void:
	WorkerThreadPool.wait_for_task_completion(jobs[chunk])
	jobs.erase(chunk)
	lock.lock()
	var result: Array = results[chunk]
	results.erase(chunk)
	lock.unlock()
	if not chunks.has(chunk):
		if not result:
			return
		var made := Interactable.new(self, Vector3.ONE, Vector3.ZERO)
		made.collision_layer = 2
		made.shape.shape = ConcavePolygonShape3D.new()
		made.prompt = _prompt
		made.use_tool = _dig
		var view := MeshInstance3D.new()
		view.mesh = ArrayMesh.new()
		view.material_override = material
		made.add_child(view)
		chunks[chunk] = made
	var body: Interactable = chunks[chunk]
	var mesh: ArrayMesh = body.get_child(1).mesh
	mesh.clear_surfaces()
	body.shape.disabled = not result
	if result:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result[0])
		body.shape.shape.set_faces(result[1])


## Copia de los bloques de un trozo y de su borde, para calcular sin tocar el modelo. Orden: z, x, y.
func _sample(chunk: Vector3i) -> PackedFloat32Array:
	var field := state.field
	var first := chunk * SandField.CHUNK - Vector3i.ONE * PAD
	var data := PackedFloat32Array()
	for z in N:
		var row := clampi(first.z + z, 0, SandField.NZ - 1) * SandField.NX
		for x in N:
			var c := row + clampi(first.x + x, 0, SandField.NX - 1)
			if first.y < 0:
				data.append_array([1.0, 1.0])
			data.append_array(field.fill.slice(c * SandField.NY + maxi(first.y, 0), c * SandField.NY + mini(first.y + N, SandField.NY)))
			if first.y + N > SandField.NY:
				data.append_array([0.0, 0.0])
			for y in mini(N, field.solid[c] - first.y):
				data[data.size() - N + y] = SOLID
	return data


## Superficie suave entre bloques llenos y vacíos (surface nets). Devuelve [malla, caras para chocar], o vacío.
static func _mesh(data: PackedFloat32Array, origin: Vector3, cell: float) -> Array:
	const SX := N
	const SZ := N * N
	var corner := PackedInt32Array([0, 1, SX, SX + 1, SZ, SZ + 1, SZ + SX, SZ + SX + 1])
	var low := PackedInt32Array() # primer bloque vacío y último lleno de cada columna: fuera de ahí no hay superficie
	var high := PackedInt32Array()
	for c in N * N:
		var first := N
		var last := -1
		for y in N:
			if data[c * N + y] > 0.5:
				last = y
			elif first == N:
				first = y
		low.append(first)
		high.append(last)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var cells := PackedInt32Array()
	var vertex := PackedInt32Array()
	vertex.resize(N * N * N)
	var d := PackedFloat32Array()
	d.resize(8)
	for z in range(PAD - 1, N - PAD):
		for x in range(PAD - 1, N - PAD):
			var c := z * N + x
			var from := maxi(PAD - 1, mini(mini(low[c], low[c + 1]), mini(low[c + N], low[c + N + 1])) - 1)
			var to := mini(N - PAD - 1, maxi(maxi(high[c], high[c + 1]), maxi(high[c + N], high[c + N + 1])))
			for y in range(from, to + 1):
				var i := c * N + y
				var full := 0
				for k in 8:
					d[k] = minf(data[i + corner[k]], 1.0)
					if d[k] > 0.5:
						full += 1
				if full == 0 or full == 8:
					continue
				var sum := Vector3.ZERO
				var count := 0
				for e in 12:
					var edge := EDGES[e]
					var a := d[edge.x]
					var b := d[edge.y]
					if e < 4 and a > 0.5 and b <= 0.5 and (a == 1.0 or b == 0.0): # superficie: su altura exacta
						sum += CORNERS[edge.x] + Vector3(0, 0.5 + b if a == 1.0 else a - 0.5, 0)
						count += 1
					elif (a > 0.5) != (b > 0.5):
						sum += CORNERS[edge.x].lerp(CORNERS[edge.y], (0.5 - a) / (b - a))
						count += 1
				var point := origin + (Vector3(x, y, z) + sum / count) * cell
				vertex[i] = points.size()
				cells.append(i)
				points.append(point)
				var facing := _facing(data, i)
				normals.append(Vector3(facing.x, facing.y, facing.z))
				var shade := 1.0 - clampf(-point.y * 0.13, 0.0, 0.45) - clampf(facing.w * 2.5, 0.0, 0.3) # más oscura en lo hondo y en los hoyos
				colors.append(Color(shade, shade, shade))
	var indices := PackedInt32Array()
	for i in cells:
		var y := i % N
		var x := i / N % N
		var z := i / SZ
		for axis in 3: # arista que sale del bloque i hacia x, y o z
			var ahead: int = [SX, 1, SZ][axis]
			var u: int = [1, SZ, SX][axis]
			var w: int = [SZ, SX, 1][axis]
			if x < PAD or y < PAD or z < PAD:
				continue # es de otro trozo
			var here := data[i]
			var there := data[i + ahead]
			if (here > 0.5) == (there > 0.5) or maxf(here, there) == SOLID:
				continue
			var q0 := vertex[i]
			var q1 := vertex[i - u]
			var q2 := vertex[i - u - w]
			var q3 := vertex[i - w]
			if here > there:
				indices.append_array([q0, q2, q1, q0, q3, q2])
			else:
				indices.append_array([q0, q1, q2, q0, q2, q3])
	if not indices:
		return []
	var faces := PackedVector3Array()
	for i in indices:
		faces.append(points[i])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	return [arrays, faces]


## Hacia dónde mira la superficie, con los 4 × 4 × 4 bloques de alrededor. En w, cuánto se hunde respecto a su borde.
static func _facing(data: PackedFloat32Array, i: int) -> Vector4:
	var slope := Vector3.ZERO
	var bottom := 0.0
	var top := 0.0
	var hollow := 0.0
	for z in 4:
		for x in 4:
			var k := i + ((z - 1) * N + x - 1) * N - 1
			var a := minf(data[k], 1.0)
			var b := minf(data[k + 1], 1.0)
			var c := minf(data[k + 2], 1.0)
			var e := minf(data[k + 3], 1.0)
			var tall := a + b + c + e
			slope.x += tall if x < 2 else -tall
			slope.z += tall if z < 2 else -tall
			slope.y += a + b - c - e
			bottom += a
			hollow += tall / 12.0 if x % 3 == 0 or z % 3 == 0 else -tall / 4.0
			top += e
	if bottom > 15.9 and top < 0.1: # terreno normal: la suma de cada columna es su altura
		slope.y = 16.0
	else:
		hollow = 0.0
	slope = slope.normalized() if slope else Vector3.UP
	return Vector4(slope.x, slope.y, slope.z, hollow)
