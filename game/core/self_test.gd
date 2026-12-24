class_name SelfTest
extends RefCounted
## Comprobaciones que el usuario puede ejecutar en su propio teléfono, sin tocar sus partidas.

static func run() -> String:
	var out := PackedStringArray()
	var fails := 0
	var checks := {
		"Contenido cargado": func() -> bool: return Content.FILES.all(func(f: String) -> bool: return not (Content.get(f) as Dictionary).is_empty()),
		"Escritura en almacenamiento": func() -> bool:
			var f := FileAccess.open("user://prueba.tmp", FileAccess.WRITE)
			if f == null: return false
			f.store_string("ok")
			f.close()
			var ok := FileAccess.get_file_as_string("user://prueba.tmp") == "ok"
			DirAccess.remove_absolute("user://prueba.tmp")
			return ok,
		"Arte disponible": func() -> bool: return ArtDB.icon("ui_moneda") != null and not ArtDB.prop("palma").is_empty(),
		"Retratos": func() -> bool: return PortraitPainter.texture(Content.npcs.kiara.look).get_width() == PortraitPainter.S,
		"Pantalla horizontal": func() -> bool:
			var s := DisplayServer.window_get_size()
			return s.x >= s.y}
	for n: String in checks:
		var ok: bool = checks[n].call()
		if not ok: fails += 1
		out.append("%s: %s" % [n, "correcto" if ok else "FALLÓ"])
	Diag.event("prueba en dispositivo: %d fallos" % fails)
	return "\n".join(out)
