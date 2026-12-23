extends Node2D
## LAST ENCORE — the playbill shown between nights.
##
## The overlay owns the whole screen while it is active.  Its background is opaque
## from the very first drawn frame; only the typography and stage lights fade in.
## The caller drives the real progress with begin_loading() / set_loading() and
## closes the interlude explicitly with end_loading().

const I18N = preload("res://src/i18n.gd")

const W := 1280.0
const H := 720.0
const RULE_L := 72.0
const RULE_R := 1208.0
const CONTENT_L := 88.0
const CONTENT_R := 1192.0
const BAR_X := 130.0
const BAR_Y := 550.0
const BAR_W := 1020.0
const BAR_H := 16.0

const CREAM := Color("#f4e8ce")
const BLUE_GRAY := Color("#a9bdd7")
const SOFT := Color("#8799b1")
const DEEP := Color("#070b15")
## 本轮共享的中性标签：不读单夜 difficulty，也不显示星星。
const RUN_DIFFICULTY_LABEL := "本轮统一"

const EYEBROW_Y := 108.0
const TITLE_Y := 228.0
const RULE1_Y := 264.0
const TAG_Y := 334.0
const INFO_Y := 416.0
const RULE2_Y := 464.0
const PHASE_Y := 526.0
const FOOT_Y := 608.0

var active: bool = false
var elapsed: float = 0.0

var _g = null
var _f_sans: Font
var _f_display: Font
var _f_mono: Font

var _chapter := "下一夜"
var _title := "即将开幕"
var _tagline := "追光正在校准，下一场戏即将开演。"
var _accent := Color("#e6c184")
var _accent2 := Color("#f5dba8")
var _difficulty := RUN_DIFFICULTY_LABEL
var _boss := ""
var _rooms: Array = []
var _route: Array = []
var _act_i := 0
var _act_count := 3
var _phase := "准备舞台"

var _progress_target := 0.0
var _progress_show := 0.0
var _title_size := 72
var _tag_size := 34
var _tag_lines: Array = []


func _init(owner_game = null) -> void:
	_g = owner_game
	z_index = 2000
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	_resolve_fonts()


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
	var fb: Font = ThemeDB.fallback_font
	_f_sans = san if san != null else fb
	_f_display = dis if dis != null else fb
	_f_mono = mon if mon != null else fb


func begin_loading(payload: Dictionary) -> void:
	active = true
	visible = true
	elapsed = 0.0
	_progress_target = 0.0
	_progress_show = 0.0
	_chapter = "下一夜"
	_title = "即将开幕"
	_tagline = "追光正在校准，下一场戏即将开演。"
	_accent = Color("#e6c184")
	_accent2 = Color("#f5dba8")
	_difficulty = RUN_DIFFICULTY_LABEL
	_boss = ""
	_rooms = []
	_route = []
	_act_i = 0
	_act_count = 3
	_phase = "准备舞台"
	_resolve_fonts()
	_apply_payload(payload, true)
	_refresh_text_layout()
	set_process(true)
	queue_redraw()


func set_loading(payload: Dictionary) -> void:
	if not active:
		return
	_apply_payload(payload, false)
	_refresh_text_layout()
	queue_redraw()


func end_loading() -> void:
	active = false
	visible = false
	set_process(false)


func _apply_payload(payload: Dictionary, initial: bool) -> void:
	if payload.is_empty():
		return
	if payload.has("night"):
		var night = payload.get("night")
		if night is Dictionary:
			_chapter = str(night.get("chapter", _chapter))
			_title = str(night.get("title", _title))
			_tagline = str(night.get("tagline", _tagline))
			_accent = _color_or(night.get("accent", _accent), _accent)
			_accent2 = _color_or(night.get("accent2", _accent2), _accent2)
			if night.has("rooms"):
				var rr = night.get("rooms", [])
				_rooms = rr if rr is Array else []
			if night.has("boss"):
				_boss = _boss_name(night.get("boss"))
	if payload.has("boss"):
		_boss = _boss_name(payload.get("boss"))
	if payload.has("act_count"):
		_act_count = maxi(1, int(payload.get("act_count", _act_count)))
	if payload.has("act_i"):
		_act_i = int(payload.get("act_i", _act_i))
	_act_i = clampi(_act_i, 0, _act_count - 1)
	if payload.has("route"):
		var raw = payload.get("route", [])
		if raw is Array:
			_route = _sanitize_route(raw)
	if payload.has("phase"):
		_phase = str(payload.get("phase", _phase))
	if payload.has("progress"):
		var p := clampf(float(payload.get("progress", _progress_target)), 0.0, 1.0)
		if initial:
			_progress_target = p
			_progress_show = p
		elif p >= _progress_target:
			_progress_target = p
	# A shortened payload is allowed (progress + phase only), so missing keys keep
	# the values established by begin_loading().


