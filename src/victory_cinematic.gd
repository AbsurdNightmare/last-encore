extends Node2D
## LAST ENCORE — the final curtain-call sequence.
##
## Root-facing API (wired in game.gd):
##     var c = preload("res://src/victory_cinematic.gd").new()
##     c.game = self ; add_child(c)
##     c.play_victory()   # reads game.player / run_stats / run_nights
##     c.is_running() ; c.skip_victory()
## Every path ends in _finish_once(): hidden, active=false, done flag set on the
## game, redraw requested, and `finished` emitted exactly once per playback.
## The original payload API (start_victory(payload)) is supported as well.

signal finished

const DATA = preload("res://src/data.gd")
const I18N = preload("res://src/i18n.gd")
const W := 1280.0
const H := 720.0

const INK := Color("#070915")
const CREAM := Color("#f4e8ce")
const GOLD := Color("#f1bd70")
const BLUE_GRAY := Color("#aebfd5")
const SOFT := Color("#8799b1")
const VELVET_DARK := Color("#35101f")
const VELVET_MID := Color("#6d1b34")
const VELVET_HI := Color("#9b3150")

const T_CURTAIN_START := 0.82
const T_CURTAIN_OPEN := 2.15
const T_ACTOR_IN := 1.55
const T_FINALE := 4.55
const T_TITLE := 5.05
const T_FADE_OUT := 9.02

const STAGE_C := Vector2(640.0, 386.0)
const STAGE_R := 154.0
const FINAL_C := Vector2(238.0, 410.0)
const FINAL_R := 136.0

var game = null
var active: bool = false
var elapsed: float = 0.0
var duration: float = 9.6
## Optional courtesy hint for callers; skip_victory() itself always skips at once.
var input_grace: float = 0.0

var _g = null
var _actor: Dictionary = {}
var _route: Array = []
var _stats: Dictionary = {}
var _nights_cleared := 3
var _is_final := true
var _time_text := "--:--"
var _kills := 0
var _seed := 4801
var _actor_col := Color("#8fc7c2")
var _accent := GOLD
var _portrait: Texture2D = null
var _unit_pts := PackedVector2Array()
var _unit_uvs := PackedVector2Array()
var _confetti: Array = []
var _motes: Array = []
var _grain: Array = []
var _f_sans: Font
var _f_display: Font
var _f_mono: Font


func _init(owner_game = null) -> void:
	game = owner_game
	_g = owner_game
	z_index = 1300
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_make_circle_mesh()
	_resolve_fonts()


func _make_circle_mesh() -> void:
	_unit_pts = PackedVector2Array()
	_unit_uvs = PackedVector2Array()
	var n := 56
	for i in range(n):
		var a := TAU * float(i) / float(n)
		var d := Vector2(cos(a), sin(a))
		_unit_pts.append(d)
		_unit_uvs.append(Vector2(0.5 + d.x * 0.497, 0.5 + d.y * 0.497))


func _resolve_fonts() -> void:
	var san: Font = null
	var dis: Font = null
	var mon: Font = null
	if _g != null and is_instance_valid(_g):
		var v = _g.get("f_sans")
		if v is Font:
			san = v
		v = _g.get("f_display")
		if v is Font:
			dis = v
		v = _g.get("f_mono")
		if v is Font:
			mon = v
	if san == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimSun"])
		san = sf
	if dis == null:
		var df := SystemFont.new()
		df.font_names = PackedStringArray(["KaiTi", "STKaiti", "SimSun", "Microsoft YaHei UI"])
		dis = df
	if mon == null:
		var mf := SystemFont.new()
		mf.font_names = PackedStringArray(["Cascadia Mono", "Consolas", "Microsoft YaHei UI"])
		mon = mf
	_f_sans = san
	_f_display = dis
	_f_mono = mon


# ----------------------------------------------------------------------------
#  Root-facing, no-argument entry point
# ----------------------------------------------------------------------------
func play_victory() -> void:
	_g = game
	_actor = {}
	_stats = {}
	var run_nights_var = null
	var ci := 0
	if _g != null and is_instance_valid(_g):
		var pl = _g.get("player")
		if pl is Dictionary:
			ci = int(pl.get("char", 0))
		var st = _g.get("run_stats")
		if st is Dictionary:
			_stats = st
		run_nights_var = _g.get("run_nights")
	var chars: Array = DATA.CHARS
	if ci >= 0 and ci < chars.size() and chars[ci] is Dictionary:
		_actor = chars[ci]
	var route: Array = []
	for i in range(DATA.RUN_ACTS):
		var ni := -1
		if run_nights_var is Array and i < run_nights_var.size():
			ni = int(run_nights_var[i])
		elif _g != null and is_instance_valid(_g) and _g.has_method("_night_index_at"):
			ni = int(_g.call("_night_index_at", i))
		if ni >= 0 and ni < DATA.FLOORS.size():
			var f = DATA.FLOORS[ni]
			route.append({
				"chapter": DATA.night_label(i),
				"title": str(f.get("title", "")),
				"accent": f.get("accent", GOLD),
			})
	var payload := {
		"actor": _actor,
		"route": route,
		"stats": _stats.duplicate(true),
		"nights_cleared": 3,
		"is_final": true,
		"seed": 4801,
	}
	start_victory(payload)


# ----------------------------------------------------------------------------
#  Original payload API — also the single implementation used by play_victory()
# ----------------------------------------------------------------------------
func start_victory(payload: Dictionary) -> void:
	_g = game
	_resolve_fonts()
	var actor = payload.get("actor", {})
	_actor = actor if actor is Dictionary else {}
	_actor = _actor.duplicate()
	_actor_col = _color_of(_actor.get("color", null), Color("#8fc7c2"))
	_accent = _color_of(_actor.get("accent", null), GOLD)
	var raw_route = payload.get("route", [])
	_route = _normalise_route(raw_route)
	var st = payload.get("stats", {})
	_stats = st if st is Dictionary else {}
	_nights_cleared = int(payload.get("nights_cleared", 3))
	_is_final = bool(payload.get("is_final", true))
	_seed = int(payload.get("seed", 4801))
	_kills = int(_stats.get("kills", 0))
	_time_text = str(payload.get("duration_text", "")).strip_edges()
	if _time_text.is_empty():
		_time_text = _format_time(_stats.get("time", null))
	_portrait = null
	_load_portrait()
	_build_arrays()
	elapsed = 0.0
	active = true
	visible = true
	set_process(true)
	queue_redraw()


func is_running() -> bool:
	return active


func skip_victory() -> void:
	_finish_once()


