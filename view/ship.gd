extends Node3D
## Lo que se desentierra del carguero: el mástil, el puente y, desde la etapa 2, la cubierta; en la 3, el casco con las bodegas huecas.
## Los adornos no chocan con nada: lo macizo es lo que cuenta SandField.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")
const Build = preload("res://support/build.gd")
const Merged = preload("res://support/merged.gd")
const Textures = preload("res://support/textures.gd")
const NAME := "ESPERANZA"
const WATERLINE := -7.4 # hasta aquí llega el mar cuando flota
const RED := Color(0.72, 0.19, 0.13) # pintura de la parte sumergida
const NAVY := Color(0.13, 0.22, 0.38)
const DECK_PAINT := Color(0.24, 0.5, 0.43)
const CREAM := Color(0.97, 0.93, 0.84)
const WHITE := Color(0.95, 0.95, 0.93)
const STEEL := Color(0.58, 0.62, 0.68)
const DARK := Color(0.16, 0.18, 0.23)
const GLASS := Color(0.16, 0.34, 0.5)
const YELLOW := Color(1.0, 0.76, 0.18)
const ORANGE := Color(1.0, 0.45, 0.12)
const BOW_LONG := 11.0

var state: GameState


func _init(game_state: GameState) -> void:
	state = game_state
	var house := SandField.HOUSE
	var deep := Vector3(house.x, house.y - SandField.DECK_Y, house.z) # baja hasta la cubierta
	var center := Vector3(0, (house.y + SandField.DECK_Y) / 2, 0)
	_rust(Build.slab(self, deep, center, CREAM))
	Build.collider(self, deep, center)
	Build.collider(self, Vector3(0.35, 8.0, 0.35), Vector3(0, 4.5, 0))
	var parts := Merged.new()
	_dress_house(parts)
	_dress_mast(parts)
	parts.show(self)


## Antes de esto no se sabe la etapa: la partida se carga después de crear las vistas.
func _ready() -> void:
	if state.stage < 2:
		return
	var deck := SandField.DECK
	var parts := Merged.new()
	if state.stage == 2:
		_wall(deck, state.field.origin.y, SandField.DECK_Y)
		for i in 4:
			_dress_cover(parts, Vector3(0, SandField.DECK_Y, -8.0 - i * 8.0))
	else:
		_build_hull()
		_dress_holds(parts)
		_dress_sides(parts)
		_dress_stern(parts)
	_dress_deck(parts)
	_dress_boats(parts)
	parts.show(self)
	make_sign(self, NAME, Vector3(0, -6.2, deck.end.y + 0.03), 0.0, 1.5)


# --- Casco ---

## El casco como lo cuenta SandField: suelo, costados con el hueco de cada compuerta y mamparos entre bodegas.
func _build_hull() -> void:
	if state.stage >= 4:
		_build_belts()
	var deck := SandField.DECK
	var floor_ := SandField.HOLD_FLOOR
	_wall(deck, state.field.origin.y if state.stage == 3 else SandField.KEEL, floor_)
	_wall(Rect2(5, deck.position.y, 2, deck.size.y), floor_, SandField.DECK_Y)
	var z := deck.end.y
	for i in SandField.HOLDS.size():
		var hold := SandField.HOLDS[i]
		var gate := SandField.GATES[i]
		_wall(Rect2(-5, hold.end.y, 10, z - hold.end.y), floor_, SandField.DECK_Y)
		_wall(Rect2(-7, gate.end.y, 2, (z if i == 0 else SandField.GATES[i - 1].position.y) - gate.end.y), floor_, SandField.DECK_Y)
		_wall(gate, SandField.DECK_Y - 0.5, SandField.DECK_Y) # el paso por encima de la compuerta
		z = hold.position.y
	_wall(Rect2(-5, deck.position.y, 10, z - deck.position.y), floor_, SandField.DECK_Y)
	_wall(Rect2(-7, deck.position.y, 2, SandField.GATES[-1].position.y - deck.position.y), floor_, SandField.DECK_Y)


