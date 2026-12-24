class_name EconomySystem
extends SimModule
## Dinero, ahorros, deudas, préstamo y libro de transacciones. Economía completamente ficticia.

const FIAO_LIMIT := 1200
const LEDGER_MAX := 150
var cash := 0
var savings := 0
var debt := 0 ## "fiao" y cuentas vencidas
var loan := 0
var loan_weekly := 0
var ledger: Array = []

func fields() -> Array[String]:
	return ["cash", "savings", "debt", "loan", "loan_weekly", "ledger"]

func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + "RD$" + s + out

func _log(delta: int, reason: String) -> void:
	ledger.push_front({"d": Sim.clock.day, "a": delta, "r": reason})
	if ledger.size() > LEDGER_MAX:
		ledger.resize(LEDGER_MAX)
	Bus.money_changed.emit(delta, reason)

func earn(amount: int, reason: String) -> void:
	if amount <= 0:
		return
	cash += amount
	_log(amount, reason)
	Sim.count("ganado", amount)

func can_pay(amount: int) -> bool:
	return cash >= amount

## Gasto voluntario: falla si no alcanza.
func spend(amount: int, reason: String) -> bool:
	if amount < 0 or cash < amount:
		return false
	cash -= amount
	if amount > 0:
		_log(-amount, reason)
	return true

## Gasto obligatorio: usa efectivo, luego ahorros y el resto pasa a deuda.
func charge(amount: int, reason: String) -> void:
	var from_cash := mini(cash, amount)
	cash -= from_cash
	var rest := amount - from_cash
	var from_sav := mini(savings, rest)
	savings -= from_sav
	rest -= from_sav
	_log(-(amount - rest), reason)
	if rest > 0:
		change_debt(rest)
		Bus.say("No te alcanzó: %s quedan pendientes (%s)" % [fmt(rest), reason], "bad")

func change_debt(v: int) -> void:
	debt = maxi(0, debt + v)
	Bus.money_changed.emit(0, "")

func pay_debt(amount: int) -> bool:
	amount = mini(amount, debt)
	if amount <= 0 or not spend(amount, "Pago de deuda"):
		return false
	debt -= amount
	Sim.count("deuda_pagada", amount)
	if debt == 0:
		Sim.vitals.add_stat("reputacion", 2)
		Bus.say("Saldaste todo lo que debías. Qué alivio.", "good")
	return true

func deposit(amount: int) -> bool:
	if amount <= 0 or cash < amount:
		return false
	cash -= amount
	savings += amount
	_log(-amount, "Depósito a ahorros")
	Sim.quests.refresh()
	return true

func withdraw(amount: int) -> bool:
	if amount <= 0 or savings < amount:
		return false
	savings -= amount
	cash += amount
	_log(amount, "Retiro de ahorros")
	return true

func loan_limit() -> int:
	if loan > 0:
		return 0
	var base := 3000 + int(Sim.vitals.get_stat("reputacion")) * 250 + Sim.jobs.weekly_estimate() * 2
	return (base / 1000) * 1000

## 10% de cargo único, en 8 cuotas semanales.
func take_loan(amount: int) -> bool:
	if amount <= 0 or amount > loan_limit():
		return false
	loan = int(amount * 1.1)
	loan_weekly = ceili(loan / 8.0)
	cash += amount
	_log(amount, "Préstamo aprobado")
	return true

func pay_loan(amount: int) -> bool:
	amount = mini(amount, loan)
	if amount <= 0 or not spend(amount, "Abono a préstamo"):
		return false
	loan -= amount
	return true

func net_worth() -> int:
	return cash + savings - debt - loan + Sim.housing.assets() + Sim.business.assets() + Sim.transport.assets()

func on_day() -> void:
	if Sim.clock.weekday() == 0: # cierre de semana
		var interest := int(savings * 0.004)
		if interest > 0:
			savings += interest
			_log(interest, "Interés de ahorros")
		if loan > 0:
			var due := mini(loan_weekly, loan)
			loan -= due
			charge(due, "Cuota del préstamo")

func flow(days: int) -> Dictionary:
	var r := {"in": 0, "out": 0}
	for t in ledger:
		if int(t.d) > Sim.clock.day - days:
			if t.a > 0: r["in"] += int(t.a)
			else: r["out"] -= int(t.a)
	return r
