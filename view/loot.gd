extends Node3D
## Contenedores enterrados y objetos, tanto en el suelo como en la mano.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Interactable = preload("res://support/interactable.gd")
const Effects = preload("res://view/effects.gd")
const Player = preload("res://view/player.gd")
const ITEM_COLORS := {ducks = Color(1, 0.85, 0.15), sofa = Color(0.75, 0.3, 0.35), scrap = Color(0.55, 0.58, 0.6), engine = Color(0.3, 0.5, 0.75), shoe = Color(0.5, 0.32, 0.2)}

var state: GameState
var player: Player
var effects: Effects
var held_view := Node3D.new()
var shown_item := ""
var beep_wait := 0.0
var shown := {} # nodo -> dato de cada contenedor u objeto en el suelo


func _init(game_state: GameState, the_player: Player, the_effects: Effects) -> void:
	state = game_state
	player = the_player
	effects = the_effects
	held_view.position = Vector3(0, -0.5, -1.3)
	held_view.scale = Vector3.ONE * 0.6
	player.camera.add_child(held_view)


func _process(delta: float) -> void:
	if shown.size() < state.loose.size(): # contenedores nuevos
		for drop in state.loose:
			if not shown.values().any(func(other: Dictionary) -> bool: return is_same(other, drop)):
				add_crate(drop)
	_beep(delta)
	for node: Node3D in shown:
		node.position.y = shown[node].pos.y + (0.0 if shown[node].hits > 0 else 0.1) # caen si se quedan sin arena debajo
	if shown_item == state.held_item:
		return
	shown_item = state.held_item
	for c in held_view.get_children():
		c.queue_free()
	if shown_item:
		make_item(held_view, shown_item)


## El detector pita más seguido cuanto más cerca está un contenedor.
func _beep(delta: float) -> void:
	beep_wait -= delta
	var near := state.metal_near(player.position) if player.detecting else 0.0
	if near > 0.0 and beep_wait <= 0.0:
		beep_wait = lerpf(1.3, 0.14, near)
		effects.play("beep")


## Coloca lo que dicen las reglas.
func restore() -> void:
	for drop: Dictionary in state.loose:
		if drop.hits > 0:
			add_crate(drop)
		else:
			_show_item(drop)


func add_crate(drop: Dictionary) -> void:
	var crate := Interactable.new(self, Vector3(1.4, 0.9, 0.9), drop.pos)
	shown[crate] = drop
	crate.prompt = func() -> String: return "" if player.hands_busy() else "Clic: abrir el contenedor"
	crate.use_tool = _hit_crate.bind(crate, drop)
	Build.box(crate, Vector3(1.4, 0.9, 0.9), Vector3.ZERO, Build.CRATE_COLORS.pick_random())
	for x in [-0.45, -0.15, 0.15, 0.45]:
		Build.box(crate, Vector3(0.06, 0.78, 0.94), Vector3(x, 0, 0), Color(0.95, 0.93, 0.88), false)


func _hit_crate(point: Vector3, crate: Interactable, drop: Dictionary) -> bool:
	effects.play("clang")
	effects.burst(point, Color(0.8, 0.8, 0.8))
	if state.hit_crate(drop):
		shown.erase(crate)
		_show_item(drop)
		crate.queue_free()
	return true


func _show_item(drop: Dictionary) -> void:
	var body := Interactable.new(self, Vector3(1.1, 1.1, 1.1), drop.pos + Vector3(0, 0.1, 0))
	shown[body] = drop
	body.prompt = func() -> String: return "Tienes las manos ocupadas" if player.hands_busy() else "E: recoger"
	body.interact = _pick_up.bind(body, drop)
	make_item(body, drop.item)
	var label := Label3D.new()
	label.text = GameState.ITEMS[drop.item].name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.0
	label.pixel_size = 0.006
	label.outline_size = 12
	body.add_child(label)


func _pick_up(body: Interactable, drop: Dictionary) -> void:
	if not player.hands_busy():
		state.pick_up(drop)
		shown.erase(body)
		body.queue_free()


static func make_item(parent: Node3D, item: String) -> void:
	var c: Color = ITEM_COLORS[item]
	match item:
		"ducks":
			for x in [-0.35, 0.1, 0.45]:
				Build.ball(parent, 0.22, Vector3(x, -0.3, x * 0.4), c)
				Build.ball(parent, 0.14, Vector3(x, -0.02, x * 0.4 + 0.1), c)
				Build.box(parent, Vector3(0.1, 0.05, 0.12), Vector3(x, -0.03, x * 0.4 + 0.27), Color(1, 0.5, 0.1))
		"sofa":
			Build.box(parent, Vector3(1.4, 0.35, 0.6), Vector3(0, -0.3, 0), c)
			Build.box(parent, Vector3(1.4, 0.6, 0.2), Vector3(0, 0.05, -0.3), c)
			for x in [-0.7, 0.7]:
				Build.box(parent, Vector3(0.2, 0.55, 0.65), Vector3(x, -0.2, 0), c.darkened(0.15))
		"scrap":
			for i in 4:
				Build.box(parent, Vector3(0.8, 0.08, 0.3), Vector3(0, -0.45 + i * 0.15, 0), c.darkened(i * 0.1)).rotation = Vector3(i * 0.2, i * 0.9, 0.1)
		"engine":
			Build.box(parent, Vector3(0.8, 0.5, 0.5), Vector3(0, -0.25, 0), c)
			for x in [-0.25, 0.0, 0.25]:
				Build.box(parent, Vector3(0.16, 0.25, 0.3), Vector3(x, 0.1, 0), Color(0.75, 0.75, 0.78))
		"shoe":
			Build.box(parent, Vector3(0.28, 0.16, 0.7), Vector3(0, -0.45, 0), c)
			Build.box(parent, Vector3(0.26, 0.25, 0.3), Vector3(0, -0.28, -0.18), c)