func _boss_name(value) -> String:
	if value is Dictionary:
		return str(value.get("name", value.get("title", "")))
	if value == null:
		return ""
	return str(value)


func _sanitize_route(raw: Array) -> Array:
	var out: Array = []
	for item in raw:
		if item is Dictionary:
			var ch := str(item.get("chapter", ""))
			var ti := str(item.get("title", ""))
			if ti.is_empty():
				ti = ch
			out.append({
				"chapter": ch,
				"title": ti,
				"label": ti if not ti.is_empty() else "未命名之幕",
				"accent": _color_or(item.get("accent", _accent), _accent),
			})
		elif item is String or item is StringName:
			var s := str(item)
			out.append({"chapter": "", "title": s, "label": s, "accent": _accent})
		if out.size() >= 12:
			break
	return out


func _color_or(value, fallback: Color) -> Color:
	if value is Color:
		return value
	if value is String or value is StringName:
		var s := str(value).strip_edges()
		if not s.is_empty():
			return Color.from_string(s, fallback)
	return fallback


## 本局累计现实游玩用时；直接读 game.gd 的权威 run_stats.time，
## 与 v1.12 胜利账单的 _fmt_time(run_stats.time) 是同一份数据。
func run_time_seconds() -> float:
	if _g == null or not is_instance_valid(_g):
		return 0.0
	var stats = _g.get("run_stats")
	if stats is Dictionary:
		return maxf(0.0, float(stats.get("time", 0.0)))
	return 0.0


func run_time_text() -> String:
	return format_run_time(run_time_seconds())


static func format_run_time(seconds: float) -> String:
	# 与 game.gd 的 _fmt_time 一致：向下取整到秒。分钟数不回绕，
	# 3600 秒显示 "60:00"；未开始计时（0 或负值）显示 "00:00"。
	if not is_finite(seconds) or seconds <= 0.0:
		return "00:00"
	var total := int(seconds)
	return "%02d:%02d" % [total / 60, total % 60]


func _refresh_text_layout() -> void:
	if _f_display == null or _f_sans == null:
		return
	if _title.is_empty():
		_title = "即将开幕"
	if _tagline.is_empty():
		_tagline = "灯光已暖，静候开幕。"
	# Translate once here so measuring and wrapping happen on the displayed text.
	_title = I18N.t(_title)
	_tagline = I18N.t(_tagline)
	# Keep the display line generous, then contract long titles rather than clipping.
	_title_size = 72
	var tw: float = _f_display.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_size).x
	if tw > 980.0:
		_title_size = int(maxf(42.0, floorf(72.0 * 980.0 / tw)))
	# Fit the blue-grey description.  Normal game copy is one line; for long copy
	# wrap into at most two lines so it never runs into the time / difficulty row.
	_tag_size = 34
	var tsw: float = _f_sans.get_string_size(_tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, _tag_size).x
	if tsw > 1030.0:
		_tag_size = 30
	_tag_lines.clear()
	var max_w := 1010.0
	var cur := ""
	for idx in range(_tagline.length()):
		var ch: String = _tagline.substr(idx, 1)
		var test := cur + ch
		if not cur.is_empty() and _f_sans.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, _tag_size).x > max_w:
			_tag_lines.append(cur)
			cur = ch
			if _tag_lines.size() >= 2:
				break
		else:
			cur = test
	if _tag_lines.size() >= 2:
		# Continue on the last allowed line without dropping copy.
		var used := _tag_lines.size() - 1
		var consumed := 0
		for i in range(used):
			consumed += _tag_lines[i].length()
		_tag_lines[used] = _tagline.substr(consumed)
	else:
		_tag_lines.append(cur if not cur.is_empty() else _tagline)


