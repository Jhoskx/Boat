extends MeshInstance3D
## La lona: cubre el terreno alrededor de donde se pone.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")

var state: GameState
var shown := []


func _init(game_state: GameState) -> void:
	state = game_state
	mesh = ArrayMesh.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.2, 0.45, 0.75)
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = material


func _ready() -> void:
	_process(0.0) # la pantalla principal está en pausa


func _process(_delta: float) -> void:
	var now := [state.tarp_on, state.tarp_pos, state.levels.tarp, state.field.version]
	if now == shown:
		return
	shown = now
	mesh.clear_surfaces()
	if not state.tarp_on:
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := SandField.NX
	var reach := ceili(state.stat("tarp") / state.field.cell) + 1
	var center := state.field.column(state.tarp_pos)
	var empty := true
	for dz in range(-reach, reach):
		for dx in range(-reach, reach):
			var x := center % n + dx
			var z := center / n + dz
			if x < 0 or z < 0 or x + 1 >= n or z + 1 >= SandField.NZ:
				continue
			var i := z * n + x
			var corners := [i, i + 1, i + n, i + n + 1].map(_corner)
			var middle: Vector3 = (corners[0] + corners[3]) / 2.0
			if Vector2(middle.x - state.tarp_pos.x, middle.z - state.tarp_pos.z).length() <= state.stat("tarp"):
				empty = false
				for k: int in [0, 1, 2, 1, 3, 2]:
					tool.add_vertex(corners[k])
	if not empty:
		tool.generate_normals()
		tool.commit(mesh)


func _corner(i: int) -> Vector3:
	var p := state.field.center_of(i)
	return Vector3(p.x, state.field.top(i) + 0.06, p.y)
