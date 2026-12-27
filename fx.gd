extends Node
# PBR maps, soft shadows, HDR sky, planar reflection, fog, particles and colour grade.

var game
var mirror := SubViewport.new()
var mirror_cam := Camera3D.new()
var fog: Array[MeshInstance3D] = []
var particles: Array[GPUParticles3D] = []

func _ready() -> void:
	var env: Environment = game.get_world_3d().environment
	_sky(env)
	_grade(env)
	_pbr()
	_fog()
	# motes drifting through the neon, and rain splashes on the roof
	particles = [_particles(120, 4.0, Vector3(5, 2, 12), 2.0, Vector3(0, 0.2, 4), 0.05, Color(2.0, 0.8, 2.5)),
		_particles(160, 0.25, Vector3(3.5, 0.02, 12), 0.05, Vector3(0, -4, 0), 0.04, Color(0.6, 1.4, 1.8))]
	game.sun.light_color = Color("9db4ff")
	game.sun.light_energy = 1.8
	game.sun.shadow_blur = 2.5
	game.sun.directional_shadow_max_distance = 40
	# layer 3 marks scenery: reflected on every preset, never a shadow caster
	var scenery: Array = game.city.duplicate()
	scenery.append(game.get_node("Charminar"))
	for node in scenery:
		for child in node.get_children():
			child.layers = 1 | 4
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mirror.add_child(mirror_cam)
	add_child(mirror)
	game.road.layers = 2 # the mirror camera must not see the road itself
	game.wet.set_shader_parameter("reflection", mirror.get_texture())

# A generated HDR panorama: values above 1 act as light sources.
func _sky(env: Environment) -> void:
	var img := Image.create(256, 128, false, Image.FORMAT_RGBF)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for y in 128:
		var k := clampf(y / 64.0, 0, 1)
		var c := Color(0.02, 0.02, 0.09).lerp(Color(0.14, 0.06, 0.28), k * k)
		if y > 66:
			c = Color(0.02, 0.01, 0.05)
		for x in 256:
			img.set_pixel(x, y, c)
	for i in 70:
		var color: Color = [Color(0, 2.4, 2.6), Color(2.6, 0.4, 2.0), Color(2.6, 1.6, 0.5)][rng.randi() % 3]
		img.fill_rect(Rect2i(rng.randi() % 252, 52 + rng.randi() % 12, 2 + rng.randi() % 3, 1 + rng.randi() % 3), color)
	var mat := PanoramaSkyMaterial.new()
	mat.panorama = ImageTexture.create_from_image(img)
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 2.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_sky_affect = 0.2

func _grade(env: Environment) -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	ramp.colors = PackedColorArray([Color(0.015, 0.0, 0.04), Color(0.5, 0.48, 0.56), Color(1.0, 0.97, 0.96)])
	var lut := GradientTexture1D.new()
	lut.gradient = ramp
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.15
	env.adjustment_color_correction = lut

func _noise(normal: bool, frequency: float) -> NoiseTexture2D:
	var tex := NoiseTexture2D.new()
	var noise := FastNoiseLite.new()
	noise.frequency = frequency
	tex.noise = noise
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.as_normal_map = normal
	return tex

func _pbr() -> void:
	game.wet.set_shader_parameter("grain", _noise(false, 0.08))
	game.wet.set_shader_parameter("bumps", _noise(true, 0.08))
	var bumps := _noise(true, 0.03)
	for mat in game.mats.values():
		if not mat.emission_enabled:
			mat.normal_enabled = true
			mat.normal_texture = bumps
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3.ONE * 0.25

# Mobile has no volumetric fog, so drifting noise sheets stand in for it.
func _fog() -> void:
	var shader := Shader.new()
	shader.code = "shader_type spatial; render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled; uniform sampler2D noise; void fragment(){ float n = texture(noise, UV * vec2(2.0, 1.0) + vec2(TIME * 0.02, 0.0)).r; ALBEDO = vec3(0.12, 0.07, 0.3) * n; ALPHA = sin(UV.y * 3.14159) * 0.35; }"
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("noise", _noise(false, 0.015))
	for z in [-22.0, -40.0, -58.0]:
		var sheet := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(50, 7)
		quad.material = mat
		sheet.mesh = quad
		sheet.position = Vector3(0, 1.5, z)
		game.add_child(sheet)
		fog.append(sheet)

func _particles(count: int, life: float, extents: Vector3, speed: float, drift: Vector3, size: float, color: Color) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var move := ParticleProcessMaterial.new()
	move.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	move.emission_box_extents = extents
	move.direction = Vector3.UP
	move.spread = 70
	move.initial_velocity_max = speed
	move.gravity = drift
	p.process_material = move
	var dot := BoxMesh.new()
	dot.size = Vector3.ONE * size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	dot.material = mat
	p.draw_pass_1 = dot
	p.amount = count
	p.lifetime = life
	p.preprocess = life
	p.visibility_aabb = AABB(Vector3(-10, -2, -30), Vector3(20, 10, 60))
	p.position = Vector3(0, extents.y, -13)
	game.add_child(p)
	return p

func apply(q: int) -> void:
	game.sun.visible = q > 0
	RenderingServer.directional_shadow_atlas_set_size(2048 if q == 2 else 1024, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM if q == 2 else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if q > 0 else SubViewport.UPDATE_DISABLED
	mirror.size = get_window().size / (2 if q == 2 else 4)
	mirror_cam.cull_mask = 1 | 4 if q == 2 else 4
	# obstacle shadows only on HIGH, to save draw calls on MED
	for n in game.notes:
		for child in n.node.find_children("*", "MeshInstance3D", true, false):
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if q == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sheet in fog:
		sheet.visible = q > 0
	for p in particles:
		p.emitting = q > 0
		p.visible = q > 0

func _process(_delta: float) -> void:
	var cam: Camera3D = game.cam
	mirror_cam.fov = cam.fov
	mirror_cam.far = cam.far
	mirror_cam.v_offset = -cam.v_offset
	mirror_cam.position = cam.position * Vector3(1, -1, 1)
	mirror_cam.rotation = cam.rotation * Vector3(-1, 1, 1)
