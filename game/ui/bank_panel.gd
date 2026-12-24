class_name BankPanel
extends Modal

var _msg := ""

func _init() -> void:
	super("Banco Caribe Nuevo", "ui_banco")

func fill() -> void:
	var e: EconomySystem = Sim.economy
	text("Efectivo: %s     Ahorros: %s" % [e.fmt(e.cash), e.fmt(e.savings)], 26, UiKit.TEAL)
	if _msg: text(_msg, 20, UiKit.CORAL)
	var dep := UiKit.hbox([UiKit.label("Depositar", 20)])
	var ret := UiKit.hbox([UiKit.label("Retirar", 20)])
	for a: int in [500, 2000, 10000, -1]:
		var t := "Todo" if a < 0 else e.fmt(a)
		var b := UiKit.small(UiKit.button(t, func() -> void:
			_done(e.deposit(e.cash if a < 0 else a)), "good"), 130)
		b.disabled = e.cash < maxi(1, a)
		dep.add_child(b)
		var c := UiKit.small(UiKit.button(t, func() -> void:
			_done(e.withdraw(e.savings if a < 0 else a)), "ghost"), 130)
		c.disabled = e.savings < maxi(1, a)
		ret.add_child(c)
	add(UiKit.card(UiKit.vbox([dep, ret], 8)))
	if e.debt > 0:
		var row := UiKit.hbox([UiKit.label("Deuda y fiao: " + e.fmt(e.debt), 21, UiKit.BAD)])
		for a: int in [500, e.debt]:
			var b := UiKit.small(UiKit.button("Pagar " + e.fmt(mini(a, e.debt)), func() -> void: _done(e.pay_debt(a)), "primary"), 150)
			b.disabled = e.cash < mini(a, e.debt)
			row.add_child(b)
		add(UiKit.card(row))
	if e.loan > 0:
		var b := UiKit.small(UiKit.button("Abonar " + e.fmt(mini(e.loan_weekly, e.loan)), func() -> void: _done(e.pay_loan(e.loan_weekly)), "primary"), 170)
		b.disabled = e.cash < mini(e.loan_weekly, e.loan)
		add(UiKit.card(UiKit.hbox([UiKit.label("Préstamo pendiente: %s (cuota semanal %s)" % [e.fmt(e.loan), e.fmt(e.loan_weekly)], 20), b])))
	else:
		var row := UiKit.hbox([UiKit.label("Préstamo ficticio, hasta %s. Cargo único de 10%%, 8 cuotas semanales." % e.fmt(e.loan_limit()), 19)])
		for k: float in [0.5, 1.0]:
			var a := int(e.loan_limit() * k / 500.0) * 500
			row.add_child(UiKit.small(UiKit.button(e.fmt(a), func() -> void: _done(e.take_loan(a)), "gold"), 140))
		add(UiKit.card(row))
	var f := e.flow(7)
	add(UiKit.section("Movimientos · últimos 7 días: +%s / -%s" % [e.fmt(f["in"]), e.fmt(f["out"])]))
	for t: Dictionary in e.ledger.slice(0, 25):
		var amount := UiKit.label(("+" if t.a > 0 else "") + e.fmt(int(t.a)), 19, UiKit.GOOD if t.a > 0 else UiKit.BAD, false)
		add(UiKit.hbox([UiKit.label("Día %d · %s" % [t.d, t.r], 19), amount]))

func _done(ok: bool) -> void:
	_msg = "Operación realizada." if ok else "No se pudo completar."
	refresh()
