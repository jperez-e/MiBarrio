extends SceneTree
## Hoja de contacto para revisar arte: godot --headless -s res://tools/contact.gd -- salida.png escala img1 img2 ...
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var k := int(a[1])
	var ims: Array[Image] = []
	for p in a.slice(2):
		if p.begins_with("char:"):
			ims.append(CharPainter.paint(JSON.parse_string(p.substr(5))))
		elif p.begins_with("face:"):
			ims.append(PortraitPainter.paint(JSON.parse_string(p.substr(5))))
		else: ims.append(Image.load_from_file(p))
	var W := 1500 / k
	var x := 0
	var y := 0
	var row := 0
	var out := Image.create_empty(W, 1600, false, Image.FORMAT_RGBA8)
	out.fill(Color("8fae7a"))
	for i in ims:
		if x + i.get_width() > W:
			x = 0
			y += row
			row = 0
		out.blend_rect(i, Rect2i(Vector2i.ZERO, i.get_size()), Vector2i(x, y))
		x += i.get_width()
		row = maxi(row, i.get_height())
	out.crop(W, mini(1600, y + row))
	out.resize(W * k, out.get_height() * k, Image.INTERPOLATE_NEAREST)
	out.save_png(a[0])
	quit()
