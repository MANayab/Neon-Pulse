extends Control
# Splash, menu, track select, pause, countdown and results.

const CYAN := Color("00f0ff")
const PINK := Color("ff2bd6")
const GOLD := Color("ffb547")
var game
var box := VBoxContainer.new()
var shade := ColorRect.new()
var screen := ""
var ticket := 0 # cancels a running countdown

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 30)
	add_child(box)

func _clear(name_: String, dim := 0.35) -> void:
	screen = name_
	box.add_theme_constant_override("separation", 30)
	ticket += 1
	shade.color = Color(0.02, 0.01, 0.08, dim)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1b1040"))
	l.add_theme_constant_override("outline_size", 14)
	box.add_child(l)
	return l

func _button(text: String, action: Callable, color := CYAN) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(640, 105)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 46)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.03, 0.15, 0.85)
	style.border_color = color
	style.set_border_width_all(5)
	style.set_corner_radius_all(30)
	style.shadow_color = Color(color, 0.4)
	style.shadow_size = 14
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, style)
	b.pressed.connect(func(): AudioManager.play("click"))
	b.pressed.connect(action)
	box.add_child(b)
	return b

func splash() -> void:
	_clear("splash")
	var title := _label("NEON\nPULSE", 170, CYAN)
	_label("SKYLINE RUSH", 60, PINK)
	var tw := title.create_tween()
	for i in 12:
		tw.tween_callback(func(): title.modulate = [CYAN, PINK, Color.WHITE].pick_random())
		tw.tween_interval(0.12)
	tw.tween_callback(func():
		if game.track == 3:
			game.begin()
		else:
			menu())

func menu() -> void:
	_clear("menu", 0.2)
	_label("NEON PULSE", 130, CYAN)
	_button("PLAY", func(): play(game.track % 3), GOLD)
	_button("TRACKS", tracks)
	_button("SETTINGS", settings.bind(menu))
	_button("CREDITS", credits)
	box.alignment = BoxContainer.ALIGNMENT_END
	var gap := Control.new()
	gap.custom_minimum_size.y = 120
	box.add_child(gap)

func tracks() -> void:
	_clear("sub", 0.6)
	_label("TRACKS", 90, CYAN)
	for i in 3:
		var info: Dictionary = game.tracks[i]
		var open := SaveData.unlocked(i)
		var detail := "Best %d   %s" % [SaveData.best(i), "★".repeat(SaveData.stars(i)) + "☆".repeat(5 - SaveData.stars(i))] if open else "Needs 3 stars on the previous track"
		_button("%s · %d · %s\n%s" % [info.name, info.bpm, info.level, detail], play.bind(i), GOLD if open else PINK)
		var last: Button = box.get_child(-1)
		last.add_theme_font_size_override("font_size", 34)
		last.disabled = not open
	_button("BACK", menu)

func play(i: int) -> void:
	game.track = i
	game.begin()

func tutorial_done() -> void:
	_clear("results", 0.8)
	_label("YOU’RE READY!", 90, GOLD)
	_button("PLAY", func():
		game.track = 0
		game.restart(true), GOLD)
	_button("MENU", game.restart.bind(false))

func settings(back: Callable) -> void:
	_clear("sub" if back == menu else "pause_settings", 0.8)
	box.add_theme_constant_override("separation", 16)
	_label("SETTINGS", 70, CYAN)
	for bus in ["Music", "SFX", "UI"]:
		_label(bus + " volume", 34, Color.WHITE)
		var slider := HSlider.new()
		slider.max_value = 1.0
		slider.step = 0.1
		slider.value = SaveData.option("vol_" + bus, 0.8)
		slider.custom_minimum_size = Vector2(640, 60)
		slider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(func(v):
			SaveData.set_option("vol_" + bus, v)
			AudioManager.set_volume(bus, v)
			AudioManager.play("click"))
		box.add_child(slider)
	var quality: int = SaveData.option("quality", 1)
	_option("GRAPHICS: " + ["LOW", "MED", "HIGH"][quality], "quality", (quality + 1) % 3, back)
	for item in [["HAPTICS", "haptics", true], ["SHOW FPS", "fps", false], ["ASSIST MODE", "assist", false], ["LEFT-HANDED", "left", false]]:
		var on: bool = SaveData.option(item[1], item[2])
		_option(item[0] + (": ON" if on else ": OFF"), item[1], not on, back)
	if back == menu:
		_button("CALIBRATE (%d ms)" % roundi(game.offset * 1000), calibrate, GOLD)
	_button("BACK", back)

func _option(text: String, key: String, value: Variant, back: Callable) -> void:
	_button(text, func():
		SaveData.set_option(key, value)
		game.apply_settings()
		settings(back))

