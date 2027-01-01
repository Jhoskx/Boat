extends RefCounted
## Junta muchas piezas de adorno en una sola malla: se dibujan de una vez, aunque sean cientos.

const RoundedBox = preload("res://support/rounded_box.gd")

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var index := PackedInt32Array()


func box(size: Vector3, pos: Vector3, color: Color, turn := Vector3.ZERO) -> void:
	add(RoundedBox.new(size), Transform3D(Basis.from_euler(turn), pos), color)


## Cilindro o cono, de pie si no se gira.
func tube(bottom: float, top: float, tall: float, pos: Vector3, color: Color, turn := Vector3.ZERO, sides := 12) -> void:
	var shape := CylinderMesh.new()
	shape.bottom_radius = bottom
	shape.top_radius = top
	shape.height = tall
	shape.radial_segments = sides
	shape.rings = 1
	add(shape, Transform3D(Basis.from_euler(turn), pos), color)


## Barra entre dos puntos.
func rod(from: Vector3, to: Vector3, radius: float, color: Color) -> void:
	var way := to - from
	var up := way.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius
	shape.top_radius = radius
	shape.height = way.length()
	shape.radial_segments = 6
	shape.rings = 1
	add(shape, Transform3D(Basis(side, up, side.cross(up)), (from + to) / 2), color)


func ball(size: Vector3, pos: Vector3, color: Color) -> void:
	var shape := SphereMesh.new()
	shape.radius = 0.5
	shape.height = 1.0
	shape.radial_segments = 16
	shape.rings = 8
	add(shape, Transform3D(Basis.from_scale(size), pos), color)


func ring(inner: float, outer: float, pos: Vector3, color: Color, turn := Vector3.ZERO) -> void:
	var shape := TorusMesh.new()
	shape.inner_radius = inner
	shape.outer_radius = outer
	shape.rings = 16
	shape.ring_segments = 8
	add(shape, Transform3D(Basis.from_euler(turn), pos), color)


func add(shape: PrimitiveMesh, place: Transform3D, color: Color) -> void:
	var arrays := shape.get_mesh_arrays()
	var first := points.size()
	points.append_array(place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	var straight := place.basis.inverse().transposed() # las normales de una pieza estirada
	for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		normals.append((straight * normal).normalized())
		colors.append(color)
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		index.append(first + i)


func show(parent: Node3D) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var view := MeshInstance3D.new()
	view.mesh = ArrayMesh.new()
	view.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	view.material_override = paint()
	parent.add_child(view)
	return view


static func paint() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.5
	material.metallic_specular = 0.35
	return material