## Con bloques de 2 m, la arena se queda a 1 m del casco: estos refuerzos llenan el hueco, menos en las compuertas y el motor.
func _build_belts() -> void:
	var deck := SandField.DECK
	var engine := _engine_gap()
	for side: Array in [[7.0, [engine], GameState.ENGINE.y], [-8.0, SandField.GATES, SandField.HOLD_FLOOR]]:
		var z := deck.end.y
		for gap: Rect2 in side[1]:
			_wall(Rect2(side[0], gap.end.y, 1, z - gap.end.y), SandField.KEEL, SandField.DECK_Y)
			_wall(Rect2(side[0], gap.position.y, 1, gap.size.y), SandField.KEEL, side[2])
			_wall(Rect2(side[0], gap.position.y, 1, gap.size.y), SandField.DECK_Y - 0.5, SandField.DECK_Y)
			z = gap.position.y
		_wall(Rect2(side[0], deck.position.y, 1, z - deck.position.y), SandField.KEEL, SandField.DECK_Y)


func _engine_gap() -> Rect2:
	return Rect2(7, GameState.ENGINE.z - 1.6, 1, 3.2)


## Un trozo de casco: rojo bajo la línea de flotación, azul encima y con la cubierta pintada.
func _wall(area: Rect2, bottom: float, top: float) -> void:
	var size := Vector3(area.size.x, top - bottom, area.size.y)
	var center := Vector3(area.get_center().x, (top + bottom) / 2, area.get_center().y)
	Build.collider(self, size, center)
	var line := clampf(WATERLINE, bottom, top)
	for part: Array in [[bottom, line, RED], [line, top, NAVY]]:
		if part[1] > part[0]:
			_rust(Build.slab(self, Vector3(size.x, part[1] - part[0], size.z), Vector3(center.x, (part[0] + part[1]) / 2, center.z), part[2]))
	if top == SandField.DECK_Y:
		_rust(Build.slab(self, Vector3(size.x, 0.04, size.z), Vector3(center.x, top + 0.02, center.z), DECK_PAINT))


## Pintura vieja: manchas de óxido y chapa abollada.
func _rust(part: MeshInstance3D) -> void:
	var paint: StandardMaterial3D = part.mesh.material
	paint.albedo_texture = Textures.stains("rust", 0.012, Color(0.82, 0.76, 0.72), Color.WHITE, 0.25, 0.55)
	paint.normal_enabled = true
	paint.normal_texture = Textures.relief("dents", 0.01, 3.0)
	paint.normal_scale = 0.25
	Textures.wrap(paint, Vector3(0.16, 0.07, 0.16), false) # alargadas hacia abajo, como chorreones


## Lo ancho que es el casco hacia cada lado.
func _edge() -> float:
	return 8.0 if state.stage >= 4 else 7.0


## Por fuera: la línea de flotación, las juntas de las planchas y el cintón bajo la cubierta.
func _dress_sides(parts: Merged) -> void:
	var deck := SandField.DECK
	var bottom := maxf(state.field.origin.y, SandField.KEEL)
	for side: float in [-1.0, 1.0]:
		var x := side * _edge()
		var gaps: Array = SandField.GATES if side < 0.0 else [_engine_gap()]
		var z := deck.end.y
		for gap: Rect2 in gaps + [Rect2(0, deck.position.y, 0, 0)]:
			var long := z - gap.end.y
			if long > 0.3:
				parts.box(Vector3(0.06, 0.28, long), Vector3(x, WATERLINE, z - long / 2), WHITE)
				for i in int(long / 2.6) + 1: # cuadernas: se adivinan bajo la chapa
					var at := z - 0.25 - i * 2.6
					parts.box(Vector3(0.07, WATERLINE - bottom, 0.14), Vector3(x, (bottom + WATERLINE) / 2, at), RED.darkened(0.18))
					parts.box(Vector3(0.07, -5.4 - WATERLINE, 0.14), Vector3(x, (WATERLINE - 5.4) / 2, at), NAVY.darkened(0.2))
			z = gap.position.y
		parts.box(Vector3(0.22, 0.3, deck.size.y), Vector3(x, SandField.DECK_Y - 0.25, deck.get_center().y), YELLOW)


