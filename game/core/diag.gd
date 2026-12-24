extends Node
## Diagnóstico local: detecta cierres inesperados, mide rendimiento y arma un informe sin datos personales.

const MARK := "user://session.mark"
const LOG := "user://diag.log"
const REPORT := "user://informe_diagnostico.txt"
var previous_crash := false
var previous_state := ""
var scene_label := "inicio"
var samples := PackedFloat32Array()
var worst_ms := 0.0
var slow_frames := 0
var frames := 0
var _grace := 60

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists(MARK):
		previous_state = FileAccess.get_file_as_string(MARK)
		previous_crash = previous_state.begins_with("running")
	if FileAccess.file_exists(LOG):
		var f := FileAccess.open(LOG, FileAccess.READ)
		if f and f.get_length() > 200000:
			f.close()
			DirAccess.rename_absolute(LOG, LOG + ".old")
	_mark("running")
	event("inicio v%s previo=%s" % [version(), previous_state if previous_state else "limpio"])

func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))

func _mark(state: String) -> void:
	var f := FileAccess.open(MARK, FileAccess.WRITE)
	if f:
		f.store_string("%s|%s|%s" % [state, scene_label, Time.get_datetime_string_from_system()])

func event(text: String) -> void:
	var f := FileAccess.open(LOG, FileAccess.READ_WRITE if FileAccess.file_exists(LOG) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line("%s %s" % [Time.get_datetime_string_from_system(), text])

func set_scene(label: String) -> void:
	scene_label = label
	_grace = 60
	_mark("running")
	event("escena " + label)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_mark("background")
			event("segundo plano")
		NOTIFICATION_APPLICATION_RESUMED:
			_mark("running")
			_grace = 60
			event("reanudado")

func clean_exit() -> void:
	_mark("closed")
	event("cierre normal")

func _process(delta: float) -> void:
	if _grace > 0: # los cuadros de carga no representan la jugabilidad
		_grace -= 1
		return
	var ms := delta * 1000.0
	frames += 1
	if samples.size() < 3600:
		samples.append(ms)
	else:
		samples[frames % 3600] = ms
	worst_ms = maxf(worst_ms, ms)
	if ms > 33.4:
		slow_frames += 1

func reset_perf() -> void:
	samples.clear()
	worst_ms = 0.0
	slow_frames = 0
	frames = 0

func perf() -> Dictionary:
	if samples.is_empty():
		return {"avg_fps": 0.0, "p99_ms": 0.0, "worst_ms": 0.0, "slow": 0, "frames": 0}
	var s := samples.duplicate()
	s.sort()
	var total := 0.0
	for v in s:
		total += v
	return {"avg_fps": 1000.0 * s.size() / total, "p99_ms": s[int(s.size() * 0.99)], "worst_ms": worst_ms,
		"slow": slow_frames, "frames": frames}

func report() -> String:
	var p := perf()
	var l := PackedStringArray()
	l.append("MI BARRIO - INFORME DE DIAGNÓSTICO")
	l.append("Versión: %s (%s)" % [version(), "depuración" if OS.is_debug_build() else "release"])
	l.append("Godot: %s" % Engine.get_version_info().string)
	l.append("Sistema: %s %s" % [OS.get_name(), OS.get_version()])
	l.append("Modelo: %s | CPU: %s (%d hilos)" % [OS.get_model_name(), OS.get_processor_name(), OS.get_processor_count()])
	l.append("Arquitectura: %s" % Engine.get_architecture_name())
	l.append("GPU: %s | %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version()])
	var win := DisplayServer.window_get_size()
	l.append("Pantalla: %dx%d @ %.0f Hz | área segura %s" % [win.x, win.y, DisplayServer.screen_get_refresh_rate(), DisplayServer.get_display_safe_area()])
	l.append("Límite FPS: %d | Calidad: %d" % [Engine.max_fps, int(Settings.get_v("quality"))])
	l.append("")
	l.append("RENDIMIENTO (medido en esta sesión)")
	l.append("FPS promedio: %.1f | p99: %.1f ms | peor: %.1f ms" % [p.avg_fps, p.p99_ms, p.worst_ms])
	l.append("Cuadros medidos: %d | lentos (>33 ms): %d" % [p.frames, p.slow])
	l.append("Memoria estática: %.1f MB | texturas: %.1f MB" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	l.append("Nodos: %d | llamadas de dibujo: %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	l.append("")
	l.append("Cierre inesperado en la sesión anterior: %s" % ("SÍ (%s)" % previous_state if previous_crash else "no"))
	l.append("")
	l.append("ÚLTIMOS EVENTOS")
	l.append(_tail(LOG, 40))
	for f in _logs():
		var errs := _errors(f)
		if errs:
			l.append("")
			l.append("ERRORES EN " + f.get_file())
			l.append(errs)
	return "\n".join(l)

func _logs() -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at("user://logs"):
		out.append("user://logs/" + f)
	return out

func _tail(path: String, n: int) -> String:
	if not FileAccess.file_exists(path):
		return "(vacío)"
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	return "\n".join(lines.slice(maxi(0, lines.size() - n)))

func _errors(path: String) -> String:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.contains("ERROR") or line.contains("CRASH") or line.contains("handle_crash"):
			out.append(line.left(300))
			if out.size() >= 25:
				break
	return "\n".join(out)

## Devuelve la ruta donde quedó el informe. Intenta Descargas y siempre conserva la copia interna.
func export_report() -> String:
	var text := report()
	var f := FileAccess.open(REPORT, FileAccess.WRITE)
	if f:
		f.store_string(text)
		f.close()
	DisplayServer.clipboard_set(text)
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	if dir:
		var path := dir.path_join("MiBarrio_diagnostico_%d.txt" % int(Time.get_unix_time_from_system()))
		var g := FileAccess.open(path, FileAccess.WRITE)
		if g:
			g.store_string(text)
			return path
	return ProjectSettings.globalize_path(REPORT)
