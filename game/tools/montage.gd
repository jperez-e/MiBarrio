extends SceneTree
## Mosaico de capturas: -s res://tools/montage.gd -- salida.png columnas ancho a.png b.png ...
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 4:
		quit(1)
		return
	var cols := int(a[1])
	var w := int(a[2])
	var f := a.slice(3)
	var h := 0
	var out: Image
	for i in f.size():
		var im := Image.load_from_file(f[i])
		if h == 0:
			h = w * im.get_height() / im.get_width()
			out = Image.create_empty(cols * w, ceili(f.size() / float(cols)) * h, false, Image.FORMAT_RGB8)
		im.convert(Image.FORMAT_RGB8)
		im.resize(w, h, Image.INTERPOLATE_LANCZOS)
		out.blit_rect(im, Rect2i(0, 0, w, h), Vector2i(i % cols * w, i / cols * h))
	out.save_png(a[0])
	quit()