func _finish_once() -> void:
	if not active:
		return
	active = false
	visible = false
	set_process(false)
	elapsed = minf(elapsed, duration)
	if _g != null and is_instance_valid(_g):
		if _g.get("victory_cinematic_done") != null:
			_g.set("victory_cinematic_done", true)
		if _g.has_method("queue_redraw"):
			_g.call("queue_redraw")
	queue_redraw()
	finished.emit()


func _process(delta: float) -> void:
	if not active:
		return
	elapsed += delta
	if elapsed >= duration:
		elapsed = duration
		_finish_once()
		return
	queue_redraw()


func _normalise_route(raw) -> Array:
	var out: Array = []
	if raw is Array:
		for i in range(mini((raw as Array).size(), 3)):
			var it = raw[i]
			var chapter_label := DATA.night_label(i)
			if it is Dictionary:
				var ti := str(it.get("title", chapter_label))
				out.append({
					"chapter": chapter_label,
					"title": ti if not ti.is_empty() else chapter_label,
					"accent": _color_of(it.get("accent", null), _accent),
				})
			elif it is String or it is StringName:
				var s := str(it)
				out.append({"chapter": chapter_label, "title": s if not s.is_empty() else "未命名之幕", "accent": _accent})
	if out.is_empty():
		for i in range(mini(3, DATA.FLOORS.size())):
			var f = DATA.FLOORS[i]
			out.append({
				"chapter": DATA.night_label(i),
				"title": str(f.get("title", "未命名之幕")),
				"accent": _color_of(f.get("accent", null), _accent),
			})
	return out


func _color_of(value, fallback: Color) -> Color:
	if value is Color:
		return value
	if value is String or value is StringName:
		var s := str(value).strip_edges()
		if not s.is_empty():
			return Color.from_string(s, fallback)
	return fallback


func _format_time(value) -> String:
	if value == null:
		return "--:--"
	if value is String:
		var s: String = value.strip_edges()
		return s if not s.is_empty() else "--:--"
	if value is int or value is float:
		var total := int(round(float(value)))
		if total < 0:
			return "--:--"
		var tm := int(floor(total / 60.0))
		var secs := total % 60
		if tm >= 60:
			return "%d:%02d:%02d" % [int(floor(tm / 60.0)), tm % 60, secs]
		return "%02d:%02d" % [tm, secs]
	return "--:--"


# ----------------------------------------------------------------------------
#  Assets: portrait falls back cleanly when an import is missing
# ----------------------------------------------------------------------------
func _load_portrait() -> void:
	_portrait = null
	var candidates: Array = []
	var p = _actor.get("portrait", "")
	if p is Texture2D:
		_portrait = p
		return
	if p is String and not p.strip_edges().is_empty():
		candidates.append(p.strip_edges())
	var nm = str(_actor.get("name", "")).strip_edges()
	if not nm.is_empty() and p is String == false:
		candidates.append("assets/%s.png" % nm)
	elif not nm.is_empty():
		var c0 := str(p)
		if not c0.to_lower().ends_with(".png"):
			candidates.append("assets/%s.png" % nm)
	for cand in candidates:
		var tex := _read_texture_file(str(cand))
		if tex != null:
			_portrait = tex
			return


func _read_texture_file(path_text: String) -> Texture2D:
	var rp := path_text
	if not rp.begins_with("res://") and not rp.begins_with("user://"):
		rp = "res://" + rp.trim_prefix("/")
	# Raw file first: this works even when the editor has not imported the PNG.
	var gp := ProjectSettings.globalize_path(rp)
	if FileAccess.file_exists(gp):
		var img := Image.load_from_file(gp)
		if img != null and not img.is_empty():
			var t := ImageTexture.create_from_image(img)
			if t != null:
				return t
	if ResourceLoader.exists(rp):
		var res = load(rp)
		if res is Texture2D:
			return res
	return null


# ----------------------------------------------------------------------------
#  Deterministic particle / grain setup
# ----------------------------------------------------------------------------
func _build_arrays() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	_confetti.clear()
	_motes.clear()
	_grain.clear()
	var cols: Array = [
		GOLD, CREAM, _accent.lightened(0.18), _actor_col.lightened(0.20),
		Color("#f3a3a9"), Color("#8edbd2"),
	]
	# 146 flakes: most are a gentle rain, the first 38 burst at the downbeat.
	for i in range(146):
		var burst := i < 38
		var start: float = rng.randf_range(3.92, 4.42) if burst else rng.randf_range(1.95, 8.25)
		var x: float = (640.0 + rng.randf_range(-370.0, 370.0)) if burst else rng.randf_range(-40.0, W + 40.0)
		var rshape := rng.randf()
		var shape := 0
		var w := 10.0
		var h := 6.0
		if rshape < 0.34:
			shape = 0
			w = rng.randf_range(6.0, 14.0)
			h = rng.randf_range(4.0, 9.0)
		elif rshape < 0.60:
			shape = 1
			w = rng.randf_range(7.0, 15.0)
			h = rng.randf_range(6.0, 11.0)
		elif rshape < 0.86:
			shape = 2
			w = rng.randf_range(2.5, 4.5)
			h = rng.randf_range(18.0, 42.0)
		else:
			shape = 3
			w = rng.randf_range(3.0, 6.0)
			h = w
		_confetti.append({
			"start": start,
			"x": x,
			"y": rng.randf_range(-70.0, -12.0),
			"vx": rng.randf_range(-92.0, 92.0) if burst else rng.randf_range(-30.0, 30.0),
			"fall": rng.randf_range(88.0, 148.0) if burst else rng.randf_range(64.0, 128.0),
			"g": rng.randf_range(4.0, 20.0),
			"sway": rng.randf_range(18.0, 62.0),
			"swayf": rng.randf_range(0.8, 2.1),
			"phase": rng.randf_range(0.0, TAU),
			"rot0": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-2.8, 2.8) if shape != 2 else rng.randf_range(-1.7, 1.7),
			"twist": rng.randf_range(3.0, 7.5),
			"w": w,
			"h": h,
			"shape": shape,
			"color": cols[rng.randi_range(0, cols.size() - 1)],
			"alpha": rng.randf_range(0.64, 0.94),
		})
	for i in range(38):
		_motes.append({
			"x": rng.randf_range(0.0, W),
			"y": rng.randf_range(0.0, H),
			"speed": rng.randf_range(5.0, 20.0),
			"phase": rng.randf_range(0.0, TAU),
			"sway": rng.randf_range(12.0, 42.0),
			"size": rng.randf_range(0.8, 2.2),
			"color": GOLD.lerp(_actor_col.lerp(CREAM, 0.35), rng.randf_range(0.15, 0.75)),
		})
	for i in range(72):
		_grain.append({
			"x": rng.randf_range(0.0, W),
			"y": rng.randf_range(0.0, H),
			"size": rng.randf_range(1.0, 2.0),
			"phase": rng.randf_range(0.0, TAU),
		})


