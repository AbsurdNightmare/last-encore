extends RefCounted
## 终场铃的界面层。
## 只用实色、细线、留白和字体层级；卡片只出现在确实需要选择的地方。

const D = preload("res://src/data.gd")

const INK := Color("#0b0d17")
const INK_2 := Color("#11131f")
const PANEL := Color("#10121e")
const CREAM := Color("#f3e8d3")
const SOFT := Color("#c9c0d4")
const BODY := Color("#ded5c6")
const MUTED := Color("#9a93aa")
const LINE := Color("#39364d")
const GOLD := Color("#efbe72")

const MENU_BUTTON := Rect2(488, 624, 304, 48)
const PAUSE_RESUME := Rect2(490, 388, 300, 54)
const PAUSE_QUIT := Rect2(524, 456, 232, 44)
const CURTAIN_BUTTON := Rect2(500, 558, 280, 52)
const DEAD_BUTTON := Rect2(466, 560, 348, 52)
const VICTORY_BUTTON := Rect2(466, 592, 348, 52)
const TITLE_CONTINUE := Rect2(820, 344, 360, 52)
const TITLE_NEW := Rect2(820, 408, 360, 52)
const TITLE_SETTINGS := Rect2(820, 472, 360, 52)
const TITLE_QUIT := Rect2(820, 540, 360, 44)
const TITLE_DEV := Rect2(820, 594, 360, 32)
const LOBBY_DEV_RECT := Rect2(716, 650, 136, 46)
const LOBBY_UPGRADE := Rect2(912, 566, 304, 48)
const LOBBY_START := Rect2(486, 630, 308, 48)
const LOBBY_BACK := Rect2(64, 636, 170, 38)
const LOBBY_GO_RECT := Rect2(1014, 650, 226, 46)
const LOBBY_STATS_RECT := Rect2(870, 650, 128, 46)
const LOBBY_SELECT_OK := Rect2(490, 646, 300, 44)
const MIRROR_UPGRADE_RECT := Rect2(880, 574, 336, 52)
const WARDROBE_OPTION_RECTS = [Rect2(64, 162, 360, 438), Rect2(460, 162, 360, 438), Rect2(856, 162, 360, 438)]
const PAUSE_ABANDON := Rect2(492, 518, 296, 38)
const REST_BUTTON_RECT := Rect2(24, 612, 388, 48)
const SETTING_DMGNUM := Rect2(913, 393, 118, 36)
const SETTING_SHAKE := Rect2(913, 433, 118, 36)
const SETTING_FULLSCREEN := Rect2(913, 473, 118, 36)
const SETTING_RESOLUTION := Rect2(889, 513, 142, 36)
const SETTING_BACK := Rect2(520, 640, 240, 44)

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
	g.draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _tw(font: Font, text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _ctr(font: Font, text: String, cx: float, y: float, size: int, color: Color) -> void:
	_text(font, text, cx - _tw(font, text, size) * 0.5, y, size, color)


func _right(font: Font, text: String, rx: float, y: float, size: int, color: Color) -> void:
	_text(font, text, rx - _tw(font, text, size), y, size, color)


func _block(font: Font, text: String, x: float, y: float, size: int, color: Color, line_h: float) -> void:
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


# ---------- 主菜单 ----------
func draw_menu() -> void:
	g.draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0d17"))
	_text(g.f_display, "终场铃", 62.0, 126.0, 88, CREAM)
	_text(g.f_display, "LAST ENCORE", 428.0, 72.0, 25, GOLD)
	_text(g.f_sans, "六夜轮演，每轮随机抽三座独立大戏台。清空一间戏台才能继续。", 428.0, 106.0, 15, SOFT)
	_text(g.f_sans, "地图有岔路，可选支线绕开不打。小头目与场主藏在深处。", 428.0, 133.0, 13, MUTED)
	_rule(64.0, 1216.0, 158.0, _a(LINE, 0.95))
	for i in range(3):
		draw_menu_column(i)
	var c = D.CHARS[int(g.menu_sel)]
	_button(MENU_BUTTON, "登台开演  ·  Enter", Color("#e9b96e"), Color("#1b1219"),
		MENU_BUTTON.has_point(g._mouse()), 18)
	_ctr(g.f_sans, "1 / 2 / 3 选择演员    ·    Enter 开演    ·    WASD 移动    ·    鼠标瞄准，左键攻击    ·    右键技能    ·    Space 闪步    ·    Tab 地图    ·    C 属性",
		640.0, 700.0, 12, MUTED)


func draw_menu_column(i: int) -> void:
	var c = D.CHARS[i]
	var base: Rect2 = g._menu_card_rect(i)
	var x: float = base.position.x
	var y: float = base.position.y
	var cx: float = x + base.size.x * 0.5
	var selected: bool = i == int(g.menu_sel)
	var hot: bool = base.has_point(g._mouse())
	# 这一块底色只表示可选状态；不加阴影、不描边、不做顶部色条。
	if selected:
		g.draw_rect(base, Color("#161725"))
	elif hot:
		g.draw_rect(base, Color("#111321"))
	_text(g.f_sans, c.role, x + 24.0, y + 34.0, 15, c.accent)
	if selected:
		_right(g.f_sans, "已选", x + base.size.x - 24.0, y + 34.0, 13, c.accent)
	# 演员是主内容：保留手绘形象，让它像舞台服装手稿一样占住版心。
	var art_pos := Vector2(cx, y + 112.0)
	g._draw_character(art_pos, -PI * 0.5, i, g.anim_time * 2.4 + float(i) * 1.3, 0.0, 1.74)
	_ctr(g.f_display, c.name, cx, y + 207.0, 36, CREAM)
	_ctr(g.f_sans, c.tagline, cx, y + 231.0, 12, SOFT)
	_rule(x + 24.0, x + base.size.x - 24.0, y + 247.0, _a(c.accent, 0.34))

	_text(g.f_sans, "被动  ·  " + c.passive_name, x + 24.0, y + 271.0, 14, c.accent)
	_block(g.f_sans, c.passive_text, x + 24.0, y + 292.0, 12, SOFT, 18.0)
	_text(g.f_sans, "Q 技能  ·  " + c.skill_name, x + 24.0, y + 344.0, 14, GOLD)
	_block(g.f_sans, c.skill_line, x + 24.0, y + 365.0, 12, SOFT, 18.0)
	_text(g.f_sans, c.skill_detail, x + 24.0, y + 400.0, 11, _a(c.accent, 0.92))
	_rule(x + 24.0, x + base.size.x - 24.0, y + 412.0, _a(c.color, 0.22))
	_text(g.f_sans, "生命 %d   ·   %s   ·   初始武器：%s" % [int(c.hp), c.traits, D.WEAPONS[c.weapon].name],
		x + 24.0, y + 427.0, 11, MUTED)


# ---------- 游戏中的状态栏与操作提示 ----------
func draw_hud() -> void:
	var f = D.FLOORS[int(g.night_i)]
	var p = g.player
	var c = D.CHARS[int(p.char)]
	var w = D.WEAPONS[p.weapon]

	# 顶部状态栏：一整个实色带，用细线和留白分组，不再套小卡片。
	g.draw_rect(Rect2(0, 0, 1280, 80), _a(INK, 0.985))
	_rule(0.0, 1280.0, 79.5, _a(GOLD, 0.22))
	_text(g.f_display, "终场铃", 32.0, 38.0, 26, CREAM)
	_text(g.f_sans, "%s  ·  %s" % [D.night_label(int(g.floor_i)), f.title], 32.0, 61.0, 12, SOFT)
	g.draw_line(Vector2(204.0, 18.0), Vector2(204.0, 62.0), _a(LINE, 0.95), 1.0, true)

	var route_count: int = g.floor_map.size()
	_text(g.f_sans, "%s  ·  已探索 %d / %d 间" % [f.rooms[int(g.room_i)], g.room_visited.size(), route_count],
		224.0, 30.0, 15, CREAM)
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
	_text(g.f_sans, w.name, 774.0, 48.0, 17, CREAM)
	g.draw_line(Vector2(930.0, 18.0), Vector2(930.0, 62.0), _a(LINE, 0.95), 1.0, true)

	# 本轮三条专属戏路：小印记 + 三个节点就是全部进度，不另开数值栏。
	var actor_paths: Array = D.ACTOR_PATHS.get(int(p.char), [])
	for k in range(mini(3, actor_paths.size())):
		var path_def: Dictionary = actor_paths[k]
		var col: Color = path_def.color
		var rank: int = int(p.get("paths", {}).get(String(path_def.id), 0))
		var sx := 940.0 + float(k) * 102.0
		_text(g.f_display, String(path_def.glyph), sx, 44.0, 22, col if rank > 0 else _a(col, 0.44))
		_text(g.f_sans, String(path_def.name), sx + 26.0, 29.0, 11, col if rank > 0 else SOFT)
		for node in range(3):
			var node_pos := Vector2(sx + 30.0 + float(node) * 12.0, 42.0)
			if node < rank:
				g.draw_circle(node_pos, 2.8, col)
			else:
				g.draw_arc(node_pos, 2.6, 0.0, TAU, 14, _a(col, 0.32 if node > rank else 0.62), 1.0, true)
		if rank > 0:
			_text(g.f_sans, String(path_def.levels[rank - 1].name), sx + 26.0, 60.0, 11, CREAM)

	draw_room_routes_graph()
	draw_minimap_graph()
	draw_bottom_bar(c, p)
	draw_boss_bar()


# ---------- 本夜的连通房间图 / 门禁 ----------
func draw_minimap() -> void:
	if g.floor_map.size() < 5:
		return
	var f = D.FLOORS[int(g.night_i)]
	var panel := Rect2(996.0, 92.0, 254.0, 124.0)
	_solid(panel, _a(INK, 0.94), 4, _a(LINE, 0.95))
	_text(g.f_sans, "本夜地图 · " + str(g.map_name), 1010.0, 112.0, 12, SOFT)
	_right(g.f_mono, "%d / %d" % [g.room_visited.size(), g.floor_map.size()], 1238.0, 112.0, 11, MUTED)
	var lo := Vector2i(99, 99)
	var hi := Vector2i(-99, -99)
	for point in g.floor_map:
		lo.x = mini(lo.x, point.x)
		lo.y = mini(lo.y, point.y)
		hi.x = maxi(hi.x, point.x)
		hi.y = maxi(hi.y, point.y)
	var cell := 30.0
	var span := Vector2(hi - lo) * cell
	var origin := Vector2(panel.position.x + (panel.size.x - span.x) * 0.5, 167.0 - span.y * 0.5)
	var last_room: int = g.floor_map.size() - 1
	for i in range(g.floor_map.size() - 1):
		var pa: Vector2 = origin + Vector2(g.floor_map[i] - lo) * cell
		var pb: Vector2 = origin + Vector2(g.floor_map[i + 1] - lo) * cell
		var both_known: bool = g.room_visited.has(i) and g.room_visited.has(i + 1)
		g.draw_line(pa, pb, _a(GOLD, 0.55) if both_known else _a(LINE, 0.95), 2.0, true)
	for i in range(g.floor_map.size()):
		var pos: Vector2 = origin + Vector2(g.floor_map[i] - lo) * cell
		var is_here: bool = i == int(g.room_i)
		var known: bool = g.room_visited.has(i)
		var boss_here: bool = i == 2 or i == last_room
		var rad: float = 9.0 if is_here else 7.0
		if known:
			g.draw_circle(pos, rad, f.accent2 if is_here else _a(GOLD, 0.68))
		else:
			g.draw_circle(pos, rad, Color("#242639"))
			if boss_here:
				g.draw_arc(pos, rad, 0.0, TAU, 20, _a(GOLD, 0.5), 1.2, true)
		if is_here:
			g.draw_arc(pos, rad + 3.0, 0.0, TAU, 24, _a(CREAM, 0.8), 1.2, true)
		var ink := Color("#17121a") if known else SOFT
		_ctr(g.f_mono, str(i + 1), pos.x, pos.y + 3.5, 10, ink)


func draw_room_routes() -> void:
	if g.floor_map.size() < 5 or g.player.is_empty():
		return
	var f = D.FLOORS[int(g.night_i)]
	for link in g._room_links():
		var d: Vector2i = link.dir
		var arrow := "→"
		var x := 1228.0
		var y := 379.0
		var align := "right"
		if d == Vector2i(-1, 0):
			arrow = "←"
			x = 52.0
			align = "left"
		elif d == Vector2i(0, -1):
			arrow = "↑"
			x = 640.0
			y = 152.0
			align = "center"
		elif d == Vector2i(0, 1):
			arrow = "↓"
			x = 640.0
			y = 651.0
			align = "center"
		var is_next: bool = int(link.idx) > int(g.room_i)
		var word: String = "下一场" if is_next else "返回"
		var tail: String = "  ·  已封锁" if bool(link.locked) else ""
		var label: String = "%s  %s · %s%s" % [arrow, word, f.rooms[int(link.idx)], tail]
		var col: Color = D.ROSE if bool(link.locked) else f.accent2
		# A short, quiet backing strap keeps the doorway legend readable over FX.
		var twidth: float = _tw(g.f_sans, label, 12)
		var bx: float = x if align == "left" else (x - twidth if align == "right" else x - twidth * 0.5)
		g.draw_rect(Rect2(bx - 6.0, y - 14.0, twidth + 12.0, 20.0), _a(INK, 0.76))
		_text(g.f_sans, label, bx, y, 12, col)


func draw_big_map() -> void:
	var f = D.FLOORS[int(g.night_i)]
	g.draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0d17"))
	_ctr(g.f_display, "%s  ·  %s" % [D.night_label(int(g.floor_i)), f.title], 640.0, 92.0, 42, CREAM)
	_ctr(g.f_sans, "本夜路线  ·  %s" % g.map_name, 640.0, 130.0, 16, GOLD)
	_rule(300.0, 980.0, 153.0, _a(GOLD, 0.24))
	var lo := Vector2i(99, 99)
	var hi := Vector2i(-99, -99)
	for point in g.floor_map:
		lo.x = mini(lo.x, point.x)
		lo.y = mini(lo.y, point.y)
		hi.x = maxi(hi.x, point.x)
		hi.y = maxi(hi.y, point.y)
	# Rotated routes are three columns wide and four rows tall. Keep their
	# bottom captions clear of the summary rule instead of letting them collide.
	var tall_route: bool = (hi.y - lo.y) > 2
	var cell: float = 90.0 if tall_route else 108.0
	var map_center_y: float = 326.0 if tall_route else 346.0
	var span := Vector2(hi - lo) * cell
	var origin := Vector2(640.0 - span.x * 0.5, map_center_y - span.y * 0.5)
	var last_room: int = g.floor_map.size() - 1
	for i in range(g.floor_map.size() - 1):
		var pa: Vector2 = origin + Vector2(g.floor_map[i] - lo) * cell
		var pb: Vector2 = origin + Vector2(g.floor_map[i + 1] - lo) * cell
		var open_edge: bool = g.room_visited.has(i + 1)
		g.draw_line(pa, pb, _a(GOLD, 0.62) if open_edge else _a(LINE, 0.95), 2.0, true)
	for i in range(g.floor_map.size()):
		var pos: Vector2 = origin + Vector2(g.floor_map[i] - lo) * cell
		var is_here: bool = i == int(g.room_i)
		var known: bool = g.room_visited.has(i)
		var boss_here: bool = i == 2 or i == last_room
		var rad := 30.0 if is_here else 26.0
		var fill := Color("#1a1728") if is_here else (Color("#161622") if known else Color("#10111c"))
		g.draw_circle(pos, rad, fill)
		var ring: Color = f.accent2 if is_here else (_a(f.accent, 0.75) if known else _a(LINE, 1.0))
		if boss_here and not known:
			ring = _a(f.accent2, 0.52)
		g.draw_arc(pos, rad, 0.0, TAU, 40, ring, 2.0 if is_here else 1.4, true)
		if is_here and not bool(g.room_active):
			g.draw_arc(pos, rad + 6.0, 0.0, TAU, 40, _a(GOLD, 0.42), 1.0, true)
		_ctr(g.f_display, str(i + 1), pos.x, pos.y + 9.0, 26, CREAM if known else SOFT)
		_ctr(g.f_sans, f.rooms[i], pos.x, pos.y + 49.0, 15, CREAM if known else SOFT)
		var note := "尚未进入"
		if is_here:
			note = "当前所在" if bool(g.room_active) else "当前 · 已肃清"
		elif known:
			note = "已肃清"
		elif boss_here:
			note = "小头目" if i == 2 else "幕末场主"
		_ctr(g.f_sans, note, pos.x, pos.y + 68.0, 12, f.accent2 if is_here else MUTED)
	_rule(300.0, 980.0, 540.0, _a(LINE, 0.9))
	var cleared_now: int = g.room_visited.size() - (1 if bool(g.room_active) else 0)
	_ctr(g.f_sans, "已肃清 %d / %d    ·    小头目 #%d    ·    场主 #%d" % [cleared_now, g.floor_map.size(), int(g.mini_boss_idx) + 1, int(g.big_boss_idx) + 1],
		640.0, 574.0, 15, SOFT)


func draw_bottom_bar(c: Dictionary, p: Dictionary) -> void:
	g.draw_rect(Rect2(0, 674, 1280, 46), _a(INK, 0.985))
	_rule(0.0, 1280.0, 674.5, _a(GOLD, 0.22))

	var ready: bool = float(p.skill_cd) <= 0.0
	var col: Color = c.accent
	var sk = g._equipped_skill(int(p.char))
	var sk_name: String = String(sk.name)
	var qw: float = _keycap(24.0, 684.0, "右键", 10, col)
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
	var dw: float = _keycap(292.0, 684.0, "Space", 10, dash_col)
	_text(g.f_sans, "闪步", 292.0 + dw + 10.0, 702.0, 14, CREAM if dash_ready else SOFT)
	var dx: float = 292.0 + dw + 10.0 + _tw(g.f_sans, "闪步", 14) + 12.0
	_text(g.f_sans, "可用" if dash_ready else "%.1f 秒" % maxf(float(p.dash_cd), 0.0), dx, 702.0, 12, dash_col)
	_right(g.f_sans, "WASD 移动    左键攻击    右键技能    Tab 地图    C 属性    Esc 暂停",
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
	g.draw_rect(Rect2(378.0, 88.0, 524.0, 42.0), _a(INK, 0.96))
	_ctr(g.f_sans, "%s  ·  %s" % [boss.name, boss.title], 640.0, 105.0, 14, CREAM)
	var ratio: float = clampf(float(boss.hp) / maxf(float(boss.max_hp), 1.0), 0.0, 1.0)
	_solid(Rect2(396.0, 114.0, 488.0, 7.0), Color("#28283a"), 2)
	if ratio > 0.0:
		_solid(Rect2(396.0, 114.0, 488.0 * ratio, 7.0), f.accent2 if ratio > 0.3 else D.ROSE, 2)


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
	var kw: float = _keycap(r.position.x + 14.0, r.position.y + 12.0, "E", 10, GOLD if enabled else MUTED)
	_text(g.f_sans, "后台修整 · 回复已损失生命的 35%", r.position.x + 14.0 + kw + 10.0, r.position.y + 30.0, 14, CREAM if enabled else MUTED)
	var right_text: String = "生命已满" if full else "%d 彩筹" % cost
	_right(g.f_mono, right_text, r.end.x - 16.0, r.position.y + 30.0, 13, GOLD if enabled else MUTED)
	if g.camp_msg != "":
		_text(g.f_sans, g.camp_msg, r.position.x + 2.0, r.position.y - 10.0, 13, GOLD)
	else:
		_text(g.f_sans, "房间零 · 安全后台  |  每次修整后费用 +6", r.position.x + 2.0, r.position.y - 10.0, 12, SOFT)


func draw_reward() -> void:
	if g.reward.is_empty():
		return
	var f = D.FLOORS[int(g.night_i)]
	g.draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0d17"))
	var eyebrow: String = String(g.reward.get("eyebrow", ""))
	if eyebrow != "":
		_ctr(g.f_sans, eyebrow, 640.0, 56.0, 12, GOLD)
	_ctr(g.f_display, g.reward.title, 640.0, 110.0, 42, CREAM)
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
	var hot: bool = base.has_point(g._mouse())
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
	_text(g.f_display, String(opt.title), x + 92.0, y + 68.0, 27, CREAM)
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
		_:
			accent = opt.get("color", D.POISE_COLOR)
			glyph = opt.glyph
			title = opt.title
			kind_line = "休整" if String(opt.kind) == "heal" else "专属武器  ·  本轮调音"
			tag = opt.tag
			desc = opt.desc
			stat_line = opt.stats
	var hot: bool = base.has_point(g._mouse())
	if hot:
		g.draw_rect(base, Color("#181a29"))
	# 类别 → 大字 → 名称 → 说明 → 数值 → 动作。字体大小本身就是层级。
	_text(g.f_sans, kind_line, x + 28.0, y + 29.0, 12, accent)
	_text(g.f_display, glyph, x + 28.0, y + 84.0, 50, accent)
	_text(g.f_display, title, x + 88.0, y + 76.0, 29, CREAM)
	_text(g.f_sans, tag, x + 88.0, y + 99.0, 12, accent.lerp(SOFT, 0.38))
	_rule(x + 28.0, x + base.size.x - 28.0, y + 116.0, _a(accent, 0.32))
	_block(g.f_sans, desc, x + 28.0, y + 148.0, 14, SOFT, 21.0)
	var extra_lines: int = desc.split("\n").size() - 2
	var stat_y: float = y + 199.0 + maxf(0.0, float(extra_lines)) * 12.0
	var button_y: float = y + 226.0 + maxf(0.0, float(extra_lines)) * 19.0
	_text(g.f_sans, stat_line, x + 28.0, stat_y, 12, _a(CREAM, 0.93))
	var btn := Rect2(x + 24.0, button_y, base.size.x - 48.0, 38.0)
	_ghost_button(btn, "选择这一项", accent, hot, 15)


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
	var hot: bool = CURTAIN_BUTTON.has_point(g._mouse())
	_button(CURTAIN_BUTTON, "进入%s" % D.night_label(int(g.floor_i) + 1), nextf.accent, Color("#121019"), hot, 17)


func draw_pause() -> void:
	var f = D.FLOORS[int(g.night_i)]
	# A clean pause page keeps battle UI and floating combat text from reading
	# through the menu and colliding with the title and buttons.
	g.draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0d17"))
	_ctr(g.f_display, "暂停", 640.0, 258.0, 54, CREAM)
	_ctr(g.f_sans, "%s  ·  %s  ·  第 %d / %d 场" % [D.night_label(int(g.floor_i)), f.title, int(g.room_i) + 1, g.floor_map.size()],
		640.0, 302.0, 14, SOFT)
	var hot1: bool = PAUSE_RESUME.has_point(g._mouse())
	_button(PAUSE_RESUME, "继续", Color("#e8b96f"), Color("#1b1219"), hot1, 18)
	var hot2: bool = PAUSE_QUIT.has_point(g._mouse())
	_ghost_button(PAUSE_QUIT, "保存进度并回标题", SOFT, hot2, 14)
	var hot3: bool = PAUSE_ABANDON.has_point(g._mouse())
	_ghost_button(PAUSE_ABANDON, "按当前进度结算并回大厅", GOLD, hot3, 13)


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
	var hot: bool = DEAD_BUTTON.has_point(g._mouse())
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
	var hot: bool = VICTORY_BUTTON.has_point(g._mouse())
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
	_text(g.f_sans, "本夜地图 · " + str(g.map_name), 976.0, 112.0, 12, SOFT)
	_right(g.f_mono, "探索 %d / %d" % [g.room_visited.size(), g.floor_map.size()], 1238.0, 112.0, 11, MUTED)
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
		var boss: bool = i == int(g.mini_boss_idx) or i == int(g.big_boss_idx)
		var optional: bool = bool(g.room_optional.get(i, false))
		var rad := 8.5 if here else 6.3
		if here:
			g.draw_circle(pos, rad, f.accent2)
		elif known:
			g.draw_circle(pos, rad, f.accent)
		else:
			g.draw_circle(pos, rad, Color("#202236") if not boss else Color("#2d2332"))
		if boss:
			g.draw_arc(pos, rad + 2.2, 0.0, TAU, 20, _a(f.accent2, 0.9 if known or here else 0.6), 1.15, true)
		elif optional:
			g.draw_arc(pos, rad + 2.0, 0.0, TAU, 18, _a(MUTED, 0.58), 0.9, true)
		if here:
			g.draw_arc(pos, rad + 4.0, 0.0, TAU, 24, _a(CREAM, 0.72), 1.0, true)
		_ctr(g.f_mono, str(i + 1), pos.x, pos.y + 3.0, 8, Color("#171421") if (here or known) else SOFT)
	# A compact legend so optional rooms are readable without a second panel.
	_ctr(g.f_mono, "—", 1008.0, 279.0, 10, GOLD)
	_text(g.f_sans, "已走通", 1028.0, 279.0, 10, MUTED)
	g.draw_arc(Vector2(1092.0, 275.0), 4.5, 0.0, TAU, 14, _a(MUTED, 0.7), 1.0, true)
	_text(g.f_sans, "可选支路", 1106.0, 279.0, 10, MUTED)
	g.draw_arc(Vector2(1180.0, 275.0), 4.5, 0.0, TAU, 14, _a(f.accent2, 0.78), 1.0, true)
	_text(g.f_sans, "头目", 1194.0, 279.0, 10, MUTED)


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
		var label: String = "%s  %s · %s%s" % [arrow, word, f.rooms[idx], tail]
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
		var mini_here: bool = i == int(g.mini_boss_idx)
		var big_here: bool = i == int(g.big_boss_idx)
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
		elif mini_here or big_here:
			fill = Color("#2b2030")
			fg = f.accent2
		g.draw_circle(pos, rad, fill)
		if mini_here or big_here:
			g.draw_arc(pos, rad + 4.0, 0.0, TAU, 32, _a(f.accent2, 0.9 if here or known else 0.52),
				2.2 if here else 1.4, true)
		elif optional:
			g.draw_arc(pos, rad + 3.5, 0.0, TAU, 28, _a(MUTED, 0.68), 1.15, true)
		if here:
			g.draw_arc(pos, rad + 5.8, 0.0, TAU, 36, _a(CREAM, 0.8), 1.2, true)
		_ctr(g.f_display, str(i + 1), pos.x, pos.y + 6.0, 17, fg)
		_ctr(g.f_sans, f.rooms[i], pos.x, pos.y + rad + 20.0, 13, CREAM if here or known else SOFT)
		var note := "尚未进入"
		var note_col: Color = MUTED
		if here:
			note = "当前 · 战斗中" if bool(g.room_active) else "当前 · 已清空"
			note_col = f.accent2
		elif known:
			note = "已肃清"
		elif mini_here:
			note = "小头目"
			note_col = _a(f.accent2, 0.82)
		elif big_here:
			note = "幕末场主"
			note_col = _a(f.accent2, 0.82)
		elif optional:
			note = "可选支路"
		_ctr(g.f_sans, note, pos.x, pos.y + rad + 36.0, 11, note_col)
	_rule(262.0, 1018.0, 614.0, _a(LINE, 0.9))
	var cleared_now: int = g.room_visited.size() - (1 if bool(g.room_active) else 0)
	_ctr(g.f_sans, "已肃清 %d / %d 间    ·    小头目 #%d    ·    场主 #%d    ·    可选支路 %d 间" % [cleared_now, n, int(g.mini_boss_idx) + 1, int(g.big_boss_idx) + 1, g.room_optional.values().count(true)],
		640.0, 642.0, 14, SOFT)


# ---------- character sheet opened with C ----------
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
	_right(g.f_sans, "C / Esc 返回战斗", 1216.0, 79.0, 13, SOFT)
	_rule(64.0, 1216.0, 120.0, _a(GOLD, 0.32))

	# 左栏：定妆照与人物底子。画像是本轮演出里的小传，不是另加的导航卡。
	_text(g.f_display, c.name, 64.0, 198.0, 48, CREAM)
	_text(g.f_sans, "%s  ·  %s" % [c.role, c.english], 174.0, 193.0, 12, c.accent)
	var pic_w := 268.0
	_draw_portrait(ci, Rect2(82.0, 212.0, pic_w, portrait_height(pic_w)), c.accent)
	var ly := 496.0
	_text(g.f_sans, "被动  ·  " + c.passive_name, 64.0, ly, 14, c.accent)
	var passive_lines: Array = _wrapped(c.passive_text, 13, 304.0)
	for i in range(passive_lines.size()):
		_text(g.f_sans, String(passive_lines[i]), 64.0, ly + 23.0 + float(i) * 18.0, 13, BODY)
	ly += 23.0 + float(passive_lines.size()) * 18.0 + 12.0
	var sk = g._equipped_skill(ci)
	_text(g.f_sans, "右键技能  ·  " + String(sk.name), 64.0, ly, 14, GOLD)
	var skill_lines: Array = _wrapped(String(sk.line), 13, 304.0)
	for i in range(skill_lines.size()):
		_text(g.f_sans, String(skill_lines[i]), 64.0, ly + 23.0 + float(i) * 18.0, 13, BODY)
	var dy: float = ly + 23.0 + float(skill_lines.size()) * 18.0 + 3.0
	var detail_text: String = "基础冷却 %.1f 秒" % float(sk.cd)
	if bool(sk.get("passive", false)):
		detail_text += "  ·  被动效果"
	var detail_lines: Array = _wrapped(detail_text, 11, 304.0)
	for i in range(detail_lines.size()):
		_text(g.f_sans, String(detail_lines[i]), 64.0, dy + float(i) * 16.0, 12, c.accent)

	# 中栏：当前面板。基础值与本轮调音后的实值并陈列出来。
	g.draw_line(Vector2(388.0, 148.0), Vector2(388.0, 678.0), _a(LINE, 0.78), 1.0, true)
	_text(g.f_sans, "生命", 426.0, 158.0, 14, SOFT)
	_text(g.f_display, "%d / %d" % [int(round(float(p.hp))), int(round(float(p.max_hp)))], 426.0, 226.0, 36, CREAM)
	var hp_ratio: float = clampf(float(p.hp) / maxf(float(p.max_hp), 1.0), 0.0, 1.0)
	_solid(Rect2(426.0, 238.0, 312.0, 6.0), Color("#242638"), 3)
	if hp_ratio > 0.0:
		_solid(Rect2(426.0, 238.0, 312.0 * hp_ratio, 6.0), D.ROSE if hp_ratio < 0.3 else GOLD, 3)
	_text(g.f_sans, "武器  ·  " + String(w.school), 426.0, 298.0, 14, w.color)
	_text(g.f_display, w.name, 426.0, 334.0, 30, CREAM)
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
	# 右栏：只列当前演员的三条戏路。放宽到 390px，去掉重复提示；
	# 正常进度用 12px/17px 的疏排，只有旧存档把九幕全点满时才自动收紧。
	g.draw_line(Vector2(800.0, 148.0), Vector2(800.0, 678.0), _a(LINE, 0.78), 1.0, true)
	var rx := 826.0
	var rw := 390.0
	_text(g.f_sans, "本轮戏路", rx, 158.0, 15, GOLD)
	var taken_lines: int = 0
	for def in actor_paths:
		var dd0: Dictionary = def
		for ti in range(int(paths.get(String(dd0.id), 0))):
			var td: Dictionary = dd0.levels[ti]
			taken_lines += _wrapped("【%s】%s" % [String(td.name), String(td.desc)], 12, rw - 38.0).size()
	var dense: bool = taken_lines > 15
	var fs: int = 11 if dense else 12
	var lh: float = 15.0 if dense else 18.0
	var sy := 178.0
	for def in actor_paths:
		var dd: Dictionary = def
		var rank: int = int(paths.get(String(dd.id), 0))
		var cc: Color = dd.color
		_text(g.f_display, String(dd.glyph), rx, sy + 21.0, 28, cc if rank > 0 else _a(cc, 0.46))
		_text(g.f_display, String(dd.name), rx + 38.0, sy + 18.0, 21, cc if rank > 0 else _a(CREAM, 0.46))
		for node in range(3):
			var np := Vector2(rx + rw - 106.0 + float(node) * 15.0, sy + 11.0)
			if node < rank:
				g.draw_circle(np, 3.0, cc)
			else:
				g.draw_arc(np, 2.8, 0.0, TAU, 14, _a(cc, 0.30 if node > rank else 0.68), 1.0, true)
		_right(g.f_mono, "%d / 3" % rank, 1216.0, sy + 16.0, 11, cc if rank > 0 else MUTED)
		sy += 31.0
		for ti in range(rank):
			var tier: Dictionary = dd.levels[ti]
			var blines: Array = _wrapped("【%s】%s" % [String(tier.name), String(tier.desc)], fs, rw - 38.0)
			for li in range(blines.size()):
				# 招式说明是正文，不再用灰白色的小字。幕名取戏路主色，后续行用暖白。
				var line_col: Color = cc.lerp(CREAM, 0.62) if li == 0 else Color("#d8cfc0")
				_text(g.f_sans, String(blines[li]), rx + 38.0, sy + 5.0 + float(li) * lh, fs, line_col)
			sy += float(blines.size()) * lh + (3.0 if dense else 7.0)
		sy += 12.0 if dense else 23.0


# ---------- character sheet opened with C ----------
func _legacy_draw_stats_panel() -> void:
	if g.player.is_empty():
		return
	var f = D.FLOORS[int(g.night_i)]
	var p = g.player
	var c = D.CHARS[int(p.char)]
	var w = D.WEAPONS[p.weapon]
	g.draw_rect(Rect2(0, 0, 1280, 720), _a(INK, 0.975))
	_text(g.f_display, "演员属性", 64.0, 78.0, 42, CREAM)
	_text(g.f_sans, "%s  ·  %s" % [D.night_label(int(g.floor_i)), f.title], 68.0, 103.0, 12, MUTED)
	_right(g.f_sans, "C / Esc 返回战斗", 1216.0, 79.0, 13, SOFT)
	_rule(64.0, 1216.0, 120.0, _a(GOLD, 0.32))

	# Left column: who is on stage.
	_text(g.f_sans, "演员", 64.0, 155.0, 12, MUTED)
	_text(g.f_display, c.name, 64.0, 206.0, 48, CREAM)
	_text(g.f_sans, "%s  ·  %s" % [c.role, c.english], 172.0, 201.0, 11, c.accent)
	g._draw_character(Vector2(156.0, 333.0), -PI * 0.5, int(p.char), g.anim_time * 2.4 + float(p.char) * 1.3, 0.0, 1.78)
	_text(g.f_sans, c.tagline, 64.0, 420.0, 12, SOFT)
	_text(g.f_sans, "被动  ·  " + c.passive_name, 64.0, 459.0, 14, c.accent)
	var passive_lines: Array = _wrapped(c.passive_text, 12, 304.0)
	for i in range(passive_lines.size()):
		_text(g.f_sans, String(passive_lines[i]), 64.0, 481.0 + float(i) * 18.0, 12, SOFT)
	var sk = g._equipped_skill(int(p.char))
	_text(g.f_sans, "右键技能  ·  " + String(sk.name), 64.0, 549.0, 14, GOLD)
	var skill_lines: Array = _wrapped(String(sk.line), 12, 304.0)
	for i in range(skill_lines.size()):
		_text(g.f_sans, String(skill_lines[i]), 64.0, 571.0 + float(i) * 18.0, 12, SOFT)
	var detail_lines: Array = _wrapped(String(sk.detail) + "  ·  实际冷却 %.1f 秒" % float(g._skill_cd(c)), 11, 304.0)
	for i in range(detail_lines.size()):
		_text(g.f_sans, String(detail_lines[i]), 64.0, 618.0 + float(i) * 15.0, 11, _a(c.accent, 0.92))

	# Middle column: current effective numbers after scrolls.
	_rule(382.0, 382.0, 148.0, _a(LINE, 0.01))
	g.draw_line(Vector2(388.0, 148.0), Vector2(388.0, 648.0), _a(LINE, 0.78), 1.0, true)
	_text(g.f_sans, "状态", 426.0, 155.0, 12, MUTED)
	_text(g.f_sans, "生命", 426.0, 188.0, 12, SOFT)
	_text(g.f_display, "%d / %d" % [int(round(float(p.hp))), int(round(float(p.max_hp)))], 426.0, 231.0, 38, CREAM)
	var hp_ratio: float = clampf(float(p.hp) / maxf(float(p.max_hp), 1.0), 0.0, 1.0)
	_solid(Rect2(426.0, 243.0, 312.0, 6.0), Color("#242638"), 3)
	if hp_ratio > 0.0:
		_solid(Rect2(426.0, 243.0, 312.0 * hp_ratio, 6.0), D.ROSE if hp_ratio < 0.3 else GOLD, 3)
	var extra_hp: int = int(round(float(p.max_hp))) - int(c.hp)
	_right(g.f_mono, "生命上限 %d%s" % [int(round(float(p.max_hp))), ("  (+%d 来自等级与卷轴)" % extra_hp) if extra_hp > 0 else ""], 738.0, 270.0, 11, MUTED)

	_text(g.f_sans, "当前武器", 426.0, 307.0, 13, MUTED)
	_text(g.f_display, w.name, 426.0, 342.0, 28, CREAM)
	_text(g.f_sans, "%s  ·  %s" % [w.school, w.tag], 426.0, 364.0, 12, w.color)
	_text(g.f_sans, w.desc, 426.0, 389.0, 12, SOFT)
	var school: String = String(w.affinity)
	var sc = D.SCROLLS[school]
	var pts: int = int(g.stats[school])
	_text(g.f_sans, "%s ×%d 正在强化这把武器" % [sc.title, pts] if pts > 0 else "还没有对应卷轴：%s 强化这一类武器" % sc.title,
		426.0, 425.0, 12, sc.color if pts > 0 else MUTED)

	var rows := [
		["普通攻击伤害", "%.1f" % float(w.damage), "%.1f" % float(g._weapon_damage(w))],
		["攻击间隔", "%.2f 秒" % float(w.cooldown), "%.2f 秒" % float(g._weapon_cd(w))],
		["击退力", "%d" % int(w.knock), "%d" % int(round(float(g._weapon_knock(w))))],
	]
	if float(w.get("speed", 0.0)) > 0.0:
		rows.append(["弹道速度", "%.0f" % float(w.speed), "%.0f" % float(g._weapon_speed(w))])
	var move_now: int = int(round(float(c.speed) * (1.0 + 0.03 * float(g._char_level(int(p.char)) - 1))))
	rows.append(["移动速度", "%d" % int(c.speed), "%d" % move_now])
	var ry := 470.0
	for row in rows:
		_text(g.f_sans, row[0], 426.0, ry, 13, SOFT)
		_right(g.f_mono, row[1], 648.0, ry, 13, MUTED)
		_text(g.f_mono, "→", 666.0, ry, 13, MUTED)
		_right(g.f_mono, row[2], 738.0, ry, 15, CREAM if row[1] == row[2] else sc.color)
		_rule(426.0, 738.0, ry + 9.0, _a(LINE, 0.45))
		ry += 32.0
	_text(g.f_sans, "伤害每张 +18%，间隔按乘算递减；未对应的卷轴不影响这把武器。", 426.0, 676.0, 11, MUTED)

	# Right column: what each scroll count actually gives.
	g.draw_line(Vector2(812.0, 148.0), Vector2(812.0, 648.0), _a(LINE, 0.78), 1.0, true)
	_text(g.f_sans, "卷轴构筑", 866.0, 155.0, 12, MUTED)
	var sy := 194.0
	for key in D.SCROLL_ORDER:
		var d: Dictionary = D.SCROLLS[key]
		var cnt: int = int(g.stats[key])
		var cc: Color = d.color
		_text(g.f_display, d.glyph, 866.0, sy + 29.0, 38, cc)
		_text(g.f_display, d.title, 920.0, sy + 19.0, 25, CREAM)
		_text(g.f_sans, "%s ×%d" % [d.name, cnt], 920.0, sy + 38.0, 11, cc)
		_text(g.f_sans, "当前武器受强化" if key == school and cnt > 0 else "", 1000.0, sy + 19.0, 11, cc)
		var dy := sy + 62.0
		var dmg_b: int = int(round(float(cnt) * 18.0))
		var lines2: Array = []
		if key == "edge":
			lines2 = ["轻近战伤害  +%d%%" % dmg_b,
				"轻近战间隔  −%.1f%%" % ((1.0 - pow(0.97, float(cnt))) * 100.0),
				"最大生命  +%d" % (cnt * 6)]
		elif key == "guile":
			lines2 = ["远程伤害  +%d%%" % dmg_b,
				"远程间隔  −%.1f%%" % ((1.0 - pow(0.96, float(cnt))) * 100.0),
				"弹道速度  +%d%%  ·  最大生命  +%d" % [cnt * 4, cnt * 4]]
		else:
			lines2 = ["重近战伤害  +%d%%" % dmg_b,
				"重近战间隔  −%.1f%%" % ((1.0 - pow(0.98, float(cnt))) * 100.0),
				"击退  +%d%%  ·  最大生命  +%d" % [cnt * 10, cnt * 14]]
		for li in range(lines2.size()):
			_text(g.f_sans, lines2[li], 866.0, dy + float(li) * 21.0, 13, SOFT if cnt > 0 else MUTED)
		sy += 148.0


# ---------- 标题、后台大厅与设置 ----------
func _wrapped(text: String, size: int, max_width: float) -> Array:
	var out: Array = []
	var token_rx := RegEx.new()
	token_rx.compile("[A-Za-z0-9]+(?:[.][0-9A-Za-z]+)*[%]?|.")
	for paragraph in text.split("\n"):
		var cur := ""
		for found in token_rx.search_all(paragraph):
			var ch: String = found.get_string()
			if cur != "" and _tw(g.f_sans, cur + ch, size) > max_width:
				if "。，、；：？！）」』】".contains(ch):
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
	g.draw_rect(Rect2(0, 0, 1280, 720), INK)
	_text(g.f_display, "LAST ENCORE", 70.0, 104.0, 24, GOLD)
	_text(g.f_display, "终场铃", 62.0, 250.0, 126, CREAM)
	_rule(70.0, 505.0, 275.0, _a(GOLD, 0.55))
	_text(g.f_sans, "把今晚，再演一遍。", 70.0, 332.0, 30, CREAM)
	_text(g.f_sans, "WASD 移动    左键攻击    右键技能    空格闪步", 70.0, 666.0, 13, SOFT)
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
	var hot_c: bool = TITLE_CONTINUE.has_point(g._mouse())
	_button(TITLE_CONTINUE, "读取存档" if has_save else "暂无存档",
		GOLD if has_save else Color("#222435"), Color("#18131b") if has_save else MUTED, hot_c, 17)
	var hot_n: bool = TITLE_NEW.has_point(g._mouse())
	if bool(g.title_confirm_new):
		_ghost_button(TITLE_NEW, "再点一次 · 确认覆盖存档", D.ROSE, hot_n, 15)
	else:
		_ghost_button(TITLE_NEW, "开始新游戏", GOLD, hot_n, 16)
	var hot_s: bool = TITLE_SETTINGS.has_point(g._mouse())
	_ghost_button(TITLE_SETTINGS, "设置", SOFT, hot_s, 15)
	var hot_q: bool = TITLE_QUIT.has_point(g._mouse())
	_ghost_button(TITLE_QUIT, "退出游戏", MUTED, hot_q, 14)
	_ghost_button(TITLE_DEV, "全解锁（开发）", GOLD, TITLE_DEV.has_point(g._mouse()), 12)
	if not String(g.lobby_msg).is_empty():
		_text(g.f_sans, String(g.lobby_msg), 820.0, 652.0, 12, GOLD)
	_right(g.f_mono, "v1.13.2  /  LAST ENCORE", 1216.0, 696.0, 10, _a(MUTED, 0.55))


func lobby_char_rect(i: int) -> Rect2:
	return Rect2(64.0 + float(i) * 272.0, 118.0, 252.0, 226.0)


func lobby_skill_rect(i: int) -> Rect2:
	return Rect2(64.0 + float(i) * 272.0, 356.0, 252.0, 204.0)


func draw_lobby() -> void:
	g.draw_rect(Rect2(0, 0, 1280, 720), INK)
	_text(g.f_display, "后台排练厅", 64.0, 62.0, 38, CREAM)
	_text(g.f_sans, "终场铃  ·  演出准备", 66.0, 86.0, 12, MUTED)
	_right(g.f_display, "%d 枚升级碎片" % int(g.profile.shards), 1216.0, 58.0, 23, GOLD)
	_right(g.f_sans, "登场 %d  ·  通关 %d" % [int(g.profile.runs), int(g.profile.wins)], 1216.0, 85.0, 11, MUTED)
	_rule(64.0, 1216.0, 105.0, _a(LINE, 0.95))
	var now_s: float = float(Time.get_ticks_msec()) / 1000.0
	for i in range(3):
		var c = D.CHARS[i]
		var base := lobby_char_rect(i)
		var x: float = base.position.x
		var y: float = base.position.y
		var chosen: bool = i == int(g.selected_char)
		var hover: bool = base.has_point(g._mouse())
		if chosen or hover:
			g.draw_rect(base, Color("#161826") if chosen else Color("#10121e"))
		if chosen:
			g.draw_rect(base, c.accent, false, 1.0)
		_text(g.f_sans, c.role, x + 18.0, y + 28.0, 12, c.accent)
		_right(g.f_mono, "Lv.%d / %d" % [int(g.profile.levels[i]), D.MAX_CHAR_LEVEL], x + base.size.x - 16.0, y + 28.0, 11, GOLD if chosen else MUTED)
		_text(g.f_display, c.name, x + 18.0, y + 68.0, 32, CREAM)
		g._draw_character(Vector2(x + base.size.x * 0.5 + 14.0, y + 141.0), sin(now_s * 1.2) * 0.22, i,
			now_s + float(i) * 1.4, 0.0, 1.0)
		var card_hp: int = int(round(float(c.hp) * (1.0 + 0.06 * float(int(g.profile.levels[i]) - 1))))
		var card_speed: int = int(round(float(c.speed) * (1.0 + 0.03 * float(int(g.profile.levels[i]) - 1))))
		_text(g.f_sans, "%s  ·  生命 %d  ·  移速 %d" % [c.passive_name, card_hp, card_speed], x + 18.0, y + 212.0, 11, SOFT if chosen else MUTED)

	var ci: int = int(g.selected_char)
	var cc = D.CHARS[ci]
	var level: int = int(g.profile.levels[ci])
	var equipped: int = int(g.profile.skills[ci])
	var sets: Array = D.SKILL_SETS[cc.id]
	for i in range(3):
		var def: Dictionary = sets[i]
		var r := lobby_skill_rect(i)
		var x2: float = r.position.x
		var y2: float = r.position.y
		var unlocked: bool = int(def.unlock) <= level
		var active: bool = i == equipped and unlocked
		var hover2: bool = r.has_point(g._mouse())
		if active:
			g.draw_rect(r, Color("#171927"))
			g.draw_rect(r, _a(cc.accent, 0.9), false, 1.0)
		elif hover2:
			g.draw_rect(r, Color("#11131f"))
		_text(g.f_sans, "右键技能  ·  %d" % (i + 1), x2 + 18.0, y2 + 24.0, 11, cc.accent if active else MUTED)
		_right(g.f_sans, "已装备" if active else ("点击装备" if unlocked else "Lv.%d 解锁" % int(def.unlock)),
			x2 + r.size.x - 16.0, y2 + 24.0, 11, cc.accent if active else MUTED)
		_text(g.f_display, String(def.name), x2 + 18.0, y2 + 61.0, 27, CREAM if unlocked else _a(MUTED, 0.62))
		_rule(x2 + 18.0, x2 + r.size.x - 16.0, y2 + 76.0, _a(LINE, 0.8))
		var lines: Array = _wrapped(String(def.line), 12, r.size.x - 36.0)
		var line_col: Color = SOFT if unlocked else _a(MUTED, 0.58)
		for li in range(lines.size()):
			_text(g.f_sans, String(lines[li]), x2 + 18.0, y2 + 99.0 + float(li) * 18.0, 12, line_col)
		_text(g.f_sans, String(def.detail), x2 + 18.0, y2 + 161.0, 11, cc.accent if unlocked else MUTED)
		_text(g.f_sans, "基础冷却 %.1f 秒" % float(def.cd), x2 + 18.0, y2 + 186.0, 11, MUTED)
	if int(sets[equipped].unlock) > level:
		equipped = 0

	# Right side: transparent arithmetic for the selected performer.
	g.draw_line(Vector2(884.0, 122.0), Vector2(884.0, 560.0), _a(LINE, 0.8), 1.0, true)
	_text(g.f_sans, "当前演员", 908.0, 137.0, 11, MUTED)
	_text(g.f_display, cc.name, 908.0, 177.0, 34, CREAM)
	_text(g.f_sans, "%s  ·  %s" % [cc.role, cc.english], 908.0, 197.0, 10, cc.accent)
	var hp_now: float = float(cc.hp) * (1.0 + 0.06 * float(level - 1))
	var atk_now: int = int(round(3.0 * float(level - 1)))
	var spd_now: int = int(round(float(cc.speed) * (1.0 + 0.03 * float(level - 1))))
	var hpn: float = float(cc.hp) * (1.0 + 0.06 * float(level))
	var atkn: int = int(round(3.0 * float(level)))
	var spdn: int = int(round(float(cc.speed) * (1.0 + 0.03 * float(level))))
	_text(g.f_sans, "等级成长", 908.0, 233.0, 12, GOLD)
	var row_specs := [
		["生命上限", "%.0f" % hp_now, ("→ %.0f" % hpn) if level < D.MAX_CHAR_LEVEL else ""],
		["基础攻击", "+%d%%" % atk_now, ("→ +%d%%" % atkn) if level < D.MAX_CHAR_LEVEL else ""],
		["移动速度", "%d" % spd_now, ("→ %d" % spdn) if level < D.MAX_CHAR_LEVEL else ""],
	]
	for ri in range(row_specs.size()):
		var ry: float = 260.0 + float(ri) * 29.0
		_text(g.f_sans, row_specs[ri][0], 908.0, ry, 12, SOFT)
		_right(g.f_mono, row_specs[ri][1], 1104.0, ry, 13, CREAM)
		if row_specs[ri][2] != "":
			_text(g.f_mono, row_specs[ri][2], 1120.0, ry, 13, cc.accent)
		_rule(908.0, 1216.0, ry + 10.0, _a(LINE, 0.55))
	_text(g.f_sans, "每位演员最高 Lv.5，1 / 3 / 5 级各解锁一套右键技能。", 908.0, 358.0, 11, MUTED)
	_text(g.f_sans, "升级只加基础数值，不会重置碎片之外的进度。", 908.0, 376.0, 11, MUTED)
	_text(g.f_sans, "当前装备  ·  " + String(sets[equipped].name), 908.0, 424.0, 13, GOLD)
	_text(g.f_sans, "右键/" + String(sets[equipped].name) + "  基础冷却 %.1f 秒" % float(sets[equipped].cd), 908.0, 446.0, 11, SOFT)
	var cost: int = g._level_cost(level)
	if level >= D.MAX_CHAR_LEVEL:
		_text(g.f_sans, "已满级。换一位演员继续练，或直接登台。", 908.0, 496.0, 12, MUTED)
		_button(LOBBY_UPGRADE, "已满级", Color("#222435"), MUTED, false, 15)
	else:
		var can: bool = int(g.profile.shards) >= cost
		_text(g.f_sans, "升到 Lv.%d 需要 %d 碎片（现有 %d）" % [level + 1, cost, int(g.profile.shards)], 908.0, 496.0, 12, GOLD if can else MUTED)
		_button(LOBBY_UPGRADE, "升级演员  ·  E  ·  %d 碎片" % cost,
			Color("#e6b770") if can else Color("#222435"), Color("#18131b") if can else MUTED, LOBBY_UPGRADE.has_point(g._mouse()), 14)
	_text(g.f_sans, "演出结束会按通关进度结算碎片；升级永久保存。", 908.0, 540.0, 11, MUTED)

	var hs: bool = LOBBY_START.has_point(g._mouse())
	_button(LOBBY_START, "登台开演  ·  Enter", Color("#e9b96e"), Color("#18131b"), hs, 17)
	_ghost_button(LOBBY_BACK, "返回标题 · Esc", SOFT, LOBBY_BACK.has_point(g._mouse()), 12)
	_right(g.f_sans, "1 / 2 / 3 选角    ·    E 升级    ·    点击技能槽装备", 1216.0, 660.0, 12, MUTED)
	if not String(g.lobby_msg).is_empty():
		_ctr(g.f_sans, String(g.lobby_msg), 640.0, 703.0, 13, GOLD)


func setting_slider_rect(i: int) -> Rect2:
	return Rect2(420.0, 184.0 + float(i) * 58.0, 360.0, 8.0)


func draw_settings() -> void:
	g.draw_rect(Rect2(0, 0, 1280, 720), INK)
	_text(g.f_display, "设置", 64.0, 88.0, 48, CREAM)
	_rule(64.0, 1216.0, 142.0, _a(LINE, 0.95))
	var labels := ["主音量", "音效 / 音乐"]
	for i in range(2):
		var y: float = 188.0 + float(i) * 58.0
		var key: String = "master" if i == 0 else "sfx"
		var value: float = float(g.profile.settings[key])
		_text(g.f_sans, labels[i], 100.0, y, 20, CREAM)
		var track := setting_slider_rect(i)
		g.draw_line(track.position, Vector2(track.end.x, track.position.y), _a(LINE, 1.0), 5.0, true)
		g.draw_line(track.position, Vector2(track.position.x + track.size.x * value, track.position.y), GOLD, 5.0, true)
		var kp := Vector2(track.position.x + track.size.x * value, track.position.y)
		g.draw_circle(kp, 7.0, GOLD)
		g.draw_circle(kp, 3.0, INK)
		_right(g.f_mono, "%d%%" % int(round(value * 100.0)), 1010.0, y + 2.0, 18, SOFT)
	# Rows for switches. These are controls, not decorative icons.
	var opts := [
		["显示伤害数字", "", SETTING_DMGNUM, "damage_numbers"],
		["画面震动", "关闭后不再晃动镜头", SETTING_SHAKE, "screen_shake"],
		["全屏显示", "", SETTING_FULLSCREEN, "fullscreen"],
	]
	for j in range(opts.size()):
		var yy: float = 402.0 + float(j) * 40.0
		_text(g.f_sans, String(opts[j][0]), 100.0, yy, 18, CREAM)
		_text(g.f_sans, String(opts[j][1]), 330.0, yy, 12, MUTED)
		var rr: Rect2 = opts[j][2]
		var on: bool = bool(g.profile.settings[String(opts[j][3])])
		_ghost_button(rr, "已开启" if on else "已关闭", GOLD if on else MUTED, rr.has_point(g._mouse()), 12)
	var resolution: Vector2i = g.WINDOW_RESOLUTIONS[clampi(int(g.profile.settings.resolution), 0, g.WINDOW_RESOLUTIONS.size() - 1)]
	_text(g.f_sans, "窗口分辨率", 100.0, 522.0, 18, CREAM)
	_text(g.f_sans, "点击切换 · 仅窗口模式生效", 330.0, 522.0, 12, MUTED)
	_ghost_button(SETTING_RESOLUTION, "%d × %d" % [resolution.x, resolution.y], GOLD,
		SETTING_RESOLUTION.has_point(g._mouse()), 12)
	_button(SETTING_BACK, "返回", Color("#e6b770"), Color("#18131b"), SETTING_BACK.has_point(g._mouse()), 15)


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
			"mirror": _lobby_tag(pm, "梳妆镜 · 升级", "按 E 升级" if near == "mirror" else "靠近后按 E", GOLD, near == "mirror"),
			"wardrobe": _lobby_tag(pw, "戏服架 · 换技能", "按 E 换技能" if near == "wardrobe" else "靠近后按 E", D.GUILE_COLOR, near == "wardrobe"),
			"exit": _lobby_tag(pe, "上场门 · 登台", "按 E 开演" if near == "exit" else "靠近后按 E", GOLD, near == "exit"),
		}

	# Thin HUD: the scene remains visible between the two bars.
	g.draw_rect(Rect2(0, 0, 1280, 76), Color("#090b13"), true)
	g.draw_line(Vector2(0, 76), Vector2(1280, 76), _a(LINE, 1.0), 1.0)
	_text(g.f_display, "终场铃", 32.0, 45.0, 29, CREAM)
	_text(g.f_sans, "后台排练厅", 152.0, 38.0, 17, CREAM)
	_text(g.f_display, "%s · %s" % [c.name, c.role], 486.0, 45.0, 23, c.accent)
	_text(g.f_sans, "Lv.%d" % level, 748.0, 43.0, 16, GOLD)
	_text(g.f_sans, "生命 %d    攻击 +%d%%    移速 %d    右键「%s」" % [int(round(hp_now)), atk_pct, speed_now, String(sk.name)], 486.0, 65.0, 13, BODY)
	_right(g.f_sans, "%d 枚升级碎片" % int(g.profile.shards), 1245.0, 38.0, 18, GOLD)

	# Bottom controls sit on a single solid strip instead of another card.
	g.draw_rect(Rect2(0, 640, 1280, 80), Color("#090b13"), true)
	g.draw_line(Vector2(0, 640), Vector2(1280, 640), _a(LINE, 1.0), 1.0)
	_ghost_button(LOBBY_STATS_RECT, "演员属性", SOFT, LOBBY_STATS_RECT.has_point(g._mouse()), 13)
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
	_text(g.f_display, "终场铃", 32.0, 45.0, 29, CREAM)
	_text(g.f_sans, "后台排练厅", 152.0, 38.0, 17, CREAM)
	_ctr(g.f_display, "挑选今晚上场的演员", 640.0, 48.0, 29, CREAM)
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
	_button(LOBBY_SELECT_OK, "确认上场", Color("#e9b96e"), Color("#18131b"), LOBBY_SELECT_OK.has_point(mouse), 16)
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
	_text(g.f_display, c.name, 64.0, 201.0, 48, CREAM)
	_text(g.f_sans, "%s  ·  %s" % [c.role, c.english], 172.0, 196.0, 12, c.accent)
	_draw_portrait(ci, Rect2(78.0, 216.0, 252.0, portrait_height(252.0)), c.accent)
	_text(g.f_sans, "被动  ·  " + c.passive_name, 64.0, 496.0, 14, c.accent)
	_block(g.f_sans, c.passive_text, 64.0, 519.0, 13, BODY, 19.0)

	_text(g.f_sans, "等级", 412.0, 153.0, 12, c.accent)
	_text(g.f_display, "Lv.%d / %d" % [lev, D.MAX_CHAR_LEVEL], 412.0, 202.0, 34, CREAM)
	if not maxed:
		_text(g.f_mono, "下一级  Lv.%d" % next_lev, 718.0, 198.0, 14, GOLD)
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
	_text(g.f_display, "戏服架", 64.0, 72.0, 40, CREAM)
	_rule(64.0, 1216.0, 116.0, _a(GOLD, 0.32))
	var mouse: Vector2 = g._mouse()
	for i in range(D.SKILL_SETS[c.id].size()):
		var item = D.SKILL_SETS[c.id][i]
		var rect: Rect2 = WARDROBE_OPTION_RECTS[i]
		var unlocked: bool = lev >= int(item.unlock)
		var equipped: bool = equipped_id == String(item.id)
		var hot: bool = rect.has_point(mouse) and unlocked
		var accent: Color = c.accent if unlocked else _a(MUTED, 0.46)
		g.draw_rect(rect, Color("#151726") if equipped else (Color("#111321") if hot else Color("#0d0f1b")), true)
		if equipped:
			g.draw_rect(rect, _a(GOLD, 0.75), false, 1.0)
		elif hot:
			g.draw_rect(rect, _a(GOLD, 0.36), false, 1.0)
		else:
			g.draw_rect(rect, _a(LINE, 0.7), false, 1.0)
		var x: float = rect.position.x + 26.0
		var y: float = rect.position.y
		_text(g.f_sans, ["右键技能  ·  壹", "右键技能  ·  贰", "右键技能  ·  叁"][i], x, y + 34.0, 12, accent)
		_right(g.f_sans, "已装备" if equipped else ("点击装备" if unlocked else "Lv.%d 解锁" % int(item.unlock)), x + 308.0, y + 34.0, 12, GOLD if equipped else accent)
		_text(g.f_display, String(item.name), x, y + 90.0, 34, CREAM if unlocked else _a(MUTED, 0.55))
		var line_col: Color = BODY if unlocked else _a(MUTED, 0.45)
		var body: Array = _wrapped(String(item.line), 14, 312.0)
		for bi in range(body.size()):
			_text(g.f_sans, String(body[bi]), x, y + 124.0 + float(bi) * 23.0, 14, line_col)
		var detail_y: float = y + 124.0 + float(body.size()) * 23.0 + 22.0
		_rule(x, x + 308.0, detail_y - 3.0, _a(LINE, 0.8))
		var detail_lines: Array = _wrapped(String(item.detail), 12, 312.0)
		for di in range(detail_lines.size()):
			_text(g.f_sans, String(detail_lines[di]), x, detail_y + 18.0 + float(di) * 19.0, 12, GOLD if unlocked else _a(MUTED, 0.45))
		# Fixed level baseline, using the same formulas as combat. In-run
		# scroll bonuses are layered on top when the actor enters a run.
		var damage: Dictionary = g._skill_damage_preview(ci, String(item.id), lev)
		var stats_y: float = maxf(y + 266.0, detail_y + 18.0 + float(detail_lines.size()) * 19.0 + 8.0)
		_rule(x, x + 308.0, stats_y, _a(LINE, 0.85 if unlocked else 0.4))
		_text(g.f_sans, "基础伤害", x, stats_y + 19.0, 11, _a(accent, 0.92))
		_right(g.f_sans, "当前 Lv.%d" % lev, x + 308.0, stats_y + 19.0, 11, _a(accent, 0.76))
		var damage_text: String = String(damage.value)
		_text(g.f_mono, damage_text, x, stats_y + 56.0, 30, accent if unlocked else _a(MUTED, 0.58))
		_text(g.f_sans, String(damage.caption), x + g._tw(g.f_mono, damage_text, 30) + 10.0, stats_y + 52.0, 12, SOFT if unlocked else _a(MUTED, 0.42))
		for ni in range(damage.notes.size()):
			_text(g.f_sans, String(damage.notes[ni]), x, stats_y + 79.0 + float(ni) * 18.0, 12,
				BODY if unlocked else _a(MUTED, 0.44))
		_text(g.f_mono, "基础冷却  %.1f 秒" % float(item.cd), x, y + 398.0, 13, accent)
		_text(g.f_sans, "解锁条件  ·  Lv.%d" % int(item.unlock), x, y + 418.0, 11, _a(MUTED, 0.82))

	if not String(g.lobby_msg).is_empty():
		_ctr(g.f_sans, String(g.lobby_msg), 640.0, 674.0, 13, GOLD)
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

	_text(g.f_display, c.name, 64.0, 198.0, 48, CREAM)
	_text(g.f_sans, "%s  ·  %s" % [c.role, c.english], 172.0, 193.0, 12, c.accent)
	_draw_portrait(ci, Rect2(84.0, 212.0, 252.0, portrait_height(252.0)), c.accent)
	var ly := 480.0
	_text(g.f_sans, "被动  ·  " + c.passive_name, 64.0, ly, 14, c.accent)
	var passive_lines: Array = _wrapped(c.passive_text, 13, 304.0)
	for i in range(passive_lines.size()):
		_text(g.f_sans, String(passive_lines[i]), 64.0, ly + 23.0 + float(i) * 18.0, 13, BODY)
	ly += 23.0 + float(passive_lines.size()) * 18.0 + 14.0
	_text(g.f_sans, "当前装备  ·  " + String(sk.name), 64.0, ly, 14, GOLD)
	var skill_lines: Array = _wrapped(String(sk.line), 13, 304.0)
	for i in range(skill_lines.size()):
		_text(g.f_sans, String(skill_lines[i]), 64.0, ly + 23.0 + float(i) * 18.0, 13, BODY)
	var cooldown_y: float = ly + 23.0 + float(skill_lines.size()) * 18.0 + 4.0
	_text(g.f_sans, "右键技能  ·  基础冷却 %.1f 秒" % float(sk.cd), 64.0, cooldown_y, 12, c.accent)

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
