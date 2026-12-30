extends CanvasLayer
## Inventario: las herramientas de mano y lo comprado para colocar. Empieza vacío. Se elige con los números o la rueda del ratón.

const GameState = preload("res://model/game_state.gd")
const Player = preload("res://view/player.gd")
const Pictures = preload("res://view/pictures.gd")
const Ui = preload("res://support/ui.gd")
const ICON := 72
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
	for kind: String in GameState.HAND_TOOLS + state.stock.keys():
		_build_slot(kind)
	_process(0.0)


func _process(_delta: float) -> void:
	var kinds := player.carried()
	for kind: String in slots:
		slots[kind].visible = kind in kinds
		slots[kind].get_theme_stylebox("panel").border_color = ORANGE if player.selected == kind else Color.TRANSPARENT
		numbers[kind].text = str(kinds.find(kind) + 1)
		counts[kind].text = "×%d" % state.stock[kind] if state.stock.has(kind) else ""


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
	picture.texture = Pictures.take(self, kind, ICON * 2)
	slot.add_child(picture)
	numbers[kind] = Ui.label(slot, "", 16)
	numbers[kind].size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	counts[kind] = Ui.label(slot, "", 16)
	counts[kind].size_flags_vertical = Control.SIZE_SHRINK_END
	counts[kind].size_flags_horizontal = Control.SIZE_SHRINK_END
