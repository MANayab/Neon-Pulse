extends Control

var game
var word := ""
var knob := Vector2.ZERO
const CYAN := Color("00f0ff")
const PINK := Color("ff2bd6")
const GOLD := Color("ffb547")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _area() -> Vector2:
	return get_viewport_rect().size

func _top() -> float:
	var screen := DisplayServer.screen_get_size()
	if not OS.has_feature("mobile") or screen.y == 0:
		return 40.0
	return 30.0 + DisplayServer.get_display_safe_area().position.y * _area().y / screen.y

func _side(p: Vector2) -> Vector2:
	return Vector2(_area().x - p.x, p.y) if SaveData.option("left", false) else p
func jump_pos() -> Vector2: return _side(_area() - Vector2(200, 270))
func slide_pos() -> Vector2: return _side(_area() - Vector2(460, 180))
func dash_pos() -> Vector2: return _side(_area() - Vector2(110, 510))
func grab_pos() -> Vector2: return _side(_area() - Vector2(410, 390))
func pause_pos() -> Vector2: return Vector2(_area().x - 75, _top() + 50)
func gear_pos() -> Vector2: return Vector2(_area().x - 200, _top() + 50)

func _text(text: String, pos: Vector2, font_size: int, color: Color, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	var align := HORIZONTAL_ALIGNMENT_LEFT if width < 0 else HORIZONTAL_ALIGNMENT_CENTER
	draw_string_outline(font, pos, text, align, width, font_size, 10, Color("1b1040"))
	draw_string(font, pos, text, align, width, font_size, color)

# All shapes come from one generated texture, so they batch into very few draw calls.
static var atlas: ImageTexture

func _make_atlas() -> ImageTexture:
	var img := Image.create(768, 512, false, Image.FORMAT_RGBA8)
	var star := PackedVector2Array()
	for k in 10:
		star.append(Vector2.from_angle(k * PI / 5 - PI / 2) * (100 if k % 2 == 0 else 45))
	for y in 512:
		for x in 768:
			var cell := x / 256 + (y / 256) * 3
			var p := Vector2(x % 256, y % 256) - Vector2(128, 128)
			var d := p.length()
			var a := 0.0
			match cell:
				0: a = clampf(100.5 - d, 0, 1)
				1: a = maxf(clampf(4.0 - absf(d - 100), 0, 1), 0.3 * clampf(1.0 - absf(d - 100) / 16, 0, 1) * 2.0)
				2: a = 1.0 if Geometry2D.is_point_in_polygon(p, star) else 0.0
				3:
					var q := Vector2(absf(p.x), p.y)
					a = clampf(14.0 - q.distance_to(Geometry2D.get_closest_point_to_segment(q, Vector2(0, -35), Vector2(90, 35))), 0, 1)
				4:
					var tooth := 92.0 if fposmod(p.angle(), TAU / 8) < TAU / 18 else 68.0
					a = clampf(tooth - d, 0, 1) * clampf(d - 34, 0, 1)
				5: a = 1.0
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)

func _icon(cell: int, c: Vector2, r: float, color: Color, flip := false) -> void:
	var size := Vector2.ONE * r * 2.56
	var box := Rect2(c - size / 2, size)
	if flip:
		box.size.y = -size.y
	draw_texture_rect_region(atlas, box, Rect2((cell % 3) * 256, (cell / 3) * 256, 256, 256), color)

func _ring(c: Vector2, r: float, color: Color) -> void:
	_icon(0, c, r, Color(0.04, 0.04, 0.12, 0.65))
	_icon(1, c, r, color)

func _bar(rect: Rect2, color: Color) -> void:
	draw_texture_rect_region(atlas, rect, Rect2(600, 300, 8, 8), color)

func _draw() -> void:
	if not atlas:
		atlas = _make_atlas()
	var w := _area().x
	var y := _top()
	var t: float = game._now()
	var beat := exp(-fmod(maxf(t, 0), game.BEAT) * 8)
	var j := jump_pos()
	var s := slide_pos()
	var p := pause_pos()
	var g := gear_pos()
	var stick := _side(Vector2(200, _area().y - 250))
	# shapes first, text last, to keep batches together
	for i in (0 if game.track == 3 else 5):
		_icon(2, Vector2(50 + i * 48, y + 145), 21, GOLD if game.score >= SaveData.goals[i] else Color(1, 1, 1, 0.2))
	_bar(Rect2(w / 2 - 240, y + 245, 480, 22), Color(1, 1, 1, 0.15))
	_bar(Rect2(w / 2 - 240, y + 245, 480 * maxf(game.energy, 0), 22), CYAN)
	var judging: bool = t - game.judge_time < 0.7
	if judging:
		for i in 7:
			var height: float = 10 + 40 * absf(sin(t * 14 + i * 1.7))
			_bar(Rect2(w / 2 - 230 - i * 22, y + 328 - height / 2, 10, height), CYAN)
			_bar(Rect2(w / 2 + 220 + i * 22, y + 328 - height / 2, 10, height), CYAN)
	_ring(p, 48, CYAN)
	_bar(Rect2(p + Vector2(-16, -20), Vector2(10, 40)), CYAN)
	_bar(Rect2(p + Vector2(6, -20), Vector2(10, 40)), CYAN)
	_ring(g, 48, CYAN)
	_icon(4, g, 32, CYAN)
	_ring(j, 140 + 6 * beat, CYAN)
	_icon(3, j + Vector2(0, -35), 50, CYAN)
	_icon(3, j + Vector2(0, 5), 50, CYAN)
	_ring(s, 90 + 4 * beat, PINK)
	_icon(3, s + Vector2(0, -30), 34, PINK, true)
	var dash := dash_pos()
	var grab := grab_pos()
	_ring(dash, 80 + 4 * beat, GOLD)
	_ring(grab, 80 + 4 * beat, CYAN)
	_ring(stick, 120, PINK)
	_ring(stick + knob, 52, CYAN)
	_text("SCORE:", Vector2(30, y + 40), 36, CYAN)
	_text(str(game.score), Vector2(30, y + 100), 60, Color.WHITE)
	if game.combo > 0:
		var boost := "  BOOST x2" if t < game.boost_until else ""
		_text("COMBO x%d%s" % [game.combo, boost], Vector2(0, y + 220), 56, PINK, w)
	if judging:
		_text(word, Vector2(0, y + 355), 76, GOLD, w)
	_text("%d%% REACHED" % clampi(int(100 * t / (game.BARS * 4 * game.BEAT)), 0, 100), Vector2(w - 310, y + 150), 36, CYAN)
	_text("JUMP", j + Vector2(-140, 80), 48, Color.WHITE, 280)
	_text("SLIDE", s + Vector2(-90, 35), 34, Color.WHITE, 180)
	_text("DASH", dash + Vector2(-90, 14), 40, Color.WHITE, 180)
	_text("TAP", grab + Vector2(-90, 14), 40, Color.WHITE, 180)
	_text("‹        ›", stick + Vector2(-120, 15), 56, PINK, 240)
	if game.track == 3:
		var hints := {"lane": "SWIPE left or right to the OPEN lane", "jump": "Tap JUMP on the beat", "slide": "Tap SLIDE on the beat", "rail": "Stay in the middle, JUMP to grind"}
		for n in game.notes:
			if not n.done:
				_text(hints[n.kind], Vector2(0, y + 440), 46, Color.WHITE, w)
				break
