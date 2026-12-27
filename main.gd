extends Node3D

var BEAT := 60.0 / 110.0
const RATE := 22050
var BARS := 44
static var track := 0 # 3 is the tutorial
static var tracks: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tracks/tracks.json"))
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
var flicked := {}
var hud := preload("res://hud.gd").new()
var paused := false
var ui := preload("res://ui.gd").new()
var playing := false
var cam: Camera3D
var orbit := 0.0
var counts := {"PERFECT!": 0, "GREAT": 0, "GOOD": 0, "MISS": 0}
var best_combo := 0
static var autostart := false
static var booted := false
static var songs := {}
var offset := 0.0 # calibrated audio delay in seconds
var window := 1.0 # assist mode widens timing
var sun := DirectionalLight3D.new()
var mats := {} # shared materials, so meshes can be merged and pulsed together
var halos := {}
var holo: Array[ShaderMaterial] = []
var chroma := ColorRect.new()
var aberration := 0.0
var checkpoint := 0 # quarter of the song
var saved_score := 0
var saved_counts := {}
var window_mat: Material
var extras: Array[Node3D] = [] # decoration that LOW switches off
var road: MeshInstance3D
var wet: ShaderMaterial
var draw_distance := 90.0
var fx: Node
var stats := Label.new()
var boost_until := 0.0
var judge_time := -9.0
var grind_beat := 0
var dash := 0.0
var pops: Array[Label3D] = []
var pop_i := 0
var L := 0.0 # rail length

func _ready() -> void:
	_world()
	_decor()
	_chunk_city()
	fx = preload("res://fx.gd").new()
	fx.game = self
	add_child(fx)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud.game = self
	layer.add_child(hud)
	hud.hide()
	ui.game = self
	layer.add_child(ui)
	cam = get_viewport().get_camera_3d()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.light_energy = 0.4
	sun.shadow_enabled = true
	add_child(sun)
	stats.add_theme_font_size_override("font_size", 30)
	stats.position = Vector2(30, 450)
	layer.add_child(stats)
	music.bus = "Music"
	apply_settings()
	runner.hide()
	for i in 6:
		var p := Label3D.new()
		p.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		p.font_size = 64
		p.outline_size = 24
		p.no_depth_test = true
		p.visible = false
		add_child(p)
		pops.append(p)
	add_child(music)
	if autostart:
		autostart = false
		begin()
	elif booted:
		ui.menu()
	else:
		booted = true
		if not SaveData.tutorial_done():
			track = 3
		ui.splash()

func apply_settings() -> void:
	offset = SaveData.option("offset", 0.0)
	window = 1.6 if SaveData.option("assist", false) else 1.0
	stats.visible = SaveData.option("fps", false)
	var q: int = SaveData.option("quality", 1)
	get_viewport().scaling_3d_scale = [0.6, 0.8, 1.0][q]
	get_world_3d().environment.glow_enabled = q > 0
	sun.visible = q == 2
	for child in get_children():
		if child is CPUParticles3D:
			child.amount = [100, 300, 500][q]
	for building in city:
		for child in building.get_children():
			if child is MultiMeshInstance3D:
				child.multimesh.visible_instance_count = int(child.multimesh.instance_count * [0.5, 0.8, 1.0][q])
	var low := q == 0
	draw_distance = 50.0 if low else 90.0
	road.material_override = null if low else wet
	for node in extras:
		node.visible = not low
	for child in find_children("*", "MeshInstance3D", true, false):
		if child.mesh and child.mesh.get_surface_count() > 0 and child.mesh.surface_get_material(0) in halos.values():
			child.visible = not low
	fx.apply(q)
	hud.queue_redraw()

