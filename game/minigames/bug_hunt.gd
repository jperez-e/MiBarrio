extends Minigame
## Caza de errores: encuentra la línea equivocada de un programa ficticio y elige la corrección.

## [nivel, objetivo, líneas, índice del error, [corrección correcta, otras...]]
const BANK := [
	[0, "Dar los buenos días antes del mediodía", ["hora = leer_reloj()", "si hora > 12:", "    mostrar(\"Buenos días\")", "si no:", "    mostrar(\"Buenas tardes\")"], 1, ["si hora < 12:", "si hora == 12:", "si hora > 24:"]],
	[0, "Sumar los precios de la funda", ["total = 0", "para precio en funda:", "    total = precio", "mostrar(total)"], 2, ["    total = total + precio", "    total = 0", "    precio = total"]],
	[0, "Permitir la entrada a mayores de edad", ["edad = preguntar(\"¿Edad?\")", "si edad >= 81:", "    abrir_puerta()", "si no:", "    mostrar(\"Vuelve luego\")"], 1, ["si edad >= 18:", "si edad <= 18:", "si edad == 81:"]],
	[0, "Contar del 1 al 5", ["n = 1", "mientras n <= 5:", "    mostrar(n)", "    n = n - 1"], 3, ["    n = n + 1", "    n = 5", "    n = 1"]],
	[0, "Aplicar 10% de descuento", ["precio = 500", "descuento = precio * 0.10", "final = precio + descuento", "mostrar(final)"], 2, ["final = precio - descuento", "final = descuento", "final = precio * descuento"]],
	[1, "Encontrar el precio más bajo", ["menor = precios[0]", "para p en precios:", "    si p > menor:", "        menor = p", "devolver menor"], 2, ["    si p < menor:", "    si p == menor:", "    si menor == 0:"]],
	[1, "Calcular el promedio de notas", ["suma = 0", "para n en notas:", "    suma = suma + n", "promedio = suma / 2", "devolver promedio"], 3, ["promedio = suma / cantidad(notas)", "promedio = suma * 2", "promedio = notas / suma"]],
	[1, "Avisar cuando queden menos de 5 unidades", ["para producto en inventario:", "    si producto.nombre < 5:", "        avisar(producto)", "fin"], 1, ["    si producto.cantidad < 5:", "    si inventario < 5:", "    si producto.cantidad > 5:"]],
	[1, "Repetir hasta que la clave sea correcta", ["clave = leer()", "mientras clave != secreta:", "    mostrar(\"Intenta otra vez\")", "    secreta = leer()", "entrar()"], 3, ["    clave = leer()", "    entrar()", "    clave = secreta"]],
	[1, "Enviar un mensaje a cada vecino", ["vecinos = cargar(\"vecinos\")", "para v en vecinos:", "    enviar(vecinos[0], mensaje)", "mostrar(\"Listo\")"], 2, ["    enviar(v, mensaje)", "    enviar(mensaje, mensaje)", "    enviar(vecinos, v)"]],
	[2, "Guardar solo si hay cambios y hay espacio", ["cambios = hay_cambios()", "espacio = hay_espacio()", "si cambios o espacio:", "    guardar()", "si no:", "    avisar()"], 2, ["si cambios y espacio:", "si no cambios:", "si espacio:"]],
	[2, "Recorrer una lista sin salirse", ["n = cantidad(lista)", "i = 0", "mientras i <= n:", "    procesar(lista[i])", "    i = i + 1"], 2, ["mientras i < n:", "mientras i > n:", "mientras i <= n + 1:"]],
	[2, "Transferir dinero entre cuentas", ["si origen.saldo >= monto:", "    origen.saldo = origen.saldo - monto", "    destino.saldo = destino.saldo - monto", "    registrar(origen, destino, monto)", "si no:", "    rechazar()"], 2, ["    destino.saldo = destino.saldo + monto", "    destino.saldo = monto", "    origen.saldo = destino.saldo"]],
	[2, "Quitar elementos repetidos", ["unicos = []", "para x en lista:", "    si x en unicos:", "        agregar(unicos, x)", "devolver unicos"], 2, ["    si x no en unicos:", "    si x en lista:", "    si unicos == []:"]],
	[2, "Cerrar el archivo pase lo que pase", ["archivo = abrir(\"datos\")", "intentar:", "    procesar(archivo)", "si falla:", "    cerrar(archivo)", "mostrar(\"Fin\")"], 3, ["al final, siempre:", "si procesa:", "repetir:"]],
	[3, "Factorial de n", ["función factorial(n):", "    si n <= 1:", "        devolver 0", "    devolver n * factorial(n - 1)"], 2, ["        devolver 1", "        devolver n * n", "        factorial(n)"]],
	[3, "Buscar en una lista ordenada", ["izq = 0, der = n - 1", "mientras izq <= der:", "    medio = (izq + der) / 2", "    si lista[medio] < x:", "        izq = medio", "    si no: der = medio - 1"], 4, ["        izq = medio + 1", "        der = medio + 1", "        izq = 0"]]]