## Por dentro: refuerzos en las paredes y el brocal que rodea cada bodega.
func _dress_holds(parts: Merged) -> void:
	var tall := SandField.DECK_Y - SandField.HOLD_FLOOR
	for hold: Rect2 in SandField.HOLDS:
		var middle := hold.get_center().y
		for z: float in [hold.position.y, hold.end.y]:
			for i in 5:
				parts.box(Vector3(0.16, tall, 0.16), Vector3(-4.0 + i * 2.0, SandField.DECK_Y - tall / 2, z), STEEL.darkened(0.25))
			parts.box(Vector3(10.3, 0.3, 0.16), Vector3(0, SandField.DECK_Y + 0.13, z), YELLOW)
		for x: float in [hold.position.x, hold.end.x]:
			parts.box(Vector3(0.16, 0.3, hold.size.y), Vector3(x, SandField.DECK_Y + 0.13, middle), YELLOW)


## La tapa de una bodega, de paneles plegables.
func _dress_cover(parts: Merged, at: Vector3) -> void:
	parts.box(Vector3(9.2, 0.14, 6.7), at + Vector3(0, 0.05, 0), YELLOW)
	for i in 6:
		parts.box(Vector3(8.8, 0.14, 0.96), at + Vector3(0, 0.12, -2.65 + i * 1.06), STEEL.lightened(0.1 * (i % 2)))


## La popa bajo el agua: la hélice y el timón.
func _dress_stern(parts: Merged) -> void:
	var at := Vector3(0, -15.0, SandField.DECK.end.y)
	var bronze := Color(0.85, 0.6, 0.22)
	parts.tube(0.42, 0.3, 1.5, at + Vector3(0, 0, 0.7), STEEL, Vector3(PI / 2, 0, 0))
	parts.ball(Vector3(0.8, 0.8, 1.1), at + Vector3(0, 0, 1.45), bronze)
	for i in 4:
		var turn := Basis(Vector3.BACK, i * PI / 2)
		var blade := SphereMesh.new()
		blade.radius = 0.5
		blade.height = 1.0
		blade.radial_segments = 12
		blade.rings = 6
		parts.add(blade, Transform3D(turn * Basis(Vector3.UP, 0.6) * Basis.from_scale(Vector3(1.0, 2.1, 0.14)), at + Vector3(0, 0, 1.4) + turn * Vector3(0, 1.15, 0)), bronze)
	parts.box(Vector3(0.28, 4.4, 1.7), at + Vector3(0, 0.5, 3.1), RED)
	parts.tube(0.16, 0.16, 2.6, at + Vector3(0, 3.6, 2.6), STEEL)
	parts.box(Vector3(0.5, 0.5, 3.4), at + Vector3(0, 4.9, 1.6), RED)


# --- Cubierta ---

func _dress_deck(parts: Merged) -> void:
	var deck := SandField.DECK
	var y := SandField.DECK_Y
	var edge := _edge() - 0.12
	for side: float in [-1.0, 1.0]:
		_rail(parts, Vector3(side * edge, y, deck.end.y - 0.12), Vector3(side * edge, y, deck.position.y + 0.12))
		for z: float in [3.6, -12.0, -20.0, -28.0, -36.6]: # bitas, para las amarras
			var at := Vector3(side * (edge - 0.45), y, z)
			parts.box(Vector3(0.4, 0.1, 1.0), at + Vector3(0, 0.08, 0), DARK)
			for dz: float in [-0.28, 0.28]:
				parts.tube(0.12, 0.12, 0.45, at + Vector3(0, 0.3, dz), DARK)
				parts.tube(0.17, 0.17, 0.08, at + Vector3(0, 0.53, dz), DARK)
		for z: float in [4.9, -3.4, -37.2]: # respiraderos
			var at := Vector3(side * 4.2, y, z)
			parts.tube(0.2, 0.16, 0.9, at + Vector3(0, 0.45, 0), CREAM)
			parts.ball(Vector3(0.62, 0.34, 0.62), at + Vector3(0, 0.95, 0), ORANGE)
	_rail(parts, Vector3(-edge, y, deck.end.y - 0.12), Vector3(edge, y, deck.end.y - 0.12))
	# Molinete de las anclas, en la punta.
	var winch := Vector3(0, y, deck.position.y + 1.0)
	parts.box(Vector3(2.6, 0.16, 1.1), winch + Vector3(0, 0.1, 0), DARK)
	parts.tube(0.34, 0.34, 2.0, winch + Vector3(0, 0.55, 0), YELLOW, Vector3(0, 0, PI / 2))
	for x: float in [-1.05, -0.35, 0.35, 1.05]:
		parts.tube(0.5, 0.5, 0.1, winch + Vector3(x, 0.55, 0), STEEL, Vector3(0, 0, PI / 2), 16)


