extends Node3D
## La duna: dibuja las columnas de arena del modelo y deja cavarlas.

const GameState = preload("res://model/game_state.gd")
const SandField = preload("res://model/sand_field.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const Grains = preload("res://view/grains.gd")
const COLOR := Color(0.93, 0.78, 0.5)
const HIDDEN_Y := -0.05 # donde ya no hay arena, la malla queda bajo el suelo

var state: GameState
var player: Player
var effects: Effects
var grains: Grains
var body: Interactable
var map := HeightMapShape3D.new()
var mesh := ArrayMesh.new()
var material := StandardMaterial3D.new()
var indices := PackedInt32Array()
var shown_version := -1
var wait := 0.0 # en una avalancha se redibuja unas 25 veces por segundo


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_grains: Grains) -> void:
	grains = the_grains
	state = game_state
	player = the_player
	effects = the_effects
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	var view := MeshInstance3D.new()
	view.mesh = mesh
	add_child(view)

	body = Interactable.new(self, Vector3.ONE, Vector3.ZERO)
	body.collision_layer = 2
	map.map_width = SandField.SIZE
	map.map_depth = SandField.SIZE
	body.shape.shape = map
	body.shape.scale = Vector3.ONE * SandField.CELL
	body.prompt = _prompt
	body.use_tool = _dig

	var n := SandField.SIZE
	for z in n - 1:
		for x in n - 1:
			var i := z * n + x
			indices.append_array([i, i + 1, i + n, i + 1, i + n + 1, i + n])


func _ready() -> void:
	_redraw() # la pantalla principal está en pausa y no llega a _process()


func _process(delta: float) -> void:
	wait -= delta
	material.albedo_color = Color.WHITE.lerp(Color(0.62, 0.57, 0.53), state.weather.wet) # mojada, más oscura
	if shown_version != state.field.version and wait <= 0.0:
		wait = 0.04
		shown_version = state.field.version
		_redraw()


func _dig(point: Vector3) -> bool:
	if state.dig(point) == 0.0:
		return false
	effects.play("dig")
	if state.weather.wet < Grains.WET: # mojada no levanta polvo
		effects.burst(point, COLOR)
	grains.throw(point)
	return true


func _prompt() -> String:
	if player.hands_busy():
		return "Tienes las manos ocupadas"
	if state.barrow_full():
		return "Carretilla llena: llévala a VENDER"
	if not state.barrow_near(player.ray.get_collision_point()):
		return "Acerca la carretilla para cavar aquí"
	return "Mantén clic: cavar" + ("    Q: poner aquí la lona" if state.levels.tarp > 0 else "")


func _redraw() -> void:
	var field := state.field
	var n := SandField.SIZE
	var ys := PackedFloat32Array()
	ys.resize(n * n)
	for i in ys.size():
		ys[i] = field.base[i] + field.heights[i] if field.heights[i] > SandField.FILM else HIDDEN_Y
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var data := PackedFloat32Array()
	points.resize(n * n)
	normals.resize(n * n)
	colors.resize(n * n)
	data.resize(n * n)
	for i in ys.size():
		var x := i % n
		var z := i / n
		points[i] = Vector3((x - n / 2) * SandField.CELL, ys[i], (z - n / 2) * SandField.CELL)
		var dx := ys[i - 1 if x > 0 else i] - ys[i + 1 if x < n - 1 else i]
		var dz := ys[i - n if z > 0 else i] - ys[i + n if z < n - 1 else i]
		normals[i] = Vector3(dx, 2.0 * SandField.CELL, dz).normalized()
		colors[i] = COLOR.darkened(clampf(0.3 - ys[i] * 0.1, 0.0, 0.3)) # más oscura cuanto más honda
		data[i] = ys[i] / SandField.CELL
	map.map_data = data
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.clear_surfaces()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