var rounds := 4
var cur := 0
var points := 0.0
var q: Array = []
var phase := "find"
var misses := 0
var _pick: Array = []
var _box: VBoxContainer

func background() -> Color: return Color("1a2333")

func help() -> String: return "Lee qué debería hacer el programa, toca la línea que tiene el error y luego elige cómo corregirla. Pensar vale más que correr, pero hay tiempo límite."

func begin() -> void:
	set_time(110.0 - level * 8.0 + Sim.vitals.skill("programacion") * 0.3)
	_pick = BANK.filter(func(b: Array) -> bool: return b[0] <= level and b[0] >= level - 1)
	_pick.shuffle()
	rounds = mini(4, _pick.size())
	_box = UiKit.vbox([], 10)
	_box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	area.add_child(_box)
	_next()

func _next() -> void:
	if cur >= rounds:
		finish(points / rounds)
		return
	q = _pick[cur]
	cur += 1
	misses = 0
	phase = "find"
	set_info("Programa %d/%d" % [cur, rounds])
	_show()

func _show(note := "") -> void:
	UiKit.clear(_box)
	_box.add_child(UiKit.label("Objetivo: " + q[1], 25, Color("8ff0c8")))
	if note: _box.add_child(UiKit.label(note, 20, Color("ffb0a0")))
	if phase == "find":
		for i in q[2].size(): _box.add_child(_code("%d   %s" % [i + 1, q[2][i]], _line.bind(i)))
	else:
		_box.add_child(UiKit.label("Línea %d:  %s" % [q[3] + 1, q[2][q[3]].strip_edges()], 23, Color("ffb0a0")))
		_box.add_child(UiKit.label("¿Cómo la corriges?", 21, UiKit.CREAM))
		var o: Array = q[4].duplicate()
		o.shuffle()
		for t: String in o: _box.add_child(_code(t.strip_edges(), _fix.bind(t)))

func _code(t: String, cb: Callable) -> Button:
	var b := UiKit.button(t, cb)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", _mono())
	for st in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(st, UiKit.box(Color("26334a") if st != "pressed" else Color("3a4d70"), 8, 0, UiKit.INK, 12))
	return b

static var _font: Font
static func _mono() -> Font:
	if _font == null:
		var v := FontVariation.new()
		v.base_font = ThemeDB.fallback_font
		v.spacing_glyph = 1
		v.spacing_space = 6
		_font = v
	return _font

func _line(i: int) -> void:
	if i == q[3]:
		good()
		phase = "fix"
		_show()
	else:
		wrong()
		misses += 1
		_show("Esa línea está bien. Sigue buscando.")

func _fix(t: String) -> void:
	if t == q[4][0]:
		good()
		points += maxf(0.2, 1.0 - misses * 0.3)
		score = points / rounds
		_next()
	else:
		wrong()
		misses += 1
		_show("Con eso seguiría fallando.")
