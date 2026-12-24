class_name InfoPanel
extends Modal
## Mensaje con opciones. Cada opción: {t, cb, kind, disabled}

var message := ""
var options: Array = []

func _init(t: String, msg: String, opts: Array = [], ic := "", w := 760.0) -> void:
	super(t, ic, w)
	message = msg
	options = opts
	closable = opts.is_empty()

func fill() -> void:
	if message: text(message, 24)
	if options.is_empty():
		add(UiKit.button("Entendido", close, "primary"))
	for o: Dictionary in options:
		var cb := func() -> void:
			close()
			if o.has("cb"): o.cb.call()
		var b := UiKit.button(o.t, cb, o.get("kind", ""))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = o.get("disabled", false)
		add(b)

func _place() -> void:
	super()
	var h := minf(panel.size.y, 170.0 + message.length() / 52.0 * 34.0 + message.count("\n") * 34.0 + maxi(1, options.size()) * 68.0)
	panel.position.y += (panel.size.y - h) / 2.0
	panel.size.y = h

func back() -> void:
	if options.is_empty(): close()
