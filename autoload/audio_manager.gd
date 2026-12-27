extends Node
# Buses and synthesized sound effects.

const RATE := 22050
var sounds := {}
var players := {}

func _ready() -> void:
	for bus in ["Music", "SFX", "UI"]:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		set_volume(bus, SaveData.option("vol_" + bus, 0.8))
	# name: [seconds, start Hz, end Hz, noise amount]
	var table := {"jump": [0.18, 250, 700, 0.1], "slide": [0.2, 300, 120, 0.6], "dash": [0.15, 900, 100, 0.3], "ding": [0.25, 1320, 1320, 0.0], "miss": [0.25, 160, 60, 0.4], "grind": [0.35, 90, 90, 0.8], "click": [0.05, 700, 500, 0.0]}
	for id in table:
		var p := AudioStreamPlayer.new()
		p.bus = "UI" if id == "click" else "SFX"
		p.stream = tone(table[id][0], table[id][1], table[id][2], table[id][3])
		add_child(p)
		players[id] = p

func tone(length: float, from: float, to: float, noise: float) -> AudioStreamWAV:
	var count := int(length * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var k := float(i) / count
		phase += TAU * lerpf(from, to, k) / RATE
		var v := lerpf(sin(phase), randf_range(-1, 1), noise) * (1.0 - k) * 0.5
		data.encode_s16(i * 2, int(v * 32000))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav

func play(id: String) -> void:
	players[id].play()

func set_volume(bus: String, value: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(value, 0.001)))
	AudioServer.set_bus_mute(i, value <= 0.0)
