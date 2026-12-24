class_name GiftPanel
extends Modal

signal chosen(item: String)

func _init() -> void:
	super("Elige un regalo", "flores", 760)

func fill() -> void:
	var any := false
	for id: String in Sim.inventory.items:
		if Content.items[id].cat in ["regalo", "comida", "ingrediente"]:
			any = true
			add(UiKit.button("%s ×%d" % [Content.item_name(id), Sim.inventory.count(id)], func() -> void:
				chosen.emit(id)
				close(), "", id))
	if not any: text("No llevas nada para regalar. El supermercado del Centro tiene flores, libros y pulseras.")
