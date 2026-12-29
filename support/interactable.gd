extends StaticBody3D
## Algo que el jugador puede apuntar y usar. Quien lo crea le asigna su texto y sus acciones.

const Build = preload("res://support/build.gd")

var prompt := func() -> String: return ""
var interact: Callable # tecla E: func() -> void
var use_tool: Callable # clic con la pala: func(point: Vector3) -> bool, si sirvió de algo
var works_pushing := false # se puede usar con la carretilla en las manos
var shape: CollisionShape3D


func _init(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	shape = Build.box_shape(size)
	add_child(shape)
	position = pos
	parent.add_child(self)
