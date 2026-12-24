extends Node
## Persistencia local: escritura atómica, suma de verificación, copia previa y migraciones.

const SLOTS := 3
var slot := 1
var dir := "user://saves"
var last_error := ""

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(dir)

func path(s: int) -> String:
	return "%s/partida_%d.json" % [dir, s]

func save_game(s := -1) -> bool:
	if not Sim.active:
		return false
	if s < 0:
		s = slot
	DirAccess.make_dir_recursive_absolute(dir)
	var body := JSON.stringify(Sim.to_dict())
	var doc := {"format": "mibarrio", "checksum": body.sha256_text(), "body": body, "meta": {
		"name": Sim.vitals.name, "day": Sim.clock.day, "date": Sim.clock.date_text(), "cash": Sim.economy.cash,
		"look": Sim.vitals.look, "saved_at": Time.get_datetime_string_from_system(false, true), "version": Diag.version()}}
	var p := path(s)
	var tmp := p + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_error = "No se pudo escribir (%d)" % FileAccess.get_open_error()
		Diag.event("ERROR guardado: " + last_error)
		return false
	f.store_string(JSON.stringify(doc))
	f.close()
	if _read(tmp).is_empty():
		last_error = "La verificación del guardado falló"
		return false
	if not _read(p).is_empty(): # solo una partida sana puede reemplazar la copia de respaldo
		DirAccess.rename_absolute(p, p + ".bak")
	return DirAccess.rename_absolute(tmp, p) == OK

func _read(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) != OK or not json.data is Dictionary:
		return {}
	var doc: Dictionary = json.data
	if not doc.get("body") is String or doc.body.sha256_text() != doc.get("checksum", ""):
		return {}
	return doc

func info(s: int) -> Dictionary:
	var doc := _read(path(s))
	if doc.is_empty():
		doc = _read(path(s) + ".bak")
		if not doc.is_empty():
			doc.meta["recovered"] = true
	return doc.get("meta", {})

func exists(s: int) -> bool:
	return FileAccess.file_exists(path(s)) or FileAccess.file_exists(path(s) + ".bak")

func latest() -> int:
	var best := -1
	var when := ""
	for s in range(1, SLOTS + 1):
		var m := info(s)
		if not m.is_empty() and str(m.saved_at) > when:
			when = m.saved_at
			best = s
	return best

## Devuelve "ok", "recovered" o "error".
func load_game(s: int) -> String:
	var doc := _read(path(s))
	var result := "ok"
	if doc.is_empty():
		doc = _read(path(s) + ".bak")
		result = "recovered"
	if doc.is_empty():
		last_error = "La partida y su respaldo no se pueden leer"
		return "error"
	var body: Variant = JSON.parse_string(doc.body)
	if not body is Dictionary:
		return "error"
	Sim.from_dict(migrate(body))
	slot = s
	if result == "recovered":
		Diag.event("partida %d recuperada del respaldo" % s)
	return result

func erase(s: int) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path(s) + suffix):
			DirAccess.remove_absolute(path(s) + suffix)

## Cada paso lleva los datos de una versión a la siguiente.
func migrate(d: Dictionary) -> Dictionary:
	var v := int(d.get("version", 1))
	if v < 2: # v1 guardaba el dinero en la raíz y llamaba "hambre" a la saciedad
		if d.has("money"):
			var eco: Dictionary = d.get("economy", {})
			eco["cash"] = int(d.money)
			d["economy"] = eco
			d.erase("money")
		var stats: Dictionary = d.get("vitals", {}).get("stats", {})
		if stats.has("hambre"):
			stats["comida"] = stats.hambre
			stats.erase("hambre")
	d["version"] = Sim.SAVE_VERSION
	return d
