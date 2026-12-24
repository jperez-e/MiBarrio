class_name DaySky
extends CanvasModulate
## Color ambiental según la hora, el clima y los apagones.

const KEYS := [[0.0, "3d4a86"], [5.0, "46528c"], [6.2, "d99a8c"], [7.5, "ffe3c0"], [10.0, "ffffff"], [15.5, "fffaf0"], [17.5, "ffd9a0"], [18.6, "f2926a"], [19.6, "7a64a0"], [21.0, "454f8e"], [24.0, "3d4a86"]]

static func tint(minute: float) -> Color:
	var h := minute / 60.0
	for i in KEYS.size() - 1:
		if h >= KEYS[i][0] and h <= KEYS[i + 1][0]:
			return Color(KEYS[i][1]).lerp(Color(KEYS[i + 1][1]), (h - KEYS[i][0]) / (KEYS[i + 1][0] - KEYS[i][0]))
	return Color.WHITE

static func night(minute: float) -> float:
	var h := minute / 60.0
	if h < 5.5 or h > 19.8: return 1.0
	if h < 7.0: return 1.0 - (h - 5.5) / 1.5
	if h > 18.0: return (h - 18.0) / 1.8
	return 0.0

func refresh(map: MapView) -> void:
	var c := tint(Sim.clock.minute)
	var k := night(Sim.clock.minute)
	var power := Sim.clock.power_on()
	if map.exterior:
		if Sim.clock.is_raining(): c = c * Color(0.72, 0.78, 0.88)
		elif Sim.clock.weather == "nublado": c = c * Color(0.9, 0.92, 0.95)
	else:
		# dentro hay luz eléctrica salvo en apagón
		c = c.lerp(Color(1, 0.96, 0.88), 0.82) if power else c.lerp(Color(0.35, 0.33, 0.5), 0.55)
	color = c
	map.set_night(k if power else 0.0)
	var rain := Sim.clock.is_raining()
	var overcast := rain or Sim.clock.weather == "nublado"
	map.set_weather((1.0 - k) * (0.35 if overcast else 1.0), 0.0 if overcast else 1.0 - k, 1.0 if rain else 0.0)
