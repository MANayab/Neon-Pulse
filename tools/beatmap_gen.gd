extends SceneTree
# godot --headless -s tools/beatmap_gen.gd   (overwrites the draft; hand-tune afterwards)

func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var notes := []
	var beat := 12
	var i := 0
	var special := ["orb", "rail", "dash", "wall", "orb", "pad"]
	while beat < 168:
		var kind: String = ["jump", "slide", "lane"][rng.randi() % 3]
		if i % 3 == 2:
			kind = special[(i / 3) % special.size()]
		var lane := rng.randi() % 3
		if kind == "wall":
			lane = 0 if lane < 2 else 2
		notes.append([beat, kind, lane])
		beat += 6 if kind == "rail" else 4 if kind == "wall" else 2
		i += 1
	var f := FileAccess.open("res://data/beatmaps/charminar_nights.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"bpm": 110, "notes": notes}))
	quit()
