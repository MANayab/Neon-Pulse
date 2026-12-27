extends Node3D

const BPM := 110.0
const BEAT := 60.0 / BPM
const RATE := 22050
const BARS := 44
const SPEED := 16.0
const LEAD := 0.22 # obstacle arrives this long after its beat
const CYAN := Color("00f0ff")
const PINK := Color("ff2bd6")
const GOLD := Color("ffb547")

var music := AudioStreamPlayer.new()
var runner := Node3D.new()
var notes: Array = []
var city: Array[Node3D] = []
var lane := 1
var lane_time := -9.0
var air := 0.0
var slide := 0.0
var score := 0
var combo := 0
var energy := 1.0
var over := false
var touch_start := {}
var hud := {}

func _ready() -> void:
	_world()
	_hud()
	music.stream = _song()
	add_child(music)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var open := 1
	for b in range(8, BARS * 4 - 2, 2):
		var kind: String = ["jump", "slide", "lane"][rng.randi() % 3]
		if kind == "lane":
			open = (open + 1 + rng.randi() % 2) % 3
		var node := Node3D.new()
		for l in 3:
			if kind == "lane" and l == open:
				continue
			var size := Vector3(2, 0.7, 0.5)
			var y := 0.35
			if kind == "slide":
				size.y = 0.5
				y = 1.7
			elif kind == "lane":
				size.y = 2.6
				y = 1.3
			_box(node, size, Vector3((l - 1) * 2.4, y, 0), {"jump": CYAN, "slide": PINK, "lane": GOLD}[kind], 1.5)
		node.visible = false
		add_child(node)
		notes.append({"t": b * BEAT, "kind": kind, "open": open, "node": node, "hit": 9.0, "done": false})
	music.play()

func _now() -> float:
	return music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()

func _box(parent: Node, size: Vector3, pos: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.4
	mat.roughness = 0.25
	if glow > 0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	mesh.material = mat
	m.mesh = mesh
	m.position = pos
	parent.add_child(m)
	return m

func _world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("120c2e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5a4a9a")
	env.glow_enabled = true
	env.glow_bloom = 0.2
	env.fog_enabled = true
	env.fog_light_color = Color("1b1040")
	env.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 5, 7.5)
	cam.rotation_degrees.x = -18
	cam.fov = 70
	add_child(cam)
	_box(self, Vector3(7.6, 0.4, 200), Vector3(0, -0.2, -90), Color("14142a"))
	for x in [-3.6, -1.2, 1.2, 3.6]:
		_box(self, Vector3(0.06, 0.05, 200), Vector3(x, 0.03, -90), CYAN, 2.0)
	# Charminar: base, arches, four minarets with domes
	var c := Node3D.new()
	c.position = Vector3(0, -2, -110)
	add_child(c)
	_box(c, Vector3(16, 11, 10), Vector3(0, 5.5, 0), GOLD, 0.5)
	_box(c, Vector3(6, 8, 0.2), Vector3(0, 4, 5.1), Color("2a1420"))
	for x in [-8, 8]:
		for z in [-5, 5]:
			_box(c, Vector3(2, 24, 2), Vector3(x, 12, z), GOLD, 0.7)
			var dome := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 1.6
			s.height = 3.2
			s.material = c.get_child(0).mesh.material
			dome.mesh = s
			dome.position = Vector3(x, 25, z)
			c.add_child(dome)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.7)
	var wm := StandardMaterial3D.new()
	wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wm.vertex_color_use_as_albedo = true
	quad.material = wm
	for i in 24:
		var b := Node3D.new()
		var h := randf_range(6, 20)
		var side := -1.0 if i % 2 == 0 else 1.0
		b.position = Vector3(side * randf_range(8, 13), -6, -(i / 2) * 10.0)
		_box(b, Vector3(5, h, 6), Vector3(0, h / 2, 0), Color("181233"))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = quad
		mm.instance_count = int(h) * 4
		for w in mm.instance_count:
			mm.set_instance_transform(w, Transform3D(Basis(), Vector3(-1.8 + (w % 4) * 1.2, 0.8 + w / 4, 3.05)))
			mm.set_instance_color(w, [CYAN, PINK, GOLD, Color("120c2e")].pick_random())
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		b.add_child(mi)
		add_child(b)
		city.append(b)
	var rain := CPUParticles3D.new()
	var drop := BoxMesh.new()
	drop.size = Vector3(0.015, 0.6, 0.015)
	rain.mesh = drop
	rain.amount = 300
	rain.lifetime = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(10, 1, 15)
	rain.direction = Vector3.DOWN
	rain.initial_velocity_min = 18
	rain.initial_velocity_max = 22
	rain.position = Vector3(0, 12, -8)
	add_child(rain)
	add_child(runner)
	_box(runner, Vector3(0.7, 0.9, 0.4), Vector3(0, 1.1, 0), Color("22223a"))
	_box(runner, Vector3(0.45, 0.45, 0.45), Vector3(0, 1.8, 0), Color("33335a"))
	_box(runner, Vector3(0.08, 0.9, 0.45), Vector3(0, 1.1, 0), CYAN, 2.0)
	for x in [-0.2, 0.2]:
		_box(runner, Vector3(0.22, 0.6, 0.25), Vector3(x, 0.35, 0), Color("22223a"))
		_box(runner, Vector3(0.28, 0.1, 0.45), Vector3(x, 0.05, 0), PINK, 3.0)

