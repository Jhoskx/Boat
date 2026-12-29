extends RefCounted
## Textos y botones que comparten los menús.


static func label(parent: Node, text: String, size := 22) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_constant_override("outline_size", 8)
	node.add_theme_color_override("font_outline_color", Color(0.08, 0.07, 0.1))
	parent.add_child(node)
	return node


static func button(parent: Node, text: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = text
	node.add_theme_font_size_override("font_size", 22)
	node.pressed.connect(action)
	parent.add_child(node)
	return node
