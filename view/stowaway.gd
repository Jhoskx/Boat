extends Node3D
## El contenedor que golpea desde dentro y el cangrejo que sale de él, que se queda a vivir en el campamento.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Merged = preload("res://support/merged.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Hud = preload("res://view/hud.gd")
const Player = preload("res://view/player.gd")
const SIZE := Vector3(1.8, 1.2, 1.2)
const HEARD := 30.0 # m a los que dejan de oírse los golpes
const HOME := Vector3(-8.0, 0, 16.3) # por aquí anda
const ROAM := 1.5
const WALK := 1.6
const SHELL := Color(0.88, 0.3, 0.16)
const RUST := Color(0.5, 0.24, 0.13)
const SQUEEZED := 0.62 # encogido, para caber dentro

var state: GameState
var player: Player
var effects: Effects
var hud: Hud
var box: Interactable
var look := Node3D.new() # lo que tiembla
var door := Node3D.new()
var crab: Node3D
var knock_wait := 4.0
var rest := 0.0 # segundos que se queda parado
var goal := HOME
var steps := 0.0


func _init(game_state: GameState, the_player: Player, the_effects: Effects, the_hud: Hud) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	hud = the_hud
	box = Interactable.new(self, SIZE, Vector3.ZERO)
	box.prompt = _prompt
	box.use_tool = _hit
	box.add_child(look)
	_build_box()
	crab = build_crab()
	add_child(crab)


func _ready() -> void:
	box.position = state.box_pos
	crab.visible = state.box_open
	crab.position = HOME
	door.rotation.y = -2.0 if state.box_open else 0.0


func _process(delta: float) -> void:
	box.position = state.box_pos
	if state.box_open:
		_walk(delta)
		return
	knock_wait -= delta
	if knock_wait <= 0.0:
		knock_wait = randf_range(2.5, 5.0) if state.box_free() else randf_range(7.0, 16.0)
		_knock()


func _prompt() -> String:
	if state.box_open:
		return ""
	if player.hands_busy():
		return tr("Tienes las manos ocupadas")
	return tr("Clic: abrir el contenedor") if state.box_free() else tr("Algo golpea desde dentro    Clic: abrir el contenedor")


