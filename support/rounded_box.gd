extends PrimitiveMesh
## Caja de bordes redondeados: las caras son planas y las aristas brillan un poco, como en un juguete.

const MAX_BEVEL := 0.09

var size := Vector3.ONE


func _init(the_size: Vector3) -> void:
	size = the_size


func _create_mesh_array() -> Array:
	var half := size / 2.0
	var bevel := minf(MAX_BEVEL, minf(size.x, minf(size.y, size.z)) * 0.3)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var index := PackedInt32Array()
	# Cada esquina tiene un punto por eje: el de la cara que mira hacia ese eje.
	for corner in 8:
		var sign_ := Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1)
		for axis in 3:
			var inner := half - Vector3.ONE * bevel
			inner[axis] = half[axis]
			points.append(inner * sign_)
			var normal := Vector3.ZERO
			normal[axis] = sign_[axis]
			normals.append(normal)
	for axis in 3:
		var u := 1 << (axis + 1) % 3
		var v := 1 << (axis + 2) % 3
		for side: int in [0, 1 << axis]: # la cara
			_quad(index, points, side * 3 + axis, (side + u) * 3 + axis, (side + u + v) * 3 + axis, (side + v) * 3 + axis)
		var a := (axis + 1) % 3
		var b := (axis + 2) % 3
		for k in 4: # las cuatro aristas que van en la dirección de axis
			var from := (u if k & 1 else 0) + (v if k & 2 else 0)
			var to := from + (1 << axis)
			_quad(index, points, from * 3 + a, to * 3 + a, to * 3 + b, from * 3 + b)
	for corner in 8:
		_triangle(index, points, corner * 3, corner * 3 + 1, corner * 3 + 2)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	return arrays


static func _quad(index: PackedInt32Array, points: PackedVector3Array, a: int, b: int, c: int, d: int) -> void:
	_triangle(index, points, a, b, c)
	_triangle(index, points, a, c, d)


## La caja es convexa: la cara visible es la que mira lejos del centro.
static func _triangle(index: PackedInt32Array, points: PackedVector3Array, a: int, b: int, c: int) -> void:
	var out := (points[b] - points[a]).cross(points[c] - points[a]).dot(points[a] + points[b] + points[c])
	index.append_array([a, c, b] if out > 0.0 else [a, b, c])