func calibrate() -> void:
	_clear("calibrate", 0.9)
	var mine := ticket
	_label("Tap on every click", 60, CYAN)
	var status := _label("Listen for 2, then tap", 44, Color.WHITE)
	var taps: Array[float] = []
	var player := AudioStreamPlayer.new()
	player.bus = "Music"
	var click := AudioManager.tone(0.6, 0, 0, 0).data # one silent beat at 100 BPM
	var blip := AudioManager.tone(0.04, 1500, 1500, 0).data
	var data := PackedByteArray()
	for i in 14:
		data.append_array(blip)
		data.append_array(click.slice(blip.size()))
	var wav := AudioManager.tone(0.1, 0, 0, 0)
	wav.data = data
	player.stream = wav
	var tap := _button("TAP", func():
		var now := player.get_playback_position() + AudioServer.get_time_since_last_mix() - AudioServer.get_output_latency()
		if now > 1.0:
			taps.append(now - roundf(now / 0.6) * 0.6)
			status.text = "%d taps" % taps.size(), GOLD)
	tap.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	tap.custom_minimum_size.y = 500
	_button("CANCEL", settings.bind(menu))
	box.get_child(0).add_child(player) # freed with the screen
	player.play()
	await player.finished
	if mine != ticket:
		return
	if taps.size() >= 6:
		var total := 0.0
		for v in taps:
			total += v
		SaveData.set_option("offset", clampf(total / taps.size(), -0.25, 0.25))
		game.apply_settings()
		settings(menu)
	else:
		status.text = "Too few taps. Press CANCEL and retry."

func credits() -> void:
	_clear("sub", 0.7)
	_label("CREDITS", 90, CYAN)
	_label("Neon Pulse by MANayab\nMade with Godot Engine\nCode-generated art and music", 44, Color.WHITE)
	_button("BACK", menu)

func confirm_exit() -> void:
	_clear("exit", 0.7)
	_label("Exit the game?", 80, GOLD)
	_button("EXIT", get_tree().quit, PINK)
	_button("STAY", menu)

func pause() -> void:
	_clear("pause", 0.65)
	_label("PAUSED", 100, GOLD)
	_button("RESUME", countdown, GOLD)
	_button("RESTART", game.restart.bind(true))
	_button("SETTINGS", settings.bind(pause))
	_button("SKIP TUTORIAL" if game.track == 3 else "QUIT TO MENU", func():
		if game.track == 3:
			SaveData.finish_tutorial()
			game.track = 0
		game.restart(false), PINK)

func countdown() -> void:
	_clear("countdown")
	var mine := ticket
	var number := _label("3", 260, CYAN)
	for n in [3, 2, 1]:
		number.text = str(n)
		await get_tree().create_timer(game.BEAT).timeout
		if mine != ticket:
			return
	hide_all()
	game.resume()

func hide_all() -> void:
	_clear("", 0.0)

func results(cleared: bool) -> void:
	_clear("results", 0.8)
	_label("CLEAR!" if cleared else "FAILED", 120, GOLD)
	var score := _label("0", 100, Color.WHITE)
	score.create_tween().tween_method(func(v: float): score.text = str(int(v)), 0.0, float(game.score), 1.2)
	var stars := _label("", 90, GOLD)
	var earned := SaveData.stars_for(game.score) if cleared else 0
	var tw := stars.create_tween()
	for i in 6:
		tw.tween_callback(func(): stars.text = "★".repeat(mini(i, earned)) + "☆".repeat(5 - mini(i, earned)))
		tw.tween_interval(0.2)
	var c: Dictionary = game.counts
	var total: int = maxi(1, c["PERFECT!"] + c.GREAT + c.GOOD + c.MISS)
	var accuracy: float = 100.0 * (c["PERFECT!"] + c.GREAT * 0.66 + c.GOOD * 0.33) / total
	_label("Max combo %d · Accuracy %d%%\nPERFECT %d   GREAT %d\nGOOD %d   MISS %d" % [game.best_combo, roundi(accuracy), c["PERFECT!"], c.GREAT, c.GOOD, c.MISS], 44, CYAN)
	if game.track < 2 and SaveData.unlocked(game.track + 1):
		_button("NEXT", func():
			game.track += 1
			game.restart(true), GOLD)
	if not cleared:
		_button("CONTINUE FROM CHECKPOINT", game.continue_run, GOLD)
	_button("RETRY", game.restart.bind(true), GOLD)
	_button("MENU", game.restart.bind(false))

func back() -> void:
	match screen:
		"menu": confirm_exit()
		"sub", "exit": menu()
		"results": game.restart(false)
		"pause": countdown()
		"calibrate": settings(menu)
		"countdown", "pause_settings": pause()
		"": game.pause()
