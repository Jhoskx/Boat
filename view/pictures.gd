extends RefCounted
## Imágenes de lo que se compra y se vende: fotos de los propios modelos 3D.

const GameState = preload("res://model/game_state.gd")
const Build = preload("res://support/build.gd")
const Player = preload("res://view/player.gd")
const Placed = preload("res://view/placed.gd")
const Canal = preload("res://view/canal.gd")
const Pumps = preload("res://view/pumps.gd")
const Barrow = preload("res://view/barrow.gd")
const Excavator = preload("res://view/excavator.gd")
const Loot = preload("res://view/loot.gd")
const LOOK := Vector3(-0.35, 0.5, 0) # desde dónde se retrata


## Foto cuadrada, de size puntos de lado. Se hace una sola vez; parent debe estar ya en el árbol.
static func take(parent: Node, id: String, size: int) -> ViewportTexture:
	var studio := SubViewport.new()
	studio.size = Vector2i.ONE * size
	studio.own_world_3d = true
	studio.transparent_bg = true
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(studio)
	var subject := model(id)
	studio.add_child(subject)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.8, 0.9, 0)
	studio.add_child(light)
	# Encuadre: lo que ocupa el modelo visto desde la cámara.
	var view := Basis.from_euler(LOOK)
	var frame := AABB()
	for mesh: MeshInstance3D in subject.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree():
			var box := Transform3D(view.inverse()) * mesh.global_transform * mesh.get_aabb()
			frame = frame.merge(box) if frame.size else box
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(frame.size.x, frame.size.y) * 1.12
	camera.basis = view
	camera.position = view * (frame.get_center() + Vector3(0, 0, frame.size.z + 2.0))
	studio.add_child(camera)
	return studio.get_texture()


static func model(id: String) -> Node3D:
	if id in GameState.BUILDABLES:
		var placed := Placed.model(id, 1.2 if id == "prop" else GameState.BUILDABLES[id].tall)
		if placed.has_meta("light"):
			placed.get_meta("light").visible = false
		return placed
	var made := Node3D.new()
	var steel := Color(0.6, 0.63, 0.68)
	match id:
		"shovel", "wide_shovel", "motor":
			var motor := Player.build_shovel(made)
			motor.visible = id == "motor"
			Player.blade(made).scale.x = 1.0 if id == "shovel" else Player.WIDE
			made.rotation = Vector3(0.9, 0.9, 0)
		"vacuum", "turbo_vacuum", "cannon", "quaker", "auger", "hose":
			made.add_child(Player.build_tool(id))
			made.rotation = Vector3(0.7, 0.9, 0)
		"barrow":
			return Barrow.build()
		"detector":
			var stick := Build.box(made, Vector3(0.06, 1.3, 0.06), Vector3(0, 0.65, 0.35), steel)
			stick.rotation.x = 0.55
			var plate := CylinderMesh.new()
			plate.top_radius = 0.34
			plate.bottom_radius = 0.34
			plate.height = 0.07
			Build.mesh(made, plate, Vector3(0, 0.05, 0), Color(0.25, 0.28, 0.32))
			Build.box(made, Vector3(0.2, 0.16, 0.28), Vector3(0, 1.12, 0.6), Color(0.95, 0.62, 0.22))
		"excavator":
			return Excavator.model()
		"hopper":
			Excavator.build_hopper(made, Vector3.ZERO)
			var heap := Build.ball(made, 0.7, Vector3(0, 0.2, 0), Color(0.93, 0.78, 0.5))
			heap.scale = Vector3(1.1, 0.7, 0.65)
		"tracks":
			Excavator.build_track(made, Vector3.ZERO)
		"belt_motor":
			Build.box(made, Vector3(0.9, 0.7, 0.7), Vector3.ZERO, Color(0.2, 0.45, 0.65))
			for x in [-0.25, 0.0, 0.25]:
				Build.box(made, Vector3(0.08, 0.76, 0.76), Vector3(x, 0, 0), Color(0.15, 0.33, 0.48))
			var drum := CylinderMesh.new()
			drum.top_radius = 0.3
			drum.bottom_radius = 0.3
			drum.height = 0.5
			Build.mesh(made, drum, Vector3(0.75, 0, 0), steel).rotation.z = PI / 2
		"grid": # una torreta: el poste entero no se distinguiría
			var wood := Color(0.45, 0.32, 0.2)
			Build.box(made, Vector3(0.16, 1.5, 0.16), Vector3.ZERO, wood)
			for y in [0.35, 0.65]:
				Build.box(made, Vector3(1.2, 0.12, 0.12), Vector3(0, y, 0), wood)
				for x in [-0.5, 0.5]:
					Build.box(made, Vector3(0.1, 0.16, 0.1), Vector3(x, y + 0.13, 0), Color(0.85, 0.9, 0.92))
			Build.box(made, Vector3(0.36, 0.42, 0.18), Vector3(0, -0.2, 0.16), Color(0.95, 0.75, 0.15))
		"pump_power":
			made.add_child(Placed.model("ship_turbo", 0.9))
		"dredge":
			made.add_child(Canal.build_dredge())
			made.rotation.y = 0.9
		"blast_power": # tres cargas y el fogonazo
			for x in [-0.7, 0.0, 0.7]:
				var charge := Placed.model("charge", 1.0)
				charge.position = Vector3(x, 0, absf(x))
				made.add_child(charge)
			Build.ball(made, 0.5, Vector3(0, 0.95, -0.1), Color(1.0, 0.7, 0.2))
		"pipeline":
			made.add_child(Pumps.build_outlet())
			made.rotation.y = 0.9
		"drone":
			made.add_child(Pumps.build_drone())
		"stage":
			Build.box(made, Vector3(1.4, 0.7, 4.4), Vector3.ZERO, Color(0.62, 0.27, 0.2))
			for z in [-1.5, -0.5, 0.5]:
				Build.box(made, Vector3(0.9, 0.12, 0.7), Vector3(0, 0.38, z), Color(0.4, 0.45, 0.5))
			Build.box(made, Vector3(1.1, 0.9, 0.7), Vector3(0, 0.8, 1.6), Color(0.93, 0.93, 0.9))
			Build.box(made, Vector3(0.1, 1.4, 0.1), Vector3(0, 1.8, 1.6), steel)
		_:
			Loot.make_item(made, id)
	return made