## Barandilla blanca de dos barras.
static func _rail(parts: Merged, from: Vector3, to: Vector3) -> void:
	var long := from.distance_to(to)
	var count := maxi(1, roundi(long / 2.0))
	for i in count + 1:
		parts.rod(from.lerp(to, float(i) / count), from.lerp(to, float(i) / count) + Vector3.UP, 0.035, WHITE)
	for up: float in [0.5, 1.0]:
		parts.rod(from + Vector3.UP * up, to + Vector3.UP * up, 0.03, WHITE)


## Botes salvavidas, colgados a los lados del puente.
static func _dress_boats(parts: Merged) -> void:
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * 3.55, -1.5, 0.2)
		parts.ball(Vector3(1.15, 1.0, 3.3), at, ORANGE)
		parts.ball(Vector3(1.22, 0.22, 3.34), at, WHITE)
		parts.ball(Vector3(0.85, 0.75, 1.5), at + Vector3(0, 0.35, -0.2), ORANGE.lightened(0.15))
		for z: float in [-1.0, 1.0]: # pescantes
			var foot := Vector3(side * 2.75, -1.9, at.z + z)
			var top := Vector3(side * 3.0, -0.25, at.z + z)
			parts.rod(foot, top, 0.07, WHITE)
			parts.rod(top, top + Vector3(side * 0.6, 0.12, 0), 0.07, WHITE)
			parts.rod(top + Vector3(side * 0.55, 0.1, 0), at + Vector3(0, 0.3, z), 0.025, DARK)


# --- Puente ---

static func _dress_house(parts: Merged) -> void:
	var half := SandField.HOUSE / 2.0
	var roof := SandField.HOUSE.y
	# El techo sobresale, y cada piso tiene su cornisa.
	parts.box(Vector3(half.x * 2 + 0.7, 0.16, half.z * 2 + 0.7), Vector3(0, roof, 0), WHITE)
	parts.box(Vector3(half.x * 2 + 0.72, 0.08, half.z * 2 + 0.72), Vector3(0, roof - 0.1, 0), ORANGE)
	for y: float in [-0.35, -2.5]:
		parts.box(Vector3(half.x * 2 + 0.24, 0.12, half.z * 2 + 0.24), Vector3(0, y, 0), NAVY)
	for face in 4: # cada cara: ventanal del puente y ojos de buey debajo
		var turn := Basis(Vector3.UP, face * PI / 2)
		var wide := half.x if face % 2 == 0 else half.z
		var deep := half.z if face % 2 == 0 else half.x
		var angle := Vector3(0, face * PI / 2, 0)
		parts.box(Vector3(wide * 2 - 0.3, 0.72, 0.08), turn * Vector3(0, 0.42, deep), DARK, angle)
		var count := 5 if face % 2 == 0 else 4
		var step := (wide * 2 - 0.5) / count
		for i in count:
			parts.box(Vector3(step - 0.1, 0.56, 0.06), turn * Vector3((i - (count - 1) / 2.0) * step, 0.42, deep + 0.04), GLASS, angle)
		for y: float in [-1.3, -3.4]:
			for i in 3:
				if y < -3.0 and i == 1:
					continue # ahí va la puerta
				var at := turn * Vector3((i - 1) * wide * 0.62, y, deep + 0.02)
				parts.tube(0.24, 0.24, 0.05, at, GLASS, angle + Vector3(PI / 2, 0, 0), 16)
				parts.ring(0.22, 0.32, at, WHITE, angle + Vector3(PI / 2, 0, 0))
		parts.box(Vector3(0.95, 1.9, 0.08), turn * Vector3(0, -4.0, deep), NAVY, angle)
		parts.box(Vector3(0.8, 1.75, 0.1), turn * Vector3(0, -4.0, deep + 0.02), ORANGE.darkened(0.15), angle)
		parts.ball(Vector3.ONE * 0.1, turn * Vector3(0.28, -4.0, deep + 0.1), YELLOW)
		if face % 2 == 0: # salvavidas
			for x: float in [-1.0, 1.0]:
				parts.ring(0.17, 0.33, turn * Vector3(x * 0.95, -3.1, deep + 0.06), ORANGE, angle + Vector3(PI / 2, 0, 0))
	# En el techo: barandilla, foco, antena redonda y caja de señales.
	for side: float in [-1.0, 1.0]:
		var x := side * (half.x + 0.2)
		_low_rail(parts, Vector3(x, roof, half.z + 0.2), Vector3(x, roof, -half.z - 0.2))
		_low_rail(parts, Vector3(-half.x - 0.2, roof, side * (half.z + 0.2)), Vector3(half.x + 0.2, roof, side * (half.z + 0.2)))
	parts.box(Vector3(1.0, 0.45, 0.8), Vector3(-1.6, roof + 0.3, -1.2), ORANGE)
	parts.tube(0.1, 0.1, 0.7, Vector3(-1.7, roof + 0.35, 1.3), STEEL)
	parts.ball(Vector3(0.9, 0.75, 0.9), Vector3(-1.7, roof + 0.95, 1.3), WHITE)
	parts.tube(0.07, 0.07, 0.6, Vector3(1.9, roof + 0.3, 1.5), STEEL)
	parts.tube(0.2, 0.28, 0.4, Vector3(1.9, roof + 0.7, 1.5), DARK, Vector3(PI / 2, 0, 0))
	parts.tube(0.24, 0.24, 0.04, Vector3(1.9, roof + 0.7, 1.72), Color(1.0, 0.96, 0.75), Vector3(PI / 2, 0, 0))


