extends CanvasLayer
## Inventario: lo comprado para colocar. Empieza vacío. Se elige con los números o la rueda del ratón.

const GameState = preload("res://model/game_state.gd")
const Player = preload("res://view/player.gd")
const Placed = preload("res://view/placed.gd")
const Ui = preload("res://support/ui.gd")
const ICON := 72
## Altura que abarca cada imagen, en m.
const FRAMING := {prop = 1.5, panel = 1.9, turbine = 5.4, lamp = 1.1, vibrator = 1.4}
const NAVY := Color(0.1, 0.12, 0.18, 0.85)
const ORANGE := Color(0.95, 0.62, 0.22)

var state: GameState
var player: Player
var bar := HBoxContainer.new()
var slots := {} # objeto -> PanelContainer
var counts := {} # objeto -> Label
var numbers := {} # objeto -> Label


func _init(game_state: GameState, the_player: Player) -> void:
	state = game_state
	player = the_player


func _ready() -> void:
	add_child(bar)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation", 8)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -ICON - 34
	bar.offset_bottom = -14
	for kind: String in state.stock:
		_build_slot(kind)
	_process(0.0)


func _process(_delta: float) -> void:
	var kinds := player.carried()
	for kind: String in slots:
		slots[kind].visible = kind in kinds
		slots[kind].get_theme_stylebox("panel").border_color = ORANGE if player.selected == kind else Color.TRANSPARENT
		numbers[kind].text = str(kinds.find(kind) + 1)
		counts[kind].text = "×%d" % state.stock[kind]


func _build_slot(kind: String) -> void:
	var slot := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = NAVY
	box.set_corner_radius_all(10)
	box.set_border_width_all(3)
	box.set_content_margin_all(5)
	slot.add_theme_stylebox_override("panel", box)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(slot)
	slots[kind] = slot
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2.ONE * ICON
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture = _picture(kind)
	slot.add_child(picture)
	numbers[kind] = Ui.label(slot, "", 16)
	numbers[kind].size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	counts[kind] = Ui.label(slot, "", 16)
	counts[kind].size_flags_vertical = Control.SIZE_SHRINK_END
	counts[kind].size_flags_horizontal = Control.SIZE_SHRINK_END


## Foto del propio modelo 3D, sacada una sola vez.
func _picture(kind: String) -> ViewportTexture:
	var studio := SubViewport.new()
	studio.size = Vector2i.ONE * ICON * 2
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(studio)
	var model := Placed.model(kind, 1.2 if kind == "prop" else GameState.BUILDABLES[kind].tall)
	model.rotation.y = 0.5
	if model.has_meta("light"):
		model.get_meta("light").visible = false
	studio.add_child(model)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.8, 0.5, 0)
	studio.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = FRAMING[kind]
	camera.position = Vector3(0, 1.6 + (0.45 if kind == "turbine" else 0.0), 6)
	camera.rotation.x = -0.26
	studio.add_child(camera)
	return studio.get_texture()