func _process(delta: float) -> void:
	if not active:
		set_process(false)
		return
	elapsed += delta
	var safe_dt := clampf(delta, 0.0, 0.1)
	if _progress_target >= 0.9999:
		# Give a requested 100% a crisp, visible arrival in under half a second.
		_progress_show = move_toward(_progress_show, 1.0, safe_dt * 2.4)
	elif _progress_show < _progress_target:
		var k: float = 1.0 - exp(-9.0 * safe_dt)
		_progress_show = lerpf(_progress_show, _progress_target, k)
		if _progress_target - _progress_show < 0.0003:
			_progress_show = _progress_target
	elif _progress_show > _progress_target:
		_progress_show = _progress_target
	_progress_show = clampf(_progress_show, 0.0, 1.0)
	queue_redraw()


# ----------------------------------------------------------------------------
# Drawing
# ----------------------------------------------------------------------------

func _draw() -> void:
	# Opaque immediately: the old fight can never show through the fade.
	draw_rect(Rect2(-80.0, -80.0, W + 160.0, H + 160.0), DEEP)
	if not active:
		return
	if _f_sans == null or _f_display == null or _f_mono == null:
		_resolve_fonts()
	var enter := clampf(elapsed / 0.55, 0.0, 1.0)
	enter = 1.0 - pow(1.0 - enter, 3.0)
	_draw_backdrop(enter)
	_draw_header(enter)
	_draw_rules(enter)
	_draw_tagline(enter)
	_draw_info(enter)
	_draw_progress(enter)
	_draw_footer(enter)


func _draw_backdrop(enter: float) -> void:
	# Night-blue ink with a very slight lift toward the open stage.
	draw_polygon(
		PackedVector2Array([Vector2(0.0, 0.0), Vector2(W, 0.0), Vector2(W, H), Vector2(0.0, H)]),
		PackedColorArray([Color("#0c1527"), Color("#0b1323"), Color("#060b15"), Color("#050911")])
	)
	# Quiet top light: stacked translucent discs instead of a hard band.
	_soft_disc(Vector2(640.0, 30.0), 640.0, _alpha(_accent.lerp(Color("#dbe7ff"), 0.35), 0.024 * enter), 6)
	_soft_disc(Vector2(640.0, 30.0), 410.0, _alpha(_accent2, 0.016 * enter), 5)
	# Two pale fan beams from above the flies.
	var top_col_a := _alpha(_accent2, 0.055 * enter)
	var top_col_b := _alpha(_accent2, 0.020 * enter)
	draw_polygon(
		PackedVector2Array([Vector2(560.0, -20.0), Vector2(720.0, -20.0), Vector2(985.0, 650.0), Vector2(295.0, 650.0)]),
		PackedColorArray([top_col_a, top_col_a, _alpha(_accent2, 0.0), _alpha(_accent2, 0.0)])
	)
	draw_polygon(
		PackedVector2Array([Vector2(604.0, -20.0), Vector2(676.0, -20.0), Vector2(760.0, 640.0), Vector2(520.0, 640.0)]),
		PackedColorArray([top_col_b, top_col_b, _alpha(_accent2, 0.0), _alpha(_accent2, 0.0)])
	)

	# A large, faint celestial clock / proscenium circle behind the type.
	var center := Vector2(640.0, 304.0)
	draw_arc(center, 376.0, PI + 0.12, TAU - 0.12, 80, _alpha(_accent, 0.105 * enter), 1.0, true)
	draw_arc(center, 368.0, PI + 0.30, TAU - 0.30, 72, _alpha(BLUE_GRAY, 0.060 * enter), 1.0, true)
	for i in range(36):
		var ang := TAU * float(i) / 36.0
		if sin(ang) > 0.52:
			continue
		var r0 := 376.0
		var r1 := 385.0 if i % 3 == 0 else 381.0
		var c := _alpha(_accent, (0.16 if i % 3 == 0 else 0.085) * enter)
		draw_line(center + Vector2(cos(ang), sin(ang)) * r0, center + Vector2(cos(ang), sin(ang)) * r1, c, 1.0, true)
	# Side arcs frame the text without competing with it.
	draw_arc(center, 414.0, PI * 1.10, PI * 1.36, 18, _alpha(_accent, 0.07 * enter), 1.0, true)
	draw_arc(center, 414.0, PI * 1.64, PI * 1.90, 18, _alpha(_accent, 0.07 * enter), 1.0, true)
	_draw_sparkle(Vector2(256.0, 154.0), 5.0, _alpha(_accent2, 0.56 * enter))
	_draw_sparkle(Vector2(1027.0, 386.0), 3.6, _alpha(_accent, 0.46 * enter))
	_draw_sparkle(Vector2(222.0, 469.0), 2.6, _alpha(BLUE_GRAY, 0.38 * enter))

	# Barely-there side drapes give the wide sheet edges a stage-like weight.
	_draw_side_drapes(enter)

	# Dust caught in the top light.  Positions are a deterministic drift, no RNG.
	for i in range(34):
		var fi := float(i)
		var travel := fposmod(fi * 67.3 + elapsed * (5.0 + fmod(fi * 0.91, 7.0)), 520.0)
		var dx := fposmod(fi * 223.17 + sin(fi * 1.7) * 84.0, 1280.0)
		var px := dx + sin(elapsed * 0.31 + fi * 1.9) * 15.0
		var py := 538.0 - travel
		var da := (0.045 + 0.085 * fmod(fi * 0.173, 1.0)) * enter
		draw_circle(Vector2(px, py), 0.75 + fmod(fi * 0.38, 1.0) * 0.7, _alpha(_accent2.lerp(CREAM, 0.5), da))
	# Fine, static paper grain.
	for i in range(96):
		var gi := float(i)
		var gx := fposmod(gi * 157.71 + 29.0, W)
		var gy := fposmod(gi * 71.33 + gi * gi * 0.29, H)
		var ga := (0.012 + 0.020 * fmod(gi * 0.37, 1.0)) * enter
		draw_rect(Rect2(gx, gy, 1.4, 1.4), _alpha(Color("#dbe8ff"), ga))