static func _low_rail(parts: Merged, from: Vector3, to: Vector3) -> void:
	for i in 4:
		parts.rod(from.lerp(to, i / 3.0), from.lerp(to, i / 3.0) + Vector3.UP * 0.55, 0.025, WHITE)
	parts.rod(from + Vector3.UP * 0.55, to + Vector3.UP * 0.55, 0.025, WHITE)
	parts.rod(from + Vector3.UP * 0.3, to + Vector3.UP * 0.3, 0.018, WHITE)


static func _dress_mast(parts: Merged) -> void:
	parts.tube(0.22, 0.13, 6.2, Vector3(0, 4.0, 0), CREAM)
	parts.tube(0.13, 0.08, 1.5, Vector3(0, 7.8, 0), ORANGE)
	parts.ball(Vector3.ONE * 0.4, Vector3(0, 8.6, 0), Color(0.95, 0.2, 0.15))
	for y: float in [2.2, 2.6, 3.0, 3.4, 3.8, 4.2, 4.6]: # peldaños
		parts.rod(Vector3(-0.22, y, 0.18), Vector3(0.22, y, 0.18), 0.025, STEEL)
	# La cofa, con su barandilla, y el radar encima.
	parts.tube(0.5, 0.75, 0.16, Vector3(0, 5.0, 0), WHITE, Vector3.ZERO, 16)
	parts.ring(0.7, 0.76, Vector3(0, 5.45, 0), WHITE)
	for i in 6:
		var at := Vector3(cos(i * TAU / 6), 0, sin(i * TAU / 6)) * 0.73
		parts.rod(at + Vector3(0, 5.05, 0), at + Vector3(0, 5.45, 0), 0.02, WHITE)
	parts.box(Vector3(1.9, 0.22, 0.16), Vector3(0, 5.75, 0.35), WHITE, Vector3(0, 0.5, 0))
	parts.box(Vector3(0.3, 0.3, 0.3), Vector3(0, 5.55, 0.3), DARK)
	# Vergas con las luces de navegación, y los cables que sujetan el mástil.
	parts.rod(Vector3(-1.5, 6.4, 0), Vector3(1.5, 6.4, 0), 0.06, CREAM)
	parts.rod(Vector3(-0.9, 7.4, 0), Vector3(0.9, 7.4, 0), 0.05, CREAM)
	parts.ball(Vector3.ONE * 0.24, Vector3(-1.5, 6.5, 0), Color(0.95, 0.2, 0.15))
	parts.ball(Vector3.ONE * 0.24, Vector3(1.5, 6.5, 0), Color(0.2, 0.85, 0.35))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			parts.rod(Vector3(0, 6.9, 0), Vector3(x * 2.7, 1.1, z * 2.2), 0.018, DARK)
	# La bandera, con un pliegue.
	for i in 4:
		parts.box(Vector3(0.34, 0.62, 0.03), Vector3(0.3 + i * 0.31, 6.95, sin(i * 1.3) * 0.07), YELLOW if i % 2 == 0 else ORANGE, Vector3(0, cos(i * 1.3) * -0.3, 0))


