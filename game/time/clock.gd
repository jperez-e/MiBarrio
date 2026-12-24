class_name ClockSystem
extends SimModule
## Reloj, calendario ficticio (12 meses de 28 días, 4 semanas exactas), clima y apagones.

const WEEKDAYS := ["Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado", "Domingo"]
const MONTHS := ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"]
const START_OFFSET := 28 ## la historia arranca un lunes 1 de febrero

var day := 1
var minute := 450.0
var weather := "sol"
var rain_from := 0
var rain_to := 0
var blackout_until := -1.0 ## minuto absoluto
var _raining := false

func fields() -> Array[String]:
	return ["day", "minute", "weather", "rain_from", "rain_to", "blackout_until"]

func hour() -> int:
	return int(minute) / 60

func absolute() -> float:
	return day * 1440.0 + minute

func weekday(d := -1) -> int:
	return ((day if d < 0 else d) - 1) % 7

func weekday_name(d := -1) -> String:
	return WEEKDAYS[weekday(d)]

func date_text(d := -1) -> String:
	var n := (day if d < 0 else d) - 1 + START_OFFSET
	return "%s %d de %s" % [WEEKDAYS[n % 7], n % 28 + 1, MONTHS[(n / 28) % 12].to_lower()]

func short_date() -> String:
	var n := day - 1 + START_OFFSET
	return "%s %d %s" % [WEEKDAYS[n % 7].left(3), n % 28 + 1, MONTHS[(n / 28) % 12].left(3)]

func time_text(m := -1.0) -> String:
	var t := int(minute if m < 0 else m) % 1440
	var h := t / 60
	return "%d:%02d %s" % [(h + 11) % 12 + 1, t % 60, "a. m." if h < 12 else "p. m."]

func is_night() -> bool:
	return minute < 360 or minute >= 1110

func is_raining() -> bool:
	return weather == "lluvia" and hour() >= rain_from and hour() < rain_to

func power_on() -> bool:
	return absolute() >= blackout_until

func start_blackout(hours: int) -> void:
	blackout_until = absolute() + hours * 60
	Bus.power_changed.emit(false)

func roll_weather() -> void:
	var r := randf()
	weather = "sol" if r < 0.58 else ("nublado" if r < 0.78 else "lluvia")
	if day == 1:
		weather = "sol"
	rain_from = randi_range(9, 17)
	rain_to = rain_from + randi_range(2, 5)
	Bus.weather_changed.emit()

func tick() -> Dictionary:
	var had_power := power_on()
	var r := {"hour": false, "day": false}
	minute += 1.0
	if minute >= 1440.0:
		minute -= 1440.0
		day += 1
		r.day = true
		roll_weather()
	if int(minute) % 60 == 0:
		r.hour = true
		if is_raining() != _raining:
			_raining = is_raining()
			Bus.weather_changed.emit()
	if not had_power and power_on():
		Bus.power_changed.emit(true)
	return r

func minutes_until(target_hour: int) -> int:
	var t := target_hour * 60 - int(minute)
	return t if t > 0 else t + 1440
