extends Node3D
## Lo que asoma del carguero en la etapa 1: el mástil y, bajo la duna, el techo del puente.

const SandField = preload("res://model/sand_field.gd")
const Build = preload("res://support/build.gd")

var radar := Node3D.new()


func _init() -> void:
	var white := Color(0.93, 0.93, 0.9)
	var steel := Color(0.55, 0.58, 0.62)
	var red := Color(0.8, 0.25, 0.18)
	var house := SandField.HOUSE
	var deep := Vector3(house.x, house.y - SandField.ORIGIN.y, house.z) # sigue hacia abajo, hasta donde se puede cavar
	var center := Vector3(0, (house.y + SandField.ORIGIN.y) / 2, 0)
	Build.box(self, deep, center, white)
	Build.collider(self, deep, center)
	for z in [-1.0, 1.0]: # ventanas del puente
		for x in 5:
			Build.box(self, Vector3(0.75, 0.45, 0.06), Vector3(-2.0 + x, 0.55, z * house.z / 2), Color(0.15, 0.3, 0.42), false)
	for x in [-1.0, 1.0]:
		for z in 4:
			Build.box(self, Vector3(0.06, 0.45, 0.7), Vector3(x * house.x / 2, 0.55, -1.5 + z), Color(0.15, 0.3, 0.42), false)
	Build.box(self, Vector3(1.0, 0.5, 0.8), Vector3(-1.6, house.y + 0.25, -1.2), red)

	Build.box(self, Vector3(0.35, 8.0, 0.35), Vector3(0, 4.5, 0), steel)
	Build.collider(self, Vector3(0.35, 8.0, 0.35), Vector3(0, 4.5, 0))
	Build.box(self, Vector3(3.0, 0.14, 0.14), Vector3(0, 6.2, 0), steel)
	Build.box(self, Vector3(1.8, 0.12, 0.12), Vector3(0, 7.4, 0), steel)
	Build.ball(self, 0.22, Vector3(0, 8.6, 0), red)
	radar.position = Vector3(0, 5.2, 0.35)
	radar.rotation.y = 0.5
	add_child(radar)
	Build.box(radar, Vector3(1.6, 0.25, 0.15), Vector3.ZERO, white)
	Build.box(self, Vector3(1.0, 0.6, 0.04), Vector3(0.95, 6.9, 0), Color(1, 0.75, 0.15)) # bandera
