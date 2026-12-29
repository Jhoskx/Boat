extends Node3D
## Lo que el jugador coloca: puntales, paneles solares y molinos. Lo muestra donde dicen las reglas y deja recogerlo.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const WOOD := Color(0.6, 0.42, 0.24)
const STEEL := Color(0.55, 0.58, 0.62)

var state: GameState
var player: Player
var effects: Effects


func _init(game_state: GameState, the_player: Player, the_effects: Effects) -> void:
	state = game_state
	player = the_player
	effects = the_effects


func _ready() -> void:
	_process(0.0) # la pantalla principal está en pausa


func _process(delta: float) -> void:
	if get_child_count() != state.placed.size():
		if player.is_inside_tree(): # al cargar la partida no suena
			effects.play("knock")
		for old in get_children():
			remove_child(old)
			old.queue_free()
		for thing in state.placed:
			_build(thing)
	for i in get_child_count():
		var body := get_child(i)
		body.position.y = state.placed[i].pos.y + state.placed[i].tall / 2 # caen si se cava debajo
		if body.has_meta("blades"):
			body.get_meta("blades").rotation.z += delta * state.wind() * 9.0


func _build(thing: Dictionary) -> void:
	var tall: float = thing.tall
	var size: Vector3 = {prop = Vector3(0.3, tall, 0.3), panel = Vector3(1.6, tall, 1.0), turbine = Vector3(0.5, tall, 0.5)}[thing.kind]
	var body := Interactable.new(self, size, thing.pos + Vector3(0, tall / 2, 0))
	if thing.kind == "prop":
		body.collision_layer = 4 # se puede apuntar, pero no estorba al pasar por un túnel estrecho
	body.rotation.y = thing.yaw
	body.prompt = _prompt.bind(thing)
	body.interact = func() -> void:
		if not player.hands_busy():
			state.take(thing)
	match thing.kind:
		"prop":
			Build.box(body, Vector3(0.13, tall, 0.13), Vector3.ZERO, WOOD)
			Build.box(body, Vector3(1.0, 0.08, 0.26), Vector3(0, tall / 2 - 0.04, 0), WOOD.darkened(0.12))
			Build.box(body, Vector3(0.34, 0.06, 0.34), Vector3(0, 0.03 - tall / 2, 0), WOOD.darkened(0.2))
		"panel":
			for x in [-0.6, 0.6]:
				Build.box(body, Vector3(0.08, tall * 0.8, 0.08), Vector3(x, -tall * 0.1, 0), STEEL)
			var tilted := Node3D.new()
			tilted.position.y = tall * 0.28
			tilted.rotation.x = 0.45
			body.add_child(tilted)
			Build.box(tilted, Vector3(1.6, 0.06, 1.0), Vector3.ZERO, STEEL)
			for x in 3:
				for z in 2:
					Build.box(tilted, Vector3(0.48, 0.03, 0.44), Vector3((x - 1) * 0.51, 0.04, (z - 0.5) * 0.47), Color(0.1, 0.18, 0.42), false)
		"turbine":
			Build.box(body, Vector3(0.5, 0.12, 0.5), Vector3(0, 0.06 - tall / 2, 0), STEEL.darkened(0.2))
			Build.box(body, Vector3(0.12, tall, 0.12), Vector3.ZERO, Color(0.9, 0.9, 0.88))
			Build.box(body, Vector3(0.22, 0.22, 0.5), Vector3(0, tall / 2, 0.05), Color(0.9, 0.9, 0.88))
			var blades := Node3D.new()
			blades.position = Vector3(0, tall / 2, 0.36)
			body.add_child(blades)
			Build.ball(blades, 0.12, Vector3.ZERO, Color(0.85, 0.35, 0.2))
			for i in 3:
				var blade := Node3D.new()
				blade.rotation.z = i * TAU / 3
				blades.add_child(blade)
				Build.box(blade, Vector3(0.16, 1.0, 0.04), Vector3(0, 0.55, 0), Color(0.95, 0.95, 0.93))
			body.set_meta("blades", blades)


func _prompt(thing: Dictionary) -> String:
	if player.hands_busy():
		return "Tienes las manos ocupadas"
	var text := "E: recoger"
	if thing.kind != "prop":
		text = "Tapado por la arena    " + text if state.buried(thing) else "%d W ahora    " % state.watts(thing) + text
	return text
