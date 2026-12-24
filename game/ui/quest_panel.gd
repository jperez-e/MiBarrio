class_name QuestPanel
extends Modal

func _init() -> void:
	super("Objetivos", "ui_mision")

func fill() -> void:
	var names := {"principal": "Historia", "personal": "Tu sueño", "secundaria": "Encargos y desafíos"}
	for t: String in names:
		var ids: Array = Sim.quests.active.keys().filter(func(i: String) -> bool: return Content.quests[i].type == t)
		if ids.is_empty(): continue
		add(UiKit.section(names[t]))
		for id: String in ids:
			var q: Dictionary = Content.quests[id]
			var v := UiKit.vbox([UiKit.label(q.name, 23), UiKit.label(q.text, 18, UiKit.MUTED)], 3)
			for g: Dictionary in q.goals:
				var p: Array = Sim.quests.progress(id, g)
				var ok: bool = p[0] >= p[1]
				v.add_child(UiKit.label("%s %s%s" % ["✔" if ok else "•", g.text, "  (%d/%d)" % p if p[1] > 1 else ""], 19, UiKit.GOOD if ok else UiKit.INK))
			var r := Rules.describe(q.get("reward", {}))
			if r: v.add_child(UiKit.label("Recompensa: " + r, 16, UiKit.TEAL))
			var b := UiKit.small(UiKit.button("Siguiendo" if Sim.quests.tracked == id else "Seguir", func() -> void:
				Sim.quests.tracked = id
				Bus.quests_changed.emit()
				refresh(), "gold" if Sim.quests.tracked == id else ""), 130)
			add(UiKit.card(UiKit.hbox([v, b])))
	if not Sim.quests.done.is_empty():
		add(UiKit.section("Cumplidas: %d" % Sim.quests.done.size()))
		for id: String in Sim.quests.done: text("✔ %s (día %d)" % [Content.quests[id].name, Sim.quests.done[id]], 18, UiKit.MUTED)
