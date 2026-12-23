extends SceneTree
## Headless logic smoke test for the v1.18 regression suite.

const I18N = preload("res://src/i18n.gd")
var g
var fails := 0

func _initialize() -> void:
	call_deferred("run")

func check(cond: bool, name: String) -> void:
	if cond:
		print("ok   ", name)
	else:
		fails += 1
		print("FAIL ", name)

func run() -> void:
	g = load("res://src/game.gd").new()
	root.add_child(g)
	await process_frame
	g.set_process(false)

	# --- i18n ---
	I18N.set_lang("zh")
	check(I18N.t("设置") == "设置", "zh passthrough")
	I18N.set_lang("en")
	check(I18N.t("设置") == "Settings", "exact literal")
	check(I18N.t("Cool") == "Cool", "unknown passthrough")
	var s1: String = "已肃清 %d / %d 间    ·    小头目 #%d    ·    场主 #%d    ·    可选支路 %d 间" % [3, 5, 2, 5, 2]
	check(I18N.t(s1) == "Cleared 3 / 5    ·    Miniboss #2    ·    Headliner #5    ·    Optional 2 rooms", "template numeric")
	check(I18N.t("靠近后按 E") == "Press E when near", "trailing placeholder")
	check(I18N.t("阿拍  ·  三条戏路，选一条继续") == "Ati  ·  Choose a path to continue", "composite name + template")
	check(I18N.t("第 2 幕  ·  紧板") == "Act 2  ·  Tightening Beat", "template + data name")
	check(I18N.t("已为 阿拍 装备「强拍」。") == "Ati now equips “Downbeat”.", "captured name translated")
	check(I18N.t("阿拍  ·  已回复 20% 生命") == "Ati  ·  Restored 20% HP", "%% literal")
	check(I18N.t("每清空一间戏台，\n额外得到 1 枚彩筹。") == "Each room cleared grants\n1 extra token.", "multiline exact")
	check(I18N.t("冷却 %.1f 秒" % 5.2) == "Cooldown 5.2 s", "float template")
	I18N.set_lang("zh")

	# --- key bindings ---
	check(g._key_action(KEY_W) == "move_up", "default W")
	check(g._key_action(KEY_SPACE) == "dash", "default Space")
	check(g._key_action(KEY_KP_ENTER) == "confirm", "keypad enter")
	g._assign_key("dash", KEY_Q)
	check(g._key_of("dash") == KEY_Q, "assign dash to Q")
	g._assign_key("map", KEY_Q)
	check(g._key_of("dash") == KEY_TAB and g._key_of("map") == KEY_Q, "conflict swap")
	g._reset_keybinds()
	check(g._key_of("dash") == KEY_SPACE, "reset defaults")

	# --- trinkets & special rooms ---
	g._begin_run(0)
	await process_frame
	check(g.player.get("trinkets", []) == [], "run starts with no trinkets")
	var loots: Array = g.room_loot.values()
	check(loots.has("trinket") and loots.has("shop"), "trinket + shop rooms generated")
	g._take_trinket("stub")
	check(g._has_trinket("stub"), "take trinket")
	g._take_trinket("teapot")
	g.run_stats["camp_heals"] = 0
	check(g._rest_cost() == 0, "teapot makes first rest free")
	g._make_reward("trinket", 0)
	check(g.state == g.STATE_REWARD and String(g.reward.get("type", "")) == "trinket" and g.reward.options.size() == 3, "trinket reward has 3 options")
	g._make_reward("shop", 0)
	check(String(g.reward.get("type", "")) == "shop" and g.reward.options.size() == 3, "shop reward has 3 options")
	g.run_stats.coins = 99
	g._choose_reward(1)
	check(String(g.reward.get("type", "")) == "trinket", "shop trinket opens chooser")
	check(int(g.run_stats.coins) == 93, "shop trinket costs 6")
	var before: int = (g.player.trinkets as Array).size()
	g._choose_reward(0)
	check((g.player.trinkets as Array).size() == before + 1, "choosing trinket adds it")
	check(g.reward.is_empty() and g.state == g.STATE_PLAY, "reward closes back to play")

	# --- Jingzhe sky bolts: one quiet synthesized thump per hit ---
	check(not g.sfx.has("raw_zap") and not g.sfx.has("thunder"), "jz bolts no longer load the harsh two-layer recordings")
	check(g.sfx.has("jz_strike") and g.sfx["jz_strike"].size() == 2, "jz bolts have two dedicated synthesized variants")
	var soft_thump: AudioStreamWAV = g._make_wave(520.0, 180.0, 0.09, 0.08, 0.16)
	g.sfx["jz_strike"] = [soft_thump]
	g.sfx_cursor = 0
	g._resolve_jz_strike({"pos": g.player.pos, "radius": 64.0, "dmg": 1.0, "volley": 2})
	check(g.sfx_cursor == 1, "one jz strike plays exactly one sound")
	check(g.audio_players[0].stream == soft_thump, "jz strike uses its dedicated soft thump")
	check(absf(g.audio_players[0].pitch_scale - 1.0) <= 0.0251, "jz strike stays near its steady pitch")
	check(is_equal_approx(g.audio_players[0].volume_db, -8.0), "jz strike uses the quieter call volume")

	print("SMOKE DONE fails=", fails)
	g.queue_free()
	await process_frame
	await process_frame
	quit(0 if fails == 0 else 1)
