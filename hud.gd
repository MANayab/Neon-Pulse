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

func jump_pos() -> Vector2: return _area() - Vector2(200, 270)
func slide_pos() -> Vector2: return _area() - Vector2(460, 180)
func dash_pos() -> Vector2: return _area() - Vector2(110, 510)
func grab_pos() -> Vector2: return _area() - Vector2(410, 390)
func pause_pos() -> Vector2: return Vector2(_area().x - 75, _top() + 50)
func gear_pos() -> Vector2: return Vector2(_area().x - 200, _top() + 50)
func haptic_rect() -> Rect2: return Rect2(_area() / 2 + Vector2(-300, 120), Vector2(600, 120))

func _text(text: String, pos: Vector2, font_size: int, color: Color, width := -1.0) -> void:
	var font := ThemeDB.fallback_font
	var align := HORIZONTAL_ALIGNMENT_LEFT if width < 0 else HORIZONTAL_ALIGNMENT_CENTER
	draw_string_outline(font, pos, text, align, width, font_size, 10, Color("1b1040"))
	draw_string(font, pos, text, align, width, font_size, color)

func _ring(c: Vector2, r: float, color: Color) -> void:
	draw_circle(c, r, Color(0.04, 0.04, 0.12, 0.65))
	draw_arc(c, r, 0, TAU, 48, Color(color, 0.25), 18, true)
	draw_arc(c, r, 0, TAU, 48, color, 5, true)

func _draw() -> void:
	var w := _area().x
	var y := _top()
	var t: float = game._now()
	_text("SCORE:", Vector2(30, y + 40), 36, CYAN)
	_text(str(game.score), Vector2(30, y + 100), 60, Color.WHITE)
	var goals := [3000, 10000, 20000, 32000, 45000]
	for i in 5:
		var star := PackedVector2Array()
		for k in 10:
			star.append(Vector2(50 + i * 48, y + 145) + Vector2.from_angle(k * PI / 5 - PI / 2) * (21 if k % 2 == 0 else 9))
		draw_colored_polygon(star, GOLD if game.score >= goals[i] else Color(1, 1, 1, 0.2))
	if game.combo > 0:
		var boost := "  BOOST x2" if t < game.boost_until else ""
		_text("COMBO x%d%s" % [game.combo, boost], Vector2(0, y + 220), 56, PINK, w)
	draw_rect(Rect2(w / 2 - 240, y + 245, 480, 22), Color(1, 1, 1, 0.15))
	draw_rect(Rect2(w / 2 - 240, y + 245, 480 * maxf(game.energy, 0), 22), CYAN)
	if t - game.judge_time < 0.7:
		_text(word, Vector2(0, y + 355), 76, GOLD, w)
		for i in 7:
			var h: float = 10 + 40 * absf(sin(t * 14 + i * 1.7))
			for x in [w / 2 - 230 - i * 22, w / 2 + 220 + i * 22]:
				draw_rect(Rect2(x, y + 328 - h / 2, 10, h), CYAN)
	_text("%d%% REACHED" % clampi(int(100 * t / (game.BARS * 4 * game.BEAT)), 0, 100), Vector2(w - 310, y + 150), 36, CYAN)
	var p := pause_pos()
	_ring(p, 48, CYAN)
	for x in [-16, 6]:
		draw_rect(Rect2(p + Vector2(x, -20), Vector2(10, 40)), CYAN)
	var g := gear_pos()
	_ring(g, 48, CYAN)
	draw_arc(g, 17, 0, TAU, 24, CYAN, 8)
	for k in 8:
		var d := Vector2.from_angle(k * TAU / 8)
		draw_line(g + d * 18, g + d * 30, CYAN, 8)
	var beat := exp(-fmod(maxf(t, 0), game.BEAT) * 8)
	var j := jump_pos()
	_ring(j, 140 + 6 * beat, CYAN)
	for k in [-55, -15]:
		draw_polyline(PackedVector2Array([j + Vector2(-45, k + 30), j + Vector2(0, k), j + Vector2(45, k + 30)]), CYAN, 12, true)
	_text("JUMP", j + Vector2(-140, 80), 48, Color.WHITE, 280)
	var s := slide_pos()
	_ring(s, 90 + 4 * beat, PINK)
	draw_polyline(PackedVector2Array([s + Vector2(-30, -40), s + Vector2(0, -20), s + Vector2(30, -40)]), PINK, 9, true)
	_text("SLIDE", s + Vector2(-90, 35), 34, Color.WHITE, 180)
	for item in [[dash_pos(), "DASH", GOLD], [grab_pos(), "TAP", CYAN]]:
		_ring(item[0], 80 + 4 * beat, item[2])
		_text(item[1], item[0] + Vector2(-90, 14), 40, Color.WHITE, 180)
	var stick := Vector2(200, _area().y - 250)
	_ring(stick, 120, PINK)
	_ring(stick + knob, 52, CYAN)
	_text("‹        ›", stick + Vector2(-120, 15), 56, PINK, 240)
	if game.paused or game.over:
		draw_rect(Rect2(Vector2.ZERO, _area()), Color(0, 0, 0, 0.6))
		var title: String = "PAUSED" if game.paused else ("FAILED" if game.energy <= 0 else "CLEAR!")
		_text(title, Vector2(0, _area().y / 2 - 80), 100, GOLD, w)
		_text("Tap to resume" if game.paused else "Tap to play again", Vector2(0, _area().y / 2 + 30), 48, Color.WHITE, w)
		if game.paused:
			_text("HAPTICS: %s" % ("ON" if game.haptics else "OFF"), Vector2(0, _area().y / 2 + 195), 48, CYAN, w)