func _draw_side_drapes(enter: float) -> void:
	# Softened vertical folds hugging both edges.  Dark at the wall, accent-lit
	# toward the stage.  Only ~5% of the sheet width so the type keeps its space.
	for side in [-1.0, 1.0]:
		for j in range(4):
			var fj := float(j)
			var outer: float = 0.0
			var inner: float = 104.0 - fj * 20.0
			var xa := outer if side < 0.0 else W - inner
			var xb := inner if side < 0.0 else W - outer
			var sway: float = sin(elapsed * 0.34 + fj * 1.2) * 4.0
			if side > 0.0:
				xa += sway
				xb += sway
			else:
				xa += sway
				xb += sway
			var edge_col := _alpha(_accent.lerp(Color("#101c31"), 0.62), (0.12 - 0.018 * fj) * enter)
			var dark_col := _alpha(Color("#030711"), 0.55 * enter)
			var strip_cols: PackedColorArray
			if side < 0.0:
				strip_cols = PackedColorArray([dark_col, edge_col, edge_col, dark_col])
			else:
				strip_cols = PackedColorArray([edge_col, dark_col, dark_col, edge_col])
			draw_polygon(
				PackedVector2Array([Vector2(xa, 0.0), Vector2(xb, 0.0), Vector2(xb + sin(elapsed * 0.27 + fj) * 5.0, H), Vector2(xa, H)]),
				strip_cols
			)
		# one hairline fold highlight
		var fold_x: float = 57.0 if side < 0.0 else W - 57.0
		var pts := PackedVector2Array()
		for k in range(10):
			var yy := float(k) * 80.0
			pts.append(Vector2(fold_x + sin(yy * 0.016 + elapsed * 0.4 + side) * 5.0 + side * 4.0, yy))
		draw_polyline(pts, _alpha(_accent2, 0.055 * enter), 1.0, true)