# ----------------------------------------------------------------------------
#  Small helpers
# ----------------------------------------------------------------------------
func _smooth(u: float) -> float:
	var x: float = clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


func _ease_out(u: float) -> float:
	var x: float = clampf(u, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


func _with_a(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * a)


func _spaced(s: String) -> String:
	var out := ""
	for i in range(s.length()):
		out += s.substr(i, 1)
		if i < s.length() - 1:
			out += " "
	return out


func _diamond(center: Vector2, size: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -size), center + Vector2(size, 0.0),
		center + Vector2(0.0, size), center + Vector2(-size, 0.0),
	]), color)


func _spark(center: Vector2, size: float, color: Color) -> void:
	draw_line(center + Vector2(-size, 0.0), center + Vector2(size, 0.0), color, 1.5, true)
	draw_line(center + Vector2(0.0, -size), center + Vector2(0.0, size), color, 1.5, true)
	draw_circle(center, maxf(1.0, size * 0.16), color)


# ----------------------------------------------------------------------------
#  Frame
# ----------------------------------------------------------------------------
func _draw() -> void:
	# Opaque from the first frame, so no part of the old victory panel leaks in.
	draw_rect(Rect2(0.0, 0.0, W, H), INK, true)
	if not active:
		return
	var t := elapsed
	var stage_w := 1.0 - _smooth(clampf((t - T_FINALE) / 0.6, 0.0, 1.0))
	_draw_backdrop(t, stage_w)
	if t < T_CURTAIN_OPEN:
		var cp := _smooth(clampf((t - T_CURTAIN_START) / (T_CURTAIN_OPEN - T_CURTAIN_START), 0.0, 1.0))
		_draw_curtains(t, cp)
	var pel_a := 1.0 - _smooth(clampf((t - T_FINALE) / 0.58, 0.0, 1.0))
	if pel_a > 0.01:
		_draw_valance(pel_a)
	# Opening beat: a dark stage card over the still-closed drapes, so the
	# clock emblem never collides with the centre seam or tassels. It lifts
	# just before the curtains start parting, revealing the velvet behind it.
	var pre_a := 1.0 - _smooth(clampf((t - 0.62) / 0.22, 0.0, 1.0))
	if pre_a > 0.001:
		draw_rect(Rect2(0.0, 0.0, W, H), _with_a(INK, pre_a), true)
		_draw_overture_light(t, pre_a)
	_draw_overture(t)
	_draw_lamps(t)
	_draw_actor(t)
	_draw_stage_caption(t)
	_draw_confetti(t)
	_draw_finale(t)
	# Final breath: settle into ink before handing control back to the result page.
	if t > T_FADE_OUT:
		var fade_len := maxf(0.08, duration - 0.05 - T_FADE_OUT)
		var f := _smooth(clampf((t - T_FADE_OUT) / fade_len, 0.0, 1.0))
		if f > 0.0:
			draw_rect(Rect2(0.0, 0.0, W, H), _with_a(INK, f), true)


# ----------------------------------------------------------------------------
#  Backdrop: night gradient, warm stage, rays, clock halo, floating floor
# ----------------------------------------------------------------------------
func _draw_backdrop(t: float, sw: float) -> void:
	var tint: Color = _actor_col.lerp(GOLD, 0.42)
	var veil := Color("#0d1428")
	for i in range(9):
		var va: float = (0.12 - i * 0.012) * (0.55 + 0.45 * sw)
		draw_rect(Rect2(0.0, i * 80.0, W, 80.0), _with_a(veil, va), true)
	for i in range(12):
		var f := 1.0 - float(i) / 12.0
		var rad := 610.0 * f
		var ga := 0.016 * (1.0 - f * 0.35) * (0.62 + 0.38 * sw)
		draw_circle(Vector2(640.0, 364.0), rad, _with_a(tint, ga))
	_draw_beams(t, sw)
	if sw > 0.01:
		_draw_halo(t, sw)
	_draw_floor(t, sw)
	for m in _motes:
		var mx: float = float(m["x"]) + sin(t * float(m["speed"]) * 0.12 + float(m["phase"])) * float(m["sway"])
		mx = fposmod(mx + 30.0, W + 60.0) - 30.0
		var my: float = fposmod(float(m["y"]) - t * float(m["speed"]), H + 30.0) - 15.0
		var tw: float = 0.5 + 0.5 * sin(t * float(m["speed"]) * 0.23 + float(m["phase"]))
		var mc: Color = m["color"]
		draw_circle(Vector2(mx, my), float(m["size"]), _with_a(mc, 0.10 + 0.24 * tw))
	for gg in _grain:
		var galpha: float = 0.014 + 0.026 * (0.5 + 0.5 * sin(t * 0.9 + float(gg["phase"])))
		var gs: float = float(gg["size"])
		draw_rect(Rect2(float(gg["x"]), float(gg["y"]), gs, gs), Color(0.79, 0.84, 1.0, galpha), true)


func _draw_beams(t: float, sw: float) -> void:
	var tint: Color = GOLD.lerp(_accent, 0.35)
	var pu := _smooth(clampf((t - 0.20) / 1.3, 0.0, 1.0))
	if pu > 0.01:
		var aim := sin(t * 0.9) * 42.0
		var a := (0.042 * pu + 0.018) * (0.72 + 0.28 * sin(t * 2.0))
		draw_colored_polygon(PackedVector2Array([
			Vector2(598.0, 48.0), Vector2(682.0, 48.0),
			Vector2(1000.0 + aim, 654.0), Vector2(280.0 + aim, 654.0),
		]), _with_a(tint, a))
		draw_colored_polygon(PackedVector2Array([
			Vector2(626.0, 48.0), Vector2(654.0, 48.0),
			Vector2(810.0 + aim, 654.0), Vector2(470.0 + aim, 654.0),
		]), _with_a(tint, a * 0.85))
	var fe := _smooth(clampf((t - T_FINALE) / 0.5, 0.0, 1.0))
	fe *= 1.0 - 0.55 * _smooth(clampf((t - 7.4) / 2.0, 0.0, 1.0))
	if fe > 0.01:
		for i in range(2):
			var sgn := 1.0 if i == 0 else -1.0
			var origin := Vector2(640.0 - sgn * 612.0, 20.0)
			var ang := deg_to_rad(42.0 + 10.0 * sin(t * 1.05 + i * 2.0))
			var dir := Vector2(sgn * sin(ang), cos(ang))
			var side := Vector2(-dir.y, dir.x) * 84.0
			var bc: Color = _accent.lightened(0.18) if i == 0 else GOLD
			draw_colored_polygon(PackedVector2Array([
				origin, origin + dir * 1280.0 + side, origin + dir * 1280.0 - side,
			]), _with_a(bc, 0.030 * fe))
			draw_colored_polygon(PackedVector2Array([
				origin, origin + dir * 1280.0 + side * 0.32, origin + dir * 1280.0 - side * 0.32,
			]), _with_a(CREAM, 0.026 * fe))