func _label(layer: Node, pos: Vector2, size: int, color: Color, text := "") -> Label:
	var l := Label.new()
	l.position = pos
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color("1b1040"))
	layer.add_child(l)
	return l

func _hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var h := get_viewport().get_visible_rect().size.y
	hud.score = _label(layer, Vector2(40, 90), 56, CYAN)
	hud.combo = _label(layer, Vector2(420, 90), 56, PINK)
	hud.judge = _label(layer, Vector2(360, 300), 80, GOLD)
	var bar := ColorRect.new()
	bar.position = Vector2(340, 180)
	bar.color = CYAN
	layer.add_child(bar)
	hud.bar = bar
	hud.slide = _label(layer, Vector2(520, h - 260), 60, PINK, "SLIDE")
	hud.jump = _label(layer, Vector2(800, h - 280), 80, CYAN, "JUMP")

func _act(a: String) -> void:
	var t := _now()
	if a == "jump" and air <= 0:
		air = 0.5
		slide = 0
	elif a == "slide":
		slide = 0.5
		air = 0
	elif a == "left" or a == "right":
		lane = clampi(lane + (1 if a == "right" else -1), 0, 2)
		lane_time = t
	for n in notes:
		if not n.done and n.kind == a and absf(t - n.t) <= 0.14:
			n.hit = absf(t - n.t)
			break

func _unhandled_input(e: InputEvent) -> void:
	if over:
		if e is InputEventScreenTouch and e.pressed:
			get_tree().reload_current_scene()
		return
	if e is InputEventScreenTouch and e.pressed:
		if hud.jump.get_global_rect().grow(60).has_point(e.position):
			_act("jump")
		elif hud.slide.get_global_rect().grow(60).has_point(e.position):
			_act("slide")
		else:
			touch_start[e.index] = e.position
	elif e is InputEventScreenDrag and touch_start.has(e.index):
		var d: Vector2 = e.position - touch_start[e.index]
		if d.length() > 70:
			if absf(d.x) > absf(d.y):
				_act("right" if d.x > 0 else "left")
			else:
				_act("jump" if d.y < 0 else "slide")
			touch_start.erase(e.index)
	elif e is InputEventKey and e.pressed and not e.echo:
		var keys := {KEY_UP: "jump", KEY_DOWN: "slide", KEY_LEFT: "left", KEY_RIGHT: "right"}
		if keys.has(e.keycode):
			_act(keys[e.keycode])

func _judge(n: Dictionary) -> void:
	n.done = true
	var err: float = n.hit
	if n.kind == "lane":
		err = 9.0
		if lane == n.open:
			err = minf(absf(lane_time - n.t), 0.14)
	var points := 0
	var word := "MISS"
	if err <= 0.045:
		points = 300
		word = "PERFECT!"
	elif err <= 0.09:
		points = 200
		word = "GREAT"
	elif err <= 0.14:
		points = 100
		word = "GOOD"
	hud.judge.text = word
	if points == 0:
		combo = 0
		energy -= 0.2
		Input.vibrate_handheld(80)
	else:
		combo += 1
		energy = minf(1.0, energy + 0.05)
		var mult := 4 if combo >= 50 else 3 if combo >= 25 else 2 if combo >= 10 else 1
		score += points * mult

func _process(delta: float) -> void:
	if over:
		return
	var t := _now()
	air -= delta
	slide -= delta
	runner.position.x = lerpf(runner.position.x, (lane - 1) * 2.4, minf(1.0, delta * 15))
	runner.position.y = sin(clampf(air / 0.5, 0, 1) * PI) * 1.8
	runner.scale.y = 0.5 if slide > 0 else 1.0
	for b in city:
		b.position.z += SPEED * delta
		if b.position.z > 10:
			b.position.z -= 120
	for n in notes:
		var z: float = -(n.t + LEAD - t) * SPEED
		n.node.position.z = z
		n.node.visible = z > -90 and z < 8
		if not n.done and t > n.t + (LEAD if n.kind == "lane" else 0.14):
			_judge(n)
	hud.score.text = "SCORE\n%d" % score
	hud.combo.text = "x%d" % combo
	hud.bar.size = Vector2(400 * maxf(energy, 0), 24)
	if energy <= 0 or t >= BARS * 4 * BEAT - 0.1:
		over = true
		music.stop()
		hud.judge.text = "FAILED\nTap to retry" if energy <= 0 else "CLEAR!\nTap to replay"

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()

func _song() -> AudioStreamWAV:
	var bar := PackedByteArray()
	var count := roundi(4 * BEAT * RATE)
	bar.resize(count * 2)
	for i in count:
		var t := float(i) / RATE
		var bt := fmod(t, BEAT)
		var beat := int(t / BEAT)
		var kick := sin(TAU * (50 * bt + 4 * (1 - exp(-bt * 30)))) * exp(-bt * 9)
		var snare := randf_range(-1, 1) * exp(-bt * 20) if beat % 2 == 1 else 0.0
		var hat := randf_range(-1, 1) * exp(-fmod(t, BEAT / 2) * 60)
		var f: float = [55.0, 55.0, 65.4, 49.0][beat % 4]
		var bass := (fmod(t * f, 1.0) * 2 - 1) * minf(1.0, bt * 6)
		var v := kick * 0.5 + snare * 0.2 + hat * 0.08 + bass * 0.18
		bar.encode_s16(i * 2, int(clampf(v, -1, 1) * 32000))
	var data := PackedByteArray()
	for i in BARS:
		data.append_array(bar)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