## Letras con relieve: un texto plano se ve roto de lejos. size: alto en metros.
static func make_sign(parent: Node3D, text: String, at: Vector3, yaw: float, size: float) -> void:
	var letters := TextMesh.new()
	letters.text = text
	letters.font_size = 64
	letters.pixel_size = size / 64.0
	letters.depth = 0.06
	Build.mesh(parent, letters, at, WHITE).rotation.y = yaw


# --- Proa ---

## La punta del barco. Se hace al final, cuando deja de taparla la arena.
static func build_bow(parent: Node3D) -> void:
	var start := SandField.DECK.position.y
	var top := SandField.DECK_Y + 1.3
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band: Array in [[SandField.KEEL, WATERLINE - 0.14, RED], [WATERLINE - 0.14, WATERLINE + 0.14, WHITE], [WATERLINE + 0.14, top - 0.15, NAVY], [top - 0.15, top, YELLOW]]:
		for side: float in [-1.0, 1.0]:
			for row in 4:
				for i in 14:
					var corners: Array[Vector3] = []
					for c: Vector2 in [Vector2(i, row), Vector2(i + 1, row), Vector2(i + 1, row + 1), Vector2(i, row + 1)]:
						corners.append(_bow_point(c.x / 14.0, lerpf(band[0], band[1], c.y / 4.0), side, start, top))
					for k: int in ([0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]):
						tool.set_color(band[2])
						tool.add_vertex(corners[k])
	for i in 14: # la cubierta de la punta
		var near := _bow_point(i / 14.0, SandField.DECK_Y + 0.9, 1.0, start, top)
		var far := _bow_point((i + 1) / 14.0, SandField.DECK_Y + 0.9, 1.0, start, top)
		for p: Vector3 in [near, near * Vector3(-1, 1, 1), far * Vector3(-1, 1, 1), near, far * Vector3(-1, 1, 1), far]:
			tool.set_color(DECK_PAINT)
			tool.add_vertex(p)
	tool.generate_normals()
	var hull := MeshInstance3D.new()
	hull.mesh = tool.commit()
	hull.material_override = Merged.paint()
	hull.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	parent.add_child(hull)
	var parts := Merged.new()
	parts.box(Vector3(16, 1.0, 0.2), Vector3(0, SandField.DECK_Y + 0.45, start), CREAM) # el escalón
	for side: float in [-1.0, 1.0]: # anclas
		var at := _bow_point(0.5, -6.3, side, start, top) + Vector3(side * 0.12, 0, 0)
		parts.rod(at + Vector3(0, 0.5, 0), at + Vector3(side * -0.2, -0.9, 0), 0.1, DARK)
		parts.rod(at + Vector3(side * -0.2, -0.9, 0), at + Vector3(0, -0.4, -0.6), 0.1, DARK)
		parts.rod(at + Vector3(side * -0.2, -0.9, 0), at + Vector3(0, -0.4, 0.6), 0.1, DARK)
		parts.ring(0.14, 0.26, at + Vector3(0, 0.6, 0), DARK, Vector3(0, 0, PI / 2))
	parts.rod(Vector3(0, SandField.DECK_Y + 0.9, start - BOW_LONG + 2.0), Vector3(0, SandField.DECK_Y + 4.0, start - BOW_LONG + 1.6), 0.07, CREAM)
	parts.show(parent)
	for side: float in [-1.0, 1.0]:
		var from := _bow_point(0.15, -5.7, side, start, top)
		var to := _bow_point(0.5, -5.7, side, start, top)
		var way := to - from
		make_sign(parent, NAME, (from + to) / 2 + Vector3(side * 0.5, 0, -0.1), atan2(-way.z, way.x) if side > 0.0 else atan2(way.z, -way.x), 0.8)


## Un punto del costado de la proa: t va de la cubierta (0) a la punta (1). Abajo es más afilada y más corta.
static func _bow_point(t: float, y: float, side: float, start: float, top: float) -> Vector3:
	var up := inverse_lerp(SandField.KEEL, top, y)
	var long := BOW_LONG * lerpf(0.62, 1.0, up * up)
	var wide := 8.0 * pow(1.0 - t * t, lerpf(1.1, 0.62, up))
	return Vector3(side * wide, y, start - t * long)
