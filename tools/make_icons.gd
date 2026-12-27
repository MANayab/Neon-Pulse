extends SceneTree
const NP := '<g fill="none" stroke-width="38" stroke-linecap="round" stroke-linejoin="round"><path d="M121 326V186l80 140V186" stroke="#00F0FF"/><path d="M265 326V186h38a40 40 0 0 1 0 80h-38" stroke="#FF2BD6"/></g>'
const BG := '<rect width="432" height="432" fill="#1B1040"/><circle cx="216" cy="216" r="150" fill="#2a1466"/>'
func save(body: String, file: String, scale: float) -> void:
	var img := Image.new()
	img.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="432" height="432">' + body + '</svg>', scale)
	img.save_png("res://icons/" + file)
func _initialize():
	save(NP, "foreground.png", 1.0)
	save(BG, "background.png", 1.0)
	save(BG + NP, "main.png", 192.0 / 432.0)
	quit()
