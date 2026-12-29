extends Node3D
## El carguero, con lo que se mueve con él: los montones de arena y las argollas.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")

var state: GameState
var player: Player
var effects: Effects
var hooks: Array[Node3D] = []
var mounds: Array[MeshInstance3D] = []
var mound_bodies: Array[Interactable] = []


func _init(game_state: GameState, the_player: Player, the_effects: Effects) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	_build_hull()
	_build_mounds()


## Muestra la partida cargada, sin animaciones.
func restore() -> void:
	position.z = state.distance / 100.0
	for i in GameState.MOUNDS:
		_refresh_mound(i)


## Lleva el barco hasta donde dicen las reglas y vuelve a mostrar la arena.
func advance() -> void:
	for i in GameState.MOUNDS:
		_refresh_mound(i)
	create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(self, "position:z", state.distance / 100.0, 1.5)


func _dig(point: Vector3, i: int) -> void:
	state.dig(i)
	effects.play("dig")
	effects.burst(point, Color(0.93, 0.78, 0.5))
	_refresh_mound(i)


func _refresh_mound(i: int) -> void:
	var amount: float = state.sand[i]
	mounds[i].visible = amount > 0.0
	mounds[i].scale = Vector3(0.6 + 0.4 * amount, maxf(0.05, amount), 0.6 + 0.4 * amount)
	mound_bodies[i].shape.disabled = amount <= 0.0


func _hook_cable(side: int) -> void:
	if player.held_cable == side:
		state.attached[side] = true
		player.held_cable = -1
		effects.play("clang")


func _hook_prompt(side: int) -> String:
	if player.held_cable == side:
		return "E: enganchar"
	return "Cable enganchado" if state.attached[side] else "Aquí va el cable %s" % GameState.SIDE_NAMES[side]


func _build_hull() -> void:
	var red := Color(0.7, 0.2, 0.17)
	var navy := Color(0.16, 0.25, 0.4)
	# Punta de la proa en z = 0; el casco se extiende hacia -Z.
	for part: Array in [[7.0, 2.5, red], [15.0, 13.5, navy], [1.0, 21.5, Color(0.93, 0.93, 0.9)]]:
		var bow := PrismMesh.new()
		bow.size = Vector3(24, 12, part[0])
		Build.mesh(self, bow, Vector3(0, part[1], -6), part[2]).rotation.x = PI / 2
		Build.box(self, Vector3(24, part[0], 130), Vector3(0, part[1], -77), part[2])
	var hull := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var convex := ConvexPolygonShape3D.new()
	convex.points = PackedVector3Array([Vector3(0, -1, 0), Vector3(-12, -1, -12), Vector3(12, -1, -12), Vector3(0, 20, 0), Vector3(-12, 20, -12), Vector3(12, 20, -12)])
	shape.shape = convex
	hull.add_child(shape)
	add_child(hull)
	for x in 4:
		for z in 9:
			for y in 1 + (x * 7 + z * 5) % 3:
				Build.box(self, Vector3(5, 3, 9.4), Vector3(-8.4 + x * 5.6, 23.6 + y * 3.1, -20 - z * 10), Build.CRATE_COLORS[(x + z * 3 + y) % 4])
	Build.box(self, Vector3(20, 20, 8), Vector3(0, 32, -118), Color(0.93, 0.93, 0.9))
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var ship_name := Label3D.new()
		ship_name.text = "LA INOPORTUNA"
		ship_name.font_size = 160
		ship_name.pixel_size = 0.012
		ship_name.outline_size = 0
		ship_name.position = Vector3(side * 6.05, 16, -5.95)
		ship_name.rotation.y = side * PI / 4
		add_child(ship_name)

		var hook := Interactable.new(self, Vector3(1.1, 1.1, 1.1), Vector3(side * 2.3, 2.7, -1.6))
		hook.prompt = _hook_prompt.bind(i)
		hook.interact = _hook_cable.bind(i)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.25
		ring.outer_radius = 0.42
		Build.mesh(hook, ring, Vector3.ZERO, Color(1, 0.8, 0.1)).rotation.x = PI / 2
		hooks.append(hook)


func _build_mounds() -> void:
	for i in GameState.MOUNDS:
		var side := -1.0 if i < 3 else 1.0
		var along := i % 3 * 3.3
		var pos := Vector3(side * (1.5 + along), 0, 0.5 - along)
		var mound := Build.ball(self, 2.1, pos, Color(0.96, 0.8, 0.5))
		var body := Interactable.new(self, Vector3(2.8, 1.9, 2.8), pos + Vector3(0, 0.95, 0))
		body.prompt = func() -> String: return "" if player.hands_busy() else "Clic: cavar"
		body.use_tool = _dig.bind(i)
		mounds.append(mound)
		mound_bodies.append(body)
