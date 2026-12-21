extends "res://src/loading_overlay.gd"
## Root-facing adapter for the between-night loading interlude.
##
## The game owns the clock and calls
##     open(act, total) -> advance(elapsed, total) ... -> close()
## every transition.  This adapter resolves the three-night route from the
## current run and turns real elapsed time into a staged, monotonic playbill.
## The original loading_overlay API remains available for callers that already
## use begin_loading() / set_loading() / end_loading() directly.

const DATA = preload("res://src/data.gd")

var game = null
var act_i := 0
var total_time := 4.35
var _last_progress := 0.0
var _last_phase := "选夜"
var _open := false


func open(act: int, total: float) -> void:
	_open = true
	act_i = clampi(act, 0, DATA.RUN_ACTS - 1)
	total_time = maxf(0.5, total)
	_last_progress = 0.0
	_last_phase = "选夜"
	_g = game
	begin_loading(_make_payload(0.0, "选夜"))
	_z_keep_low()


func advance(elapsed: float, total: float) -> void:
	if not _open:
		return
	total_time = maxf(0.5, total)
	var t: float = clampf(elapsed / total_time, 0.0, 1.0)
	var staged := _stage_at(t)
	var p: float = maxf(_last_progress, clampf(float(staged[0]), 0.0, 1.0))
	var phase: String = str(staged[1])
	_last_progress = p
	_last_phase = phase
	# A partial payload is intentional: set_loading merges it over the night that
	# begin_loading() installed, so fonts/accents/route are not rebuilt each frame.
	set_loading({"progress": p, "phase": phase})


func close() -> void:
	_open = false
	end_loading()


func is_open() -> bool:
	return _open


func _z_keep_low() -> void:
	# The root assigns its own z-index immediately after new(); do not stomp on it.
	pass


func _stage_at(t: float) -> Array:
	if t < 0.10:
		return [0.08 * (t / 0.10), "选夜"]
	if t < 0.32:
		return [lerpf(0.08, 0.31, (t - 0.10) / 0.22), "校准灯位"]
	if t < 0.55:
		return [lerpf(0.31, 0.59, (t - 0.32) / 0.23), "铺台"]
	if t < 0.76:
		return [lerpf(0.59, 0.84, (t - 0.55) / 0.21), "点名"]
	return [lerpf(0.84, 1.0, clampf((t - 0.76) / 0.20, 0.0, 1.0)), "开幕"]


func _make_payload(progress: float, phase: String) -> Dictionary:
	var floors: Array = DATA.FLOORS
	var route: Array = []
	for i in range(DATA.RUN_ACTS):
		var ri := _run_night_index(i)
		if ri >= 0 and ri < floors.size():
			var rf: Dictionary = floors[ri]
			route.append({
				"chapter": DATA.night_label(i),
				"title": str(rf.get("title", "")),
				"accent": rf.get("accent", Color("#e6c184")),
			})
	var ni := _run_night_index(act_i)
	if ni < 0 or ni >= floors.size():
		ni = 0
	var night: Dictionary = (floors[ni] as Dictionary).duplicate()
	# The running order owns the night label; the theme never does.
	night["chapter"] = DATA.night_label(act_i)
	# Optional display name only; other night fields are passed straight through.
	if ni >= 0 and ni < DATA.BOSSES.size():
		var bd = DATA.BOSSES[ni]
		if bd is Dictionary and bd.get("big", null) is Dictionary:
			night["boss"] = str(bd["big"].get("name", ""))
	return {
		"night": night,
		"act_i": act_i,
		"act_count": DATA.RUN_ACTS,
		"route": route,
		"progress": progress,
		"phase": phase,
	}


func _run_night_index(act: int) -> int:
	# Preferred path: the live game resolves the shuffled three-night route.
	if game != null and is_instance_valid(game) and game.has_method("_night_index_at"):
		var got = game.call("_night_index_at", act)
		return int(got)
	if game != null and is_instance_valid(game):
		var rn = game.get("run_nights")
		if rn is Array and rn.size() >= DATA.RUN_ACTS:
			return int(rn[clampi(act, 0, DATA.RUN_ACTS - 1)])
	return clampi(act, 0, DATA.FLOORS.size() - 1)
