extends Node3D
## El paisaje que rodea la arena que se cava: dunas, montañas, palmeras, matas y rocas. Solo adorna: no se toca ni se guarda.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")
const Build = preload("res://support/build.gd")
const LEAF := Color(0.36, 0.68, 0.2)
const TRUNK := Color(0.56, 0.38, 0.22)
const MOUNTAIN := Color(0.56, 0.56, 0.68)

var state: GameState
var sand: Material
var random := RandomNumberGenerator.new()


func _init(game_state: GameState, sand_material: Material) -> void:
	state = game_state
	sand = sand_material


func _ready() -> void:
	random.seed = 7 # el mismo paisaje en todas las partidas
	_build_dunes()
	_build_mountains()
	_scatter(_palm(), 46, Vector2(0.8, 1.4), true)
	_scatter(_tuft(), 420, Vector2(0.6, 1.6), false)
	_scatter(_rock(), 60, Vector2(0.4, 1.8), false)


## A la espalda del campamento y a los lados.
func _build_dunes() -> void:
	for i in 26:
		var at := Vector3(-150 + i * 30, 0, 95 + (i % 3) * 22) if i < 11 else Vector3((195 + (i % 4) * 30) * (1 if i % 2 else -1), 0, 90 - (i - 11) * 19)
		var tall := 7.0 + (i * 5 % 4) * 2.5
		var dune := Build.ball(self, 1.0, at - Vector3(0, tall, 0), Color.WHITE) # solo asoma la mitad de arriba
		dune.scale = Vector3(38 + (i * 7 % 5) * 7, tall * 2.0, 24 + (i * 3 % 4) * 6)
		dune.material_override = sand
		dune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_mountains() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in 34: # un arco que deja libre el mar
		var angle := lerpf(-0.25, PI + 0.25, i / 33.0)
		var far := random.randf_range(370, 470)
		var wide := random.randf_range(45, 85)
		var tall := random.randf_range(28, 80)
		_cone(tool, Transform3D(Basis.IDENTITY, Vector3(cos(angle) * far, -4, sin(angle) * far)), wide, 0.0, tall, 7, MOUNTAIN, MOUNTAIN.lightened(0.3), 0.25)
	var view := _show(tool)
	view.material_override.disable_fog = true # ya llevan el color de la distancia
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)


## Reparte copias por la franja que queda fuera del terreno: detrás del campamento y a los dos lados.
func _scatter(model: MeshInstance3D, count: int, sizes: Vector2, shadow: bool) -> void:
	var side := -state.field.origin.x + 8.0
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = model.mesh
	many.instance_count = count
	for i in count:
		var at := Vector3(random.randf_range(-95, 95), 0, random.randf_range(27, 72))
		if i % 2: # a los lados, hasta donde empieza la playa
			at = Vector3((side + 55.0 * pow(random.randf(), 1.5)) * (1 if i % 4 == 1 else -1), 0, random.randf_range(SandField.SHORE + 12.0, 30))
		if absf(at.x + 6.0) < 5.0 and at.z < 50.0: # el tendido eléctrico
			at.x -= 12.0
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(sizes.x, sizes.y)), at))
	var view := MultiMeshInstance3D.new()
	view.multimesh = many
	view.material_override = model.material_override
	if not shadow:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	model.free()


static func _palm() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var at := Vector3(0, -0.3, 0)
	for i in 7: # el tronco se curva a trozos
		var tilt := Basis(Vector3.BACK, -0.05 * i)
		_cone(tool, Transform3D(tilt, at), 0.26 - i * 0.015, 0.19 - i * 0.015, 0.95, 7, TRUNK.darkened(0.06 * (i % 2)), TRUNK)
		at += tilt.y * 0.9
	for ring: Array in [[8, 0.35, 3.2, 0.0], [6, 0.85, 2.5, 0.4]]:
		for i: int in ring[0]:
			_leaf(tool, Transform3D(Basis(Vector3.UP, i * TAU / ring[0] + ring[3]), at), ring[1], ring[2], LEAF.lightened(0.12 * (i % 3)))
	for i in 3:
		var turn := i * TAU / 3
		_cone(tool, Transform3D(Basis.IDENTITY, at + Vector3(cos(turn) * 0.22, -0.35, sin(turn) * 0.22)), 0.15, 0.1, 0.25, 6, Color(0.45, 0.28, 0.14), Color(0.55, 0.35, 0.18))
	return _show(tool)


