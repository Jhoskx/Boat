extends Node3D
## Puntales de madera: los muestra donde dicen las reglas y deja recogerlos.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const WOOD := Color(0.6, 0.42, 0.24)

var state: GameState
var player: Player
var effects: Effects


func _init(game_state: GameState, the_player: Player, the_effects: Effects) -> void:
	state = game_state
	player = the_player
	effects = the_effects


func _ready() -> void:
	_process(0.0) # la pantalla principal está en pausa


func _process(_delta: float) -> void:
	if get_child_count() != state.props.size():
		if player.is_inside_tree(): # al cargar la partida no suena
			effects.play("knock")
		for old in get_children():
			remove_child(old)
			old.queue_free()
		for prop in state.props:
			_build(prop)
	for i in get_child_count(): # caen si se cava debajo
		get_child(i).position.y = state.props[i].pos.y + state.props[i].tall / 2


func _build(prop: Dictionary) -> void:
	var tall: float = prop.tall
	var body := Interactable.new(self, Vector3(0.3, tall, 0.3), prop.pos + Vector3(0, tall / 2, 0))
	body.collision_layer = 4 # se puede apuntar, pero no estorba al pasar por un túnel estrecho
	body.rotation.y = prop.yaw
	body.prompt = func() -> String: return "Tienes las manos ocupadas" if player.hands_busy() else "E: quitar el puntal"
	body.interact = func() -> void:
		if not player.hands_busy():
			state.take_prop(prop)
	Build.box(body, Vector3(0.13, tall, 0.13), Vector3.ZERO, WOOD)
	Build.box(body, Vector3(1.0, 0.08, 0.26), Vector3(0, tall / 2 - 0.04, 0), WOOD.darkened(0.12))
	Build.box(body, Vector3(0.34, 0.06, 0.34), Vector3(0, 0.03 - tall / 2, 0), WOOD.darkened(0.2))