func _hit(point: Vector3) -> bool:
	if state.box_open:
		return false
	effects.play("clang")
	effects.burst(point, Color(0.8, 0.8, 0.8))
	if state.open_box():
		crab.visible = true
		crab.position = state.box_pos - Vector3(0, 0.3, 0)
		crab.rotation.y = PI
		crab.scale = Vector3.ONE * SQUEEZED
		rest = 1.2 # se asoma antes de salir
		goal = HOME
		create_tween().tween_property(door, "rotation:y", -2.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		effects.play("groan")
		hud.say(tr("¡Un cangrejo enorme, con la gorra del capitán!\nDel capitán, ni rastro. El cangrejo se queda a vivir en el campamento."), 12.0)
	else:
		hud.say(tr("Está atrancado. Algo golpea desde dentro."), 4.0)
		knock_wait = minf(knock_wait, 0.7) # responde
	return true


## Tres golpes, más fuertes cuanto más cerca está el jugador. También se ven, para quien juegue sin sonido.
func _knock() -> void:
	var near := clampf(1.0 - player.position.distance_to(box.position) / HEARD, 0.0, 1.0)
	if near == 0.0:
		return
	var hits := create_tween()
	for i in 3:
		hits.tween_callback(effects.play.bind("thump", near * near))
		hits.tween_property(look, "rotation:z", 0.07 * (1 if i % 2 else -1), 0.05)
		hits.parallel().tween_property(look, "position:y", 0.06, 0.05)
		hits.tween_property(look, "rotation:z", 0.0, 0.12)
		hits.parallel().tween_property(look, "position:y", 0.0, 0.12)
		hits.tween_interval(0.16)


## Da paseos de lado, como los cangrejos, y mira al jugador si está cerca.
func _walk(delta: float) -> void:
	rest -= delta
	var way := goal - crab.position
	way.y = 0.0
	var claws: Node3D = crab.get_meta("claws")
	if rest > 0.0 or way.length() < 0.1:
		if rest <= 0.0:
			rest = randf_range(2.0, 7.0)
			goal = HOME + Vector3(randf_range(-ROAM, ROAM), 0, randf_range(-ROAM, ROAM))
		var toward := player.position - crab.position
		var close := toward.length() < 6.0
		if close:
			crab.rotation.y = lerp_angle(crab.rotation.y, atan2(-toward.x, -toward.z), 1.0 - exp(-delta * 4.0))
		claws.rotation.x = lerpf(claws.rotation.x, 0.45 + sin(state.time * 9.0) * 0.12 if close else 0.0, 1.0 - exp(-delta * 6.0)) # saluda
	else:
		crab.scale = crab.scale.move_toward(Vector3.ONE, delta)
		crab.position += way.normalized() * minf(WALK * delta, way.length())
		crab.rotation.y = lerp_angle(crab.rotation.y, atan2(-way.z, way.x), 1.0 - exp(-delta * 6.0))
		steps += delta * 14.0
	crab.position.y = lerpf(crab.position.y, state.field.surface(crab.position), 1.0 - exp(-delta * 10.0))
	var legs: Array = crab.get_meta("legs")
	for i in legs.size():
		legs[i].rotation.z = sin(steps + i * 2.1) * 0.22


func _build_box() -> void:
	var thick := 0.07
	Build.box(look, Vector3(SIZE.x, thick, SIZE.z), Vector3(0, SIZE.y / 2 - thick / 2, 0), RUST)
	Build.box(look, Vector3(SIZE.x, thick, SIZE.z), Vector3(0, -SIZE.y / 2 + thick / 2, 0), RUST.darkened(0.3))
	Build.box(look, Vector3(SIZE.x, SIZE.y, thick), Vector3(0, 0, -SIZE.z / 2 + thick / 2), RUST)
	for x in [-1, 1]:
		Build.box(look, Vector3(thick, SIZE.y, SIZE.z), Vector3(x * (SIZE.x - thick) / 2, 0, 0), RUST.darkened(0.1))
		for z in [-1, 1]: # esquinas
			Build.box(look, Vector3(0.14, SIZE.y + 0.05, 0.14), Vector3(x * (SIZE.x / 2 - 0.05), 0, z * (SIZE.z / 2 - 0.05)), RUST.darkened(0.35))
	door.position = Vector3(-SIZE.x / 2 + 0.1, 0, SIZE.z / 2 - thick / 2)
	look.add_child(door)
	var width := SIZE.x - 0.2
	Build.box(door, Vector3(width, SIZE.y - 0.1, thick), Vector3(width / 2, 0, 0), RUST.lightened(0.08))
	for i in 6: # chapa ondulada
		Build.box(door, Vector3(0.07, SIZE.y - 0.16, 0.05), Vector3(0.15 + i * (width - 0.3) / 5, 0, 0.04), RUST.darkened(0.08))
	Build.box(door, Vector3(0.62, 0.3, 0.05), Vector3(width / 2, 0.25, 0.06), Color(0.93, 0.9, 0.82)) # la placa del número, en blanco
	for bump: Array in [[0.42, -0.2], [1.1, -0.3], [1.25, 0.1]]: # abolladuras, hacia fuera
		var dent := Build.ball(door, 0.14, Vector3(bump[0], bump[1], 0.02), RUST.lightened(0.16))
		dent.scale.z = 0.5


## Apoyado en y = 0 y mirando hacia −Z. Metadatos: legs, las patas, y claws, las pinzas.
static func build_crab() -> Node3D:
	var made := Node3D.new()
	var body := Merged.new()
	var shell := Build.ball(made, 0.5, Vector3(0, 0.5, 0), SHELL)
	shell.scale = Vector3(1.15, 0.55, 0.85)
	var belly := Build.ball(made, 0.46, Vector3(0, 0.42, 0), Color(1.0, 0.78, 0.55))
	belly.scale = Vector3(1.12, 0.45, 0.84)
	for spot: Array in [[-0.3, 0.1], [0.28, 0.16], [0.02, 0.3]]:
		var dot := Build.ball(made, 0.07, Vector3(spot[0], 0.69, spot[1]), SHELL.lightened(0.25))
		dot.scale.y = 0.5
	for x in [-0.17, 0.17]:
		body.rod(Vector3(x, 0.6, -0.33), Vector3(x * 1.15, 0.9, -0.42), 0.035, SHELL)
		Build.ball(made, 0.1, Vector3(x * 1.15, 0.94, -0.42), Color.WHITE)
		Build.ball(made, 0.05, Vector3(x * 1.15, 0.95, -0.5), Color(0.06, 0.06, 0.1))
	body.show(made)
	var legs: Array[Node3D] = []
	for x in [-1, 1]:
		for i in 3:
			var leg := Node3D.new()
			leg.position = Vector3(x * 0.42, 0.45, -0.1 + i * 0.2)
			made.add_child(leg)
			var limb := Merged.new()
			limb.rod(Vector3.ZERO, Vector3(x * 0.34, 0.16, (i - 1) * 0.1), 0.05, SHELL)
			limb.rod(Vector3(x * 0.34, 0.16, (i - 1) * 0.1), Vector3(x * 0.52, -0.43, (i - 1) * 0.18), 0.04, SHELL.darkened(0.15))
			limb.show(leg)
			legs.append(leg)
	var claws := Node3D.new()
	claws.position = Vector3(0, 0.45, -0.25)
	made.add_child(claws)
	for x in [-1, 1]:
		var arm := Merged.new()
		arm.rod(Vector3(x * 0.35, 0, 0), Vector3(x * 0.62, 0.02, -0.28), 0.065, SHELL)
		arm.show(claws)
		var fist := Build.ball(claws, 0.19, Vector3(x * 0.6, 0.05, -0.42), SHELL.lightened(0.05))
		fist.scale = Vector3(0.8, 0.85, 1.1)
		for y in [-1, 1]: # los dos dedos
			var finger := Build.ball(claws, 0.14, Vector3(x * 0.54, 0.05 + y * 0.085, -0.66), SHELL.lightened(0.05) if y > 0 else Color(1.0, 0.78, 0.55))
			finger.scale = Vector3(0.5, 0.45, 1.25)
			finger.rotation.x = y * 0.25
	# La gorra del capitán
	var cap := Node3D.new()
	cap.position = Vector3(0.04, 0.74, 0.06)
	cap.rotation = Vector3(0.05, 0, -0.14)
	made.add_child(cap)
	var cloth := Merged.new()
	cloth.tube(0.23, 0.24, 0.12, Vector3(0, 0.04, 0), Color(0.08, 0.11, 0.24), Vector3.ZERO, 20)
	cloth.tube(0.25, 0.34, 0.1, Vector3(0, 0.14, 0), Color(0.96, 0.96, 0.94), Vector3.ZERO, 20)
	cloth.tube(0.34, 0.27, 0.05, Vector3(0, 0.215, 0), Color(0.96, 0.96, 0.94), Vector3.ZERO, 20)
	cloth.box(Vector3(0.34, 0.03, 0.18), Vector3(0, 0.0, -0.26), Color(0.06, 0.07, 0.12), Vector3(-0.25, 0, 0))
	cloth.box(Vector3(0.11, 0.1, 0.03), Vector3(0, 0.06, -0.24), Color(1.0, 0.8, 0.25))
	cloth.show(cap)
	made.set_meta("legs", legs)
	made.set_meta("claws", claws)
	return made