func _draw_halo(t: float, sw: float) -> void:
	var center := Vector2(640.0, 352.0)
	var c: Color = _actor_col.lerp(GOLD, 0.34)
	draw_arc(center, 334.0, 0.0, TAU, 96, _with_a(GOLD, 0.050 * sw), 1.1, true)
	draw_arc(center, 318.0, PI, TAU, 72, _with_a(GOLD, 0.19 * sw), 2.0, true)
	draw_arc(center, 309.0, PI, TAU, 72, _with_a(_accent, 0.13 * sw), 1.2, true)
	var rot := t * 0.055
	for i in range(36):
		var ang: float = rot + TAU * float(i) / 36.0
		var dir := Vector2(cos(ang), sin(ang))
		var ln: float = 10.0 if i % 3 == 0 else 5.0
		draw_line(center + dir * 278.0, center + dir * (278.0 + ln), _with_a(c, 0.17 * sw), 1.2, true)
	var slow := t * 0.10
	draw_arc(center, 254.0, slow, slow + 0.72, 28, _with_a(GOLD, 0.22 * sw), 3.0, true)
	draw_arc(center, 254.0, slow + PI, slow + PI + 0.72, 28, _with_a(_accent, 0.18 * sw), 2.0, true)


func _draw_floor(t: float, sw: float) -> void:
	if sw <= 0.005:
		return
	var y0 := 516.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(242.0, y0), Vector2(1038.0, y0), Vector2(1328.0, 762.0), Vector2(-48.0, 762.0),
	]), Color(0.035, 0.052, 0.100, 0.92 * sw))
	draw_line(Vector2(240.0, y0), Vector2(1040.0, y0), _with_a(GOLD, 0.38 * sw), 2.3, true)
	draw_line(Vector2(246.0, y0 + 4.0), Vector2(1034.0, y0 + 4.0), _with_a(_accent, 0.18 * sw), 1.0, true)
	for i in range(1, 8):
		var u := float(i) / 8.0
		draw_line(
			Vector2(lerpf(242.0, 1038.0, u), y0),
			Vector2(lerpf(-48.0, 1328.0, u), 720.0),
			_with_a(_accent, 0.085 * sw), 1.0, true
		)
	for j in range(1, 4):
		var u2 := float(j) / 4.0
		var y := y0 + (720.0 - y0) * pow(u2, 1.35)
		var f := (y - y0) / (720.0 - y0)
		draw_line(Vector2(lerpf(242.0, -48.0, f), y), Vector2(lerpf(1038.0, 1328.0, f), y), _with_a(_accent, 0.065 * sw), 1.0, true)
	for i in range(11):
		var fx := 235.0 + i * 81.0
		draw_circle(Vector2(fx, y0 - 1.0), 15.0, _with_a(_accent, 0.035 * sw))
		draw_circle(Vector2(fx, y0 - 2.0), 2.4, _with_a(GOLD.lightened(0.2), 0.66 * sw))
	# The actor's reflection smudge, useful when no real portrait is loaded.
	var sl := _smooth(clampf((t - 1.9) / 0.8, 0.0, 1.0))
	if sl > 0.01:
		for i in range(3):
			var ry := 550.0 + i * 17.0
			var rw := (124.0 - i * 26.0) * sl
			draw_line(Vector2(640.0 - rw, ry), Vector2(640.0 + rw, ry), _with_a(_actor_col.lerp(GOLD, 0.4), (0.060 - i * 0.014) * sw), 5.0 - i, true)


# ----------------------------------------------------------------------------
#  Velvet curtains: gathered folds, gilded leading edge, tassels, scalloped top
# ----------------------------------------------------------------------------
func _curtain_edge(x_edge: float, cp: float, t: float, y: float) -> float:
	var yy: float = clampf(y / H, 0.0, 1.0)
	var bulge: float = sin(yy * PI) * (17.0 + 15.0 * cp)
	var flutter: float = sin(y * 0.025 + t * 1.15) * 4.0 * cp * yy
	return maxf(0.5, x_edge + bulge + flutter)


func _draw_curtains(t: float, cp: float) -> void:
	var x_edge: float = W * 0.5 * (1.0 - cp)
	if x_edge <= 0.8:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_curtain_panel(x_edge, cp, t)
	# Mirroring around x=W draws the right half without duplicating its code.
	draw_set_transform(Vector2(W, 0.0), 0.0, Vector2(-1.0, 1.0))
	_draw_curtain_panel(x_edge, cp, t)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_curtain_panel(x_edge: float, cp: float, t: float) -> void:
	var folds := 14
	for j in range(folds):
		var u0 := float(j) / float(folds)
		var u1 := float(j + 1) / float(folds)
		var pts := PackedVector2Array()
		for s in range(7):
			var y: float = H * float(s) / 6.0
			pts.append(Vector2(_curtain_edge(x_edge, cp, t, y) * u0, y))
		for s in range(6, -1, -1):
			var y2: float = H * float(s) / 6.0
			pts.append(Vector2(_curtain_edge(x_edge, cp, t, y2) * u1, y2))
		var fold: float = 0.5 + 0.5 * sin(u0 * TAU * 2.7 + 0.4)
		var col: Color = VELVET_DARK.lerp(VELVET_MID, fold)
		if j % 2 == 1:
			col = col.lerp(VELVET_HI, 0.10)
		draw_colored_polygon(pts, col)
	# A dark pool at the hem gives the flat folds some weight.
	var hem := PackedVector2Array()
	hem.append(Vector2(0.0, 574.0))
	for s in range(8):
		var y3: float = 574.0 + 146.0 * float(s) / 7.0
		hem.append(Vector2(_curtain_edge(x_edge, cp, t, y3), y3))
	hem.append(Vector2(0.0, H))
	draw_colored_polygon(hem, Color(0.025, 0.008, 0.022, 0.20))
	var trim := PackedVector2Array()
	var trim2 := PackedVector2Array()
	for s in range(41):
		var y4: float = H * float(s) / 40.0
		var e: float = _curtain_edge(x_edge, cp, t, y4)
		trim.append(Vector2(e, y4))
		trim2.append(Vector2(maxf(1.0, e - 7.0), y4))
	draw_polyline(trim, _with_a(GOLD, 0.80), 3.2, true)
	draw_polyline(trim2, _with_a(GOLD, 0.22), 1.4, true)
	var ty := 382.0
	var te := _curtain_edge(x_edge, cp, t, ty)
	if te > 30.0:
		var origin := Vector2(te - 9.0, ty)
		draw_line(origin + Vector2(-4.0, -16.0), origin + Vector2(0.0, 106.0), _with_a(GOLD, 0.54), 2.0, true)
		draw_circle(origin, 8.0, Color("#f4cf8f"))
		draw_circle(origin, 3.2, Color("#60351d"))
		for k in range(-3, 4):
			draw_line(origin + Vector2(k * 1.6, 6.0), origin + Vector2(k * 4.2, 38.0 + abs(k) * 1.6), _with_a(GOLD, 0.72), 2.0, true)