func _draw_header(enter: float) -> void:
	if enter <= 0.001:
		return
	var slide := (1.0 - enter) * 10.0
	var eye_cn := I18N.t("%s  ·  即将揭幕" % _chapter)
	var eye_en := "NOW ENTERING   ·   NIGHT %02d / %02d" % [clampi(_act_i + 1, 1, _act_count), _act_count]
	var fsize_cn := 18
	var fsize_en := 13
	var w1: float = _f_sans.get_string_size(eye_cn, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize_cn).x
	var w2: float = _f_mono.get_string_size(eye_en, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize_en).x
	var total := w1 + 22.0 + w2
	var x0 := 640.0 - total * 0.5
	var ey := EYEBROW_Y + slide
	_draw_diamond(Vector2(x0 - 19.0, ey - 6.0), 3.4, 3.4, _alpha(_accent2, 0.80 * enter))
	draw_string(_f_sans, Vector2(x0, ey + 1.0), eye_cn, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize_cn, _alpha(CREAM, 0.865 * enter))
	draw_string(_f_mono, Vector2(x0 + w1 + 22.0, ey + 1.0), eye_en, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize_en, _alpha(_accent2.lerp(CREAM, 0.15), 0.78 * enter))

	var ty := TITLE_Y + slide * 1.7
	draw_string(_f_display, Vector2(0.0, ty + 4.0), _title, HORIZONTAL_ALIGNMENT_CENTER, W, _title_size, _alpha(Color("#02050c"), 0.68 * enter))
	draw_string(_f_display, Vector2(0.0, ty), _title, HORIZONTAL_ALIGNMENT_CENTER, W, _title_size, _alpha(CREAM.lerp(_accent2, 0.10), enter))


func _draw_rules(enter: float) -> void:
	if enter <= 0.001:
		return
	var a := enter * (0.86 + 0.14 * sin(elapsed * 0.8))
	# Rule 1 — full measure, with an accent core under the title.
	draw_line(Vector2(RULE_L, RULE1_Y), Vector2(RULE_R, RULE1_Y), _alpha(_accent2, 0.235 * a), 1.0, true)
	draw_line(Vector2(640.0 - 136.0, RULE1_Y), Vector2(640.0 + 136.0, RULE1_Y), _alpha(_accent2.lerp(CREAM, 0.28), 0.58 * a), 1.3, true)
	_draw_diamond(Vector2(640.0, RULE1_Y), 4.2, 4.2, _alpha(_accent2, 0.72 * a))
	# Rule 2 — pauses the bill before the live progress rail.
	draw_line(Vector2(RULE_L, RULE2_Y), Vector2(RULE_R, RULE2_Y), _alpha(_accent, 0.18 * a), 1.0, true)
	draw_line(Vector2(RULE_L, RULE2_Y), Vector2(RULE_L + 88.0, RULE2_Y), _alpha(_accent2, 0.38 * a), 1.2, true)
	draw_line(Vector2(RULE_R - 88.0, RULE2_Y), Vector2(RULE_R, RULE2_Y), _alpha(_accent2, 0.38 * a), 1.2, true)


