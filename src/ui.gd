extends RefCounted
## 终场铃的界面层。
## 只用实色、细线、留白和字体层级；卡片只出现在确实需要选择的地方。

const D = preload("res://src/data.gd")
const I18N = preload("res://src/i18n.gd")

const INK := Color("#0b0d17")
const CREAM := Color("#f3e8d3")
const SOFT := Color("#c9c0d4")
const BODY := Color("#ded5c6")
const MUTED := Color("#9a93aa")
const LINE := Color("#39364d")
const GOLD := Color("#efbe72")

const PAUSE_RESUME := Rect2(470, 326, 340, 50)
const PAUSE_SETTINGS := Rect2(470, 388, 340, 46)
const PAUSE_QUIT := Rect2(470, 446, 340, 46)
const CURTAIN_BUTTON := Rect2(500, 558, 280, 52)
const DEAD_BUTTON := Rect2(466, 560, 348, 52)
const VICTORY_BUTTON := Rect2(466, 592, 348, 52)
const TITLE_CONTINUE := Rect2(820, 344, 360, 52)
const TITLE_NEW := Rect2(820, 408, 360, 52)
const TITLE_SETTINGS := Rect2(820, 472, 360, 52)
const TITLE_BOSS_LAB := Rect2(820, 536, 360, 44)
const TITLE_QUIT := Rect2(820, 590, 360, 38)
const TITLE_DEV := Rect2(820, 638, 360, 28)
const BOSS_LAB_BACK := Rect2(64, 640, 190, 40)
const BOSS_LAB_STAGE := Rect2(760, 681, 108, 31)
const BOSS_LAB_REPLAY := Rect2(876, 681, 168, 31)
const BOSS_LAB_HOME := Rect2(1056, 681, 172, 31)
const LOBBY_DEV_RECT := Rect2(716, 650, 136, 46)
const LOBBY_BACK := Rect2(64, 636, 170, 38)
const LOBBY_STATS_RECT := Rect2(870, 650, 128, 46)
const LOBBY_SELECT_OK := Rect2(490, 646, 300, 44)
const MIRROR_UPGRADE_RECT := Rect2(880, 574, 336, 52)
const WARDROBE_OPTION_RECTS = [Rect2(64, 142, 360, 470), Rect2(460, 142, 360, 470), Rect2(856, 142, 360, 470)]
const PAUSE_ABANDON := Rect2(470, 504, 340, 46)
const REST_BUTTON_RECT := Rect2(24, 612, 388, 48)
const STATS_PAGE_SIZE := 6
const STATS_TABS := [Rect2(826, 142, 188, 40), Rect2(1022, 142, 194, 40)]
const SETTING_TABS := [Rect2(64, 130, 260, 46), Rect2(340, 130, 260, 46), Rect2(616, 130, 260, 46)]
const SETTING_DMGNUM := Rect2(960, 230, 220, 44)
const SETTING_SHAKE := Rect2(960, 290, 220, 44)
const SETTING_FULLSCREEN := Rect2(960, 350, 220, 44)
const SETTING_LANG := Rect2(960, 410, 220, 44)
const SETTING_RESOLUTION := Rect2(960, 470, 220, 44)
const SETTING_BACK := Rect2(520, 636, 240, 44)
const SETTING_CONTROL := Rect2(960, 384, 220, 44)
const KEYBIND_RESET := Rect2(800, 636, 220, 44)
const KEYBIND_ACTIONS := ["move_up", "move_down", "move_left", "move_right", "attack", "skill", "dash", "interact", "map", "stats", "pause", "confirm"]
const KEYBIND_LABELS := {
	"move_up": "向上移动", "move_down": "向下移动", "move_left": "向左移动", "move_right": "向右移动",
	"attack": "普通攻击", "skill": "主动技能", "dash": "闪步", "interact": "互动",
	"map": "路线图", "stats": "属性面板", "pause": "暂停", "confirm": "确认",
}

const WEAPON_GLYPH := {
	"drumsticks": "槌", "scissors": "剪", "stool": "凳", "horn": "号",
	"hat": "杖", "program": "单", "umbrella": "伞", "ladle": "勺",
	"salute": "枪",
}
# Portraits are looked up by the actor's own data: a character entry may set
# `portrait`, otherwise `assets/<name>.png` is used. A new actor only needs a
# new CHARS entry, an ACTOR_PATHS entry and its portrait file.
# The supplied portraits are 1056 × 1056 with a generator watermark in the
# lower-right corner; trimming the lower 96 px (outside the bust) keeps every
# face, prop and both hands while leaving only clean art. A replacement with
# different proportions can set `portrait_crop` on that character.
const PORTRAIT_CROP := Rect2(0.0, 0.0, 1056.0, 960.0)

var g
var _spot_mask_tex: GradientTexture2D
var _spot_glow_tex: GradientTexture2D
var _portraits: Array = []
var lobby_click_rects: Dictionary = {}


func _init(owner_game) -> void:
	g = owner_game


func _portrait_tex(ci: int) -> Texture2D:
	if ci < 0 or ci >= D.CHARS.size():
		return null
	while _portraits.size() <= ci:
		_portraits.append(null)
	var actor: Dictionary = D.CHARS[ci]
	var path: String = String(actor.get("portrait", "res://assets/%s.png" % String(actor.name)))
	if _portraits[ci] == null and ResourceLoader.exists(path):
		_portraits[ci] = load(path)
	return _portraits[ci]


func _draw_portrait(ci: int, rect: Rect2, accent: Color) -> void:
	var frame: Rect2 = rect.grow(3.0)
	g.draw_rect(frame, Color("#111522"))
	g.draw_rect(frame, _a(accent, 0.34), false, 1.0)
	var tex = _portrait_tex(ci)
	if tex != null:
		var crop: Rect2 = D.CHARS[ci].get("portrait_crop", PORTRAIT_CROP)
		g.draw_texture_rect_region(tex, rect, crop)
	else:
		# The painted portrait is the normal presentation; keep a safe fallback
		# for an asset-poor package rather than leaving an empty frame.
		g._draw_character(rect.get_center(), -PI * 0.5, ci, g.anim_time * 2.4, 0.0, rect.size.y / 148.0)


func portrait_height(width: float) -> float:
	return width * PORTRAIT_CROP.size.y / PORTRAIT_CROP.size.x


func roster_rect(i: int) -> Rect2:
	# The roster is sized from the cast table, so future actors join the row
	# without a layout rewrite.
	var count: int = D.CHARS.size()
	var gap := 10.0
	var w: float = minf(140.0, (1200.0 - gap * float(count - 1)) / float(count))
	var total: float = w * float(count) + gap * float(count - 1)
	return Rect2((1280.0 - total) * 0.5 + float(i) * (w + gap), 86.0, w, 154.0)


# ---------- 画笔（全部走本 CanvasItem 的绘制阶段） ----------
func _a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, alpha)