func _draw_valance(a: float) -> void:
	draw_rect(Rect2(0.0, 0.0, W, 25.0), _with_a(Color("#190b15"), 0.98 * a), true)
	draw_line(Vector2(0.0, 24.0), Vector2(W, 24.0), _with_a(GOLD, 0.42 * a), 2.0, true)
	var swags := 5
	var sw := W / float(swags)
	for i in range(swags):
		var x0 := i * sw
		var x1 := x0 + sw
		var pts := PackedVector2Array()
		pts.append(Vector2(x0, 25.0))
		pts.append(Vector2(x1, 25.0))
		for k in range(18, -1, -1):
			var u: float = float(k) / 18.0
			var y: float = 44.0 + 50.0 * pow(sin(u * PI), 0.80)
			pts.append(Vector2(lerpf(x0, x1, u), y))
		var cc: Color = VELVET_DARK.lerp(VELVET_MID, 0.30 + 0.32 * (0.5 + 0.5 * sin(i * 1.7 + 0.3)))
		draw_colored_polygon(pts, _with_a(cc, a))
		var out := PackedVector2Array()
		for k in range(21):
			var u2: float = float(k) / 20.0
			out.append(Vector2(lerpf(x0, x1, u2), 44.0 + 50.0 * pow(sin(u2 * PI), 0.80)))
		draw_polyline(out, _with_a(GOLD, 0.56 * a), 2.4, true)
		for k in range(1, 18, 2):
			var u3: float = float(k) / 18.0
			var bx := lerpf(x0, x1, u3)
			var by := 44.0 + 50.0 * pow(sin(u3 * PI), 0.80)
			draw_line(Vector2(bx, by), Vector2(bx, by + 5.0), _with_a(GOLD, 0.34 * a), 1.3, true)
	# Central clasp over the seams of the swags.
	_diamond(Vector2(W * 0.5, 47.0), 9.0, _with_a(GOLD, 0.88 * a))
	_diamond(Vector2(W * 0.5, 47.0), 4.0, _with_a(INK, 0.80 * a))


# ----------------------------------------------------------------------------
#  Overture: a last clock hand sweeping home before the drapes part
# ----------------------------------------------------------------------------
func _draw_overture_light(t: float, a: float) -> void:
	if a <= 0.004:
		return
	var warm: Color = _actor_col.lerp(GOLD, 0.55)
	# A single warm follow-spot from above; two nested cones give it a soft
	# falloff without relying on viewport shaders or screen-space effects.
	draw_colored_polygon(PackedVector2Array([
		Vector2(592.0, -8.0), Vector2(688.0, -8.0),
		Vector2(842.0, 548.0), Vector2(438.0, 548.0),
	]), _with_a(warm, 0.042 * a))
	draw_colored_polygon(PackedVector2Array([
		Vector2(618.0, -8.0), Vector2(662.0, -8.0),
		Vector2(744.0, 548.0), Vector2(536.0, 548.0),
	]), _with_a(warm, 0.060 * a))
	for i in range(4):
		draw_circle(Vector2(640.0, 16.0), 150.0 + float(i) * 78.0, _with_a(warm, 0.011 * a))
	# A thin stage edge and eleven footlights grounding the emblem.
	draw_line(Vector2(252.0, 548.0), Vector2(1028.0, 548.0), _with_a(GOLD, 0.30 * a), 1.3, true)
	draw_line(Vector2(320.0, 554.0), Vector2(960.0, 554.0), _with_a(warm, 0.10 * a), 1.0, true)
	for i in range(11):
		var fx := 320.0 + float(i) * 64.0
		var pulse := 0.78 + 0.22 * sin(t * 2.1 + float(i) * 0.7)
		draw_circle(Vector2(fx, 548.0), 2.3, _with_a(warm, 0.56 * a * pulse))


func _draw_overture(t: float) -> void:
	if t < 0.05 or t > 0.84:
		return
	var a := _smooth(clampf((t - 0.05) / 0.42, 0.0, 1.0)) * (1.0 - _smooth(clampf((t - 0.58) / 0.26, 0.0, 1.0)))
	if a <= 0.004:
		return
	var ce := Vector2(640.0, 346.0)
	draw_circle(ce, 134.0, _with_a(INK, 0.40 * a))
	draw_arc(ce, 138.0, -PI * 0.5, -PI * 0.5 + TAU, 72, _with_a(GOLD, 0.46 * a), 2.2, true)
	draw_arc(ce, 146.0, -PI * 0.5, -PI * 0.5 + TAU, 72, _with_a(_accent, 0.18 * a), 1.2, true)
	for i in range(36):
		var ang: float = TAU * float(i) / 36.0 + t * 0.12
		var d := Vector2(cos(ang), sin(ang))
		var ln: float = 8.0 if i % 3 == 0 else 4.0
		draw_line(ce + d * 152.0, ce + d * (152.0 + ln), _with_a(GOLD, 0.30 * a), 1.3, true)
	var u := _smooth(clampf(t / 0.80, 0.0, 1.0))
	var hand_ang := -PI * 0.5 + TAU * (1.0 - u)
	draw_line(ce, ce + Vector2(cos(hand_ang), sin(hand_ang)) * 92.0, _with_a(CREAM, 0.80 * a), 3.0, true)
	draw_circle(ce, 5.0, _with_a(GOLD, a))
	draw_string(_f_display, Vector2(0.0, ce.y + 38.0), I18N.t("终场"), HORIZONTAL_ALIGNMENT_CENTER, W, 78, _with_a(CREAM, a))
	draw_string(_f_mono, Vector2(0.0, ce.y + 61.0), _spaced("LAST ENCORE"), HORIZONTAL_ALIGNMENT_CENTER, W, 11, _with_a(GOLD, 0.82 * a))


