extends SceneTree
# godot --headless -s tools/beatmap_gen.gd   (overwrites the draft; hand-tune afterwards)

func _initialize() -> void:
	# name, bpm, last beat, seed, chance of a one-beat jump/slide follow-up
	for s in [["charminar_nights", 110, 168, 7, 0.0], ["hi_tech_drift", 128, 200, 21, 0.3], ["neon_monsoon", 140, 216, 35, 0.6]]:
		_draft(s[0], s[1], s[2], s[3], s[4])
	quit()

func _draft(file: String, bpm: int, last: int, seed_value: int, dense: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var notes := []
	var beat := 12
	var i := 0
	var special := ["orb", "rail", "dash", "wall", "orb", "pad"]
	while beat < last:
		var kind: String = ["jump", "slide", "lane"][rng.randi() % 3]
		if i % 3 == 2:
			kind = special[(i / 3) % special.size()]
		var lane := rng.randi() % 3
		if kind == "wall":
			lane = 0 if lane < 2 else 2
		notes.append([beat, kind, lane])
		if dense > 0 and kind in ["jump", "slide"] and rng.randf() < dense:
			notes.append([beat + 1, "slide" if kind == "jump" else "jump", lane])
		beat += 6 if kind == "rail" else 4 if kind == "wall" else 2
		i += 1
	var f := FileAccess.open("res://data/beatmaps/%s.json" % file, FileAccess.WRITE)
	f.store_string(JSON.stringify({"bpm": bpm, "notes": notes}))
