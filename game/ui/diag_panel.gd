class_name DiagPanel
extends Modal

var _msg := ""

func _init() -> void:
	super("Diagnóstico", "ui_ajustes", 1100)

func fill() -> void:
	if Diag.previous_crash: text("La sesión anterior terminó de forma inesperada. Exporta el informe para revisarlo.", 21, UiKit.BAD)
	if _msg: text(_msg, 20, UiKit.CORAL)
	add(UiKit.hbox([UiKit.button("Exportar y copiar", func() -> void:
		_msg = "Copiado al portapapeles y guardado en: " + Diag.export_report()
		refresh(), "primary"), UiKit.button("Prueba rápida del sistema", func() -> void:
		_msg = SelfTest.run()
		refresh(), "good"), UiKit.button("Reiniciar medición", func() -> void:
		Diag.reset_perf()
		refresh(), "ghost")]))
	text(Diag.report(), 17)
	text("El informe no incluye nombre, cuenta, ubicación ni identificadores personales.", 16, UiKit.MUTED)
