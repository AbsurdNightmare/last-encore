extends SceneTree
## Regression for the in-run character sheet and its trinket pages.

const D = preload("res://src/data.gd")
const I18N = preload("res://src/i18n.gd")
var fails := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		fails += 1
	print("ok   " if ok else "FAIL ", label)

func run() -> void:
	var g = load("res://src/game.gd").new()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g._begin_run(0)
	g._on_key(g._key_of("stats"))
	check(g.stats_open and g.stats_tab == 0, "character sheet opens on paths")
	g._on_key(KEY_DOWN)
	check(g.stats_focus == 1, "keyboard selects a path")
	g._on_key(KEY_RIGHT)
	check(g.stats_tab == 1 and g.stats_focus == 0 and g._stats_count() == 0, "empty trinket tab opens")
	g.queue_redraw()
	await process_frame
	for trinket in D.TRINKETS:
		g.player.trinkets.append(String(trinket.id))
	g._on_click(g.ui.stats_page_rect(1).get_center())
	check(g.stats_focus == 6, "next page selects its first trinket")
	g._on_click(g.ui.stats_page_rect(1).get_center())
	check(g.stats_focus == 12, "last partial page is reachable")
	g._on_key(KEY_UP)
	check(g.stats_focus == 11, "keyboard crosses trinket pages")
	g._on_click(g.ui.stats_row_rect(1, 0).get_center())
	check(g.stats_focus == 6, "click selects a visible trinket")
	g.queue_redraw()
	await process_frame
	g._on_click(g.ui.STATS_TABS[0].get_center())
	check(g.stats_tab == 0 and g.stats_focus == 0, "click returns to paths")
	var fits := true
	for lang in [I18N.LANG_ZH, I18N.LANG_EN]:
		I18N.set_lang(lang)
		for defs in D.ACTOR_PATHS.values():
			for path in defs:
				var height := 0.0
				for tier in path.levels:
					var lines: Array = g.ui._wrapped(String(tier.desc), 10, 370.0)
					height += 31.0 + float(lines.size()) * 14.0
				if height > 305.0:
					fits = false
	I18N.set_lang(I18N.LANG_ZH)
	check(fits, "all path descriptions fit the detail area in both languages")
	# English character sheets have longer passive/skill prose and trinket text.
	# Verify both dedicated columns stay inside their dividers at the real fonts.
	I18N.set_lang(I18N.LANG_EN)
	var en_left_fits := true
	var en_weapon_fits := true
	var compact_actors := 0
	for ci in range(D.CHARS.size()):
		var lay: Dictionary = g.ui.stats_left_layout(ci)
		if float(lay.bottom) > 678.0:
			en_left_fits = false
		if bool(lay.compact):
			compact_actors += 1
		var w: Dictionary = D.WEAPONS[D.CHARS[ci].weapon]
		var wsize: int = g.ui._fit_size(g.f_display, String(w.name), 30, 312.0, 22)
		if g.ui._tw(g.f_display, String(w.name), wsize) > 312.0:
			en_weapon_fits = false
	check(en_left_fits and compact_actors >= 3, "English passive and skill blocks tighten only overflowing actors and stay above the divider")
	check(en_weapon_fits, "English weapon names fit the stats column")
	var tabs_fit := true
	for tab in range(2):
		var label: String = ["本轮戏路", "后台杂物"][tab]
		var rect: Rect2 = g.ui.STATS_TABS[tab]
		if g.ui._tw(g.f_sans, label, 15) > rect.size.x - 16.0:
			tabs_fit = false
	check(tabs_fit and g.ui._tw(g.f_sans, "←→ 切换栏目  ·  ↑↓ 选择", 11) <= 390.0, "English stats tabs and footer fit their column")
	var trinkets_fit := true
	for tr in D.TRINKETS:
		var row_size: int = g.ui._fit_size(g.f_sans, String(tr.name), 15, 330.0, 11)
		var title_size: int = g.ui._fit_size(g.f_sans, String(tr.name), 18, 390.0, 12)
		var desc_lines: Array = g.ui._wrapped(String(tr.desc), 14, 380.0)
		var fit_row: bool = g.ui._tw(g.f_sans, String(tr.name), row_size) <= 330.0
		var fit_title: bool = g.ui._tw(g.f_sans, String(tr.name), title_size) <= 390.0
		var fit_tag: bool = g.ui._tw(g.f_sans, String(tr.tag), 12) <= 390.0
		if not fit_row or not fit_title or not fit_tag or desc_lines.size() > 5:
			trinkets_fit = false
	check(trinkets_fit, "all English trinket rows, tags and descriptions fit the dedicated panel")
	var skill_cards_fit := true
	var skill_card_count := 0
	for lang in [I18N.LANG_ZH, I18N.LANG_EN]:
		I18N.set_lang(lang)
		for ci in range(D.CHARS.size()):
			g.player.char = ci
			g.player.skill_slot = 0
			for opt in g._skill_swap_options():
				skill_card_count += 1
				var lay: Dictionary = g.ui.reward_desc_layout(String(opt.desc), D.REWARD_CARD_W)
				var lines: Array = lay.lines
				if lines.is_empty() or float(lay.button_y) + 38.0 > 292.0 or float(lay.stat_y) >= float(lay.button_y):
					skill_cards_fit = false
				for line in lines:
					if g.ui._tw(g.f_sans, String(line), int(lay.size)) > D.REWARD_CARD_W - 56.0:
						skill_cards_fit = false
				var stat_label: String = I18N.t(String(opt.stats))
				var stat_size: int = g.ui._fit_size(g.f_sans, stat_label, 12, D.REWARD_CARD_W - 56.0, 10)
				if g.ui._tw(g.f_sans, stat_label, stat_size) > D.REWARD_CARD_W - 56.0:
					skill_cards_fit = false
	var expected_cards: int = D.CHARS.size() * 4
	check(skill_card_count == expected_cards and skill_cards_fit, "all Chinese/English skill-swap cards wrap inside their card and button bounds")
	I18N.set_lang(I18N.LANG_ZH)
	g._on_key(g._key_of("stats"))
	check(not g.stats_open, "character sheet closes")
	print("STATS DONE fails=", fails)
	g.queue_free()
	await process_frame
	quit(0 if fails == 0 else 1)