# ----------------------------------------------------------------------------
#  Three night lamps drop in, one by one
# ----------------------------------------------------------------------------
func _draw_lamps(t: float) -> void:
	if _route.is_empty():
		return
	var fade := 1.0 - _smooth(clampf((t - T_FINALE) / 0.45, 0.0, 1.0))
	if fade <= 0.005:
		return
	var xs := [336.0, 640.0, 956.0]
	var ys := [132.0, 113.0, 132.0]
	for i in range(mini(_route.size(), 3)):
		var u := clampf((t - (T_CURTAIN_OPEN - 0.12 + i * 0.34)) / 0.72, 0.0, 1.0)
		if u <= 0.0:
			continue
		var x: float = xs[i]
		var ybase: float = ys[i]
		var y: float = ybase - 54.0 * (1.0 - _ease_out(u)) + sin(u * PI * 2.0) * 6.0 * exp(-u * 3.5) - 42.0 * (1.0 - fade)
		var a := _ease_out(u) * fade
		var it: Dictionary = _route[i]
		var ac: Color = _color_of(it.get("accent", null), _accent)
		draw_line(Vector2(x, 58.0), Vector2(x, y - 14.0), _with_a(GOLD, 0.28 * a), 1.5, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 10.0, y + 9.0), Vector2(x + 10.0, y + 9.0),
			Vector2(x + 72.0, y + 132.0), Vector2(x - 72.0, y + 132.0),
		]), _with_a(ac, 0.036 * a))
		draw_circle(Vector2(x, y), 38.0, _with_a(ac, 0.035 * a))
		draw_circle(Vector2(x, y), 25.0, _with_a(ac, 0.055 * a))
		draw_circle(Vector2(x, y), 12.0, _with_a(ac.lightened(0.38), 0.95 * a))
		draw_circle(Vector2(x - 3.0, y - 3.0), 3.0, Color(1.0, 1.0, 1.0, 0.75 * a))
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 15.0, y - 8.0), Vector2(x + 15.0, y - 8.0),
			Vector2(x + 9.0, y - 20.0), Vector2(x - 9.0, y - 20.0),
		]), _with_a(GOLD, a))
		draw_line(Vector2(x - 20.0, y - 8.0), Vector2(x + 20.0, y - 8.0), _with_a(GOLD.lightened(0.25), a), 2.0, true)
		draw_string(_f_sans, Vector2(x - 115.0, y + 49.0), I18N.t(str(it.get("chapter", ""))), HORIZONTAL_ALIGNMENT_CENTER, 230.0, 14, _with_a(ac.lightened(0.25), 0.95 * a))
		draw_string(_f_display, Vector2(x - 115.0, y + 80.0), I18N.t(str(it.get("title", ""))), HORIZONTAL_ALIGNMENT_CENTER, 230.0, 24, _with_a(CREAM, a))


# ----------------------------------------------------------------------------
#  Actor medallion: rises, bows deeply, salutes, then steps aside for the billing
# ----------------------------------------------------------------------------
func _draw_actor(t: float) -> void:
	if t < T_ACTOR_IN:
		return
	var enter := _smooth(clampf((t - T_ACTOR_IN) / 0.68, 0.0, 1.0))
	if enter <= 0.001:
		return
	var bow := _smooth(clampf((t - 2.35) / 0.52, 0.0, 1.0)) * (1.0 - _smooth(clampf((t - 3.22) / 0.50, 0.0, 1.0)))
	var salute := _smooth(clampf((t - 3.35) / 0.48, 0.0, 1.0)) * (1.0 - _smooth(clampf((t - 4.30) / 0.30, 0.0, 1.0)))
	var mv := _smooth(clampf((t - T_FINALE) / 0.8, 0.0, 1.0))
	var c := STAGE_C.lerp(FINAL_C, mv) + Vector2(0.0, 24.0 * (1.0 - enter) + 17.0 * bow - 9.0 * salute)
	var r := lerpf(STAGE_R, FINAL_R, mv)
	var rot := bow * 0.115 - salute * 0.030 + sin(t * 1.25) * 0.011 * (1.0 - mv) * enter
	var scl := (0.92 + 0.08 * enter) * (1.0 - 0.015 * bow + 0.035 * salute)
	var a := enter
	var halo_col: Color = _actor_col.lerp(GOLD, 0.35)
	draw_circle(c, (r + 34.0) * scl, _with_a(halo_col, 0.032 * a))
	draw_circle(c, (r + 17.0) * scl, _with_a(halo_col, 0.055 * a))
	if salute > 0.01:
		for i in range(12):
			var ang: float = t * 0.32 + TAU * float(i) / 12.0
			var d := Vector2(cos(ang), sin(ang))
			draw_line(c + d * (r + 16.0), c + d * (r + 26.0 + 22.0 * salute), _with_a(GOLD.lightened(0.15), 0.36 * salute * a), 2.3, true)
	draw_set_transform(c + Vector2(0.0, 7.0 * mv), rot, Vector2(scl, scl))
	draw_circle(Vector2(0.0, 11.0), r + 11.0, Color(0.0, 0.0, 0.0, 0.34 * a))
	draw_circle(Vector2.ZERO, r + 2.0, Color("#080d19"))
	if _portrait != null:
		_draw_circle_texture(r, a)
	else:
		_draw_silhouette(r, a, salute)
	for k in range(3):
		draw_arc(Vector2.ZERO, r - 3.0 - 5.0 * k, 0.0, TAU, 72, Color(0.027, 0.04, 0.075, 0.10 * a), 5.0, true)
	var ringfill := _smooth(clampf(t / 4.95, 0.0, 1.0))
	draw_arc(Vector2.ZERO, r + 4.0, 0.0, TAU, 80, _with_a(GOLD, 0.26 * a), 2.0, true)
	draw_arc(Vector2.ZERO, r + 4.0, -PI * 0.5, -PI * 0.5 + TAU * ringfill, 80, _with_a(_accent.lightened(0.2), 0.92 * a), 3.2, true)
	if ringfill > 0.02 and ringfill < 0.999:
		var ang2 := -PI * 0.5 + TAU * ringfill
		draw_circle(Vector2(cos(ang2), sin(ang2)) * (r + 4.0), 4.5, _with_a(CREAM, 0.95 * a))
	var orbit := t * 0.22 + mv * 0.7
	draw_arc(Vector2.ZERO, r + 12.0, orbit, orbit + 1.1, 32, _with_a(GOLD, 0.55 * a), 1.8, true)
	draw_arc(Vector2.ZERO, r + 12.0, orbit + PI, orbit + PI + 1.1, 32, _with_a(_accent, 0.42 * a), 1.8, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_circle_texture(r: float, a: float) -> void:
	var n := _unit_pts.size()
	if n == 0 or _portrait == null:
		return
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	pts.resize(n)
	cols.resize(n)
	for i in range(n):
		pts[i] = _unit_pts[i] * r
		cols[i] = Color(1.0, 1.0, 1.0, a)
	draw_polygon(pts, cols, _unit_uvs, _portrait)


func _draw_silhouette(r: float, a: float, salute: float) -> void:
	var body_c: Color = _actor_col.darkened(0.46)
	var body := _with_a(body_c, 0.96 * a)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-r * 0.60, r * 0.90), Vector2(-r * 0.54, r * 0.13),
		Vector2(-r * 0.22, -r * 0.08), Vector2(r * 0.22, -r * 0.08),
		Vector2(r * 0.54, r * 0.13), Vector2(r * 0.60, r * 0.90),
	]), body)
	draw_rect(Rect2(-r * 0.11, -r * 0.22, r * 0.22, r * 0.28), body, true)
	var head := Vector2(0.0, -r * 0.38)
	draw_circle(head, r * 0.23, body)
	draw_arc(head, r * 0.23, -PI * 0.95, -PI * 0.12, 24, _with_a(GOLD, 0.68 * a), 3.0, true)
	draw_line(Vector2(0.0, -r * 0.06), Vector2(0.0, r * 0.68), _with_a(_actor_col.lightened(0.35), 0.45 * a), 3.0, true)
	draw_circle(Vector2(0.0, 2.0), 6.0, _with_a(_accent, 0.95 * a))
	if salute > 0.02:
		var sh := Vector2(r * 0.43, -r * 0.05)
		var hd := Vector2(r * 0.64, -r * (0.42 + 0.20 * salute))
		draw_line(sh, hd, _with_a(_actor_col.lightened(0.25), a), 9.0, true)
		draw_circle(hd, 8.0, _with_a(CREAM, 0.9 * a))
		for i in range(3):
			draw_line(hd + Vector2(8.0, -12.0 + i * 6.0), hd + Vector2(30.0, -18.0 + i * 8.0), _with_a(GOLD, 0.7 * a), 1.8, true)
	# Small stage mask highlight instead of a face keeps the fallback elegant.
	draw_arc(head, r * 0.15, 0.1, PI - 0.1, 14, _with_a(CREAM, 0.35 * a), 2.0, true)