func begin() -> void:
	ui.hide_all()
	var info: Dictionary = tracks[track]
	BEAT = 60.0 / info.bpm
	BARS = int(info.bars)
	L = 4 * BEAT * SPEED
	if not songs.has(track):
		ui._label("LOADING…", 80, CYAN)
		await get_tree().process_frame
		await get_tree().process_frame
		songs[track] = _song()
		ui.hide_all()
	music.stream = songs[track]
	cam.position = Vector3(0, 5, 7.5)
	cam.rotation_degrees = Vector3(-12, 0, 0)
	cam.v_offset = -1.6
	runner.show()
	hud.show()
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/beatmaps/%s.json" % info.map))
	for row in map.notes:
		var node := _make(row[1], int(row[2]))
		node.visible = false
		add_child(node)
		notes.append({"t": row[0] * BEAT, "kind": row[1], "lane": int(row[2]), "node": node, "hit": 9.0, "done": false})
	var best := 0
	var chain := 0
	for n in notes:
		if n.kind != "pad":
			chain += 1
			best += 300 * (4 if chain >= 50 else 3 if chain >= 25 else 2 if chain >= 10 else 1)
	SaveData.goals = [0.05, 0.15, 0.3, 0.5, 0.7].map(func(f): return int(best * f))
	apply_settings()
	saved_counts = counts.duplicate()
	playing = true
	music.play()

func _neon(parent: Node, size: Vector3, pos: Vector3, color: Color, roll := 0.0) -> void:
	var core := _box(parent, size, pos, color, 2.5)
	var halo := _box(core, size + Vector3.ONE * 0.16, Vector3.ZERO, color)
	if not halos.has(color):
		var h := StandardMaterial3D.new()
		h.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		h.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		h.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		h.albedo_color = Color(color, 0.18)
		halos[color] = h
	halo.mesh.material = halos[color]
	core.rotation.z = roll

func _chevron(parent: Node, pos: Vector3, dir: float) -> void:
	for side in [-1, 1]:
		_neon(parent, Vector3(0.45, 0.1, 0.08), pos + Vector3(side * 0.16, 0, 0), Color.WHITE, -side * dir * 0.7)

func _make(kind: String, lane_i: int) -> Node3D:
	var node := Node3D.new()
	var x := (lane_i - 1) * 2.4
	if kind == "rail":
		var path := Path3D.new()
		path.curve = Curve3D.new()
		for p in [Vector2(0, 0.3), Vector2(6, 1.5), Vector2(L - 6, 1.5), Vector2(L, 0.3)]:
			path.curve.add_point(Vector3(x, p.y, -p.x))
		node.add_child(path)
		for side in [-0.35, 0.35]:
			var rail := CSGPolygon3D.new()
			rail.polygon = PackedVector2Array([Vector2(side - 0.07, -0.14), Vector2(side - 0.07, 0), Vector2(side + 0.07, 0), Vector2(side + 0.07, -0.14)])
			rail.mode = CSGPolygon3D.MODE_PATH
			var mat := StandardMaterial3D.new()
			mat.albedo_color = CYAN if side < 0 else PINK
			mat.emission_enabled = true
			mat.emission = mat.albedo_color
			mat.emission_energy_multiplier = 2.5
			rail.material = mat
			path.add_child(rail)
			rail.path_node = NodePath("..")
	elif kind == "pad":
		for r in [0.0, PI / 4]:
			var ring := Node3D.new()
			ring.position = Vector3(x, 0.08, 0)
			ring.rotation.y = r
			ring.add_to_group("sigil")
			node.add_child(ring)
			for k in [-0.8, 0.8]:
				_neon(ring, Vector3(1.6, 0.05, 0.1), Vector3(0, 0, k), GOLD)
				_neon(ring, Vector3(0.1, 0.05, 1.6), Vector3(k, 0, 0), CYAN)
		var text := Label3D.new()
		text.text = "COMBO\nBOOST"
		text.font_size = 80
		text.modulate = GOLD
		text.position = Vector3(x, 1.6, 0)
		node.add_child(text)
	elif kind == "orb":
		var orb := _cyl(node, 0.45, 0.45, 0.2, Vector3(x, 1.2, 0), GOLD, 2.5)
		orb.rotation.x = PI / 2
		_neon(node, Vector3(0.6, 0.6, 0.05), Vector3(x, 1.2, 0), CYAN, PI / 4)
	elif kind == "wall":
		var wx := x * 1.55
		_neon(node, Vector3(0.15, 2.4, 2 * BEAT * SPEED), Vector3(wx, 1.6, -BEAT * SPEED), Color("5a1a9a"))
		for k in 6:
			_neon(node, Vector3(0.25, 0.15, 1.5), Vector3(wx, 1.6, -k * 3.0), CYAN)
	elif kind == "dash":
		for y in [0.3, 1.1, 1.9, 2.7]:
			_neon(node, Vector3(7.0, 0.08, 0.08), Vector3(0, y, 0), Color("b040ff"))
		for l in 3:
			for k in [-0.25, 0.25]:
				for side in [-1, 1]:
					_neon(node, Vector3(0.6, 0.1, 0.08), Vector3((l - 1) * 2.4 + k, 1.5 + side * 0.2, 0.1), Color.WHITE, -side * 0.7)
	else:
		for l in 3:
			var px := (l - 1) * 2.4
			if kind == "jump":
				_neon(node, Vector3(1.6, 0.14, 0.2), Vector3(px, 0.75, 0), CYAN)
				_neon(node, Vector3(1.6, 0.08, 0.1), Vector3(px, 0.1, 0), CYAN)
				_chevron(node, Vector3(px, 0.42, 0), 1)
			elif kind == "slide":
				_neon(node, Vector3(1.6, 0.6, 0.1), Vector3(px, 1.8, 0), Color("6a0a70"))
				_neon(node, Vector3(1.7, 0.12, 0.2), Vector3(px, 1.45, 0), PINK)
				for side in [-0.82, 0.82]:
					_neon(node, Vector3(0.07, 2.1, 0.07), Vector3(px + side, 1.05, 0), PINK)
				_chevron(node, Vector3(px, 1.82, 0.12), -1)
			elif l != lane_i:
				for side in [-0.75, 0.75]:
					_neon(node, Vector3(0.12, 2.4, 0.12), Vector3(px + side, 1.2, 0), GOLD)
				for roll in [-1.0, 1.0]:
					_neon(node, Vector3(2.6, 0.12, 0.1), Vector3(px, 1.2, 0), GOLD, roll)
	if kind == "pad":
		for child in node.get_children():
			if child.is_in_group("sigil"):
				_bake(child)
	else:
		_bake(node)
	return node

