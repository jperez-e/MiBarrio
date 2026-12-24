class_name CookPanel
extends Modal

const RECIPES := {
	"mangu": {"need": {"platano": 2, "salami": 1}, "n": 1, "skill": 0, "min": 30},
	"bandera": {"need": {"arroz": 1, "habichuelas": 1, "pollo": 1}, "n": 2, "skill": 4, "min": 60},
	"empanada": {"need": {"pan_agua": 1, "pollo": 1}, "n": 3, "skill": 8, "min": 45},
	"sancocho": {"need": {"platano": 2, "pollo": 2, "salami": 1}, "n": 3, "skill": 18, "min": 120}}
var free := false
var _msg := ""

func _init(f := false) -> void:
	free = f
	super("Cocina", "bandera")

func fill() -> void:
	if _msg: text(_msg, 21, UiKit.CORAL)
	if free:
		var eaten: bool = Sim.flags.get("comida_mami", 0) == Sim.clock.day
		var b := UiKit.button("Hoy ya comiste lo de mami" if eaten else "Comer lo que dejó mami (gratis, una vez al día)", func() -> void:
			Sim.flags["comida_mami"] = Sim.clock.day
			Sim.advance(20, "idle")
			Rules.apply({"stat": {"comida": 48, "bienestar": 4}})
			Sim.count("comidas")
			Audio.play("comer")
			_msg = "Arroz, habichuela y cariño. Alimentación +48."
			refresh(), "good", "bandera")
		b.disabled = eaten
		add(b)
	for id: String in RECIPES:
		var r: Dictionary = RECIPES[id]
		var need := PackedStringArray()
		for i: String in r.need: need.append("%s %d/%d" % [Content.item_name(i), Sim.inventory.count(i), r.need[i]])
		var ok: bool = Rules.check({"item": r.need}) and Sim.vitals.skill("cocina") >= r.skill
		var l := ", ".join(need) + "  ·  %d min" % r.min
		if r.skill > 0: l += "  ·  Cocina %d" % r.skill
		var b := UiKit.small(UiKit.button("Cocinar", func() -> void:
			for i: String in r.need: Sim.inventory.remove(i, r.need[i])
			var extra := 1 if randf() < Sim.vitals.skill("cocina") / 120.0 else 0
			Sim.inventory.add(id, r.n + extra)
			Sim.advance(r.min, "idle")
			Sim.vitals.add_skill("cocina", 1.6)
			Sim.count("cocinar")
			_msg = "Preparaste %s ×%d%s" % [Content.item_name(id), r.n + extra, ". ¡Te rindió más!" if extra else "."]
			refresh(), "primary"), 130)
		b.disabled = not ok
		add(UiKit.card(UiKit.hbox([UiKit.icon(id, 60), UiKit.vbox([UiKit.label("%s ×%d" % [Content.item_name(id), r.n], 22), UiKit.label(l, 17, UiKit.MUTED)], 0), b])))
	text("Los ingredientes se venden en el colmado y en el supermercado.", 17, UiKit.MUTED)