func _draw_stage_caption(t: float) -> void:
	var a := _smooth(clampf((t - (T_CURTAIN_OPEN + 0.22)) / 0.55, 0.0, 1.0)) * (1.0 - _smooth(clampf((t - T_FINALE) / 0.4, 0.0, 1.0)))
	if a <= 0.004:
		return
	var ch := DATA.night_label(DATA.RUN_NIGHTS - 1)
	if not _route.is_empty():
		ch = str(_route[_route.size() - 1].get("chapter", "终场"))
	if ch.is_empty():
		ch = "终场"
	draw_line(Vector2(592.0, 558.0), Vector2(688.0, 558.0), _with_a(_accent, 0.55 * a), 1.8, true)
	draw_circle(Vector2(640.0, 558.0), 2.6, _with_a(_accent, a))
	draw_string(_f_display, Vector2(0.0, 600.0), I18N.t("%s · 终场" % ch), HORIZONTAL_ALIGNMENT_CENTER, W, 31, _with_a(CREAM, a))
	draw_string(_f_sans, Vector2(0.0, 633.0), I18N.t("灯还亮着，掌声没有停。"), HORIZONTAL_ALIGNMENT_CENTER, W, 21, _with_a(BLUE_GRAY, a))


# ----------------------------------------------------------------------------
#  Paper rain and ribbons — all motion is a pure function of time and seed
# ----------------------------------------------------------------------------
func _draw_confetti(t: float) -> void:
	if t < 1.9:
		return
	var calm := 1.0 - 0.52 * _smooth(clampf((t - 6.0) / 1.6, 0.0, 1.0))
	for c in _confetti:
		var age: float = t - float(c["start"])
		if age < 0.0:
			continue
		var x: float = float(c["x"]) + float(c["vx"]) * age + sin(age * float(c["swayf"]) + float(c["phase"])) * float(c["sway"])
		if x < -70.0 or x > W + 70.0:
			continue
		var y: float = float(c["y"]) + float(c["fall"]) * age + 0.5 * float(c["g"]) * age * age
		if y < -45.0 or y > H + 50.0:
			continue
		var rot: float = float(c["rot0"]) + float(c["spin"]) * age
		var aa: float = float(c["alpha"]) * calm * clampf(age / 0.22, 0.0, 1.0)
		var col: Color = c["color"]
		var cc := Color(col.r, col.g, col.b, col.a * aa)
		var shape := int(c["shape"])
		var w: float = float(c["w"])
		var h: float = float(c["h"])
		if shape == 0:
			var flip: float = 0.22 + 0.78 * absf(sin(age * float(c["twist"]) + float(c["phase"])))
			draw_set_transform(Vector2(x, y), rot, Vector2(flip, 1.0))
			draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), cc, true)
		elif shape == 1:
			draw_set_transform(Vector2(x, y), rot, Vector2(1.0, 1.0))
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.0, -h * 0.65), Vector2(w * 0.5, 0.0),
				Vector2(0.0, h * 0.65), Vector2(-w * 0.5, 0.0),
			]), cc)
		elif shape == 2:
			var pts := PackedVector2Array()
			for k in range(5):
				var u: float = float(k) / 4.0
				pts.append(Vector2(sin(u * 5.0 + age * float(c["twist"])) * w * 1.2, (u - 0.5) * h))
			draw_set_transform(Vector2(x, y), rot, Vector2(1.0, 1.0))
			draw_polyline(pts, cc, maxf(1.6, w * 0.55), true)
		else:
			draw_set_transform(Vector2(x, y), 0.0, Vector2.ONE)
			draw_circle(Vector2.ZERO, w * 0.28, cc)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ----------------------------------------------------------------------------