func _draw_tagline(enter: float) -> void:
	if enter <= 0.001:
		return
	var slide := (1.0 - enter) * 9.0
	var lines := _tag_lines
	if lines.is_empty():
		lines = [_tagline]
	for i in range(mini(lines.size(), 2)):
		var line := str(lines[i])
		var ty := TAG_Y + slide + float(i) * 44.0
		draw_string(_f_sans, Vector2(CONTENT_L, ty + 2.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, _tag_size, _alpha(Color("#02060d"), 0.42 * enter))
		draw_string(_f_sans, Vector2(CONTENT_L, ty), line, HORIZONTAL_ALIGNMENT_LEFT, -1, _tag_size, _alpha(BLUE_GRAY, 0.97 * enter))
	# A tiny blue-grey dash before the line, like a stage direction.
	draw_line(Vector2(RULE_L, TAG_Y - 11.0), Vector2(RULE_L + 8.0, TAG_Y - 11.0), _alpha(_accent2, 0.62 * enter), 1.6, true)


func _draw_info(enter: float) -> void:
	if enter <= 0.001:
		return
	var slide := (1.0 - enter) * 7.0
	var y := INFO_Y + slide
	var label_col := _alpha(SOFT.lerp(CREAM, 0.14), 0.80 * enter)
	var value_col := _alpha(CREAM, 0.97 * enter)
	# left — 时间
	var lab1 := I18N.t("时间")
	draw_string(_f_sans, Vector2(CONTENT_L, y + 8.0), lab1, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, label_col)
	var lw: float = _f_sans.get_string_size(lab1, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var vx := CONTENT_L + lw + 16.0
	# 每帧从本局累计计时现读，计时若推进则同帧刷新；计时暂停时自然不动。
	draw_string(_f_sans, Vector2(vx, y + 11.0), run_time_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, value_col)
	# right — 难度
	var lab2 := I18N.t("难度")
	var diff_text := I18N.t(_difficulty)
	var lw2: float = _f_sans.get_string_size(lab2, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var vw2: float = _f_sans.get_string_size(diff_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	var value_x: float = CONTENT_R - vw2
	draw_string(_f_sans, Vector2(value_x, y + 11.0), diff_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, _alpha(CREAM.lerp(_accent2, 0.28), 0.97 * enter))
	var label_x: float = value_x - 14.0 - lw2
	draw_string(_f_sans, Vector2(label_x, y + 8.0), lab2, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, label_col)
	# hairline ticks flanking the row, aligned to the rule margins
	_draw_diamond(Vector2(label_x - 17.0, y + 1.0), 2.6, 2.6, _alpha(_accent2, 0.58 * enter))
	_draw_diamond(Vector2(CONTENT_L - 12.0, y + 1.0), 2.6, 2.6, _alpha(_accent2, 0.58 * enter))


func _draw_progress(enter: float) -> void:
	if enter <= 0.001:
		return
	var p := clampf(_progress_show, 0.0, 1.0)
	var pct := int(floorf(p * 100.0 + 0.00001))
	var complete := pct >= 100
	var slide := (1.0 - enter) * 6.0
	var py := PHASE_Y + slide
	# Phase / status line, left.
	var pulse := 0.5 + 0.5 * sin(elapsed * 3.4)
	var marker_col := _accent2 if complete else _accent
	_draw_diamond(Vector2(BAR_X + 7.0, py - 6.0), 5.0, 5.0, _alpha(marker_col, (0.72 + 0.24 * pulse) * enter))
	if complete:
		draw_circle(Vector2(BAR_X + 7.0, py - 6.0), 13.0 + 2.0 * pulse, _alpha(_accent2, 0.09 * enter))
	var phase_text := I18N.t("幕启 · 入场" if complete else (_phase.strip_edges() if not _phase.strip_edges().is_empty() else "准备舞台"))
	var phase_col := _alpha(CREAM.lerp(_accent2, 0.30) if complete else CREAM, 0.95 * enter)
	draw_string(_f_sans, Vector2(BAR_X + 29.0, py + 1.0), phase_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, _alpha(Color("#02050c"), 0.45 * enter))
	draw_string(_f_sans, Vector2(BAR_X + 29.0, py), phase_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, phase_col)
	# Honest percent, right aligned to the bar.
	var pct_text := "%d%%" % pct
	draw_string(_f_mono, Vector2(960.0, py + 2.0), pct_text, HORIZONTAL_ALIGNMENT_RIGHT, 190.0, 25, _alpha(Color("#02050c"), 0.45 * enter))
	draw_string(_f_mono, Vector2(960.0, py), pct_text, HORIZONTAL_ALIGNMENT_RIGHT, 190.0, 25, _alpha(CREAM.lerp(_accent2, 0.48), enter))

	# Rail: clear outer frame, dark trough, luminous fill.
	draw_rect(Rect2(BAR_X - 1.0, BAR_Y - 1.0, BAR_W + 2.0, BAR_H + 2.0), _alpha(_accent, (0.36 + 0.10 * pulse) * enter), false, 1.0)
	draw_rect(Rect2(BAR_X, BAR_Y, BAR_W, BAR_H), _alpha(Color("#091320"), 0.98 * enter), true)
	draw_line(Vector2(BAR_X + 1.0, BAR_Y + 1.0), Vector2(BAR_X + BAR_W - 1.0, BAR_Y + 1.0), _alpha(Color("#d6e5ff"), 0.075 * enter), 1.0, true)
	var inner_x := BAR_X + 2.0
	var inner_y := BAR_Y + 2.0
	var inner_h := BAR_H - 4.0
	var inner_w := BAR_W - 4.0
	var fill_w := inner_w * p
	if fill_w > 0.4:
		var c_left := _alpha(_accent, 0.72 * enter)
		var c_right := _alpha(_accent2, 0.98 * enter)
		draw_polygon(
			PackedVector2Array([Vector2(inner_x, inner_y), Vector2(inner_x + fill_w, inner_y), Vector2(inner_x + fill_w, inner_y + inner_h), Vector2(inner_x, inner_y + inner_h)]),
			PackedColorArray([c_left, c_right, c_right, c_left])
		)
		# Soft travelling glint constrained to the filled part.
		if fill_w > 46.0:
			var glint_x: float = inner_x + fposmod(elapsed * 96.0, fill_w)
			glint_x = minf(glint_x, inner_x + fill_w - 26.0)
			draw_rect(Rect2(glint_x, inner_y, 26.0, inner_h), _alpha(Color.WHITE, 0.055 * enter))
			draw_rect(Rect2(glint_x + 10.0, inner_y, 2.0, inner_h), _alpha(Color("#fff7e8"), 0.30 * enter))
		# Bright leading pip.  It sits on the exact percentage being displayed.
		var end_x: float = inner_x + fill_w
		draw_circle(Vector2(end_x, BAR_Y + BAR_H * 0.5), 16.0, _alpha(_accent2, 0.085 * enter))
		draw_circle(Vector2(end_x, BAR_Y + BAR_H * 0.5), 3.2, _alpha(CREAM.lerp(_accent2, 0.35), 0.98 * enter))
		draw_line(Vector2(end_x, BAR_Y - 2.0), Vector2(end_x, BAR_Y + BAR_H + 2.0), _alpha(CREAM, 0.72 * enter), 1.5, true)
	# Segment notches over the fill give the rail a measured, instrument feel.
	for i in range(1, 10):
		var tx: float = BAR_X + BAR_W * float(i) / 10.0
		var tall := 5.0 if i % 5 == 0 else 3.0
		draw_line(Vector2(tx, BAR_Y - tall), Vector2(tx, BAR_Y), _alpha(_accent2, 0.34 * enter), 1.0, true)
		draw_line(Vector2(tx, BAR_Y + BAR_H), Vector2(tx, BAR_Y + BAR_H + tall), _alpha(_accent2, 0.34 * enter), 1.0, true)
		draw_line(Vector2(tx, BAR_Y + 2.0), Vector2(tx, BAR_Y + BAR_H - 2.0), _alpha(Color("#040913"), 0.46 * enter), 1.0, true)
	if complete:
		# Arrival flourish: the whole rail breathes once per wave.
		var ca := (0.22 + 0.15 * pulse) * enter
		draw_rect(Rect2(BAR_X - 6.0, BAR_Y - 6.0, BAR_W + 12.0, BAR_H + 12.0), _alpha(_accent2, ca), false, 1.0)
		_draw_sparkle(Vector2(BAR_X - 16.0, BAR_Y + BAR_H * 0.5), 6.5 + 1.0 * pulse, _alpha(_accent2, 0.80 * enter))
		_draw_sparkle(Vector2(BAR_X + BAR_W + 16.0, BAR_Y + BAR_H * 0.5), 6.5 + 1.0 * pulse, _alpha(_accent2, 0.80 * enter))


func _draw_footer(enter: float) -> void:
	if enter <= 0.001:
		return
	var y := FOOT_Y + (1.0 - enter) * 5.0
	var left_text := I18N.t("%s  /  共 %d 夜" % [_chapter, _act_count])
	draw_string(_f_sans, Vector2(BAR_X, y), left_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _alpha(BLUE_GRAY.lerp(SOFT, 0.25), 0.76 * enter))
	var right_text := I18N.t(("守台  ·  %s" % _boss) if not _boss.is_empty() else "终场铃  ·  LAST ENCORE")
	draw_string(_f_sans, Vector2(960.0, y), right_text, HORIZONTAL_ALIGNMENT_RIGHT, 190.0, 14, _alpha(SOFT, 0.70 * enter))

	# Three-night route as small lit nodes.  Current night's node carries accent.
	if _route.is_empty():
		return
	var count := mini(_route.size(), 5)
	var gap := 38.0
	var total := 0.0
	for i in range(count):
		var text := I18N.t(str(_route[i].get("label", "")))
		total += _f_sans.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	if count > 1:
		total += gap * float(count - 1)
	if total > 640.0:
		gap = 16.0
		total -= 22.0 * float(count - 1)
	var cursor := 640.0 - total * 0.5
	var node_y := y - 8.0
	var prev_x := -1.0
	for i in range(count):
		var item: Dictionary = _route[i]
		var text := I18N.t(str(item.get("label", "")))
		var text_w: float = _f_sans.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var cx := cursor + text_w * 0.5
		if prev_x >= 0.0:
			draw_line(Vector2(prev_x + 11.0, node_y), Vector2(cx - 11.0, node_y), _alpha(_accent, 0.19 * enter), 1.0, true)
		var col := _color_or(item.get("accent", _accent), _accent)
		var passed := i < _act_i
		var current := i == _act_i
		if current:
			draw_circle(Vector2(cx, node_y), 10.0, _alpha(col, 0.11 * enter))
			_draw_diamond(Vector2(cx, node_y), 4.6, 4.6, _alpha(col.lerp(CREAM, 0.25), enter))
		elif passed:
			_draw_diamond(Vector2(cx, node_y), 3.8, 3.8, _alpha(col.lerp(SOFT, 0.25), 0.72 * enter))
		else:
			_draw_diamond(Vector2(cx, node_y), 3.8, 3.8, _alpha(SOFT, 0.30 * enter))
			_draw_diamond_outline(Vector2(cx, node_y), 4.6, _alpha(SOFT, 0.30 * enter))
		var label_col := _alpha(CREAM.lerp(col, 0.22), 0.94 * enter) if current else _alpha(SOFT, (0.66 if passed else 0.47) * enter)
		draw_string(_f_sans, Vector2(cx - text_w * 0.5, y + 16.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, label_col)
		prev_x = cx
		cursor += text_w + gap


# ----------------------------------------------------------------------------
# Small drawing helpers
# ----------------------------------------------------------------------------

func _alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0))


func _soft_disc(center: Vector2, radius: float, color: Color, layers: int = 7) -> void:
	if color.a <= 0.0001:
		return
	var lc: Color
	for i in range(layers):
		lc = _alpha(color, color.a * (0.62 + 0.10 * float(layers - i)) / float(layers))
		draw_circle(center, radius * (1.0 - float(i) / float(layers)), lc)


func _draw_diamond(center: Vector2, hw: float, hh: float, color: Color) -> void:
	draw_colored_polygon(
		PackedVector2Array([
			center + Vector2(0.0, -hh), center + Vector2(hw, 0.0),
			center + Vector2(0.0, hh), center + Vector2(-hw, 0.0),
		]),
		color
	)


func _draw_diamond_outline(center: Vector2, half: float, color: Color) -> void:
	draw_polyline(
		PackedVector2Array([
			center + Vector2(0.0, -half), center + Vector2(half, 0.0),
			center + Vector2(0.0, half), center + Vector2(-half, 0.0),
			center + Vector2(0.0, -half),
		]),
		color, 1.0, true
	)


func _draw_sparkle(center: Vector2, size: float, color: Color) -> void:
	# A four-point star with pinched arms; cheap, legible at tiny sizes.
	draw_colored_polygon(
		PackedVector2Array([
			center + Vector2(0.0, -size), center + Vector2(size * 0.22, -size * 0.22),
			center + Vector2(size, 0.0), center + Vector2(size * 0.22, size * 0.22),
			center + Vector2(0.0, size), center + Vector2(-size * 0.22, size * 0.22),
			center + Vector2(-size, 0.0), center + Vector2(-size * 0.22, -size * 0.22),
		]),
		color
	)
