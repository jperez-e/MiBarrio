extends Node
## Canal global de señales: los sistemas no se conocen entre sí, solo emiten y escuchan aquí.

signal toast(text: String, kind: String)
signal minute_passed
signal hour_passed(hour: int)
signal day_passed(day: int)
signal stats_changed
signal money_changed(delta: int, reason: String)
signal inventory_changed
signal quests_changed
signal quest_completed(id: String)
signal relation_changed(npc: String, delta: int)
signal weather_changed
signal power_changed(on: bool)
signal counter_changed(counter: String)
signal event_queued
signal message_received
signal time_jumped
signal home_changed
signal vehicle_changed
signal business_changed
signal settings_changed

func say(text: String, kind := "info") -> void:
	toast.emit(text, kind)