func _text(font: Font, text: String, x: float, y: float, size: int, color: Color) -> void:
	g.draw_string(font, Vector2(x, y), I18N.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _tw(font: Font, text: String, size: int) -> float:
	return font.get_string_size(I18N.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _fit_size(font: Font, text: String, size: int, max_width: float, min_size: int = 12) -> int:
	var fitted: int = size
	while fitted > min_size and _tw(font, text, fitted) > max_width:
		fitted -= 1
	return fitted


func _text_fit(font: Font, text: String, x: float, y: float, size: int, max_width: float, color: Color, min_size: int = 12) -> void:
	_text(font, text, x, y, _fit_size(font, text, size, max_width, min_size), color)


func _ctr_fit(font: Font, text: String, cx: float, y: float, size: int, max_width: float, color: Color, min_size: int = 12) -> void:
	_ctr(font, text, cx, y, _fit_size(font, text, size, max_width, min_size), color)


func _ctr(font: Font, text: String, cx: float, y: float, size: int, color: Color) -> void:
	_text(font, text, cx - _tw(font, text, size) * 0.5, y, size, color)


func _right(font: Font, text: String, rx: float, y: float, size: int, color: Color) -> void:
	_text(font, text, rx - _tw(font, text, size), y, size, color)


func _block(font: Font, text: String, x: float, y: float, size: int, color: Color, line_h: float) -> void:
	text = I18N.t(text)
	var lines := text.split("\n")
	for i in range(lines.size()):
		_text(font, lines[i], x, y + float(i) * line_h, size, color)


func _rule(x0: float, x1: float, y: float, color: Color = LINE, width: float = 1.0) -> void:
	g.draw_line(Vector2(x0, y), Vector2(x1, y), color, width, true)


func _solid(rect: Rect2, color: Color, radius: int = 0, border: Color = Color(0, 0, 0, 0)) -> void:
	if radius > 0 or border.a > 0.0:
		g._fill_round(rect, color, radius, border, 1 if border.a > 0.0 else 0)
	else:
		g.draw_rect(rect, color)


func _keycap(x: float, y: float, label: String, size: int, color: Color) -> float:
	var w: float = maxf(26.0, _tw(g.f_mono, label, size) + 14.0)
	_solid(Rect2(x, y, w, 24.0), _a(color, 0.07), 4, _a(color, 0.48))
	_ctr(g.f_mono, label, x + w * 0.5, y + 16.5, size, color)
	return w


func _button(rect: Rect2, label: String, fill: Color, fg: Color, hot: bool, size: int = 18) -> void:
	_solid(rect, fill.lightened(0.10) if hot else fill, 6)
	_ctr(g.f_sans, label, rect.position.x + rect.size.x * 0.5,
		rect.position.y + rect.size.y * 0.5 + float(size) * 0.36, size, fg)


func _ghost_button(rect: Rect2, label: String, accent: Color, hot: bool, size: int = 15) -> void:
	var fill := _a(accent, 0.16 if hot else 0.055)
	_solid(rect, fill, 5, _a(accent, 0.75 if hot else 0.42))
	_ctr(g.f_sans, label, rect.position.x + rect.size.x * 0.5,
		rect.position.y + rect.size.y * 0.5 + float(size) * 0.36, size, CREAM if hot else accent)


# ---------- 游戏中 HUD ----------
func draw_hud() -> void:
	var f = D.FLOORS[int(g.night_i)]
	var p = g.player
	var c = D.CHARS[int(p.char)]
	var w = D.WEAPONS[p.weapon]

	# 顶部状态栏：一整个实色带，用细线和留白分组，不再套小卡片。
	g.draw_rect(Rect2(0, 0, 1280, 80), _a(INK, 0.985))
	_rule(0.0, 1280.0, 79.5, _a(GOLD, 0.22))
	_text_fit(g.f_display, "终场铃", 32.0, 38.0, 26, 160.0, CREAM, 20)
	if bool(g.boss_lab_active):
		_text_fit(g.f_sans, "试招舞台  ·  %s" % f.title, 32.0, 61.0, 12, 160.0, SOFT, 9)
	else:
		_text_fit(g.f_sans, "%s  ·  %s" % [D.night_label(int(g.floor_i)), f.title], 32.0, 61.0, 12, 160.0, SOFT, 9)
	g.draw_line(Vector2(204.0, 18.0), Vector2(204.0, 62.0), _a(LINE, 0.95), 1.0, true)

	if bool(g.boss_lab_active):
		_text_fit(g.f_sans, "Boss 试招 · %s" % String(D.BOSSES[int(g.night_i)].big.name), 224.0, 30.0, 15, 204.0, CREAM, 11)
		_solid(Rect2(224.0, 43.0, 188.0, 4.0), GOLD, 2)
		_text(g.f_sans, "专属大招反复试看", 224.0, 66.0, 11, GOLD)
	else:
		var route_count: int = g.floor_map.size()
		var room_title: String = "第 %d 场" % (int(g.room_i) + 1) if bool(g.room_active) or bool(g.pending_clear_reward) else String(f.rooms[int(g.room_i)])
		_text_fit(g.f_sans, "%s  ·  已探索 %d / %d 间" % [room_title, g.room_visited.size(), route_count],
			224.0, 30.0, 15, 204.0, CREAM, 11)
		var route_frac: float = clampf(float(g.room_visited.size()) / maxf(float(route_count), 1.0), 0.0, 1.0)
		_solid(Rect2(224.0, 43.0, 188.0, 4.0), Color("#2a2b3d"), 2)
		if route_frac > 0.0:
			_solid(Rect2(224.0, 43.0, 188.0 * route_frac, 4.0), f.accent, 2)
		_text(g.f_sans, "彩筹 %d" % int(g.run_stats.get("coins", 0)), 224.0, 66.0, 11, GOLD)
	g.draw_line(Vector2(442.0, 18.0), Vector2(442.0, 62.0), _a(LINE, 0.95), 1.0, true)

	# 生命
	var hpit: float = clampf(float(p.hp) / maxf(float(p.max_hp), 1.0), 0.0, 1.0)
	var hp_col: Color = D.ROSE if hpit < 0.3 else Color("#dfaa67")
	_text(g.f_sans, "生命", 462.0, 29.0, 12, SOFT)
	_right(g.f_mono, "%d / %d" % [int(round(float(p.hp))), int(round(float(p.max_hp)))], 704.0, 29.0, 14, CREAM)
	_solid(Rect2(462.0, 39.0, 242.0, 9.0), Color("#242638"), 3)
	if hpit > 0.0:
		_solid(Rect2(462.0, 39.0, 242.0 * hpit, 9.0), hp_col, 3)
	if hpit < 0.3:
		_text(g.f_sans, "生命告急", 462.0, 64.0, 11, hp_col)
	elif c.skill_id == "trapdoor" and bool(p.second_wind):
		_text(g.f_sans, "这一夜还能倒下一次", 462.0, 64.0, 11, _a(c.accent, 0.92))
	g.draw_line(Vector2(722.0, 18.0), Vector2(722.0, 62.0), _a(LINE, 0.95), 1.0, true)

	# 武器
	_text(g.f_sans, "武器", 742.0, 28.0, 12, SOFT)
	_text(g.f_display, WEAPON_GLYPH.get(p.weapon, "器"), 742.0, 57.0, 22, w.color)
	_text_fit(g.f_sans, w.name, 774.0, 48.0, 17, 144.0, CREAM, 12)
	g.draw_line(Vector2(930.0, 18.0), Vector2(930.0, 62.0), _a(LINE, 0.95), 1.0, true)

	# 本轮三条专属戏路：小印记 + 三个节点就是全部进度，不另开数值栏。
	var actor_paths: Array = D.ACTOR_PATHS.get(int(p.char), [])
	for k in range(mini(3, actor_paths.size())):
		var path_def: Dictionary = actor_paths[k]
		var col: Color = path_def.color
		var rank: int = int(p.get("paths", {}).get(String(path_def.id), 0))
		var sx := 936.0 + float(k) * 112.0
		_text(g.f_display, String(path_def.glyph), sx, 44.0, 22, col if rank > 0 else _a(col, 0.44))
		_text_fit(g.f_sans, String(path_def.name), sx + 26.0, 29.0, 11, 82.0, col if rank > 0 else SOFT, 9)
		for node in range(3):
			var node_pos := Vector2(sx + 30.0 + float(node) * 12.0, 42.0)
			if node < rank:
				g.draw_circle(node_pos, 2.8, col)
			else:
				g.draw_arc(node_pos, 2.6, 0.0, TAU, 14, _a(col, 0.32 if node > rank else 0.62), 1.0, true)
		if rank > 0:
			_text_fit(g.f_sans, String(path_def.levels[rank - 1].name), sx + 26.0, 60.0, 11, 82.0, CREAM, 9)

	if not bool(g.boss_lab_active):
		draw_room_routes_graph()
		draw_minimap_graph()
	draw_bottom_bar(c, p)
	draw_boss_bar()
	draw_trial_timer()
	draw_boss_lab_bar()


func draw_trial_timer() -> void:
	if not bool(g.trial_running) or not bool(g.room_active):
		return
	var left: float = maxf(float(g.trial_time_left), 0.0)
	var ratio: float = clampf(left / maxf(float(g.TRIAL_TIME_LIMIT), 0.01), 0.0, 1.0)
	var urgent: bool = left <= 5.0
	var accent: Color = D.ROSE if urgent else D.GOLD
	var panel := Rect2(472.0, 90.0, 336.0, 48.0)
	_solid(panel, _a(INK, 0.96), 10, _a(accent, 0.55))
	_text(g.f_sans, "排练室  ·  限时击破", panel.position.x + 16.0, panel.position.y + 21.0, 12, accent)
	_right(g.f_mono, "%.1f 秒" % left, panel.end.x - 16.0, panel.position.y + 21.0, 15, CREAM if not urgent else accent)
	_solid(Rect2(panel.position.x + 16.0, panel.position.y + 31.0, 304.0, 5.0), Color("#292a3a"), 2)
	if ratio > 0.0:
		_solid(Rect2(panel.position.x + 16.0, panel.position.y + 31.0, 304.0 * ratio, 5.0), accent, 2)


# ---------- 底部技能条与头目血条 ----------
func draw_bottom_bar(c: Dictionary, p: Dictionary) -> void:
	g.draw_rect(Rect2(0, 674, 1280, 46), _a(INK, 0.985))
	_rule(0.0, 1280.0, 674.5, _a(GOLD, 0.22))

	var ready: bool = float(p.skill_cd) <= 0.0
	var col: Color = c.accent
	var sk = g._equipped_skill(int(p.char))
	var sk_name: String = String(sk.name)
	var skill_key_label: String = g._key_name("skill") if g._keyboard_only() else "右键 / " + g._key_name("skill")
	var qw: float = _keycap(24.0, 684.0, skill_key_label, 10, col)
	_text(g.f_sans, sk_name, 24.0 + qw + 8.0, 702.0, 14, CREAM if ready else SOFT)
	var sw: float = _tw(g.f_sans, sk_name, 14)
	if ready:
		_text(g.f_sans, "可用", 24.0 + qw + 8.0 + sw + 12.0, 702.0, 12, col)
	else:
		_text(g.f_sans, "冷却 %.1f 秒" % maxf(float(p.skill_cd), 0.0), 24.0 + qw + 8.0 + sw + 12.0, 702.0, 12, MUTED)
	_solid(Rect2(24.0, 709.0, 224.0, 2.0), Color("#292a3a"), 1)
	var frac: float = 1.0 if ready else 1.0 - clampf(float(p.skill_cd) / maxf(float(p.skill_cd_max), 0.01), 0.0, 1.0)
	if frac > 0.0:
		_solid(Rect2(24.0, 709.0, 224.0 * frac, 2.0), _a(col, 0.85), 1)

	var dash_ready: bool = float(p.dash_cd) <= 0.0
	var dash_col: Color = D.GUILE_COLOR if dash_ready else MUTED
	var dw: float = _keycap(292.0, 684.0, g._key_name("dash"), 10, dash_col)
	_text(g.f_sans, "闪步", 292.0 + dw + 10.0, 702.0, 14, CREAM if dash_ready else SOFT)
	var dx: float = 292.0 + dw + 10.0 + _tw(g.f_sans, "闪步", 14) + 12.0
	_text(g.f_sans, "可用" if dash_ready else "%.1f 秒" % maxf(float(p.dash_cd), 0.0), dx, 702.0, 12, dash_col)
	if g._keyboard_only():
		_right(g.f_sans, "%s%s%s%s 移动 / 瞄准    %s 攻击    %s 技能    %s 地图    %s 属性    %s 暂停" % [
			g._key_name("move_up"), g._key_name("move_left"), g._key_name("move_down"), g._key_name("move_right"),
			g._key_name("attack"), g._key_name("skill"), g._key_name("map"), g._key_name("stats"), g._key_name("pause")],
			1252.0, 701.0, 12, SOFT)
	else:
		_right(g.f_sans, "%s%s%s%s 移动    左键攻击    右键技能    %s 地图    %s 属性    %s 暂停" % [g._key_name("move_up"), g._key_name("move_left"), g._key_name("move_down"), g._key_name("move_right"), g._key_name("map"), g._key_name("stats"), g._key_name("pause")],
			1252.0, 701.0, 12, SOFT)


func draw_boss_bar() -> void:
	var boss = {}
	for e in g.enemies:
		if bool(e.is_boss) and not bool(e.dead) and float(e.hp) > 0.0:
			boss = e
			break
	if boss.is_empty():
		return
	var f = D.FLOORS[int(g.night_i)]
	var big: bool = not bool(boss.get("boss_mini", false))
	var accent: Color = f.accent2 if big else f.accent
	var panel := Rect2(322.0, 82.0, 636.0, 58.0)
	g.draw_rect(Rect2(panel.position + Vector2(0.0, 3.0), panel.size), Color(0.02, 0.015, 0.04, 0.72))
	g.draw_rect(panel, _a(INK, 0.97))
	g.draw_rect(panel, _a(accent, 0.76), false, 1.2)
	g.draw_rect(Rect2(panel.position, Vector2(6.0, panel.size.y)), accent)
	# Rank ribbon, phase pips and the encounter name share one strong header so
	# neither the miniboss nor the act owner can be mistaken for a large mob.
	var role_rect := Rect2(340.0, 91.0, 66.0 if big else 58.0, 22.0)
	g.draw_rect(role_rect, _a(accent, 0.20 if big else 0.14))
	g.draw_rect(role_rect, _a(accent, 0.88), false, 1.0)
	_ctr(g.f_sans, "场主" if big else "小头目", role_rect.position.x + role_rect.size.x * 0.5, role_rect.position.y + 15.5, 12, accent.lightened(0.16))
	_text(g.f_display if big else g.f_sans, "%s  ·  %s" % [boss.name, boss.title], 418.0, 108.0, 15, CREAM)
	if String(boss.get("pattern", "")) in ["forge_mini", "forge_boss"]:
		var stage: int = maxi(1, int(boss.get("phase_i", 1)))
		var stages: int = 3 if big else 1
		_right(g.f_sans, "第 %d / %d 阶段" % [stage, stages], 940.0, 107.0, 11, _a(accent, 0.92))
	var ratio: float = clampf(float(boss.hp) / maxf(float(boss.max_hp), 1.0), 0.0, 1.0)
	_solid(Rect2(340.0, 120.0, 600.0, 8.0), Color("#28283a"), 2)
	if ratio > 0.0:
		_solid(Rect2(340.0, 120.0, 600.0 * ratio, 8.0), accent if ratio > 0.3 else D.ROSE, 2)
		_solid(Rect2(340.0, 120.0, 600.0 * ratio, 2.0), _a(CREAM, 0.36), 1)
	if big:
		for tick in [0.34, 0.67]:
			g.draw_rect(Rect2(340.0 + 600.0 * float(tick) - 1.0, 118.5, 2.0, 11.0), _a(CREAM, 0.68))


# ---------- 房间零：不打断走动的后台修整处 ----------
func draw_rest_prompt() -> void:
	if g.room_i != 0 or g.room_active or g.player.is_empty():
		return
	var p = g.player
	var r: Rect2 = REST_BUTTON_RECT
	var full: bool = float(p.hp) >= float(p.max_hp) - 0.5
	var cost: int = g._rest_cost()
	var can_pay: bool = int(g.run_stats.get("coins", 0)) >= cost
	var enabled: bool = not full and can_pay
	var hot: bool = enabled and r.has_point(g._mouse())
	_solid(r, Color("#1d1b28") if hot else Color("#151724"), 7, _a(GOLD, 0.78 if hot else (0.48 if enabled else 0.22)))
	var kw: float = _keycap(r.position.x + 14.0, r.position.y + 12.0, g._key_name("interact"), 10, GOLD if enabled else MUTED)
	_text(g.f_sans, "后台修整 · 回复已损失生命的 35%", r.position.x + 14.0 + kw + 10.0, r.position.y + 30.0, 14, CREAM if enabled else MUTED)
	var right_text: String = "生命已满" if full else "%d 彩筹" % cost
	_right(g.f_mono, right_text, r.end.x - 16.0, r.position.y + 30.0, 13, GOLD if enabled else MUTED)
	if g.camp_msg != "":
		_text(g.f_sans, g.camp_msg, r.position.x + 2.0, r.position.y - 10.0, 13, GOLD)
	else:
		_text(g.f_sans, "房间零 · 安全后台  |  每次修整后费用 +%d" % int(g.REST_COST_STEP), r.position.x + 2.0, r.position.y - 10.0, 12, SOFT)


func draw_reward() -> void:
	if g.reward.is_empty():
		return
	var f = D.FLOORS[int(g.night_i)]
	g.draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0d17"))
	var eyebrow: String = String(g.reward.get("eyebrow", ""))
	if eyebrow != "":
		_ctr(g.f_sans, eyebrow, 640.0, 56.0, 12, GOLD)
	_ctr_fit(g.f_display, g.reward.title, 640.0, 110.0, 42, 1120.0, CREAM)
	_ctr(g.f_sans, g.reward.subtitle, 640.0, 145.0, 14, SOFT)
	var options: Array = g.reward.get("options", [])
	for i in range(options.size()):
		if i > 0:
			var xr: float = g._reward_rect(i).position.x - 13.0
			g.draw_line(Vector2(xr, 260.0), Vector2(xr, 528.0), _a(LINE, 0.6), 1.0, true)
		draw_reward_option(i, options[i])
	var is_path: bool = String(g.reward.get("type", "")) == "path"
	# The choices are buttons: no hotkey legend or tutorial copy on top of them.


func _draw_path_reward(i: int, opt: Dictionary, base: Rect2) -> void:
	var x: float = base.position.x
	var y: float = base.position.y
	var w: float = base.size.x
	var accent: Color = opt.color
	var hot: bool = base.has_point(g._mouse()) or (g._keyboard_only() and int(g.reward_focus) == i)
	var rank: int = int(opt.next) - 1
	var actor = D.CHARS[int(g.player.char)]
	g.draw_rect(base, Color("#171a2b") if hot else Color("#10131f"))
	g.draw_rect(Rect2(x, y, w, 2.0), _a(accent, 0.95 if hot else 0.68))
	g.draw_rect(base, _a(accent, 0.74 if hot else 0.30), false, 1.0)
	_text(g.f_sans, "专属戏路  ·  %s" % String(actor.name), x + 24.0, y + 27.0, 11, accent)
	_right(g.f_mono, "进度 %d / 3" % rank, x + w - 24.0, y + 27.0, 11, _a(accent, 0.92))
	# The seal reproduces the same glyph and colour shown on the in-run HUD.
	var seal := Vector2(x + 52.0, y + 72.0)
	g.draw_arc(seal, 27.0, 0.0, TAU, 40, _a(accent, 0.72), 1.3, true)
	g.draw_arc(seal, 31.0, 0.0, TAU, 40, _a(accent, 0.16), 1.0, true)
	_ctr(g.f_display, String(opt.glyph), seal.x, y + 85.0, 34, accent)
	_text_fit(g.f_display, String(opt.title), x + 92.0, y + 68.0, 27, w - 116.0, CREAM)
	_text(g.f_sans, String(opt.tag), x + 92.0, y + 93.0, 12, accent)
	_rule(x + 24.0, x + w - 24.0, y + 116.0, _a(accent, 0.36))
	var lines: Array = _wrapped(String(opt.desc), 14, w - 48.0)
	for li in range(mini(lines.size(), 3)):
		_text(g.f_sans, String(lines[li]), x + 24.0, y + 147.0 + float(li) * 21.0, 14, SOFT)
	# Three pips: filled = already played, hollow bright = the act on offer.
	_text(g.f_sans, "戏路进度", x + 24.0, y + 220.0, 11, MUTED)
	for node in range(3):
		var p := Vector2(x + w - 78.0 + float(node) * 18.0, y + 216.0)
		if node > 0:
			g.draw_line(Vector2(p.x - 14.0, p.y), p, _a(accent, 0.24), 1.0, true)
		if node < rank:
			g.draw_circle(p, 4.0, accent)
		elif node == rank:
			g.draw_arc(p, 4.0, 0.0, TAU, 20, accent, 1.5, true)
			g.draw_circle(p, 1.6, accent)
		else:
			g.draw_arc(p, 4.0, 0.0, TAU, 20, _a(accent, 0.32), 1.1, true)
	var btn := Rect2(x + 24.0, y + 236.0, w - 48.0, 40.0)
	_ghost_button(btn, "选择这条戏路", accent, hot, 15)
	if hot:
		g.draw_rect(base, _a(accent, 0.55), false, 1.0)


func draw_reward_option(i: int, opt: Dictionary) -> void:
	var base: Rect2 = g._reward_rect(i)
	var x: float = base.position.x
	var y: float = base.position.y
	if String(opt.get("kind", "")) == "path":
		_draw_path_reward(i, opt, base)
		return
	var opacity := 1.0
	var accent: Color = GOLD
	var glyph := "？"
	var title := ""
	var kind_line := ""
	var tag := ""
	var desc := ""
	var stat_line := ""
	match String(opt.kind):
		"weapon":
			var w = D.WEAPONS[opt.id]
			accent = w.color
			glyph = WEAPON_GLYPH.get(opt.id, "器")
			title = w.name
			kind_line = "新武器"
			tag = w.tag
			desc = w.desc
			stat_line = "伤害 %.1f  ·  间隔 %.2f 秒  ·  击退 %d" % [float(w.damage), float(w.cooldown), int(w.knock)]
		"scroll":
			var sc = D.SCROLLS[opt.stat]
			accent = sc.color
			glyph = sc.glyph
			title = sc.title
			kind_line = sc.name
			tag = sc.tag
			desc = sc.desc
			stat_line = "目前 %d 张  ·  选择后 %d 张" % [int(g.stats[opt.stat]), int(g.stats[opt.stat]) + 1]
		"trinket":
			accent = opt.get("color", D.POISE_COLOR)
			glyph = opt.glyph
			title = opt.title
			kind_line = "后台杂物"
			tag = opt.tag
			desc = opt.desc
			stat_line = opt.stats
		"shop_heal", "shop_trinket", "leave":
			accent = opt.get("color", GOLD)
			glyph = opt.glyph
			title = opt.title
			kind_line = "茶寮"
			tag = opt.tag
			desc = opt.desc
			stat_line = opt.stats
		"event_path", "event_skill", "event_leave":
			accent = opt.get("color", GOLD)
			glyph = opt.glyph
			title = opt.title
			kind_line = "化妆间"
			tag = opt.tag
			desc = opt.desc
			stat_line = opt.stats
		"skill_swap":
			accent = opt.get("color", D.GUILE_COLOR)
			glyph = opt.glyph
			title = opt.title
			kind_line = "化妆间  ·  换装"
			tag = opt.tag
			desc = opt.desc
			stat_line = opt.stats
		_:
			accent = opt.get("color", D.POISE_COLOR)
			glyph = opt.glyph
			title = opt.title
			kind_line = "休整" if String(opt.kind) == "heal" else "专属武器  ·  本轮调音"
			tag = opt.tag
			desc = opt.desc
			stat_line = opt.stats
	var hot: bool = base.has_point(g._mouse()) or (g._keyboard_only() and int(g.reward_focus) == i)
	if hot:
		g.draw_rect(base, Color("#181a29"))
	# 类别 → 大字 → 名称 → 说明 → 数值 → 动作。字体大小本身就是层级。
	_text(g.f_sans, kind_line, x + 28.0, y + 29.0, 12, accent)
	# These are oversized seal-like glyphs, not prose. Keeping them untranslated
	# avoids English entries such as “Swap” expanding over the card title.
	g.draw_string(g.f_display, Vector2(x + 28.0, y + 84.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, accent)
	_text_fit(g.f_display, title, x + 88.0, y + 76.0, 29, base.size.x - 116.0, CREAM)
	_text(g.f_sans, tag, x + 88.0, y + 99.0, 12, accent.lerp(SOFT, 0.38))
	_rule(x + 28.0, x + base.size.x - 28.0, y + 116.0, _a(accent, 0.32))
	var layout: Dictionary = reward_desc_layout(desc, base.size.x)
	var desc_lines: Array = layout.lines
	for li in range(desc_lines.size()):
		_text(g.f_sans, String(desc_lines[li]), x + 28.0, y + 148.0 + float(li) * float(layout.line_h), int(layout.size), SOFT)
	var stat_y: float = y + float(layout.stat_y)
	var button_y: float = y + float(layout.button_y)
	_text_fit(g.f_sans, stat_line, x + 28.0, stat_y, 12, base.size.x - 56.0, _a(CREAM, 0.93), 10)
	var btn := Rect2(x + 24.0, button_y, base.size.x - 48.0, 38.0)
	_ghost_button(btn, "选择这一项", accent, hot, 15)


func reward_desc_layout(desc: String, card_width: float) -> Dictionary:
	# Reward cards have a fixed 304px height. Chinese skill lines can wrap to
	# three or four lines while the English weapon/trinket prose can be longer;
	# lay out from the actual wrapped line count instead of assuming two lines.
	var max_width: float = card_width - 56.0
	var size := 14
	var lines: Array = _wrapped(desc, size, max_width)
	while lines.size() > 4 and size > 11:
		size -= 1
		lines = _wrapped(desc, size, max_width)
	var line_h := 20.0
	if lines.size() > 1:
		line_h = minf(20.0, (211.0 - 148.0) / float(lines.size() - 1))
	var desc_bottom: float = 148.0 + float(maxi(0, lines.size() - 1)) * line_h
	var stat_y: float = maxf(199.0, desc_bottom + 31.0)
	var button_y: float = minf(254.0, maxf(226.0, stat_y + 27.0))
	return {"lines": lines, "size": size, "line_h": line_h, "stat_y": stat_y, "button_y": button_y}


# ---------- 幕间 / 暂停 / 失败 / 通关 ----------
func draw_stat_row(items: Array, y: float, accent: Color) -> void:
	var slot := 188.0
	var total: float = slot * float(items.size())
	var start: float = (1280.0 - total) * 0.5
	for i in range(items.size()):
		var cx: float = start + float(i) * slot + slot * 0.5
		if i > 0:
			var lx: float = start + float(i) * slot
			g.draw_line(Vector2(lx, y - 25.0), Vector2(lx, y + 27.0), _a(LINE, 0.9), 1.0, true)
		_ctr(g.f_display, str(items[i][0]), cx, y, 32, CREAM)
		_ctr(g.f_sans, str(items[i][1]), cx, y + 22.0, 12, MUTED)


func draw_path_summary(cx: float, y: float, size: int = 13) -> void:
	# Compact legacy-style summary for results screens: name + acts completed.
	var paths: Dictionary = g.player.get("paths", {})
	var labels: Array = []
	var colors: Array = []
	var widths: Array = []
	var gap := 24.0
	var total := -gap
	for def in D.ACTOR_PATHS.get(int(g.player.char), []):
		var rank: int = int(paths.get(String(def.id), 0))
		var label: String = String(def.name) + ("  —" if rank == 0 else "  %d / 3" % rank)
		var ww: float = _tw(g.f_sans, label, size)
		labels.append(label)
		colors.append(def.color if rank > 0 else MUTED)
		widths.append(ww)
		total += ww + gap
	var px: float = cx - total * 0.5
	for i in range(labels.size()):
		if i > 0:
			_ctr(g.f_sans, "·", px - gap * 0.5, y, size, _a(MUTED, 0.55))
		_text(g.f_sans, String(labels[i]), px, y, size, colors[i])
		px += float(widths[i]) + gap


func draw_curtain() -> void:
	var f = D.FLOORS[int(g.night_i)]
	var nextf = D.FLOORS[int(g.run_nights[mini(int(g.floor_i) + 1, g.run_nights.size() - 1)])]
	g.draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0d17"))
	_ctr(g.f_sans, "%s落幕" % D.night_label(int(g.floor_i)), 640.0, 76.0, 14, f.accent2)
	_ctr(g.f_display, "大幕暂落", 640.0, 154.0, 62, CREAM)
	_ctr(g.f_sans, "「%s」已经退场。" % D.BOSSES[int(g.night_i)].big.name, 640.0, 190.0, 14, SOFT)
	_ctr(g.f_display, "%s  ·  %s" % [D.night_label(int(g.floor_i) + 1), nextf.title], 640.0, 266.0, 36, nextf.accent2)
	_ctr(g.f_sans, nextf.tagline, 640.0, 300.0, 14, SOFT)
	_rule(360.0, 920.0, 326.0, _a(GOLD, 0.22))
	draw_stat_row([
		[str(int(g.run_stats.kills)), "击倒"],
		[g._fmt_time(float(g.run_stats.time)), "用时"],
		[str(int(g.run_stats.get("paths_taken", 0))), "戏路"],
		[str(int(g.run_stats.hits_taken)), "受伤次数"],
	], 380.0, f.accent2)
	var c = D.CHARS[int(g.player.char)]
	var ww = D.WEAPONS[g.player.weapon]
	_ctr(g.f_sans, "%s  ·  %s       %s      生命 %d / %d" % [c.name, c.role, ww.name, int(round(float(g.player.hp))), int(round(float(g.player.max_hp)))],
		640.0, 454.0, 15, CREAM)
	draw_path_summary(640.0, 491.0, 14)
	var hot: bool = CURTAIN_BUTTON.has_point(g._mouse()) or g._keyboard_only()
	_button(CURTAIN_BUTTON, "进入%s" % D.night_label(int(g.floor_i) + 1), nextf.accent, Color("#121019"), hot, 17)


func draw_pause() -> void:
	var f = D.FLOORS[int(g.night_i)]
	g.draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0d17"))
	_ctr(g.f_display, "暂停", 640.0, 222.0, 54, CREAM)
	_ctr(g.f_sans, "%s  ·  %s  ·  第 %d / %d 场" % [D.night_label(int(g.floor_i)), f.title, int(g.room_i) + 1, g.floor_map.size()],
		640.0, 266.0, 14, SOFT)
	var keyboard: bool = g._keyboard_only()
	var focus: int = int(g.pause_focus)
	var hot1: bool = PAUSE_RESUME.has_point(g._mouse()) or (keyboard and focus == 0)
	_button(PAUSE_RESUME, "继续", Color("#e8b96f"), Color("#1b1219"), hot1, 18)
	_ghost_button(PAUSE_SETTINGS, "设置", GOLD, PAUSE_SETTINGS.has_point(g._mouse()) or (keyboard and focus == 1), 15)
	_ghost_button(PAUSE_QUIT, "保存进度并回标题", SOFT, PAUSE_QUIT.has_point(g._mouse()) or (keyboard and focus == 2), 14)
	_ghost_button(PAUSE_ABANDON, "按当前进度结算并回大厅", GOLD, PAUSE_ABANDON.has_point(g._mouse()) or (keyboard and focus == 3), 13)
	_ctr(g.f_sans, "↑ / ↓ 选择    Enter 确认    Esc 返回战斗", 640.0, 602.0, 12, MUTED)


func draw_dead() -> void:
	var f = D.FLOORS[int(g.night_i)]
	var c = D.CHARS[int(g.player.char)]
	var ww = D.WEAPONS[g.player.weapon]
	g.draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0d17"))
	_ctr(g.f_sans, "演出中止", 640.0, 74.0, 14, D.ROSE)
	_ctr(g.f_display, "这一场，没演完。", 640.0, 148.0, 56, CREAM)
	_ctr(g.f_sans, "%s  ·  %s      倒在  %s · %s · %s" % [c.name, c.role, D.night_label(int(g.floor_i)), f.title, f.rooms[int(g.room_i)]],
		640.0, 184.0, 14, SOFT)
	_ctr(g.f_sans, "%s    第 %d / %d 场" % [D.night_label(int(g.floor_i)), int(g.room_i) + 1, g.floor_map.size()],
		640.0, 211.0, 12, MUTED)
	draw_stat_row([
		[str(int(g.run_stats.kills)), "击倒"],
		[str(int(g.run_stats.rooms_cleared)), "通过场次"],
		[g._fmt_time(float(g.run_stats.time)), "用时"],
		[str(int(g.run_stats.get("paths_taken", 0))), "选定戏路"],
	], 286.0, D.ROSE)
	_rule(330.0, 950.0, 348.0, _a(GOLD, 0.22))
	_ctr(g.f_display, "%s  ·  %s" % [c.name, ww.name], 640.0, 396.0, 30, CREAM)
	draw_path_summary(640.0, 434.0, 14)
	_ctr(g.f_sans, "本次获得 %d 枚升级碎片" % int(g.run_shard_gain), 640.0, 500.0, 14, GOLD)
	var hot: bool = DEAD_BUTTON.has_point(g._mouse()) or g._keyboard_only()
	_button(DEAD_BUTTON, "回到后台", Color("#e8b96f"), Color("#1b1219"), hot, 18)


func draw_victory() -> void:
	var c = D.CHARS[int(g.player.char)]
	var ww = D.WEAPONS[g.player.weapon]
	g.draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0d17"))
	_ctr(g.f_sans, "三夜已谢", 640.0, 70.0, 14, GOLD)
	_ctr(g.f_display, "灯还亮着", 640.0, 142.0, 64, GOLD)
	_ctr(g.f_display, "你把自己演回来了", 640.0, 186.0, 24, CREAM)
	_rule(390.0, 890.0, 208.0, _a(GOLD, 0.3))
	var route: Array = []
	for n in g.run_nights:
		route.append(String(D.FLOORS[int(n)].title))
	_ctr(g.f_sans, "  →  ".join(PackedStringArray(route)) + "  ·  三夜谢幕", 640.0, 233.0, 13, SOFT)
	draw_stat_row([
		[str(int(g.run_stats.kills)), "击倒"],
		[g._fmt_time(float(g.run_stats.time)), "用时"],
		[str(int(g.run_stats.get("paths_taken", 0))), "戏路"],
		[str(int(g.run_stats.hits_taken)), "受伤次数"],
	], 300.0, GOLD)
	_rule(330.0, 950.0, 360.0, _a(GOLD, 0.22))
	_ctr(g.f_display, "%s  ·  %s" % [c.name, c.role], 640.0, 412.0, 32, CREAM)
	_ctr(g.f_sans, "搭档  %s" % ww.name, 640.0, 442.0, 14, SOFT)
	draw_path_summary(640.0, 481.0, 15)
	_ctr(g.f_display, "「谢幕不是结束，是下一次登台的暗号。」", 640.0, 543.0, 18, GOLD)
	_ctr(g.f_sans, "本次获得 %d 枚升级碎片" % int(g.run_shard_gain), 640.0, 570.0, 13, GOLD)
	var hot: bool = VICTORY_BUTTON.has_point(g._mouse()) or g._keyboard_only()
	_button(VICTORY_BUTTON, "回到后台", Color("#e8bd72"), Color("#1b1219"), hot, 18)


# ---------- connected maps (the graph version replaces the old linear rows) ----------
func _graph_bounds() -> Dictionary:
	var lo := Vector2i(99, 99)
	var hi := Vector2i(-99, -99)
	for point in g.floor_map:
		lo.x = mini(lo.x, point.x)
		lo.y = mini(lo.y, point.y)
		hi.x = maxi(hi.x, point.x)
		hi.y = maxi(hi.y, point.y)
	return {"lo": lo, "hi": hi}


func _link_color(i: int, j: int, on_map: bool = false) -> Color:
	var f = D.FLOORS[int(g.night_i)]
	var ai: bool = g.room_visited.has(i)
	var aj: bool = g.room_visited.has(j)
	if ai and aj:
		return _a(GOLD, 0.6)
	if i == int(g.room_i) or j == int(g.room_i):
		if bool(g.room_active):
			return _a(f.accent, 0.38 if on_map else 0.46)
		return _a(f.accent2, 0.92 if on_map else 0.82)
	return _a(LINE, 0.95)


func draw_minimap_graph() -> void:
	if g.player.is_empty() or g.floor_map.is_empty():
		return
	var f = D.FLOORS[int(g.night_i)]
	var panel := Rect2(960.0, 92.0, 292.0, 212.0)
	_solid(panel, _a(INK, 0.95), 4, _a(LINE, 0.9))
	var explored_text: String = "探索 %d / %d" % [g.room_visited.size(), g.floor_map.size()]
	var explored_w: float = _tw(g.f_mono, explored_text, 11)
	_right(g.f_mono, explored_text, 1238.0, 112.0, 11, MUTED)
	_text_fit(g.f_sans, "本夜地图 · " + str(g.map_name), 976.0, 112.0, 12, 262.0 - explored_w - 12.0, SOFT, 9)
	_rule(976.0, 1236.0, 120.0, _a(LINE, 0.72))
	var b := _graph_bounds()
	var lo: Vector2i = b.lo
	var hi: Vector2i = b.hi
	var cell := 22.0
	var span := Vector2(hi - lo) * cell
	var origin := Vector2(panel.position.x + (panel.size.x - span.x) * 0.5, 179.0 - span.y * 0.5)
	var n: int = g.floor_map.size()
	for i in range(n):
		for jj in g.room_graph.get(i, []):
			var j := int(jj)
			if j <= i:
				continue
			var pa := origin + Vector2(g.floor_map[i] - lo) * cell
			var pb := origin + Vector2(g.floor_map[j] - lo) * cell
			g.draw_line(pa, pb, _link_color(i, j), 2.2 if (i == int(g.room_i) or j == int(g.room_i)) else 1.5, true)
	for i in range(n):
		var pos := origin + Vector2(g.floor_map[i] - lo) * cell
		var here: bool = i == int(g.room_i)
		var known: bool = g.room_visited.has(i)
		var optional: bool = bool(g.room_optional.get(i, false))
		var rad := 8.5 if here else 6.3
		if here:
			g.draw_circle(pos, rad, f.accent2)
		elif known:
			g.draw_circle(pos, rad, f.accent)
		else:
			g.draw_circle(pos, rad, Color("#202236"))
		if optional:
			g.draw_arc(pos, rad + 2.0, 0.0, TAU, 18, _a(MUTED, 0.7), 0.9, true)
		if here:
			g.draw_arc(pos, rad + 4.0, 0.0, TAU, 24, _a(CREAM, 0.72), 1.0, true)
		var node_col: Color = Color("#171421") if (here or known) else SOFT
		_ctr(g.f_mono, str(i + 1), pos.x, pos.y + 3.0, 8, node_col)
	# A compact legend whose spacing follows the active language's text width.
	var legend_x: float = panel.position.x + 16.0
	_ctr(g.f_mono, "—", legend_x + 4.0, 279.0, 10, GOLD)
	legend_x += 20.0
	_text(g.f_sans, "已走通", legend_x, 279.0, 10, MUTED)
	legend_x += _tw(g.f_sans, "已走通", 10) + 15.0
	g.draw_arc(Vector2(legend_x + 4.5, 275.0), 4.5, 0.0, TAU, 14, _a(MUTED, 0.7), 1.0, true)
	legend_x += 14.0
	_text(g.f_sans, "可选支路", legend_x, 279.0, 10, MUTED)


func draw_room_routes_graph() -> void:
	if g.player.is_empty() or g.floor_map.is_empty():
		return
	var f = D.FLOORS[int(g.night_i)]
	for link in g._room_links():
		var d: Vector2i = link.dir
		var arrow := "→"
		var x := 1232.0
		var y := 379.0
		var align := "right"
		if d == Vector2i(-1, 0):
			arrow = "←"
			x = 48.0
			align = "left"
		elif d == Vector2i(0, -1):
			arrow = "↑"
			x = 640.0
			y = 163.0
			align = "center"
		elif d == Vector2i(0, 1):
			arrow = "↓"
			x = 640.0
			y = 654.0
			align = "center"
		var idx: int = int(link.idx)
		var word: String = "返回" if g.room_visited.has(idx) and idx != int(g.room_i) else "通往"
		var tail: String = "  ·  清场后放行" if bool(link.locked) else ""
		var label: String = "%s  %s · 第 %d 场%s" % [arrow, word, idx + 1, tail]
		var col: Color = D.ROSE if bool(link.locked) else f.accent2
		var tw: float = _tw(g.f_sans, label, 12)
		var bx: float = x if align == "left" else (x - tw if align == "right" else x - tw * 0.5)
		g.draw_rect(Rect2(bx - 7.0, y - 15.0, tw + 14.0, 21.0), _a(INK, 0.82))
		_text(g.f_sans, label, bx, y, 12, col)


func draw_big_map_graph() -> void:
	var f = D.FLOORS[int(g.night_i)]
	g.draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0d17"))
	_ctr(g.f_display, "%s  ·  %s" % [D.night_label(int(g.floor_i)), f.title], 640.0, 85.0, 40, CREAM)
	_ctr(g.f_sans, "本夜地图「%s」  ·  每一格是一间相连的戏台，岔路可以绕开，也可以回头再走" % g.map_name,
		640.0, 118.0, 14, SOFT)
	_rule(262.0, 1018.0, 139.0, _a(GOLD, 0.24))
	var b := _graph_bounds()
	var lo: Vector2i = b.lo
	var hi: Vector2i = b.hi
	var nx: int = maxi(1, hi.x - lo.x)
	var ny: int = maxi(1, hi.y - lo.y)
	var cell_x: float = minf(128.0, 548.0 / float(nx))
	var cell_y: float = minf(82.0, 342.0 / float(ny))
	var span := Vector2(float(nx) * cell_x, float(ny) * cell_y)
	var origin := Vector2(640.0 - span.x * 0.5, 363.0 - span.y * 0.5)
	var n: int = g.floor_map.size()
	for i in range(n):
		for jj in g.room_graph.get(i, []):
			var j := int(jj)
			if j <= i:
				continue
			var pa := origin + Vector2(g.floor_map[i] - lo) * Vector2(cell_x, cell_y)
			var pb := origin + Vector2(g.floor_map[j] - lo) * Vector2(cell_x, cell_y)
			var live: bool = i == int(g.room_i) or j == int(g.room_i)
			g.draw_line(pa, pb, _link_color(i, j, true), 3.0 if live and not bool(g.room_active) else 2.0, true)
	for i in range(n):
		var pos := origin + Vector2(g.floor_map[i] - lo) * Vector2(cell_x, cell_y)
		var here: bool = i == int(g.room_i)
		var known: bool = g.room_visited.has(i)
		var optional: bool = bool(g.room_optional.get(i, false))
		var rad: float = 21.0 if here else 18.0
		var fill := Color("#191b2b")
		var fg := SOFT
		if here:
			fill = f.accent2
			fg = Color("#171322")
		elif known:
			fill = f.accent.darkened(0.06)
			fg = Color("#14121f")
		g.draw_circle(pos, rad, fill)
		if optional:
			g.draw_arc(pos, rad + 3.5, 0.0, TAU, 28, _a(MUTED, 0.68), 1.15, true)
		if here:
			g.draw_arc(pos, rad + 5.8, 0.0, TAU, 36, _a(CREAM, 0.8), 1.2, true)
		_ctr(g.f_display, str(i + 1), pos.x, pos.y + 6.0, 17, fg)
		var note := "尚未进入"
		var note_col: Color = MUTED
		if here:
			note = "当前 · 战斗中" if bool(g.room_active) else "当前 · 已清空"
			note_col = f.accent2
		elif known:
			note = "已肃清"
		elif optional:
			note = "可选支路"
		_ctr(g.f_sans, note, pos.x, pos.y + rad + 18.0, 11, note_col)
	_rule(262.0, 1018.0, 614.0, _a(LINE, 0.9))
	var cleared_now: int = g.room_visited.size() - (1 if bool(g.room_active) else 0)
	_ctr(g.f_sans, "已肃清 %d / %d 间    ·    可选支路 %d 间" % [cleared_now, n, g.room_optional.values().count(true)],
		640.0, 642.0, 14, SOFT)


# ---------- character sheet opened with C ----------
func stats_left_layout(ci: int) -> Dictionary:
	# English names/sentences run longer than Chinese. Keep the normal airy
	# rhythm when it fits, and tighten line spacing only for the actors whose
	# passive + skill block would cross the 678 px divider.
	var c: Dictionary = D.CHARS[ci]
	var sk: Dictionary = g._equipped_skill(ci)
	var passive_lines: Array = _wrapped(String(c.passive_text), 13, 304.0)
	var skill_lines: Array = _wrapped(String(sk.line), 13, 304.0)
	var detail_text: String = "基础冷却 %.1f 秒" % float(sk.cd)
	if bool(sk.get("passive", false)):
		detail_text += "  ·  被动效果"
	var detail_lines: Array = _wrapped(detail_text, 11, 304.0)
	var regular_bottom: float = 496.0 + 23.0 + float(passive_lines.size()) * 18.0 + 12.0 + 23.0 + float(skill_lines.size()) * 18.0 + 3.0 + float(maxi(detail_lines.size() - 1, 0)) * 16.0 + 14.0
	var compact: bool = I18N.lang() == I18N.LANG_EN and regular_bottom > 674.0
	var start_y: float = 490.0 if compact else 496.0
	var header_gap: float = 21.0 if compact else 23.0
	var passive_step: float = 17.0 if compact else 18.0
	var section_gap: float = 9.0 if compact else 12.0
	var skill_step: float = 17.0 if compact else 18.0
	var detail_gap: float = 1.0 if compact else 3.0
	var detail_step: float = 15.0 if compact else 16.0
	var skill_y: float = start_y + header_gap + float(passive_lines.size()) * passive_step + section_gap
	var detail_y: float = skill_y + header_gap + float(skill_lines.size()) * skill_step + detail_gap
	var bottom: float = detail_y + float(maxi(detail_lines.size() - 1, 0)) * detail_step + 14.0
	return {
		"passive_lines": passive_lines, "skill_lines": skill_lines, "detail_lines": detail_lines,
		"start_y": start_y, "header_gap": header_gap, "passive_step": passive_step,
		"section_gap": section_gap, "skill_step": skill_step, "detail_gap": detail_gap,
		"detail_step": detail_step, "bottom": bottom, "compact": compact,
	}


func draw_stats_panel() -> void:
	if g.player.is_empty():
		return
	var f = D.FLOORS[int(g.night_i)]
	var p = g.player
	var ci: int = int(p.char)
	var c = D.CHARS[ci]
	var w = D.WEAPONS[p.weapon]
	var paths: Dictionary = p.get("paths", {})
	var actor_paths: Array = D.ACTOR_PATHS.get(ci, [])
	g.draw_rect(Rect2(0, 0, 1280, 720), _a(INK, 0.982))
	_text(g.f_display, "演员属性", 64.0, 78.0, 42, CREAM)
	_right(g.f_sans, "%s / %s 返回战斗" % [g._key_name("stats"), g._key_name("pause")], 1216.0, 79.0, 13, SOFT)
	_rule(64.0, 1216.0, 120.0, _a(GOLD, 0.32))

	# 左栏：定妆照与人物底子。画像是本轮演出里的小传，不是另加的导航卡。
	_draw_actor_identity(c, 198.0, 193.0, 382.0)
	var pic_w := 268.0
	_draw_portrait(ci, Rect2(82.0, 212.0, pic_w, portrait_height(pic_w)), c.accent)
	var left_layout: Dictionary = stats_left_layout(ci)
	var passive_lines: Array = left_layout.passive_lines
	var skill_lines: Array = left_layout.skill_lines
	var detail_lines: Array = left_layout.detail_lines
	var ly: float = float(left_layout.start_y)
	_text(g.f_sans, "被动  ·  " + c.passive_name, 64.0, ly, 14, c.accent)
	for i in range(passive_lines.size()):
		_text(g.f_sans, String(passive_lines[i]), 64.0, ly + float(left_layout.header_gap) + float(i) * float(left_layout.passive_step), 13, BODY)
	ly += float(left_layout.header_gap) + float(passive_lines.size()) * float(left_layout.passive_step) + float(left_layout.section_gap)
	var sk = g._equipped_skill(ci)
	_text(g.f_sans, "右键技能  ·  " + String(sk.name), 64.0, ly, 14, GOLD)
	for i in range(skill_lines.size()):
		_text(g.f_sans, String(skill_lines[i]), 64.0, ly + float(left_layout.header_gap) + float(i) * float(left_layout.skill_step), 13, BODY)
	var dy: float = ly + float(left_layout.header_gap) + float(skill_lines.size()) * float(left_layout.skill_step) + float(left_layout.detail_gap)
	for i in range(detail_lines.size()):
		_text(g.f_sans, String(detail_lines[i]), 64.0, dy + float(i) * float(left_layout.detail_step), 12, c.accent)

	# 中栏：当前面板。基础值与本轮调音后的实值并陈列出来。
	g.draw_line(Vector2(388.0, 148.0), Vector2(388.0, 678.0), _a(LINE, 0.78), 1.0, true)
	_text(g.f_sans, "生命", 426.0, 158.0, 14, SOFT)
	_text(g.f_display, "%d / %d" % [int(round(float(p.hp))), int(round(float(p.max_hp)))], 426.0, 226.0, 36, CREAM)
	var hp_ratio: float = clampf(float(p.hp) / maxf(float(p.max_hp), 1.0), 0.0, 1.0)
	_solid(Rect2(426.0, 238.0, 312.0, 6.0), Color("#242638"), 3)
	if hp_ratio > 0.0:
		_solid(Rect2(426.0, 238.0, 312.0 * hp_ratio, 6.0), D.ROSE if hp_ratio < 0.3 else GOLD, 3)
	_text(g.f_sans, "武器  ·  " + String(w.school), 426.0, 298.0, 14, w.color)
	_text_fit(g.f_display, w.name, 426.0, 334.0, 30, 312.0, CREAM, 22)
	_text(g.f_sans, String(w.tag), 426.0, 358.0, 13, SOFT)

	var rows := [
		["普通攻击伤害", "%.1f" % float(w.damage), "%.1f" % float(g._weapon_damage(w))],
		["攻击间隔", "%.2f 秒" % float(w.cooldown), "%.2f 秒" % float(g._weapon_cd(w))],
		["击退力", "%d" % int(w.knock), "%d" % int(round(float(g._weapon_knock(w))))],
	]
	if float(w.get("speed", 0.0)) > 0.0:
		rows.append(["弹道速度", "%.0f" % float(w.speed), "%.0f" % float(g._weapon_speed(w))])
	var move_now: int = int(round(float(c.speed) * (1.0 + 0.03 * float(g._char_level(ci) - 1))))
	rows.append(["移动速度", "%d" % int(c.speed), "%d" % move_now])
	var ry := 402.0
	for row in rows:
		var changed: bool = String(row[1]) != String(row[2])
		_text(g.f_sans, row[0], 426.0, ry, 14, BODY)
		_right(g.f_mono, row[1], 648.0, ry, 13, SOFT)
		_text(g.f_mono, "→", 666.0, ry, 13, MUTED)
		_right(g.f_mono, row[2], 738.0, ry, 16, GOLD if changed else CREAM)
		_rule(426.0, 738.0, ry + 9.0, _a(LINE, 0.45))
		ry += 33.0
	_draw_stats_collection()


func stats_row_rect(tab: int, row: int) -> Rect2:
	return Rect2(826.0, 206.0 + float(row) * (44.0 if tab == 0 else 39.0), 390.0, 38.0 if tab == 0 else 35.0)


func stats_page_rect(step: int) -> Rect2:
	return Rect2(826.0 if step < 0 else 1116.0, 446.0, 100.0, 30.0)


func stats_hit(pos: Vector2) -> Dictionary:
	for tab in range(STATS_TABS.size()):
		if (STATS_TABS[tab] as Rect2).has_point(pos):
			return {"tab": tab}
	var count: int = g._stats_count()
	var page: int = int(g.stats_focus / STATS_PAGE_SIZE) if int(g.stats_tab) == 1 else 0
	var first: int = page * STATS_PAGE_SIZE
	var rows: int = mini(STATS_PAGE_SIZE, count - first) if int(g.stats_tab) == 1 else count
	for row in range(maxi(0, rows)):
		if stats_row_rect(int(g.stats_tab), row).has_point(pos):
			return {"focus": first + row}
	if int(g.stats_tab) == 1 and count > STATS_PAGE_SIZE:
		for step in [-1, 1]:
			if stats_page_rect(step).has_point(pos):
				return {"step": step}
	return {}


func _draw_stats_collection() -> void:
	g.draw_line(Vector2(800.0, 142.0), Vector2(800.0, 678.0), _a(LINE, 0.78), 1.0, true)
	var labels := ["本轮戏路", "后台杂物"]
	for tab in range(2):
		var rect: Rect2 = STATS_TABS[tab]
		_ghost_button(rect, labels[tab], GOLD if tab == int(g.stats_tab) else MUTED, tab == int(g.stats_tab), 15)
	if int(g.stats_tab) == 0:
		_draw_stats_paths()
	else:
		_draw_stats_trinkets()
	_text(g.f_sans, "←→ 切换栏目  ·  ↑↓ 选择", 826.0, 701.0, 11, MUTED)


func _draw_stats_paths() -> void:
	var p = g.player
	var paths: Dictionary = p.get("paths", {})
	var defs: Array = D.ACTOR_PATHS.get(int(p.char), [])
	if defs.is_empty():
		return
	var focus: int = clampi(int(g.stats_focus), 0, defs.size() - 1)
	for i in range(defs.size()):
		var def: Dictionary = defs[i]
		var rect: Rect2 = stats_row_rect(0, i)
		var rank: int = int(paths.get(String(def.id), 0))
		var accent: Color = def.color
		_solid(rect, Color("#202033") if i == focus else INK, 4, _a(accent, 0.75 if i == focus else 0.25))
		_text(g.f_display, String(def.glyph), rect.position.x + 10.0, rect.position.y + 27.0, 22, accent)
		_text_fit(g.f_sans, String(def.name), rect.position.x + 44.0, rect.position.y + 25.0, 16, 250.0, CREAM, 12)
		_right(g.f_mono, "%d / 3" % rank, rect.end.x - 12.0, rect.position.y + 25.0, 13, accent)
	_rule(826.0, 1216.0, 350.0, _a(LINE, 0.8))
	var selected: Dictionary = defs[focus]
	var selected_rank: int = int(paths.get(String(selected.id), 0))
	var fs := 13
	var lines_by_tier: Array = []
	while true:
		lines_by_tier.clear()
		var height := 0.0
		for tier in selected.levels:
			var lines: Array = _wrapped(String(tier.desc), fs, 370.0)
			lines_by_tier.append(lines)
			height += 23.0 + float(lines.size()) * float(fs + 4) + 8.0
		if height <= 305.0 or fs <= 10:
			break
		fs -= 1
	var y := 374.0
	for i in range(selected.levels.size()):
		var tier: Dictionary = selected.levels[i]
		var earned: bool = i < selected_rank
		_text_fit(g.f_sans, String(tier.name), 826.0, y, 15, 390.0, selected.color if earned else SOFT, 11)
		y += 20.0
		for line in lines_by_tier[i]:
			_text(g.f_sans, String(line), 838.0, y, fs, BODY if earned else MUTED)
			y += float(fs + 4)
		y += 11.0


func _draw_stats_trinkets() -> void:
	var owned: Array = g.player.get("trinkets", [])
	if owned.is_empty():
		_text(g.f_sans, "尚未获得杂物", 826.0, 232.0, 16, SOFT)
		return
	var focus: int = clampi(int(g.stats_focus), 0, owned.size() - 1)
	var page: int = int(focus / STATS_PAGE_SIZE)
	var first: int = page * STATS_PAGE_SIZE
	for i in range(first, mini(first + STATS_PAGE_SIZE, owned.size())):
		var def: Dictionary = D.trinket(String(owned[i]))
		if def.is_empty():
			continue
		var rect: Rect2 = stats_row_rect(1, i - first)
		var accent: Color = def.color
		_solid(rect, Color("#202033") if i == focus else INK, 4, _a(accent, 0.75 if i == focus else 0.25))
		_text(g.f_display, String(def.glyph), rect.position.x + 10.0, rect.position.y + 25.0, 20, accent)
		_text_fit(g.f_sans, String(def.name), rect.position.x + 44.0, rect.position.y + 23.0, 15, 330.0, CREAM, 11)
	if owned.size() > STATS_PAGE_SIZE:
		_ghost_button(stats_page_rect(-1), "上一页", MUTED, false, 12)
		_ghost_button(stats_page_rect(1), "下一页", MUTED, false, 12)
		_ctr(g.f_mono, "%d / %d" % [page + 1, int((owned.size() - 1) / STATS_PAGE_SIZE) + 1], 1020.0, 467.0, 12, SOFT)
	_rule(826.0, 1216.0, 489.0, _a(LINE, 0.8))
	var selected: Dictionary = D.trinket(String(owned[focus]))
	if selected.is_empty():
		return
	_text_fit(g.f_sans, String(selected.name), 826.0, 520.0, 18, 390.0, selected.color, 12)
	_text(g.f_sans, String(selected.tag), 826.0, 546.0, 12, SOFT)
	var y := 572.0
	for line in _wrapped(String(selected.desc), 14, 380.0):
		_text(g.f_sans, String(line), 826.0, y, 14, BODY)
		y += 20.0


func _draw_actor_identity(c: Dictionary, name_y: float, sub_y: float, right_edge: float) -> void:
	var name_size: int = _fit_size(g.f_display, String(c.name), 48, 180.0, 30)
	_text(g.f_display, String(c.name), 64.0, name_y, name_size, CREAM)
	var sub_x: float = 64.0 + _tw(g.f_display, String(c.name), name_size) + 14.0
	var subtitle: String = String(c.english) if I18N.lang() == I18N.LANG_EN else "%s  ·  %s" % [String(c.role), String(c.english)]
	_text_fit(g.f_sans, subtitle, sub_x, sub_y, 12, maxf(40.0, right_edge - sub_x), c.accent, 9)


func _path_tier_text(name: String, desc: String) -> String:
	# Translate the two fields before joining them. Passing mixed Chinese/English
	# text through the fragment scanner can match short pieces inside a longer
	# sentence and leave half-translated output.
	var en: bool = I18N.lang() == I18N.LANG_EN
	return ("[%s] %s" if en else "【%s】%s") % [I18N.t(name), I18N.t(desc)]


func _wrapped(text: String, size: int, max_width: float) -> Array:
	text = I18N.t(text)
	var out: Array = []
	var token_rx := RegEx.new()
	token_rx.compile("[A-Za-z0-9]+(?:[.][0-9A-Za-z]+)*[%]?|.")
	for paragraph in text.split("\n"):
		var cur := ""
		for found in token_rx.search_all(paragraph):
			var ch: String = found.get_string()
			if cur != "" and _tw(g.f_sans, cur + ch, size) > max_width:
				if "。，、；：？！）」』】.,;:!?".contains(ch):
					# Keep closing punctuation attached without allowing the final
					# glyph to poke past a fixed card edge. Move the preceding token
					# character down with it when necessary.
					if cur.length() > 1:
						out.append(cur.left(cur.length() - 1).strip_edges())
						cur = cur.right(1) + ch
					else:
						out.append(cur + ch)
						cur = ""
				else:
					out.append(cur.strip_edges())
					cur = "" if ch == " " else ch
			else:
				if cur != "" or ch != " ":
					cur += ch
		if cur != "":
			out.append(cur.strip_edges())
	return out


func draw_title() -> void:
	if bool(g.boss_lab_open):
		_draw_boss_lab_select()
		return
	g.draw_rect(Rect2(0, 0, 1280, 720), INK)
	_text_fit(g.f_display, "LAST ENCORE", 70.0, 104.0, 24, 680.0, GOLD)
	_text_fit(g.f_display, "终场铃", 62.0, 250.0, 126, 680.0, CREAM, 24)
	_rule(70.0, 505.0, 275.0, _a(GOLD, 0.55))
	_text(g.f_sans, "把今晚，再演一遍。", 70.0, 332.0, 30, CREAM)
	if g._keyboard_only():
		_text(g.f_sans, "%s%s%s%s 移动 / 瞄准    %s 攻击    %s 技能    %s 闪步" % [
			g._key_name("move_up"), g._key_name("move_left"), g._key_name("move_down"), g._key_name("move_right"),
			g._key_name("attack"), g._key_name("skill"), g._key_name("dash")], 70.0, 666.0, 13, SOFT)
	else:
		_text(g.f_sans, "%s%s%s%s 移动    左键攻击    右键技能    %s 闪步" % [g._key_name("move_up"), g._key_name("move_left"), g._key_name("move_down"), g._key_name("move_right"), g._key_name("dash")], 70.0, 666.0, 13, SOFT)
	# Archive summary is plain text, not a badge or live status.
	var has_save: bool = FileAccess.file_exists(g.SAVE_PATH)
	_text(g.f_sans, "戏班档案", 820.0, 120.0, 13, MUTED)
	if has_save:
		_text(g.f_display, "%d 枚碎片" % int(g.profile.get("shards", 0)), 820.0, 164.0, 28, GOLD)
		_text(g.f_sans, "已登场 %d 次  ·  通关 %d 次" % [int(g.profile.get("runs", 0)), int(g.profile.get("wins", 0))], 820.0, 190.0, 13, SOFT)
		if not String(g.profile.get("run", "")).is_empty():
			_text(g.f_sans, "有一场尚未演完的戏，可以继续。", 820.0, 216.0, 13, GOLD)
	else:
		_text(g.f_display, "还没有开场", 820.0, 164.0, 28, SOFT)
	_rule(820.0, 1180.0, 250.0, _a(LINE, 0.85))
	var keyboard: bool = g._keyboard_only()
	var focus: int = int(g.menu_focus)
	var hot_c: bool = TITLE_CONTINUE.has_point(g._mouse()) or (keyboard and focus == 0)
	_button(TITLE_CONTINUE, "读取存档" if has_save else "暂无存档",
		GOLD if has_save else Color("#222435"), Color("#18131b") if has_save else MUTED, hot_c, 17)
	var hot_n: bool = TITLE_NEW.has_point(g._mouse()) or (keyboard and focus == 1)
	if bool(g.title_confirm_new):
		_ghost_button(TITLE_NEW, "再点一次 · 确认覆盖存档", D.ROSE, hot_n, 15)
	else:
		_ghost_button(TITLE_NEW, "开始新游戏", GOLD, hot_n, 16)
	var hot_s: bool = TITLE_SETTINGS.has_point(g._mouse()) or (keyboard and focus == 2)
	_ghost_button(TITLE_SETTINGS, "设置", SOFT, hot_s, 15)
	var hot_lab: bool = TITLE_BOSS_LAB.has_point(g._mouse()) or (keyboard and focus == 3)
	_ghost_button(TITLE_BOSS_LAB, "Boss 试招", GOLD, hot_lab, 15)
	var hot_q: bool = TITLE_QUIT.has_point(g._mouse()) or (keyboard and focus == 4)
	_ghost_button(TITLE_QUIT, "退出游戏", MUTED, hot_q, 14)
	_ghost_button(TITLE_DEV, "全解锁（开发）", GOLD, TITLE_DEV.has_point(g._mouse()) or (keyboard and focus == 5), 12)
	if keyboard:
		_ctr(g.f_sans, "↑ / ↓ 选择    Enter 确认", 640.0, 694.0, 12, _a(SOFT, 0.72))
	if not String(g.lobby_msg).is_empty():
		_text(g.f_sans, String(g.lobby_msg), 820.0, 652.0, 12, GOLD)
	_right(g.f_mono, "v1.18  /  LAST ENCORE", 1216.0, 696.0, 10, _a(MUTED, 0.55))


func boss_lab_card_rect(i: int) -> Rect2:
	return Rect2(64.0 + float(i % 4) * 288.0, 202.0 + float(i / 4) * 184.0, 272.0, 162.0)


func _draw_boss_lab_select() -> void:
	g.draw_rect(Rect2(0, 0, 1280, 720), INK)
	_text(g.f_display, "Boss 试招", 64.0, 82.0, 46, CREAM)
	_text(g.f_sans, "选一场场主，直接看专属大招。每次重播都会从起势开始。", 64.0, 118.0, 15, SOFT)
	_right(g.f_display, "阿拍 · 试招无敌", 1216.0, 76.0, 21, GOLD)
	_right(g.f_sans, "固定角色 · 受击不掉血", 1216.0, 108.0, 13, MUTED)
	_rule(64.0, 1216.0, 142.0, _a(LINE, 0.95))
	for i in range(g.D.BOSSES.size()):
		var rect: Rect2 = boss_lab_card_rect(i)
		var boss: Dictionary = g.D.BOSSES[i].big
		var accent: Color = g.D.FLOORS[i].accent2
		var hot: bool = rect.has_point(g._mouse()) or int(g.boss_lab_focus) == i
		_solid(rect, _a(accent, 0.12 if hot else 0.045), 8, _a(accent, 0.84 if hot else 0.34))
		g.draw_rect(Rect2(rect.position, Vector2(5.0, rect.size.y)), _a(accent, 0.96 if hot else 0.58))
		_text(g.f_sans, "专属大招 · %02d" % (i + 1), rect.position.x + 22.0, rect.position.y + 30.0, 12, accent)
		if i < 4:
			_right(g.f_sans, "已重做", rect.end.x - 18.0, rect.position.y + 30.0, 11, GOLD)
		_text_fit(g.f_display, String(g.BOSS_ULTIMATE_NAMES[i]), rect.position.x + 22.0, rect.position.y + 68.0, 22, rect.size.x - 44.0, CREAM, 15)
		_text_fit(g.f_display, String(boss.name), rect.position.x + 22.0, rect.position.y + 108.0, 26, rect.size.x - 44.0, accent, 18)
		_text(g.f_sans, String(boss.title), rect.position.x + 22.0, rect.position.y + 138.0, 14, SOFT)
	var back_hot: bool = BOSS_LAB_BACK.has_point(g._mouse())
	_ghost_button(BOSS_LAB_BACK, "返回主页", SOFT, back_hot, 15)
	_ctr(g.f_sans, "方向键选择  ·  Enter 开始  ·  1–7 直接进入  ·  Esc 返回", 640.0, 668.0, 13, MUTED)


func draw_boss_lab_bar() -> void:
	if not bool(g.boss_lab_active):
		return
	g.draw_rect(Rect2(520, 675, 760, 45), _a(INK, 0.985))
	_rule(520.0, 1280.0, 674.5, _a(GOLD, 0.22))
	_text(g.f_sans, "试招 · 阿拍  ·  无敌不掉血", 542.0, 699.0, 14, GOLD)
	if int(g.boss_lab_index) in [2, 3]:
		var stage_label: String = "T  切三阶段" if int(g.boss_lab_bell_stage) == 1 else "T  切二阶段"
		_ghost_button(BOSS_LAB_STAGE, stage_label, GOLD, BOSS_LAB_STAGE.has_point(g._mouse()), 12)
	_ghost_button(BOSS_LAB_REPLAY, "R  重播大招", GOLD, BOSS_LAB_REPLAY.has_point(g._mouse()), 13)
	_ghost_button(BOSS_LAB_HOME, "Esc  选其他 Boss", SOFT, BOSS_LAB_HOME.has_point(g._mouse()), 12)


func setting_slider_rect(i: int) -> Rect2:
	return Rect2(760.0, 258.0 + float(i) * 72.0, 300.0, 8.0)


func _setting_focus_row(center_y: float, focused: bool) -> void:
	if not focused:
		return
	_solid(Rect2(80.0, center_y - 28.0, 1120.0, 56.0), _a(GOLD, 0.065), 8, _a(GOLD, 0.30))
	g.draw_rect(Rect2(80.0, center_y - 21.0, 3.0, 42.0), GOLD)


func _draw_settings_tabs() -> void:
	var labels: Array = ["声音与操作", "显示与语言", "按键绑定"]
	for i in range(SETTING_TABS.size()):
		var rect: Rect2 = SETTING_TABS[i]
		var selected: bool = int(g.settings_tab) == i
		var hot: bool = rect.has_point(g._mouse())
		if selected:
			_button(rect, String(labels[i]), GOLD, Color("#17131b"), hot, 15)
		else:
			_ghost_button(rect, String(labels[i]), SOFT, hot, 15)


func draw_settings() -> void:
	g.draw_rect(Rect2(0, 0, 1280, 720), INK)
	_text(g.f_display, "设置", 64.0, 86.0, 46, CREAM)
	_rule(64.0, 1216.0, 112.0, _a(LINE, 0.95))
	_draw_settings_tabs()
	if int(g.settings_tab) == 2:
		_draw_keybind_tab()
	else:
		_draw_settings_options()
	var last_index: int = 13 if int(g.settings_tab) == 2 else (3 if int(g.settings_tab) == 0 else 5)
	var back_hot: bool = SETTING_BACK.has_point(g._mouse()) or (g._keyboard_only() and int(g.settings_focus) == last_index)
	_button(SETTING_BACK, "返回", Color("#e6b770"), Color("#18131b"), back_hot, 15)
	_ctr_fit(g.f_sans, "Q / E 切换分类  ·  ↑ / ↓ 选择  ·  ← / → 调整  ·  Enter 确认  ·  Esc 返回",
		640.0, 612.0, 12, 1080.0, MUTED, 10)


func _draw_settings_options() -> void:
	var keyboard: bool = g._keyboard_only()
	var focus: int = int(g.settings_focus)
	if int(g.settings_tab) == 0:
		var labels: Array = ["主音量", "音效 / 音乐", "操作方式"]
		var descs: Array = ["调节游戏整体响度", "同时控制音效与背景音乐", "键鼠自由瞄准；纯键盘用移动方向瞄准"]
		var centers: Array = [262.0, 334.0, 406.0]
		for i in range(3):
			var cy: float = float(centers[i])
			var focused: bool = keyboard and focus == i
			_setting_focus_row(cy, focused)
			_text(g.f_sans, String(labels[i]), 100.0, cy + 6.0, 19, GOLD if focused else CREAM)
			_text(g.f_sans, String(descs[i]), 400.0, cy + 4.0, 12, MUTED)
		for i in range(2):
			var key: String = "master" if i == 0 else "sfx"
			var value: float = float(g.profile.settings[key])
			var track := setting_slider_rect(i)
			g.draw_line(track.position, Vector2(track.end.x, track.position.y), _a(LINE, 1.0), 6.0, true)
			g.draw_line(track.position, Vector2(track.position.x + track.size.x * value, track.position.y), GOLD, 6.0, true)
			var kp := Vector2(track.position.x + track.size.x * value, track.position.y)
			g.draw_circle(kp, 8.0, GOLD)
			g.draw_circle(kp, 3.4, INK)
			_right(g.f_mono, "%d%%" % int(round(value * 100.0)), 1180.0, float(track.position.y) + 6.0, 17, SOFT)
		_ghost_button(SETTING_CONTROL, "纯键盘" if keyboard else "键鼠", GOLD,
			SETTING_CONTROL.has_point(g._mouse()) or (keyboard and focus == 2), 13)
		return
	var options: Array = [
		["显示伤害数字", "战斗中显示伤害、治疗与状态数字", SETTING_DMGNUM, "damage_numbers"],
		["画面震动", "关闭后受击和重击不再晃动镜头", SETTING_SHAKE, "screen_shake"],
		["全屏显示", "切换全屏与窗口显示", SETTING_FULLSCREEN, "fullscreen"],
		["语言 / Language", "中文 / English", SETTING_LANG, "lang"],
		["窗口分辨率", "仅窗口模式生效", SETTING_RESOLUTION, "resolution"],
	]
	for i in range(options.size()):
		var opt: Array = options[i]
		var rect: Rect2 = opt[2]
		var cy: float = rect.position.y + rect.size.y * 0.5
		var focused: bool = keyboard and focus == i
		_setting_focus_row(cy, focused)
		_text(g.f_sans, String(opt[0]), 100.0, cy + 6.0, 19, GOLD if focused else CREAM)
		_text(g.f_sans, String(opt[1]), 400.0, cy + 4.0, 12, MUTED)
		var hot: bool = rect.has_point(g._mouse()) or focused
		var value_key: String = String(opt[3])
		var label: String = ""
		var accent: Color = GOLD
		if value_key == "lang":
			label = "中文" if String(g.profile.settings.get("lang", "zh")) == "zh" else "English"
		elif value_key == "resolution":
			var resolution: Vector2i = g.WINDOW_RESOLUTIONS[clampi(int(g.profile.settings.resolution), 0, g.WINDOW_RESOLUTIONS.size() - 1)]
			label = "%d × %d" % [resolution.x, resolution.y]
		else:
			var on: bool = bool(g.profile.settings[value_key])
			label = "已开启" if on else "已关闭"
			accent = GOLD if on else MUTED
		_ghost_button(rect, label, accent, hot, 13)


func keybind_row_rect(i: int) -> Rect2:
	return Rect2(300.0 + float(i / 6) * 560.0, 232.0 + float(i % 6) * 54.0, 220.0, 40.0)


func _draw_keybind_tab() -> void:
	_ctr_fit(g.f_sans, "点击按键后按下新键完成绑定  ·  Esc 取消  ·  占用同一按键时双方互换", 640.0, 208.0, 13, 1120.0, MUTED, 10)
	var keyboard: bool = g._keyboard_only()
	var focus: int = int(g.settings_focus)
	for i in range(KEYBIND_ACTIONS.size()):
		var action: String = String(KEYBIND_ACTIONS[i])
		var rect: Rect2 = keybind_row_rect(i)
		var focused: bool = keyboard and focus == i
		_text_fit(g.f_sans, String(KEYBIND_LABELS[action]), rect.position.x - 156.0, rect.position.y + 26.0, 16, 136.0,
			GOLD if focused else CREAM, 11)
		var capturing: bool = String(g.key_capture_action) == action
		var label: String = "请按键…" if capturing else g._key_name(action)
		_ghost_button(rect, label, GOLD if capturing else SOFT, rect.has_point(g._mouse()) or focused or capturing, 14)
	var reset_hot: bool = KEYBIND_RESET.has_point(g._mouse()) or (keyboard and focus == KEYBIND_ACTIONS.size())
	_ghost_button(KEYBIND_RESET, "恢复默认", SOFT, reset_hot, 14)


# ---------- the backstage lobby: a live 3D room with a light HUD ----------
func _lobby_tag(point: Vector2, title: String, detail: String, accent: Color, active: bool) -> Rect2:
	var tw: float = maxf(_tw(g.f_sans, title, 14), _tw(g.f_sans, detail, 11))
	var w: float = maxf(132.0, tw + 30.0)
	var h: float = 45.0 if detail != "" else 28.0
	var x: float = clampf(point.x - w * 0.5, 18.0, 1262.0 - w)
	var y: float = clampf(point.y, 88.0, 585.0 - h)
	g.draw_rect(Rect2(x, y, w, h), Color(0.035, 0.043, 0.075, 0.94 if active else 0.84), true)
	g.draw_rect(Rect2(x, y, w, h), _a(accent, 0.92 if active else 0.34), false, 1.0)
	_ctr(g.f_sans, title, x + w * 0.5, y + 19.0, 14, accent if active else CREAM)
	if detail != "":
		_ctr(g.f_sans, detail, x + w * 0.5, y + 36.0, 11, GOLD if active else SOFT)
	return Rect2(x, y, w, h)


func _draw_lobby_brand() -> float:
	var title_size: int = _fit_size(g.f_display, "终场铃", 27, 190.0, 20)
	_text(g.f_display, "终场铃", 32.0, 44.0, title_size, CREAM)
	var title_w: float = _tw(g.f_display, "终场铃", title_size)
	var sub_x: float = 32.0 + title_w + 18.0
	var sub_size: int = _fit_size(g.f_sans, "后台排练厅", 16, 160.0, 12)
	_text(g.f_sans, "后台排练厅", sub_x, 41.0, sub_size, CREAM)
	var sub_w: float = _tw(g.f_sans, "后台排练厅", sub_size)
	return sub_x + sub_w + 24.0


func draw_lobby_scene() -> void:
	var c = D.CHARS[int(g.selected_char)]
	var ci: int = int(g.selected_char)
	var level: int = int(g.profile.levels[ci])
	var hp_now: float = float(c.hp) * (1.0 + 0.06 * float(level - 1))
	var speed_now: int = int(round(float(c.speed) * (1.0 + 0.03 * float(level - 1))))
	var atk_pct: int = int(round(3.0 * float(level - 1)))
	var sk: Dictionary = g._equipped_skill(ci)
	var dio = g.diorama
	var near: String = String(g.lobby_near)
	if bool(g.lobby_selecting):
		_draw_character_select(dio)
		return

	# Labels belong to physical stations in the room. Their anchors are
	# projected from the same 3D camera as the furniture beneath them.
	if is_instance_valid(dio):
		var pm: Vector2 = dio.screen_of(g.LOBBY_MIRROR, 2.55) + Vector2(0.0, -62.0)
		var pw: Vector2 = dio.screen_of(g.LOBBY_WARDROBE, 2.55) + Vector2(0.0, -62.0)
		var pe: Vector2 = dio.screen_of(g.LOBBY_EXIT, 3.0) + Vector2(0.0, -48.0)
		lobby_click_rects = {
			"mirror": _lobby_tag(pm, "梳妆镜 · 升级", "按 %s 升级" % g._key_name("interact") if near == "mirror" else "靠近后按 %s" % g._key_name("interact"), GOLD, near == "mirror"),
			"wardrobe": _lobby_tag(pw, "戏服架 · 换技能", "按 %s 换技能" % g._key_name("interact") if near == "wardrobe" else "靠近后按 %s" % g._key_name("interact"), D.GUILE_COLOR, near == "wardrobe"),
			"exit": _lobby_tag(pe, "上场门 · 登台", "按 %s 开演" % g._key_name("interact") if near == "exit" else "靠近后按 %s" % g._key_name("interact"), GOLD, near == "exit"),
		}

	# Thin HUD: the scene remains visible between the two bars.
	g.draw_rect(Rect2(0, 0, 1280, 76), Color("#090b13"), true)
	g.draw_line(Vector2(0, 76), Vector2(1280, 76), _a(LINE, 1.0), 1.0)
	var header_x: float = _draw_lobby_brand()
	var actor_text: String = "%s · %s" % [c.name, c.role]
	var level_text: String = "Lv.%d" % level
	var level_w: float = _tw(g.f_sans, level_text, 16)
	var actor_size: int = _fit_size(g.f_display, actor_text, 22, maxf(170.0, 1090.0 - header_x - level_w - 16.0), 16)
	_text(g.f_display, actor_text, header_x, 43.0, actor_size, c.accent)
	var actor_w: float = _tw(g.f_display, actor_text, actor_size)
	_text(g.f_sans, level_text, header_x + actor_w + 16.0, 41.0, 16, GOLD)
	_text_fit(g.f_sans, "生命 %d    攻击 +%d%%    移速 %d    技能「%s」" % [int(round(hp_now)), atk_pct, speed_now, String(sk.name)],
		header_x, 65.0, 13, 1240.0 - header_x, BODY, 9)
	_right(g.f_sans, "%d 枚升级碎片" % int(g.profile.shards), 1245.0, 38.0, 18, GOLD)

	# Bottom controls sit on a single solid strip instead of another card.
	g.draw_rect(Rect2(0, 640, 1280, 80), Color("#090b13"), true)
	g.draw_line(Vector2(0, 640), Vector2(1280, 640), _a(LINE, 1.0), 1.0)
	_ghost_button(LOBBY_STATS_RECT, "演员属性", SOFT, LOBBY_STATS_RECT.has_point(g._mouse()) or g._keyboard_only(), 13)
	_ghost_button(LOBBY_DEV_RECT, "全解锁", GOLD, LOBBY_DEV_RECT.has_point(g._mouse()), 12)
	if not String(g.lobby_msg).is_empty():
		var msg: String = String(g.lobby_msg)
		var mw: float = g._tw(g.f_sans, msg, 13) + 32.0
		g.draw_rect(Rect2(640.0 - mw * 0.5, 600.0, mw, 28.0), Color(0.035, 0.043, 0.075, 0.92), true)
		_ctr(g.f_sans, msg, 640.0, 620.0, 13, GOLD)
	g.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_character_select(dio) -> void:
	var ci: int = int(g.selected_char)
	var c = D.CHARS[ci]
	var lev: int = int(g.profile.levels[ci])
	var hp_now: int = int(round(float(c.hp) * (1.0 + 0.06 * float(lev - 1))))
	var speed_now: int = int(round(float(c.speed) * (1.0 + 0.03 * float(lev - 1))))
	var foot: Vector2 = dio.screen_of(g.LOBBY_SPOTS[ci], 0.0)
	var head: Vector2 = dio.screen_of(g.LOBBY_SPOTS[ci], 2.35)
	var spot := Vector2(foot.x, (head.y + foot.y) * 0.5 + 8.0)
	_draw_follow_spot(spot)

	g.draw_rect(Rect2(0, 0, 1280, 76), Color("#090b13"), true)
	g.draw_line(Vector2(0, 76), Vector2(1280, 76), _a(LINE, 1.0), 1.0)
	_draw_lobby_brand()
	_ctr_fit(g.f_display, "挑选今晚上场的演员", 640.0, 46.0, 28, 560.0, CREAM, 20)
	_right(g.f_sans, "候选  %d / %d" % [ci + 1, D.CHARS.size()], 1245.0, 46.0, 14, GOLD)

	# The painted cast is the roster; the dimmed stage below stays the main
	# preview. Every choice is a mouse click.
	var mouse: Vector2 = g._mouse()
	for i in range(D.CHARS.size()):
		var card: Rect2 = roster_rect(i)
		var chosen: bool = i == ci
		var card_hot: bool = card.has_point(mouse)
		var actor = D.CHARS[i]
		var inner := Rect2(card.position.x + 4.0, card.position.y + 4.0, card.size.x - 8.0,
			portrait_height(card.size.x - 8.0))
		g.draw_rect(card, Color("#131624") if chosen else Color("#0d101b"), true)
		_draw_portrait(i, inner, actor.accent if chosen else _a(LINE, 0.85))
		if not chosen:
			g.draw_rect(inner, Color(0.035, 0.043, 0.075, 0.48), true)
		_ctr(g.f_sans, String(actor.name), card.get_center().x, card.end.y - 9.0, 14,
			actor.accent if chosen else (SOFT if card_hot else MUTED))
		if chosen:
			g.draw_rect(card.grow(1.0), _a(GOLD, 0.88), false, 1.4)
			g.draw_rect(Rect2(card.position.x, card.end.y - 2.0, card.size.x, 2.0), GOLD, true)
		elif card_hot:
			g.draw_rect(card, _a(GOLD, 0.42), false, 1.0)

	_ctr(g.f_display, c.name, 640.0, 599.0, 42, c.accent)
	_ctr(g.f_sans, "%s  ·  Lv.%d  ·  生命 %d  ·  基础攻击 +%d%%  ·  移速 %d" % [
		c.role, lev, hp_now, 3 * (lev - 1), speed_now], 640.0, 624.0, 13, SOFT)

	g.draw_rect(Rect2(0, 640, 1280, 80), Color("#090b13"), true)
	g.draw_line(Vector2(0, 640), Vector2(1280, 640), _a(LINE, 1.0), 1.0)
	_button(LOBBY_SELECT_OK, "确认上场", Color("#e9b96e"), Color("#18131b"), LOBBY_SELECT_OK.has_point(mouse) or g._keyboard_only(), 16)
	_ctr(g.f_sans, "A / D 切换演员", 640.0, 706.0, 11, _a(SOFT, 0.72))
	g.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _make_radial_texture(offsets: Array, colors: Array, size: int) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array(offsets)
	grad.colors = PackedColorArray(colors)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


func _draw_follow_spot(center: Vector2) -> void:
	# A soft-edged follow spot falling from above. A radial alpha mask keeps the
	# chosen actor's own colours untouched, then a faint warm pool makes the
	# light visible on the dusty backstage floor. No doorway-shaped cut-outs.
	if _spot_mask_tex == null:
		_spot_mask_tex = _make_radial_texture(
			[0.0, 0.080, 0.122, 0.182, 0.248, 0.320, 1.0],
			[_a(Color("#060810"), 0.0), _a(Color("#060810"), 0.0), _a(Color("#060810"), 0.24), _a(Color("#060810"), 0.61), _a(Color("#060810"), 0.78), _a(Color("#060810"), 0.80), _a(Color("#060810"), 0.80)],
			512)
		_spot_glow_tex = _make_radial_texture(
			[0.0, 0.20, 0.46, 0.80, 1.0],
			[_a(Color("#ffe2ad"), 0.15), _a(Color("#ffe2ad"), 0.105), _a(Color("#ffe2ad"), 0.035), _a(Color("#ffe2ad"), 0.0), _a(Color("#ffe2ad"), 0.0)],
			384)
	var extent := 1100.0
	var area := Rect2(center - Vector2(extent, extent), Vector2(extent * 2.0, extent * 2.0))
	g.draw_texture_rect(_spot_mask_tex, area, false)
	g.draw_texture_rect(_spot_glow_tex, area, false)
	# One barely-there outer falloff ring gives the pool depth without a hard rim.
	g.draw_arc(center, 103.0, 0.0, TAU, 72, _a(Color("#ffe6b8"), 0.11), 1.25, true)
	g.draw_arc(center, 137.0, 0.0, TAU, 72, _a(Color("#ffe6b8"), 0.045), 1.0, true)
	g.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_lobby_panel() -> void:
	g.draw_rect(Rect2(0, 0, 1280, 720), INK, true)
	if String(g.lobby_panel) == "mirror":
		_draw_mirror_panel()
	else:
		_draw_wardrobe_panel()


func _draw_mirror_panel() -> void:
	var ci: int = int(g.selected_char)
	var c = D.CHARS[ci]
	var lev: int = int(g.profile.levels[ci])
	var maxed: bool = lev >= D.MAX_CHAR_LEVEL
	var next_lev: int = mini(lev + 1, D.MAX_CHAR_LEVEL)
	var cur_hp: int = int(round(float(c.hp) * (1.0 + 0.06 * float(lev - 1))))
	var next_hp: int = int(round(float(c.hp) * (1.0 + 0.06 * float(next_lev - 1))))
	var cur_spd: int = int(round(float(c.speed) * (1.0 + 0.03 * float(lev - 1))))
	var next_spd: int = int(round(float(c.speed) * (1.0 + 0.03 * float(next_lev - 1))))
	var cur_atk: int = 3 * (lev - 1)
	var next_atk: int = 3 * (next_lev - 1)
	var next_skill = null
	for item in D.SKILL_SETS[c.id]:
		if not maxed and int(item.unlock) == next_lev:
			next_skill = item

	_text(g.f_display, "梳妆镜", 64.0, 72.0, 40, CREAM)
	_rule(64.0, 1216.0, 116.0, _a(GOLD, 0.32))

	# Who is under the spotlight, and why this upgrade matters.
	_draw_actor_identity(c, 201.0, 196.0, 382.0)
	_draw_portrait(ci, Rect2(78.0, 216.0, 252.0, portrait_height(252.0)), c.accent)
	_text(g.f_sans, "被动  ·  " + c.passive_name, 64.0, 496.0, 14, c.accent)
	var passive_lines: Array = _wrapped(c.passive_text, 13, 304.0)
	for pi in range(mini(passive_lines.size(), 6)):
		_text(g.f_sans, String(passive_lines[pi]), 64.0, 519.0 + float(pi) * 19.0, 13, BODY)

	_text(g.f_sans, "等级", 412.0, 153.0, 12, c.accent)
	_text(g.f_display, "Lv.%d / %d" % [lev, D.MAX_CHAR_LEVEL], 412.0, 202.0, 34, CREAM)
	if not maxed:
		_right(g.f_mono, "下一级  Lv.%d" % next_lev, 786.0, 198.0, 13, GOLD)
	_rule(412.0, 790.0, 230.0, _a(LINE, 0.9))
	_text(g.f_sans, "升级后变化", 412.0, 264.0, 13, c.accent)
	var rows: Array = [
		["生命上限", str(cur_hp), str(next_hp), next_hp != cur_hp],
		["基础攻击", "+%d%%" % cur_atk, "+%d%%" % next_atk, next_atk != cur_atk],
		["移动速度", str(cur_spd), str(next_spd), next_spd != cur_spd],
	]
	for i in range(rows.size()):
		var ry: float = 306.0 + float(i) * 38.0
		var row: Array = rows[i]
		_text(g.f_sans, String(row[0]), 412.0, ry, 14, SOFT)
		_text(g.f_mono, String(row[1]), 622.0, ry, 15, CREAM)
		_text(g.f_mono, "→", 686.0, ry, 15, MUTED)
		_right(g.f_mono, String(row[2]), 786.0, ry, 16, GOLD if bool(row[3]) else MUTED)
	_rule(412.0, 790.0, 418.0, _a(LINE, 0.9))

	if maxed:
		_text(g.f_sans, "已满级  ·  三套技能全部解锁", 412.0, 462.0, 16, GOLD)
	else:
		_text(g.f_sans, "下一级解锁", 412.0, 450.0, 12, c.accent)
		if next_skill == null:
			_text(g.f_sans, "本级提升基础属性", 412.0, 483.0, 16, BODY)
		else:
			_text(g.f_display, "「%s」" % String(next_skill.name), 412.0, 485.0, 27, GOLD)
			var unlock_lines: Array = _wrapped(String(next_skill.line), 13, 360.0)
			for li in range(mini(unlock_lines.size(), 3)):
				_text(g.f_sans, String(unlock_lines[li]), 412.0, 512.0 + float(li) * 20.0, 13, SOFT)
			_text(g.f_sans, "右键技能  ·  基础冷却 %.1f 秒" % float(next_skill.cd), 412.0, 583.0, 11, c.accent)

	_text(g.f_sans, "升级材料", 854.0, 153.0, 12, c.accent)
	if maxed:
		_text(g.f_display, "已满级", 854.0, 216.0, 38, GOLD)
	else:
		var cost: int = g._level_cost(lev)
		_text(g.f_sans, "升到 Lv.%d 需要" % next_lev, 854.0, 196.0, 14, SOFT)
		_text(g.f_display, str(cost), 854.0, 264.0, 48, GOLD)
		_text(g.f_sans, "枚升级碎片", 916.0, 262.0, 15, CREAM)
		_right(g.f_sans, "当前持有 %d 枚" % int(g.profile.shards), 1216.0, 263.0, 13, SOFT)
		_rule(854.0, 1216.0, 288.0, _a(LINE, 0.8))
		var cost_hot: bool = MIRROR_UPGRADE_RECT.has_point(g._mouse()) and int(g.profile.shards) >= cost
		_button(MIRROR_UPGRADE_RECT, "升级到 Lv.%d" % next_lev,
			Color("#e9b96e") if int(g.profile.shards) >= cost else _a(Color("#6b6474"), 1.0),
			Color("#18131b") if int(g.profile.shards) >= cost else _a(MUTED, 0.75), cost_hot, 15)

	if not String(g.lobby_msg).is_empty():
		_ctr(g.f_sans, String(g.lobby_msg), 640.0, 694.0, 13, GOLD)
	_ghost_button(LOBBY_BACK, "返回大厅", SOFT, LOBBY_BACK.has_point(g._mouse()), 13)
	g.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_wardrobe_panel() -> void:
	var ci: int = int(g.selected_char)
	var c = D.CHARS[ci]
	var lev: int = int(g.profile.levels[ci])
	var equipped_id: String = String(g._equipped_skill(ci).id)
	_text(g.f_display, "戏服架", 64.0, 78.0, 42, CREAM)
	_rule(64.0, 1216.0, 116.0, _a(GOLD, 0.32))
	var mouse: Vector2 = g._mouse()
	for i in range(D.SKILL_SETS[c.id].size()):
		var item = D.SKILL_SETS[c.id][i]
		var rect: Rect2 = WARDROBE_OPTION_RECTS[i]
		var unlocked: bool = lev >= int(item.unlock)
		var equipped: bool = equipped_id == String(item.id)
		var focused: bool = g._keyboard_only() and int(g.lobby_focus) == i
		var hot: bool = (rect.has_point(mouse) or focused) and unlocked
		var accent: Color = c.accent if unlocked else (_a(GOLD, 0.72) if focused else _a(MUTED, 0.46))
		g.draw_rect(rect, Color("#151726") if equipped else (Color("#111321") if hot else Color("#0d0f1b")), true)
		if equipped:
			g.draw_rect(rect, _a(GOLD, 0.75), false, 1.0)
		elif hot:
			g.draw_rect(rect, _a(GOLD, 0.72 if focused else 0.36), false, 2.0 if focused else 1.0)
		else:
			g.draw_rect(rect, _a(LINE, 0.7), false, 1.0)
		var x: float = rect.position.x + 24.0
		var y: float = rect.position.y
		var inner_w: float = rect.size.x - 48.0
		_text(g.f_sans, ["技能  ·  壹", "技能  ·  贰", "技能  ·  叁"][i], x, y + 32.0, 12, accent)
		_right(g.f_sans, "已装备" if equipped else ("点击装备" if unlocked else "Lv.%d 解锁" % int(item.unlock)), x + inner_w, y + 32.0, 12, GOLD if equipped else accent)
		_text_fit(g.f_display, String(item.name), x, y + 78.0, 31, inner_w, CREAM if unlocked else _a(MUTED, 0.55), 20)
		var line_col: Color = BODY if unlocked else _a(MUTED, 0.45)
		var body: Array = _wrapped(String(item.line), 13, inner_w)
		var line_y: float = y + 110.0
		for bi in range(body.size()):
			_text(g.f_sans, String(body[bi]), x, line_y, 13, line_col)
			line_y += 19.0
		line_y += 2.0
		_rule(x, x + inner_w, line_y, _a(LINE, 0.8))
		line_y += 20.0
		var detail_lines: Array = _wrapped(String(item.detail), 11, inner_w)
		for di in range(detail_lines.size()):
			_text(g.f_sans, String(detail_lines[di]), x, line_y, 11, GOLD if unlocked else _a(MUTED, 0.45))
			line_y += 16.0
		# Combat stat preview uses the same numbers as the live formulas, then
		# every note wraps before the cooldown row so nothing can collide.
		line_y += 2.0
		_rule(x, x + inner_w, line_y, _a(LINE, 0.85 if unlocked else 0.4))
		line_y += 20.0
		var damage: Dictionary = g._skill_damage_preview(ci, String(item.id), lev)
		_text(g.f_sans, "基础伤害", x, line_y, 11, _a(accent, 0.92))
		_right(g.f_sans, "当前 Lv.%d" % lev, x + inner_w, line_y, 11, _a(accent, 0.76))
		line_y += 34.0
		var damage_text: String = String(damage.value)
		_text(g.f_mono, damage_text, x, line_y, 30, accent if unlocked else _a(MUTED, 0.58))
		var caption_x: float = x + _tw(g.f_mono, damage_text, 30) + 10.0
		_text_fit(g.f_sans, String(damage.caption), caption_x, line_y - 4.0, 12, maxf(32.0, x + inner_w - caption_x),
			SOFT if unlocked else _a(MUTED, 0.42), 9)
		line_y += 21.0
		var note_col: Color = BODY if unlocked else _a(MUTED, 0.44)
		for note in damage.notes:
			var note_lines: Array = _wrapped(String(note), 11, inner_w)
			for wrapped_line in note_lines:
				_text(g.f_sans, String(wrapped_line), x, line_y, 11, note_col)
				line_y += 16.0
		line_y += 3.0
		_text(g.f_mono, "基础冷却  %.1f 秒" % float(item.cd), x, line_y, 12, accent)
		line_y += 18.0
		_text(g.f_sans, "解锁条件  ·  Lv.%d" % int(item.unlock), x, line_y, 11, _a(MUTED, 0.82))

	if not String(g.lobby_msg).is_empty():
		_ctr(g.f_sans, String(g.lobby_msg), 640.0, 632.0, 13, GOLD)
	_ghost_button(LOBBY_BACK, "返回大厅", SOFT, LOBBY_BACK.has_point(g._mouse()), 13)
	g.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_lobby_stats() -> void:
	var ci: int = int(g.selected_char)
	var c = D.CHARS[ci]
	var lev: int = int(g.profile.levels[ci])
	var sk = g._equipped_skill(ci)
	var hp_now: float = float(c.hp) * (1.0 + 0.06 * float(lev - 1))
	var speed_now: int = int(round(float(c.speed) * (1.0 + 0.03 * float(lev - 1))))
	var atk_pct: int = int(round(3.0 * float(lev - 1)))
	var cost: int = g._level_cost(lev)
	g.draw_rect(Rect2(0, 0, 1280, 720), INK, true)
	_text(g.f_display, "演员属性", 64.0, 78.0, 42, CREAM)
	_rule(64.0, 1216.0, 120.0, _a(GOLD, 0.32))

	_draw_actor_identity(c, 198.0, 193.0, 382.0)
	_draw_portrait(ci, Rect2(84.0, 212.0, 252.0, portrait_height(252.0)), c.accent)
	_text(g.f_sans, "被动  ·  " + c.passive_name, 64.0, 480.0, 14, c.accent)
	var passive_lines: Array = _wrapped(c.passive_text, 13, 304.0)
	for i in range(passive_lines.size()):
		_text(g.f_sans, String(passive_lines[i]), 64.0, 503.0 + float(i) * 18.0, 13, BODY)

	_text(g.f_sans, "永久成长", 426.0, 155.0, 12, c.accent)
	_text(g.f_display, "Lv.%d / %d" % [lev, D.MAX_CHAR_LEVEL], 426.0, 202.0, 34, CREAM)
	_rule(426.0, 760.0, 282.0, _a(LINE, 0.7))
	_text(g.f_sans, "生命上限", 426.0, 317.0, 13, SOFT)
	_text(g.f_mono, "%d  →  %d" % [int(round(float(c.hp))), int(round(hp_now))], 650.0, 317.0, 14, CREAM)
	_text(g.f_sans, "基础攻击", 426.0, 351.0, 13, SOFT)
	_text(g.f_mono, "+0%%  →  +%d%%" % atk_pct, 650.0, 351.0, 14, CREAM)
	_text(g.f_sans, "移动速度", 426.0, 385.0, 13, SOFT)
	_text(g.f_mono, "%d  →  %d" % [int(round(float(c.speed))), speed_now], 650.0, 385.0, 14, CREAM)
	_text(g.f_sans, "右键技能冷却", 426.0, 419.0, 13, SOFT)
	_text(g.f_mono, "当前装备  ·  %.1f 秒" % float(sk.cd), 650.0, 419.0, 14, CREAM)
	if lev < D.MAX_CHAR_LEVEL:
		_text(g.f_sans, "下一级  Lv.%d  ·  消耗 %d 碎片  ·  当前持有 %d" % [lev + 1, cost, int(g.profile.shards)], 426.0, 478.0, 13, GOLD)
	else:
		_text(g.f_sans, "已满级", 426.0, 478.0, 13, GOLD)
	_rule(426.0, 760.0, 508.0, _a(LINE, 0.7))

	_text(g.f_sans, "已解锁技能", 840.0, 155.0, 12, c.accent)
	var sy: float = 200.0
	var active_id: String = String(sk.id)
	for item in D.SKILL_SETS[c.id]:
		var unlocked: bool = lev >= int(item.unlock)
		var equipped: bool = active_id == String(item.id)
		_text(g.f_display, String(item.name), 840.0, sy, 24, GOLD if equipped else (CREAM if unlocked else _a(MUTED, 0.46)))
		_right(g.f_sans, "已装备" if equipped else ("已解锁" if unlocked else "Lv.%d 解锁" % int(item.unlock)), 1192.0, sy, 11, c.accent if equipped else MUTED)
		var lines: Array = _wrapped(String(item.line), 13, 368.0)
		for li in range(lines.size()):
			_text(g.f_sans, String(lines[li]), 840.0, sy + 26.0 + float(li) * 19.0, 13, BODY if unlocked else _a(MUTED, 0.48))
		var info_y: float = sy + 26.0 + float(lines.size()) * 19.0 + 4.0
		_text(g.f_mono, "基础冷却 %.1f 秒" % float(item.cd), 840.0, info_y, 12, c.accent if unlocked else _a(MUTED, 0.48))
		sy += 58.0 + float(lines.size()) * 19.0 + 22.0
	_ghost_button(LOBBY_BACK, "返回大厅", SOFT, LOBBY_BACK.has_point(g._mouse()), 13)
