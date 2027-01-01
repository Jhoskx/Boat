extends RefCounted
## Piezas básicas para construir el mundo por código: mallas de colores vivos y bordes redondeados, y colisiones.

const RoundedBox = preload("res://support/rounded_box.gd")
const CRATE_COLORS := [Color(0.9, 0.3, 0.2), Color(0.15, 0.55, 0.8), Color(1.0, 0.75, 0.2), Color(0.3, 0.65, 0.35)]


static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	return mesh(parent, RoundedBox.new(size), pos, color)


## Caja de bordes vivos, para lo que va pegado a otra pieza: el terreno y las paredes del barco.
static func slab(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh(parent, shape, pos, color)


static func ball(parent: Node3D, radius: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2
	return mesh(parent, shape, pos, color)


static func mesh(parent: Node3D, shape: PrimitiveMesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.5
	mat.metallic_specular = 0.35
	shape.material = mat
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.position = pos
	parent.add_child(node)
	return node


static func box_shape(size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box_ := BoxShape3D.new()
	box_.size = size
	shape.shape = box_
	return shape


static func collider(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(box_shape(size))
	parent.add_child(body)