## Hoja que sube y cae, doblada por el medio.
static func _leaf(tool: SurfaceTool, place: Transform3D, rise: float, long: float, color: Color) -> void:
	const PARTS := 5
	for i in PARTS:
		var a := float(i) / PARTS
		var b := float(i + 1) / PARTS
		var from := Vector3(a * long, (rise * a - 1.15 * a * a) * long * 0.6, 0)
		var to := Vector3(b * long, (rise * b - 1.15 * b * b) * long * 0.6, 0)
		var wide_a := 0.42 * sin(minf(a + 0.12, 1.0) * PI)
		var wide_b := 0.42 * sin(minf(b + 0.12, 1.0) * PI) if i < PARTS - 1 else 0.0
		for side: float in [-1.0, 1.0]:
			var fall := Vector3(0, -0.5, side)
			for p: Vector3 in [from, to, to + fall * wide_b, from, to + fall * wide_b, from + fall * wide_a]:
				tool.set_color(color if side > 0.0 else color.darkened(0.12))
				tool.add_vertex(place * p)


static func _tuft() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in 11:
		var turn := i * 2.4
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := out.cross(Vector3.UP) * 0.045
		var base := out * 0.06 * (i % 4)
		for p: Vector3 in [base - side, base + side, base + out * (0.1 + 0.05 * (i % 4)) + Vector3.UP * (0.4 + 0.12 * (i % 3))]:
			tool.set_color(Color(0.62, 0.72, 0.25).lerp(Color(0.86, 0.8, 0.38), (i % 3) / 2.0))
			tool.add_vertex(p)
	return _show(tool)


static func _rock() -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	_cone(tool, Transform3D(Basis.IDENTITY, Vector3(0, -0.2, 0)), 0.9, 0.5, 0.75, 6, Color(0.66, 0.52, 0.42), Color(0.78, 0.64, 0.52), 0.2)
	_cone(tool, Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.8, -0.2, 0.3)), 0.5, 0.25, 0.45, 5, Color(0.62, 0.49, 0.4), Color(0.74, 0.6, 0.5), 0.2)
	return _show(tool)


## Cono, o tronco de cono, de caras planas. uneven: cuánto se sale cada punto de su sitio.
static func _cone(tool: SurfaceTool, place: Transform3D, low: float, high: float, tall: float, sides: int, bottom: Color, top: Color, uneven := 0.0) -> void:
	var rings: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for i in sides:
		var turn := i * TAU / sides
		var push := 1.0 + uneven * sin(i * 5.3 + place.origin.x)
		rings[0].append(place * Vector3(cos(turn) * low * push, 0, sin(turn) * low * push))
		rings[1].append(place * Vector3(cos(turn) * high * push, tall, sin(turn) * high * push))
	var tip := place * Vector3(0, tall, 0)
	for i in sides:
		var j := (i + 1) % sides
		for p: Array in [[rings[0][i], bottom], [rings[0][j], bottom], [rings[1][j], top], [rings[0][i], bottom], [rings[1][j], top], [rings[1][i], top], [rings[1][i], top], [rings[1][j], top], [tip, top]]:
			tool.set_color(p[1])
			tool.add_vertex(p[0])


static func _show(tool: SurfaceTool) -> MeshInstance3D:
	tool.generate_normals()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.9
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var view := MeshInstance3D.new()
	view.mesh = tool.commit()
	view.material_override = paint
	return view