#  Finale: the billing, actor portrait, three-night route and quiet statistics
# ----------------------------------------------------------------------------
func _draw_finale(t: float) -> void:
	if t < T_TITLE:
		return
	var ta := _smooth(clampf((t - T_TITLE) / 0.38, 0.0, 1.0))
	var rise := 22.0 * (1.0 - ta)
	draw_string(_f_display, Vector2(0.0, 110.0 + rise + 4.0), I18N.t("终场加演"), HORIZONTAL_ALIGNMENT_CENTER, W, 86, Color(0.0, 0.0, 0.0, 0.38 * ta))
	draw_string(_f_display, Vector2(0.0, 110.0 + rise), I18N.t("终场加演"), HORIZONTAL_ALIGNMENT_CENTER, W, 86, _with_a(CREAM, ta))
	var sa := _smooth(clampf((t - (T_TITLE + 0.15)) / 0.38, 0.0, 1.0))
	if sa > 0.0:
		draw_string(_f_mono, Vector2(0.0, 147.0 + 8.0 * (1.0 - sa)), _spaced("CURTAIN CALL"), HORIZONTAL_ALIGNMENT_CENTER, W, 15, _with_a(GOLD, 0.88 * sa))
	var la := _smooth(clampf((t - (T_TITLE + 0.22)) / 0.42, 0.0, 1.0))
	if la > 0.0:
		draw_line(Vector2(640.0 - 190.0 * la, 168.0), Vector2(640.0 + 190.0 * la, 168.0), _with_a(GOLD, 0.42 * la), 1.3, true)
		_diamond(Vector2(640.0, 168.0), 5.0, _with_a(GOLD, 0.9 * la))
		_diamond(Vector2(640.0, 168.0), 2.1, _with_a(INK, 0.9 * la))
	var qa := _smooth(clampf((t - (T_TITLE + 0.30)) / 0.42, 0.0, 1.0))
	if qa > 0.0:
		draw_string(_f_display, Vector2(0.0, 214.0 + 8.0 * (1.0 - qa)), I18N.t("灯还亮着，掌声没有停。"), HORIZONTAL_ALIGNMENT_CENTER, W, 30, _with_a(CREAM, 0.94 * qa))
	var ia := _smooth(clampf((t - (T_TITLE + 0.42)) / 0.58, 0.0, 1.0))
	if ia > 0.0:
		_draw_final_info(t, ia)


func _draw_final_info(t: float, a: float) -> void:
	var nx := 58.0
	var nw := 360.0
	var name_s := str(_actor.get("name", "无名演员"))
	if name_s.strip_edges().is_empty():
		name_s = "无名演员"
	var role_s := str(_actor.get("role", "今夜的演员"))
	draw_string(_f_display, Vector2(nx, 594.0), I18N.t(name_s), HORIZONTAL_ALIGNMENT_CENTER, nw, 40, _with_a(CREAM, a))
	draw_string(_f_sans, Vector2(nx, 624.0), I18N.t(role_s), HORIZONTAL_ALIGNMENT_CENTER, nw, 17, _with_a(BLUE_GRAY, 0.92 * a))
	# The three night lanterns have become lines on tonight's programme.
	var rx := 456.0
	var rw := 704.0
	var n: int = maxi(_route.size(), 1)
	var gap := 20.0
	var cw := (rw - gap * float(n - 1)) / float(n)
	draw_string(_f_sans, Vector2(rx, 317.0), I18N.t("三夜 · 同台"), HORIZONTAL_ALIGNMENT_LEFT, rw, 15, _with_a(_accent.lightened(0.12), 0.90 * a))
	var line_right := rx + cw * float(n) + gap * float(n - 1)
	draw_line(Vector2(rx + 92.0, 312.0), Vector2(line_right, 312.0), _with_a(GOLD, 0.18 * a), 1.0, true)
	for i in range(_route.size()):
		var it: Dictionary = _route[i]
		var x := rx + float(i) * (cw + gap)
		var ac: Color = _color_of(it.get("accent", null), _accent)
		draw_line(Vector2(x, 332.0), Vector2(x + 30.0, 332.0), _with_a(ac, 0.92 * a), 2.6, true)
		draw_string(_f_sans, Vector2(x, 356.0), I18N.t(str(it.get("chapter", ""))), HORIZONTAL_ALIGNMENT_LEFT, cw, 15, _with_a(ac.lightened(0.18), 0.95 * a))
		draw_string(_f_display, Vector2(x, 393.0), I18N.t(str(it.get("title", ""))), HORIZONTAL_ALIGNMENT_LEFT, cw, 30, _with_a(CREAM, a))
	# Quiet numbers: labels, then large display values, no table chrome.
	var labels := ["用时", "击败", "通关夜数"]
	var vals := [_time_text, str(_kills), "%d / 3" % clampi(_nights_cleared, 0, 3)]
	for i in range(3):
		var x2 := rx + float(i) * (cw + gap)
		draw_string(_f_sans, Vector2(x2, 457.0), I18N.t(labels[i]), HORIZONTAL_ALIGNMENT_LEFT, cw, 14, _with_a(SOFT, 0.94 * a))
		draw_string(_f_display, Vector2(x2, 497.0), vals[i], HORIZONTAL_ALIGNMENT_LEFT, cw, 35, _with_a(CREAM, a))
	draw_line(Vector2(rx, 520.0), Vector2(rx + rw, 520.0), _with_a(GOLD, 0.20 * a), 1.2, true)
	_diamond(Vector2(rx, 520.0), 3.4, _with_a(GOLD, 0.58 * a))
	draw_string(_f_display, Vector2(rx, 556.0), I18N.t("这一晚，圆满谢幕。"), HORIZONTAL_ALIGNMENT_LEFT, rw, 26, _with_a(CREAM, 0.92 * a))
	var fa := _smooth(clampf((t - (T_TITLE + 0.8)) / 0.5, 0.0, 1.0))
	if fa > 0.0:
		draw_string(_f_mono, Vector2(0.0, 690.0), _spaced("LAST ENCORE") + I18N.t("   ·   终场铃"), HORIZONTAL_ALIGNMENT_CENTER, W, 11, _with_a(SOFT, 0.52 * fa * a))
		# A few closing glints kept out of the text columns.
		var glint := 0.5 + 0.5 * sin(t * 2.1)
		_spark(Vector2(92.0, 122.0), 5.0 + 2.0 * glint, _with_a(_accent, (0.25 + 0.30 * glint) * fa * a))
		_spark(Vector2(1188.0, 106.0), 4.0 + 2.0 * glint, _with_a(GOLD, (0.22 + 0.26 * glint) * fa * a))
		_spark(Vector2(1142.0, 238.0), 3.5 + 2.0 * glint, _with_a(CREAM, (0.22 + 0.22 * glint) * fa * a))
