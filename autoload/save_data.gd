extends Node

const PATH := "user://save.cfg"
const GOALS := [3000, 10000, 20000, 32000, 45000]
var cfg := ConfigFile.new()

func _ready() -> void:
	cfg.load(PATH) # a missing file is normal on first launch

func best() -> int: return cfg.get_value("charminar", "best", 0)
func stars() -> int: return cfg.get_value("charminar", "stars", 0)
func haptics() -> bool: return cfg.get_value("settings", "haptics", true)

func toggle_haptics() -> void:
	cfg.set_value("settings", "haptics", not haptics())
	cfg.save(PATH)

func stars_for(score: int) -> int:
	return GOALS.filter(func(g): return score >= g).size()

func record(score: int) -> void:
	cfg.set_value("charminar", "best", maxi(score, best()))
	cfg.set_value("charminar", "stars", maxi(stars_for(score), stars()))
	cfg.save(PATH)
