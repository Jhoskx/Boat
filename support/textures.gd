extends RefCounted
## Texturas de ruido generadas por código: granos y ondas de la arena, olas y óxido. Se hacen una vez y se comparten.

static var _made := {}


## Relieve para la luz: bump es cuánto sobresale.
static func relief(id: String, frequency: float, bump: float, octaves := 4) -> NoiseTexture2D:
	if not _made.has(id):
		_made[id] = _noise(frequency, octaves)
		_made[id].as_normal_map = true
		_made[id].bump_strength = bump
	return _made[id]


## Manchas de color, de dark a light, para multiplicar el color del material. from y to: entre qué valores del ruido cambia.
static func stains(id: String, frequency: float, dark: Color, light: Color, from := 0.0, to := 1.0) -> NoiseTexture2D:
	if not _made.has(id):
		_made[id] = _noise(frequency, 5)
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([from, to])
		ramp.colors = PackedColorArray([dark, light])
		_made[id].color_ramp = ramp
	return _made[id]


## Proyecta las texturas desde los tres lados: no hacen falta coordenadas en la malla. fixed: al mundo; si no, al objeto.
static func wrap(material: StandardMaterial3D, scale: Vector3, fixed: bool) -> void:
	material.uv1_triplanar = true
	material.uv1_world_triplanar = fixed
	material.uv1_scale = scale


static func _noise(frequency: float, octaves: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var texture := NoiseTexture2D.new()
	texture.width = 512
	texture.height = 512
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.noise = noise
	return texture
