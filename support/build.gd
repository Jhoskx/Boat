extends RefCounted
## Piezas básicas para construir el mundo por código: mallas con contorno y colisiones.

const CRATE_COLORS := [Color(0.85, 0.35, 0.2), Color(0.2, 0.55, 0.7), Color(0.9, 0.7, 0.25), Color(0.35, 0.6, 0.35)]

static var _outline := _make_outline()


static func _make_outline() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.07, 0.1)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_FRONT
	mat.grow = true
	mat.grow_amount = 0.02
	return mat


static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, outlined := true) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh(parent, shape, pos, color, outlined)


static func ball(parent: Node3D, radius: float, pos: Vector3, color: Color, outlined := true) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2
	return mesh(parent, shape, pos, color, outlined)


static func mesh(parent: Node3D, shape: PrimitiveMesh, pos: Vector3, color: Color, outlined := true) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	if outlined:
		mat.next_pass = _outline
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