func _charminar() -> void:
	var c := Node3D.new()
	c.name = "Charminar"
	c.position = Vector3(0, -3, -75)
	c.scale = Vector3.ONE * 0.85
	add_child(c)
	var stone := Color("a8641c")
	_box(c, Vector3(12, 9, 8), Vector3(0, 4.5, 0), stone, 0.6)
	for y in [0.2, 9.0, 11.0]:
		_neon(c, Vector3(13, 0.3, 8.4), Vector3(0, y, 0), GOLD)
	_box(c, Vector3(11, 2, 7), Vector3(0, 10, 0), stone, 0.4)
	for x in [-3.8, 0.0, 3.8]:
		var w := 3.6 if x == 0.0 else 2.0
		var h := 5.5 if x == 0.0 else 3.8
		_box(c, Vector3(w, h, 0.2), Vector3(x, h / 2, 4.1), Color("1a0a14"))
		var arch := _cyl(c, w / 2, w / 2, 0.2, Vector3(x, h, 4.1), Color("1a0a14"))
		arch.rotation.x = PI / 2
		for side in [-w / 2, w / 2]:
			_neon(c, Vector3(0.15, h, 0.15), Vector3(x + side, h / 2, 4.3), GOLD)
	for x in [-7.0, 7.0]:
		for z in [-4.5, 4.5]:
			_cyl(c, 0.8, 1.1, 19, Vector3(x, 9.5, z), stone, 0.7)
			for y in [9.0, 14.0, 19.0]:
				_cyl(c, 1.5, 1.5, 0.4, Vector3(x, y, z), GOLD, 2.0)
			_cyl(c, 0.1, 1.2, 1.8, Vector3(x, 20.6, z), GOLD, 1.5)
			_cyl(c, 0.0, 0.15, 1.4, Vector3(x, 22.0, z), GOLD, 3.0)

	for x in [-7.0, 7.0]:
		for z in [-4.5, 4.5]:
			var dome := _cyl(c, 0.0, 1.0, 1.0, Vector3(x, 19.7, z), GOLD, 1.0)
			var ball := SphereMesh.new()
			ball.radius = 1.15
			ball.height = 2.1
			ball.material = dome.mesh.material
			dome.mesh = ball
	for i in 9:
		var x := -4.8 + i * 1.2
		_box(c, Vector3(0.6, 1.3, 0.1), Vector3(x, 10.0, 3.6), Color("1a0a14"))
		_neon(c, Vector3(0.7, 0.12, 0.1), Vector3(x, 10.75, 3.65), GOLD)
		_box(c, Vector3(0.5, 0.8, 0.5), Vector3(x, 11.6, 4.0), stone, 0.6)
	_cyl(c, 0.7, 0.7, 0.15, Vector3(0, 7.6, 4.2), GOLD, 2.0).rotation.x = PI / 2
	_bake(c)

