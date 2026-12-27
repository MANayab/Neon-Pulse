extends Node

const PATH := "user://save.cfg"
const KEYS := ["charminar", "drift", "monsoon"]
var goals: Array = [1, 2, 3, 4, 5]
var cfg := ConfigFile.new()

func _ready() -> void:
	cfg.load(PATH) # a missing file is normal on first launch

func best(i: int) -> int: return cfg.get_value(KEYS[i], "best", 0)
func stars(i: int) -> int: return cfg.get_value(KEYS[i], "stars", 0)
func unlocked(i: int) -> bool: return i == 0 or stars(i - 1) >= 3
func haptics() -> bool: return cfg.get_value("settings", "haptics", true)
func tutorial_done() -> bool: return cfg.get_value("settings", "tutorial_done", false)

func option(key: String, fallback: Variant) -> Variant:
	return cfg.get_value("settings", key, fallback)

func set_option(key: String, value: Variant) -> void:
	cfg.set_value("settings", key, value)
	cfg.save(PATH)

func finish_tutorial() -> void:
	cfg.set_value("settings", "tutorial_done", true)
	cfg.save(PATH)

func toggle_haptics() -> void:
	cfg.set_value("settings", "haptics", not haptics())
	cfg.save(PATH)

func stars_for(score: int) -> int:
	return goals.filter(func(g): return score >= g).size()

func record(i: int, score: int) -> void:
	cfg.set_value(KEYS[i], "best", maxi(score, best(i)))
	cfg.set_value(KEYS[i], "stars", maxi(stars_for(score), stars(i)))
	cfg.save(PATH)
