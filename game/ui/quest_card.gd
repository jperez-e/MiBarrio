class_name QuestCard
extends Modal
## Aviso al cumplir una misión o recibir una importante: qué lograste y qué sigue.

signal chosen(id: String)
var done: Array
var fresh: Array

func _init(d: Array, f: Array) -> void:
	done = d
	fresh = f
	super("¡Misión cumplida!" if not d.is_empty() else "Nueva misión", "ui_mision", 860)

func fill() -> void:
	for id: String in done:
		var q: Dictionary = Content.quests[id]
		var v := UiKit.vbox([UiKit.label("✔ " + q.name, 25, UiKit.GOOD)], 2)
		var r := Rules.describe(q.get("reward", {}))
		if r: v.add_child(UiKit.label("Ganaste: " + r, 19, UiKit.TEAL))
		add(v)
	if not done.is_empty() and not fresh.is_empty(): add(UiKit.section("Ahora puedes"))
	for id: String in fresh:
		var q: Dictionary = Content.quests[id]
		var v := UiKit.vbox([UiKit.label(q.name, 24), UiKit.label(q.text, 18, UiKit.MUTED)], 4)
		var i := 0
		for g: Dictionary in q.goals:
			i += 1
			v.add_child(UiKit.label("%d. %s" % [i, g.text], 20))
		var s := Guide.step(id)
		if s: v.add_child(UiKit.label("Cómo empezar: " + s.how, 18, UiKit.TEAL))
		var b := UiKit.small(UiKit.button("Seguir esta", func() -> void:
			chosen.emit(id)
			close(), "primary"), 150)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		add(UiKit.card(UiKit.hbox([v, b]), UiKit.SAND, 12))
	if fresh.is_empty(): add(UiKit.button("Seguir con mi vida", close, "primary"))
	_fit.call_deferred()

func _fit() -> void:
	await get_tree().process_frame
	if not is_inside_tree(): return
	var full := panel.size.y
	panel.size.y = minf(full, body.get_combined_minimum_size().y + 150)
	panel.position.y += (full - panel.size.y) / 2.0
