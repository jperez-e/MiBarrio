class_name InventorySystem
extends SimModule

const MAX_STACK := 20
var items := {}

func fields() -> Array[String]:
	return ["items"]

func count(id: String) -> int:
	return int(items.get(id, 0))

func add(id: String, n := 1) -> int:
	if not Content.items.has(id):
		push_error("Objeto desconocido: " + id)
		return 0
	var room := MAX_STACK - count(id)
	var added := mini(n, room)
	if added > 0:
		items[id] = count(id) + added
		Bus.inventory_changed.emit()
		Sim.quests.refresh()
	return added

func remove(id: String, n := 1) -> bool:
	if count(id) < n:
		return false
	items[id] = count(id) - n
	if items[id] <= 0:
		items.erase(id)
	Bus.inventory_changed.emit()
	return true

func can_use(id: String) -> bool:
	return Content.items.get(id, {}).has("use")

func use(id: String) -> bool:
	if not can_use(id) or not remove(id):
		return false
	var it: Dictionary = Content.items[id]
	Rules.apply(it.use, it.name)
	if it.get("cat") == "comida":
		Sim.count("comidas")
	return true

func buy(id: String, price: int, on_credit := false) -> String:
	if count(id) >= MAX_STACK:
		return "No te cabe otro"
	if on_credit:
		if Sim.economy.debt + price > EconomySystem.FIAO_LIMIT:
			return "Don Fello no te fía más hasta que abones"
		Sim.economy.change_debt(price)
		Sim.count("fiado")
	elif not Sim.economy.spend(price, "Compra: " + Content.item_name(id)):
		return "No te alcanza el dinero"
	add(id)
	Sim.count("compras")
	if Content.items[id].get("cat") == "comida":
		Sim.count("compra_comida")
	return ""

func sell_price(id: String) -> int:
	return int(Content.items[id].price * 0.5)

func sell(id: String) -> bool:
	var price := sell_price(id)
	if price <= 0 or not remove(id):
		return false
	Sim.economy.earn(price, "Venta: " + Content.item_name(id))
	Sim.count("ventas")
	return true
