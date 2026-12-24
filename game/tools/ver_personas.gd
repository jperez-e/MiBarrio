extends SceneTree
## Lámina de control de personajes. Uso: godot --headless --path game -s res://tools/ver_personas.gd
func _init() -> void:
	var out := Image.create_empty(224 * 6, 224 * 2 + 288, false, Image.FORMAT_RGBA8)
	out.fill(Color("8a9486"))
	var i := 0
	for st: String in ["corto", "afro", "rizos", "largo", "trenzas", "mono", "degradado", "corto_l", "gorra", "calvo", "corto", "rizos"]:
		var l := {"skin": i % 6, "hair": st, "hair_color": [0, 0, 1, 2, 0, 1, 0, 3, 0, 0, 4, 5][i], "shirt": i % 10, "pants": i % 6, "dress": i in [3, 5], "beard": i in [6, 8, 10], "glasses": i in [2, 10]}
		var p := PortraitPainter.paint(l, ["", "feliz", "triste"][i % 3])
		out.blend_rect(p, Rect2i(0, 0, 224, 224), Vector2i(i % 6 * 224, i / 6 * 224))
		var f := CharPainter.paint(l)
		for k in 1: out.blend_rect(f, Rect2i([0, 2, 4, 9][i % 4] * 96, (i / 4 % 2) * 144, 96, 144), Vector2i(i * 104, 224 * 2 + 40))
		i += 1
	out.save_png("res://shots/personas.png")
	quit()