func _cyl(parent: Node, top: float, bottom: float, h: float, pos: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var m := _box(parent, Vector3.ONE, pos, color, glow)
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = h
	mesh.material = m.mesh.material
	m.mesh = mesh
	return m

func _runner() -> void:
	add_child(runner)
	var sh := Shader.new()
	sh.code = "shader_type spatial; void fragment(){ ALBEDO=vec3(0.08,0.08,0.16); EMISSION=vec3(0.0,0.9,1.0)*pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),4.0)*0.8; }"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for p in [[0.36, 1.0, Vector3(0, 1.15, 0)], [0.27, 0.55, Vector3(0, 1.82, 0)], [0.15, 0.8, Vector3(-0.2, 0.42, 0)], [0.15, 0.8, Vector3(0.2, 0.42, 0)], [0.11, 0.8, Vector3(-0.48, 1.2, 0)], [0.11, 0.8, Vector3(0.48, 1.2, 0)]]:
		var m := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = p[0]
		cap.height = p[1]
		cap.material = mat
		m.mesh = cap
		m.position = p[2]
		runner.add_child(m)
	_cyl(runner, 0.0, 0.34, 0.45, Vector3(0, 2.12, 0), Color("3a1460"), 0.6)
	_neon(runner, Vector3(0.07, 0.75, 0.05), Vector3(0, 1.18, 0.37), CYAN)
	_neon(runner, Vector3(0.5, 0.06, 0.05), Vector3(0, 1.5, 0.35), PINK)
	_neon(runner, Vector3(0.34, 0.06, 0.05), Vector3(0, 1.95, 0.26), PINK)
	for x in [-0.2, 0.2]:
		var color: Color = PINK if x < 0 else CYAN
		_neon(runner, Vector3(0.3, 0.1, 0.5), Vector3(x, 0.05, 0), color)
	_bake(runner)
	for r in [[Vector3(-0.2, 0.05, 0.3), 0.14, PINK], [Vector3(0.2, 0.05, 0.3), 0.14, CYAN], [Vector3(0, 1.6, 0.3), 0.22, Color("ff4fa3")]]:
		var ribbon: MeshInstance3D = preload("res://ribbon.gd").new()
		ribbon.source = runner
		ribbon.local = r[0]
		ribbon.width = r[1]
		ribbon.color = r[2]
		add_child(ribbon)

# Merges every mesh under a node into one mesh per material to save draw calls.
func _bake(root: Node3D) -> void:
	var found: Array = []
	_collect(root, Transform3D.IDENTITY, found)
	var tools := {}
	for item in found:
		var mat: Material = item[0].mesh.surface_get_material(0)
		if not tools.has(mat):
			tools[mat] = SurfaceTool.new()
		tools[mat].append_from(item[0].mesh, 0, item[1])
	for item in found:
		item[0].free()
	for mat in tools:
		var merged := MeshInstance3D.new()
		merged.mesh = tools[mat].commit()
		merged.mesh.surface_set_material(0, mat)
		root.add_child(merged)

func _collect(node: Node, xf: Transform3D, found: Array) -> void:
	for child in node.get_children():
		if child is Node3D:
			var t: Transform3D = xf * child.transform
			_collect(child, t, found)
			if child is MeshInstance3D:
				found.append([child, t])

func _decor() -> void:
	var fall := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2(7, 26)
	var water := ShaderMaterial.new()
	water.shader = preload("res://shaders/waterfall.gdshader")
	sheet.material = water
	fall.mesh = sheet
	fall.position = Vector3(-14, 4, -62)
	add_child(fall)
	extras.append(fall)
	for color in [CYAN, PINK, GOLD]:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/hologram.gdshader")
		mat.set_shader_parameter("tint", color)
		holo.append(mat)
	for i in range(0, city.size(), 3):
		var board := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(3.4, 4.6)
		quad.material = holo[(i / 3) % 3]
		board.mesh = quad
		var side := signf(city[i].position.x)
		board.position = Vector3(-side * 2.6, 10, 0)
		board.rotation.y = -side * 0.9
		city[i].add_child(board)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/chroma.gdshader")
	chroma.material = mat
	chroma.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chroma.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chroma.hide()
	layer.add_child(chroma)

# Regroups the 24 buildings into 4 scrolling chunks: one body mesh,
# one window MultiMesh and one mesh per hologram colour each.
func _chunk_city() -> void:
	var chunks: Array[Node3D] = []
	var windows: Array = [[], [], [], []]
	var quad: Mesh = city[0].get_child(1).multimesh.mesh
	window_mat = quad.material
	for c in 4:
		var chunk := Node3D.new()
		chunk.position.z = -c * 30.0
		add_child(chunk)
		chunks.append(chunk)
	for i in city.size():
		var c := i / 6
		var building := city[i]
		var at := building.position - chunks[c].position
		for child in building.get_children():
			if child is MultiMeshInstance3D:
				var mm: MultiMesh = child.multimesh
				for w in mm.instance_count:
					var xf := mm.get_instance_transform(w)
					xf.origin += at
					windows[c].append([xf, mm.get_instance_color(w)])
			else:
				building.remove_child(child)
				child.position += at
				chunks[c].add_child(child)
		building.free()
	for c in 4:
		_bake(chunks[c])
		for child in chunks[c].get_children():
			if child.mesh.surface_get_material(0) is ShaderMaterial:
				extras.append(child)
		windows[c].shuffle() # so lower presets thin windows evenly
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = quad
		mm.instance_count = windows[c].size()
		for w in mm.instance_count:
			mm.set_instance_transform(w, windows[c][w][0])
			mm.set_instance_color(w, windows[c][w][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		chunks[c].add_child(mi)
	city = chunks

func _react(t: float, delta: float) -> void:
	var beat := exp(-fmod(maxf(t, 0), BEAT) * 7)
	for key in mats:
		var mat: StandardMaterial3D = mats[key]
		if mat.emission_enabled:
			mat.emission_energy_multiplier = float(key.get_slice("/", 1)) * (0.85 + 0.45 * beat)
	for mat in holo:
		mat.set_shader_parameter("beat", beat * 0.5)
	window_mat.albedo_color = Color.WHITE * (0.8 + 0.4 * beat)
	aberration = move_toward(aberration, 0.0, delta * 0.08)
	chroma.visible = aberration > 0.001
	chroma.material.set_shader_parameter("amount", aberration)

func _pop(text: String, color: Color) -> void:
	var p := pops[pop_i]
	pop_i = (pop_i + 1) % pops.size()
	p.text = text
	p.modulate = color
	p.outline_modulate = Color.BLACK
	p.position = runner.position + Vector3(1.3, 1.8, 0)
	p.visible = true
	var tw := p.create_tween()
	tw.tween_property(p, "position:y", p.position.y + 1.2, 0.6)
	tw.parallel().tween_property(p, "modulate:a", 0.0, 0.6)
	tw.parallel().tween_property(p, "outline_modulate:a", 0.0, 0.6)

func _add(points: int) -> void:
	var mult := 4 if combo >= 50 else 3 if combo >= 25 else 2 if combo >= 10 else 1
	if _now() < boost_until:
		mult *= 2
	score += points * mult
	_pop("+%d BEAT" % (points * mult), GOLD)

func _act(a: String) -> void:
	var t := _now()
	if a == "jump" and air <= 0:
		air = 0.5
		AudioManager.play("jump")
		slide = 0
	elif a == "slide":
		slide = 0.5
		AudioManager.play("slide")
		air = 0
	elif a == "dash":
		dash = 0.45
		AudioManager.play("dash")
	elif a == "left" or a == "right":
		lane = clampi(lane + (1 if a == "right" else -1), 0, 2)
		lane_time = t
	for n in notes:
		var here: bool = lane == n.lane
		var match_kind: bool = n.kind == a or (here and a == "jump" and n.kind in ["rail", "wall"]) or (here and a == "grab" and n.kind in ["rail", "orb"])
		if not n.done and match_kind and absf(t - n.t) <= 0.14 * window:
			n.hit = absf(t - n.t)
			break

func pause() -> void:
	if not playing:
		return
	paused = true
	music.stream_paused = true
	touch_start.clear()
	hud.knob = Vector2.ZERO
	ui.pause()

func resume() -> void:
	paused = false
	music.stream_paused = false

func restart(play: bool) -> void:
	autostart = play
	get_tree().reload_current_scene()

func _unhandled_input(e: InputEvent) -> void:
	var tap: bool = e is InputEventScreenTouch and e.pressed
	if not playing or paused or over:
		return
	if tap:
		if e.position.distance_to(hud.pause_pos()) < 60:
			pause()
		elif e.position.distance_to(hud.gear_pos()) < 60:
			pause()
			ui.settings(ui.pause)
		elif e.position.distance_to(hud.jump_pos()) < 170:
			_act("jump")
		elif e.position.distance_to(hud.slide_pos()) < 110:
			_act("slide")
		elif e.position.distance_to(hud.dash_pos()) < 95:
			_act("dash")
		elif e.position.distance_to(hud.grab_pos()) < 95:
			_act("grab")
		else:
			touch_start[e.index] = e.position
			flicked.erase(e.index)
	elif e is InputEventScreenTouch:
		touch_start.erase(e.index)
		hud.knob = Vector2.ZERO
	elif e is InputEventScreenDrag and touch_start.has(e.index):
		var d: Vector2 = e.position - touch_start[e.index]
		hud.knob = d.limit_length(60)
		if d.length() < 35:
			flicked.erase(e.index)
		elif d.length() > 70 and not flicked.has(e.index):
			if absf(d.x) > absf(d.y):
				_act("right" if d.x > 0 else "left")
			else:
				_act("jump" if d.y < 0 else "slide")
			flicked[e.index] = true
	elif e is InputEventKey and e.pressed and not e.echo:
		var keys := {KEY_UP: "jump", KEY_DOWN: "slide", KEY_LEFT: "left", KEY_RIGHT: "right", KEY_D: "dash", KEY_SPACE: "grab"}
		if keys.has(e.keycode):
			_act(keys[e.keycode])

func _judge(n: Dictionary) -> void:
	n.done = true
	if n.kind == "pad":
		if lane == n.lane:
			boost_until = _now() + 8 * BEAT
			_pop("COMBO BOOST", CYAN)
		return
	var err: float = n.hit
	if n.kind == "lane" and lane == n.lane:
		err = minf(absf(lane_time - n.t), 0.14 * window)
	err /= window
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
	hud.word = word
	counts[word] += 1
	judge_time = _now()
	if points == 0:
		combo = 0
		AudioManager.play("miss")
		if track != 3 and window == 1.0:
			energy -= 0.15
		if SaveData.haptics():
			Input.vibrate_handheld(80)
	else:
		combo += 1
		best_combo = maxi(best_combo, combo)
		energy = minf(1.0, energy + 0.05)
		_add(points)
		if err <= 0.045:
			aberration = 0.02 if draw_distance > 50 else 0.0
			AudioManager.play("ding")
		if n.kind in ["rail", "wall"]:
			AudioManager.play("grind")
		if n.kind in ["rail", "wall"]:
			grind_beat = 1
		if n.kind == "orb":
			n.node.hide()

func _process(delta: float) -> void:
	if stats.visible:
		stats.text = "FPS %d\nDraws %d" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	_react(_now() if playing else Time.get_ticks_msec() / 1000.0, delta)
	if not playing:
		orbit += delta * 0.15
		var target := Vector3(0, 6, -75)
		cam.v_offset = 0
		cam.position = target + Vector3(sin(orbit) * 34, 18, cos(orbit) * 34)
		cam.look_at(target)
		return
	if over or paused:
		return
	var t := _now()
	air -= delta
	slide -= delta
	dash -= delta
	var height := sin(clampf(air / 0.5, 0, 1) * PI) * 1.8
	var grinding := false
	runner.rotation.z = 0
	for n in notes:
		var z: float = -(n.t + LEAD - t) * SPEED
		n.node.position.z = z
		var length: float = L if n.kind == "rail" else L / 2 if n.kind == "wall" else 0.0
		n.node.visible = z > -draw_distance and z < 3 + length and not (n.kind == "orb" and n.done and n.hit <= 0.14)
		if not n.done and t > n.t + (LEAD if n.kind in ["lane", "pad"] else 0.14 * window):
			_judge(n)
		if n.kind == "rail" and n.done and n.hit <= 0.14 and lane == n.lane and z >= 0 and z < L:
			grinding = true
			height = maxf(height, 0.3 + clampf(minf(z, L - z) / 6, 0, 1) * 1.2)
			if t >= n.t + grind_beat * BEAT and grind_beat < 4:
				grind_beat += 1
				_add(100)
		if n.kind == "wall" and n.done and n.hit <= 0.14 and lane == n.lane and z >= 0 and z < length:
			height = 1.4
			runner.rotation.z = (n.lane - 1) * 0.6
			if t >= n.t + grind_beat * BEAT and grind_beat < 2:
				grind_beat += 1
				_add(100)
	runner.position.x = lerpf(runner.position.x, (lane - 1) * 2.4, minf(1.0, delta * 15))
	runner.position.y = height
	runner.scale.z = 2.0 if dash > 0 else 1.0
	runner.scale.y = 0.5 if slide > 0 else 0.75 if grinding else 1.0
	for b in city:
		b.position.z += SPEED * delta
		if b.position.z > 30:
			b.position.z -= 120
	var pulse := 1.0 + 0.2 * exp(-fmod(maxf(t, 0), BEAT) * 8)
	for ring in get_tree().get_nodes_in_group("sigil"):
		ring.rotation.y += delta * 2
		ring.scale = Vector3.ONE * pulse
	hud.queue_redraw()
	if energy > 0 and int(t / (BARS * BEAT)) > checkpoint:
		checkpoint = int(t / (BARS * BEAT))
		saved_score = score
		saved_counts = counts.duplicate()
	if energy <= 0 or t >= BARS * 4 * BEAT - 0.1:
		over = true
		music.stop()
		hud.hide()
		if track == 3:
			SaveData.finish_tutorial()
			ui.tutorial_done()
		else:
			if energy > 0:
				SaveData.record(track, score)
			ui.results(energy > 0)

# Retry from the last quarter of the song reached, with a four-beat run-up.
func continue_run() -> void:
	var from := checkpoint * BARS * BEAT
	for n in notes:
		n.done = n.t < from
		if not n.done:
			n.hit = 9.0
	score = saved_score
	counts = saved_counts.duplicate()
	combo = 0
	energy = 1.0
	boost_until = 0.0
	judge_time = -9.0
	over = false
	ui.hide_all()
	hud.show()
	music.play(maxf(0.0, from - 4 * BEAT))

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		ui.back()
	elif what == NOTIFICATION_APPLICATION_PAUSED and playing and not over and ui.screen in ["", "countdown"]:
		pause()

func _now() -> float:
	return music.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency() - offset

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
	var key := "%s/%s" % [color.to_html(), glow]
	if not mats.has(key):
		mats[key] = mat
	mesh.material = mats[key]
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
	env.glow_bloom = 0.12
	env.glow_intensity = 0.9
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_light_color = Color("1b1040")
	env.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 5, 7.5)
	cam.rotation_degrees.x = -12
	cam.fov = 70
	cam.v_offset = -1.6
	add_child(cam)
	road = _box(self, Vector3(7.6, 0.4, 200), Vector3(0, -0.2, -90), Color("14142a"))
	wet = ShaderMaterial.new()
	wet.shader = preload("res://shaders/wet_roof.gdshader")
	road.material_override = wet
	for x in [-3.6, -1.2, 1.2, 3.6]:
		_box(self, Vector3(0.06, 0.05, 200), Vector3(x, 0.03, -90), CYAN, 2.0)
	_charminar()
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
	_runner()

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
		var f: float = tracks[track].bass[beat % 4]
		var bass := (fmod(t * f, 1.0) * 2 - 1) * minf(1.0, bt * 6)
		var note: float = f * [4.0, 6.0, 8.0, 6.0][int(t / (BEAT / 4)) % 4]
		var lead: float = signf(sin(TAU * note * t)) * tracks[track].arp * exp(-fmod(t, BEAT / 4) * 12)
		var v := lead + kick * 0.5 + snare * 0.2 + hat * 0.08 + bass * 0.18
		bar.encode_s16(i * 2, int(clampf(v, -1, 1) * 32000))
	var data := PackedByteArray()
	for i in BARS:
		data.append_array(bar)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav
