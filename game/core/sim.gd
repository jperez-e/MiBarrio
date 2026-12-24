extends Node
## Raíz de la simulación. Compone los módulos y expone banderas, contadores y avance del tiempo.

const SAVE_VERSION := 2
var active := false
var running := false ## el reloj avanza en tiempo real solo durante la exploración
var clock: ClockSystem
var vitals: Vitals
var economy: EconomySystem
var inventory: InventorySystem
var relations: RelationSystem
var jobs: JobSystem
var education: EducationSystem
var business: BusinessSystem
var quests: QuestSystem
var events: EventSystem
var housing: HousingSystem
var transport: TransportSystem
var flags := {}
var counters := {}
var location := {"map": "casa_familia", "x": 3.5, "y": 4.5}
var play_seconds := 0.0
var collapsed := false
var _acc := 0.0

func _init() -> void:
	reset()

func _modules() -> Dictionary:
	return {"clock": clock, "vitals": vitals, "economy": economy, "inventory": inventory, "relations": relations,
		"jobs": jobs, "education": education, "business": business, "quests": quests, "events": events,
		"housing": housing, "transport": transport}

func reset() -> void:
	clock = ClockSystem.new()
	vitals = Vitals.new()
	economy = EconomySystem.new()
	inventory = InventorySystem.new()
	relations = RelationSystem.new()
	jobs = JobSystem.new()
	education = EducationSystem.new()
	business = BusinessSystem.new()
	quests = QuestSystem.new()
	events = EventSystem.new()
	housing = HousingSystem.new()
	transport = TransportSystem.new()
	flags = {}
	counters = {}
	location = {"map": "casa_familia", "x": 3.5, "y": 4.5}
	play_seconds = 0.0
	collapsed = false

func new_game(cfg: Dictionary) -> void:
	reset()
	active = true
	vitals.setup(cfg)
	var bg: Dictionary = Content.backgrounds[vitals.background]
	economy.cash = 5000
	inventory.add("pan_agua", 1)
	Rules.apply(bg.get("effects", {}), "Trasfondo")
	economy.ledger.clear()
	housing.setup()
	clock.roll_weather()
	quests.refresh()
	relations.message("milagros", "Mi amor, te dejé comida en la estufa. Hoy empieza lo tuyo. ¡Dios te bendiga!")

func has_flag(f: String) -> bool:
	return flags.has(f)

func set_flag(f: String) -> void:
	flags[f] = clock.day
	quests.refresh()

func count(c: String, n := 1) -> void:
	counters[c] = counter(c) + n
	Bus.counter_changed.emit(c)
	quests.refresh()

func counter(c: String) -> int:
	return int(counters.get(c, 0))

## Cuenta solo la primera vez que ocurre algo (visitar un lugar, conocer a alguien).
func count_unique(group: String, key: String) -> void:
	var f := "u_%s_%s" % [group, key]
	if not flags.has(f):
		flags[f] = clock.day
		count(group)

func _process(delta: float) -> void:
	if not active or not running:
		return
	play_seconds += delta
	_acc += delta * float(Settings.get_v("time_scale"))
	while _acc >= 1.0:
		_acc -= 1.0
		_minute("idle")
		if vitals.get_stat("energia") <= 0.0:
			collapsed = true
			running = false

## Avanza el tiempo de golpe por una actividad.
func advance(minutes: int, mode := "idle") -> void:
	for i in minutes:
		_minute(mode)
	Bus.stats_changed.emit()
	Bus.time_jumped.emit()

func _minute(mode: String) -> void:
	vitals.tick(mode)
	var r := clock.tick()
	Bus.minute_passed.emit()
	if r.hour:
		var h := clock.hour()
		business.on_hour(h)
		jobs.on_hour(h)
		if h == 7:
			events.morning()
		Bus.hour_passed.emit(h)
	if r.day:
		education.on_day()
		economy.on_day()
		housing.on_day()
		transport.on_day()
		relations.on_day()
		jobs.on_day()
		quests.refresh()
		Bus.day_passed.emit(clock.day)

## El personaje se desmaya: consecuencia recuperable, nunca fin de partida.
func recover_from_collapse() -> void:
	collapsed = false
	var fee := mini(400, economy.cash / 4)
	if fee > 0:
		economy.charge(fee, "Atención en la clínica del barrio")
	vitals.add_stat("salud", -8)
	vitals.add_stat("estres", -10)
	advance(480, "sleep")
	vitals.set_stat("energia", maxf(vitals.get_stat("energia"), 55))
	vitals.set_stat("comida", maxf(vitals.get_stat("comida"), 35))
	count("colapsos")

func to_dict() -> Dictionary:
	var d := {"version": SAVE_VERSION, "flags": flags, "counters": counters, "location": location, "play_seconds": play_seconds}
	var m := _modules()
	for k in m:
		d[k] = m[k].to_dict()
	return d

func from_dict(d: Dictionary) -> void:
	reset()
	flags = d.get("flags", {})
	counters = d.get("counters", {})
	location = d.get("location", location)
	play_seconds = d.get("play_seconds", 0.0)
	var m := _modules()
	for k in m:
		m[k].from_dict(d.get(k, {}))
	active = true
	housing.setup()
	quests.refresh()
