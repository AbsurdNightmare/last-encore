extends Node2D
## 终场铃 · LAST ENCORE
## A compact top-down roguelike variety show. Everything you see is drawn procedurally
## with Godot's CanvasItem API — no imported models, textures or fonts are required.
## Controls: WASD/arrows, mouse aim + LMB attack, Q signature skill, Space dash,
## Everything is clickable. Esc pauses; menus and cards are chosen with the mouse.

const D = preload("res://src/data.gd")
const ARENA = D.ARENA
const STATE_MENU = 0
const STATE_PLAY = 1
const STATE_REWARD = 2
const STATE_CURTAIN = 3
const STATE_PAUSE = 4
const STATE_DEAD = 5
const STATE_VICTORY = 6
const STATE_SETTINGS = 7
const STATE_LOBBY = 8
const SAVE_PATH := "user://last_encore_profile.json"
const LEVEL_COSTS := [4, 7, 10, 13]
const WEAPON_GLYPH = {
	"drumsticks": "槌", "scissors": "剪", "stool": "凳", "horn": "号",
	"hat": "杖", "program": "单", "umbrella": "伞", "ladle": "勺",
	"salute": "枪",
}
const ROOM_GAP_X := 336.0
const ROOM_GAP_Y := 392.0
const CELL_W := 1212.0 + ROOM_GAP_X
const CELL_H := 1212.0 + ROOM_GAP_Y
const CORRIDOR_HALF := 90.0
const WINDOW_RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1440, 810), Vector2i(1600, 900), Vector2i(1920, 1080)]
const REWIND_SIZE := 1.8

# ---------- runtime state ----------
var state = STATE_MENU
var anim_time = 0.0
var sim_time = 0.0
var menu_sel = 0
var selected_char = 0
var floor_i = 0
var room_i = 0
var floor_map: Array = []
var room_visited: Dictionary = {}
var room_graph: Dictionary = {}
var room_depth: Dictionary = {}
var room_optional: Dictionary = {}
var room_loot: Dictionary = {}
var room_pillars: Dictionary = {}
var room_spikes: Dictionary = {}
var floor_corridors: Array = []
var mini_boss_idx := 0
var big_boss_idx := 0
var map_name = ""
var map_open = false
var stats_open = false
var camp_msg := ""
var lobby_selecting := true
var lobby_panel := ""
var door_armed = false
var run_seed = 1
var player: Dictionary = {}
var puppet_turn_uid: int = -1
var puppet_gap_t: float = 0.0
var stats: Dictionary = {"edge": 0, "guile": 0, "poise": 0}
var run_stats: Dictionary = {}
var enemies: Array = []
var p_bullets: Array = []
var e_bullets: Array = []
var enemy_fx: Array = []
var enemy_fx_seq: int = 0
var zones: Array = []
var waves: Array = []
var rings: Array = []
var slashes: Array = []
var particles: Array = []
var floaters: Array = []
var flairs: Array = []
var reward: Dictionary = {}
var room_active = false
var input_grace = 0.0
var screen_flash = 0.0
var flash_color = Color("#ffffff")
var hit_stop := 0.0
var camera_shake := 0.0
var hit_chain := 0
var best_hit_chain := 0
var hit_chain_t := 0.0
var hit_chain_flash := 0.0
var uid_counter = 0
var rng = RandomNumberGenerator.new()
var fx_rng = RandomNumberGenerator.new()
var sfx_rng = RandomNumberGenerator.new()

# ---------- presentation resources ----------
var f_sans: SystemFont
var f_display: SystemFont
var f_mono: SystemFont
var ui_style: StyleBoxFlat
var camera_center := Vector2(640.0, 690.0)
var dust: Array = []
var audio_players: Array = []
var sfx_last_variant: Dictionary = {}
var sfx: Dictionary = {}
var sfx_cursor = 0
var bgm_tracks: Dictionary = {}
var bgm_player: AudioStreamPlayer
var bgm_key := ""
var diorama
var stage_view: SubViewport
var ui
var profile: Dictionary = {}
var settings_from := STATE_MENU
var lobby_msg := ""
var title_confirm_new := false
var run_shard_gain := 0
var run_reward_claimed := false
var setting_drag := -1
var run_loading := 0.0
var loading_next_floor := false
var night_i := 0
var run_nights: Array = [0, 1, 2]
var loading_total := 1.15
var loading_overlay
var victory_cinematic
var victory_cinematic_done := false
var clear_wait := 0.0
var pending_clear_reward := false
var portal_active := false
var portal_done := false
var portal_pos := Vector2.ZERO

const MENU_START_RECT = Rect2(488, 624, 304, 48)
const PAUSE_RESUME_RECT = Rect2(490, 388, 300, 54)
const PAUSE_QUIT_RECT = Rect2(524, 456, 232, 44)
const CURTAIN_BUTTON_RECT = Rect2(500, 558, 280, 52)
const DEAD_BUTTON_RECT = Rect2(466, 560, 348, 52)
const VICTORY_BUTTON_RECT = Rect2(466, 592, 348, 52)
const LOBBY_BOUNDS := Rect2(250.0, 258.0, 780.0, 322.0)
const LOBBY_MIRROR := Vector2(304.0, 326.0)
const LOBBY_WARDROBE := Vector2(968.0, 326.0)
const LOBBY_EXIT := Vector2(640.0, 238.0)
const LOBBY_SPOTS := [Vector2(268.0, 438.0), Vector2(414.0, 468.0), Vector2(560.0, 466.0), Vector2(706.0, 466.0), Vector2(852.0, 468.0), Vector2(1004.0, 434.0)]
const LOBBY_ACTOR_RADIUS := 23.0
const LOBBY_FURNITURE := [Rect2(211.0, 259.0, 186.0, 62.0), Rect2(892.0, 262.0, 152.0, 56.0)]
var lobby_actors: Array = []
var lobby_near := ""

# Every night uses the same enemy pacing and durability baseline. Which three
# nights were drawn may change the show, never the damage numbers.
const ENEMY_HP_REF := 1.75
const ENEMY_DMG_REF := 1.35
const ENEMY_SPEED_REF := 1.10
const THEMED_AI_SPECIES := [
	"heckler", "inverted_heckler", "bronze_heckler", "drowned_horn",
	"falling_anchor", "coral_lantern", "mask_jester", "ribbon_dancer",
	"mirror_waiter", "champagne_muse", "briar_ravager",
	"bellflower_watcher", "wisteria_maid",
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	fx_rng.seed = 481516
	sfx_rng.seed = 271828
	rng.seed = int(Time.get_ticks_usec()) & 0x7fffffff
	_make_fonts()
	ui_style = StyleBoxFlat.new()
	ui_style.anti_aliasing = true
	for i in range(52):
		dust.append({
			"x": fx_rng.randf_range(20.0, 1260.0),
			"y": fx_rng.randf_range(80.0, 690.0),
			"r": fx_rng.randf_range(0.8, 2.2),
			"sp": fx_rng.randf_range(4.0, 14.0),
			"ph": fx_rng.randf_range(0.0, TAU),
			"amp": fx_rng.randf_range(4.0, 16.0),
		})
	_build_sfx()
	_build_bgm()
	_setup_3d_stage()
	ui = preload("res://src/ui.gd").new(self)
	profile = _load_profile()
	selected_char = int(profile.selected)
	menu_sel = selected_char
	_apply_settings()
	_apply_window_settings()
	state = STATE_MENU
	queue_redraw()


func _default_profile() -> Dictionary:
	return {
		"version": 4, "shards": 0, "levels": [1, 1, 1, 1, 1, 1], "skills": [0, 0, 0, 0, 0, 0],
		"selected": 0, "settings": {"master": 0.8, "sfx": 0.8, "fullscreen": true, "damage_numbers": true,
			"screen_shake": true, "resolution": 0},
		"run": "", "runs": 0, "wins": 0,
	}


func _load_profile() -> Dictionary:
	var p := _default_profile()
	if not FileAccess.file_exists(SAVE_PATH):
		return p
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not parsed is Dictionary:
		return p
	var saved_version: int = int(parsed.get("version", 0))
	for key in p.keys():
		if not parsed.has(key):
			continue
		if typeof(p[key]) == TYPE_INT and typeof(parsed[key]) in [TYPE_INT, TYPE_FLOAT]:
			# JSON reads whole numbers back as floats. Keep shards, wins and the
			# selected actor as integers so their typed fields survive a reload.
			p[key] = int(parsed[key])
		elif typeof(parsed[key]) == typeof(p[key]):
			p[key] = parsed[key]
	# Older saves had fewer actors. Grow them in place; each newly added
	# performer starts at level one without losing existing progression.
	var saved_levels = parsed.get("levels", [])
	var saved_skills = parsed.get("skills", [])
	p.levels.clear()
	p.skills.clear()
	for i in range(D.CHARS.size()):
		var lev: int = clampi(int(saved_levels[i]) if i < saved_levels.size() else 1, 1, D.MAX_CHAR_LEVEL)
		var sk: int = clampi(int(saved_skills[i]) if i < saved_skills.size() else 0, 0, 2)
		p.levels.append(lev)
		p.skills.append(sk if int(D.SKILL_SETS[D.CHARS[i].id][sk].unlock) <= lev else 0)
	var default_settings: Dictionary = _default_profile().settings
	for setting_key in default_settings.keys():
		if not p.settings.has(setting_key):
			p.settings[setting_key] = default_settings[setting_key]
	if saved_version < 4:
		p.settings.fullscreen = true
	p.version = 4
	p.selected = clampi(int(p.selected), 0, D.CHARS.size() - 1)
	p.shards = maxi(0, int(p.shards))
	for key in ["master", "sfx"]:
		p.settings[key] = clampf(float(p.settings[key]), 0.0, 1.0)
	p.settings.fullscreen = bool(p.settings.fullscreen)
	p.settings.damage_numbers = bool(p.settings.damage_numbers)
	p.settings.screen_shake = bool(p.settings.screen_shake)
	p.settings.resolution = clampi(int(p.settings.resolution), 0, WINDOW_RESOLUTIONS.size() - 1)
	if not p.run is String:
		p.run = ""
	return p


func _save_profile() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(profile))
	file.close()
	return true


func _apply_settings() -> void:
	var idx := AudioServer.get_bus_index("SFX")
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")
	for p in audio_players:
		p.bus = "SFX"
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(profile.settings.master))))
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, float(profile.settings.sfx))))


func _apply_window_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if bool(profile.settings.fullscreen):
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var res: Vector2i = WINDOW_RESOLUTIONS[clampi(int(profile.settings.resolution), 0, WINDOW_RESOLUTIONS.size() - 1)]
	DisplayServer.window_set_size(res)
	var screen: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen)
	if usable.size.x > 0 and usable.size.y > 0:
		DisplayServer.window_set_position(usable.position + Vector2i(maxi(0, (usable.size.x - res.x) / 2),
			maxi(0, (usable.size.y - res.y) / 2)))


func _set_setting_drag(x: float) -> void:
	if setting_drag < 0 or setting_drag > 1:
		return
	var track: Rect2 = ui.setting_slider_rect(setting_drag)
	var key: String = "master" if setting_drag == 0 else "sfx"
	profile.settings[key] = clampf((x - track.position.x) / track.size.x, 0.0, 1.0)
	_apply_settings()


func _new_game() -> void:
	var kept_settings: Dictionary = profile.get("settings", {}).duplicate(true)
	profile = _default_profile()
	if not kept_settings.is_empty():
		profile.settings = kept_settings
	selected_char = 0
	menu_sel = 0
	title_confirm_new = false
	lobby_msg = ""
	_apply_settings()
	_apply_window_settings()
	_go_lobby()
	_save_profile()


func _has_progress() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	if int(profile.shards) > 0 or int(profile.runs) > 0 or not String(profile.run).is_empty():
		return true
	for lev in profile.levels:
		if int(lev) > 1:
			return true
	return false


func _request_new_game() -> void:
	# A second click confirms overwriting an existing record.
	if _has_progress() and not title_confirm_new:
		title_confirm_new = true
		_play_sfx("click", 1.05, -5.0)
		return
	_new_game()


func _read_save_from_title() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		lobby_msg = "还没有存档。先开一局新游戏吧。"
		_play_sfx("hurt", 1.4, -12.0)
		return
	profile = _load_profile()
	_apply_settings()
	_apply_window_settings()
	selected_char = int(profile.selected)
	menu_sel = selected_char
	title_confirm_new = false
	if not String(profile.run).is_empty() and _resume_saved_run():
		lobby_msg = "已读取存档，回到离开时的那间戏台。"
		_play_sfx("down", 1.0, -5.0)
		return
	_go_lobby()
	lobby_msg = "存档已读取。"
	_play_sfx("down", 1.0, -5.0)


func _lobby_pick_char(ci: int) -> void:
	selected_char = ci
	menu_sel = ci
	profile.selected = ci
	lobby_msg = ""
	_save_profile()
	_play_sfx("click", 0.94 + ci * 0.05, -4.0)


func _go_title() -> void:
	# Leaving through the pause menu stores the whole run as var_to_str text.
	state = STATE_MENU
	map_open = false
	stats_open = false
	title_confirm_new = false
	_clear_transients()
	_play_sfx("click", 0.8, -4.0)


func _go_lobby() -> void:
	state = STATE_LOBBY
	map_open = false
	stats_open = false
	lobby_panel = ""
	lobby_selecting = true
	lobby_actors.clear()
	for i in range(D.CHARS.size()):
		lobby_actors.append({
			"pos": LOBBY_SPOTS[i], "facing": Vector2(0.0, 1.0),
			"walk_t": 0.0, "moving": false,
		})
	lobby_near = ""
	camera_center = Vector2(640.0, 390.0)
	_clear_transients()
	_play_sfx("click", 0.92, -4.0)


func _lobby_step(dir: int) -> void:
	var ci: int = posmod(int(selected_char) + dir, D.CHARS.size())
	selected_char = ci
	menu_sel = ci
	profile.selected = ci
	lobby_msg = ""
	_save_profile()


func _confirm_lobby_actor() -> void:
	if not lobby_selecting:
		return
	lobby_selecting = false
	lobby_panel = ""
	var active: Dictionary = lobby_actors[int(selected_char)]
	active.pos = LOBBY_SPOTS[int(selected_char)]
	active.facing = Vector2(0.0, 1.0)
	active.moving = false
	active.walk_t = 0.0
	lobby_msg = "%s 已上场。" % D.CHARS[int(selected_char)].name
	_save_profile()
	_play_sfx("down", 1.15, -5.0)


func _lobby_interact() -> void:
	if lobby_near == "":
		return
	_lobby_open_station(lobby_near)


func _lobby_open_station(station: String) -> void:
	lobby_msg = ""
	if station == "mirror":
		lobby_panel = "mirror"
		_play_sfx("click", 1.0, -4.0)
	elif station == "wardrobe":
		lobby_panel = "wardrobe"
		_play_sfx("click", 1.0, -4.0)
	elif station == "exit":
		_start_run(selected_char)


func _level_cost(level: int) -> int:
	return int(LEVEL_COSTS[clampi(level - 1, 0, LEVEL_COSTS.size() - 1)])


func _char_level(ci: int) -> int:
	return int(profile.levels[ci])


func _equipped_skill(ci: int) -> Dictionary:
	var sets: Array = D.SKILL_SETS[D.CHARS[ci].id]
	return sets[clampi(int(profile.skills[ci]), 0, 2)]


func _upgrade_selected() -> void:
	var ci: int = int(selected_char)
	var lev := _char_level(ci)
	if lev >= D.MAX_CHAR_LEVEL:
		lobby_msg = "已满级"
		return
	var cost := _level_cost(lev)
	if int(profile.shards) < cost:
		lobby_msg = "碎片不足，还差 %d 枚" % (cost - int(profile.shards))
		_play_sfx("hurt", 1.4, -12.0)
		return
	profile.shards = int(profile.shards) - cost
	profile.levels[ci] = lev + 1
	var unlocked: Array = []
	for s in D.SKILL_SETS[D.CHARS[ci].id]:
		if int(s.unlock) == lev + 1:
			unlocked.append(String(s.name))
	lobby_msg = "%s 升到了 Lv.%d" % [D.CHARS[ci].name, lev + 1]
	if not unlocked.is_empty():
		lobby_msg = "%s 升到了 Lv.%d，解锁新技能「%s」！" % [D.CHARS[ci].name, lev + 1, unlocked[0]]
	_save_profile()
	_play_sfx("down", 1.2, -6.0)


func _dev_unlock_all() -> void:
	# Development shortcut: open all five actors' three skills and stock enough
	# shards for anything else the player wants to try immediately.
	for i in range(D.CHARS.size()):
		profile.levels[i] = D.MAX_CHAR_LEVEL
	profile.shards = maxi(int(profile.shards), 999)
	title_confirm_new = false
	if state == STATE_MENU:
		_go_lobby()
	lobby_msg = "已全解锁"
	_save_profile()
	_play_sfx("down", 1.25, -5.0)


func _select_skill(ci: int, slot: int) -> void:
	var def: Dictionary = D.SKILL_SETS[D.CHARS[ci].id][slot]
	if int(def.unlock) > _char_level(ci):
		lobby_msg = "「%s」要到 Lv.%d 才解锁。" % [def.name, int(def.unlock)]
		_play_sfx("hurt", 1.4, -12.0)
		return
	profile.skills[ci] = slot
	lobby_msg = "已为 %s 装备「%s」。" % [D.CHARS[ci].name, def.name]
	_save_profile()
	_play_sfx("click", 1.1, -5.0)


func _cycle_lobby_skill() -> void:
	var ci: int = int(selected_char)
	var sets: Array = D.SKILL_SETS[D.CHARS[ci].id]
	var usable: Array = []
	for i in range(sets.size()):
		if int(sets[i].unlock) <= _char_level(ci):
			usable.append(i)
	if usable.size() <= 1:
		lobby_msg = "升到 Lv.3 / Lv.5 解锁其余技能"
		return
	var at: int = usable.find(int(profile.skills[ci]))
	if at < 0:
		at = 0
	var next_slot: int = int(usable[(at + 1) % usable.size()])
	profile.skills[ci] = next_slot
	lobby_msg = "%s 换上了「%s」。" % [D.CHARS[ci].name, String(sets[next_slot].name)]
	_save_profile()
	_play_sfx("click", 1.08, -5.0)


func _save_run_snapshot() -> void:
	if player.is_empty():
		return
	var snap := {
		"selected": selected_char, "floor_i": floor_i, "room_i": room_i,
		"night_i": night_i, "run_nights": run_nights,
		"floor_map": floor_map, "room_visited": room_visited, "room_graph": room_graph,
		"room_depth": room_depth, "room_optional": room_optional, "room_loot": room_loot,
		"mini_boss_idx": mini_boss_idx, "big_boss_idx": big_boss_idx, "map_name": map_name,
		"run_seed": run_seed, "uid_counter": uid_counter, "sim_time": sim_time,
		"player": player, "stats": stats, "run_stats": run_stats,
		"room_active": room_active, "run_shard_gain": run_shard_gain,
		"run_reward_claimed": run_reward_claimed,
	}
	profile.run = var_to_str(snap)
	_save_profile()


func _resume_saved_run() -> bool:
	if not profile.run is String or String(profile.run).is_empty():
		return false
	var snap = str_to_var(String(profile.run))
	if not snap is Dictionary or not snap.has("player"):
		return false
	selected_char = int(snap.selected)
	floor_i = int(snap.floor_i)
	run_nights = _sanitize_run_nights(snap.get("run_nights", [0, 1, 2]))
	night_i = _night_index_at(floor_i)
	room_i = int(snap.room_i)
	floor_map = snap.floor_map
	room_visited = snap.room_visited
	room_graph = snap.room_graph
	room_depth = snap.room_depth
	room_optional = snap.room_optional
	room_loot = snap.room_loot
	mini_boss_idx = int(snap.mini_boss_idx)
	big_boss_idx = int(snap.big_boss_idx)
	map_name = String(snap.map_name)
	run_seed = int(snap.run_seed)
	uid_counter = int(snap.uid_counter)
	sim_time = float(snap.sim_time)
	player = snap.player
	for key in ["paths", "rhythm_stack", "rhythm_t", "echo_t", "guard_cd", "guard_ready", "guard_break_seq", "dash_mark_hit", "tempest_amp", "tempest_finale", "fusillade_duration", "spark_ended",
			"jz_cap_cd", "twin_volley_seq", "twin_hit_uids", "twin_b0", "twin_b1", "twin_bloom_done", "twin_link_left", "twin_reserved", "twin_chain_len",
			"twin_expected_main", "twin_main_hits", "twin_boost_volley", "twin_bloom_enabled", "cloth_seq", "cloth_expire", "cloth_layers", "cloth_cd", "streak", "streak_last_seq"]:
		if not player.has(key):
			player[key] = {} if key == "paths" or key == "dash_mark_hit" else (2.0 if key == "fusillade_duration" else false if key in ["tempest_finale", "spark_ended", "guard_ready"] else 0.0)
	for key in ["hk_combo", "hk_combo_t", "hk_echo_t", "hk_boost", "hk_haste_t", "hk_step_t", "hk_skill_haste_t", "hk_shield", "hk_shield_t", "hk_still_guard", "hk_still_t", "hk_guard_cd", "hk_borrow", "hk_field_t", "hk_swing_t", "hk_swing_arc", "hk_swing_full", "hk_echo_power", "hk_echo_done"]:
		if not player.has(key):
			player[key] = false if key in ["hk_boost", "hk_borrow", "hk_swing_full"] else 0
	if not player.has("hk_echo_dir"):
		player["hk_echo_dir"] = Vector2.UP
	if not player.has("hk_swing_dir"):
		player["hk_swing_dir"] = Vector2.UP
	if not player.has("hk_swing_reach"):
		player["hk_swing_reach"] = float(D.WEAPONS.staff.range)
	if not player.has("hk_echo_pos"):
		player["hk_echo_pos"] = Vector2.ZERO
	stats = snap.stats
	run_stats = snap.run_stats
	if not run_stats.has("coins"):
		run_stats["coins"] = 8
	if not run_stats.has("camp_heals"):
		run_stats["camp_heals"] = 0
	run_shard_gain = int(snap.run_shard_gain)
	run_reward_claimed = bool(snap.run_reward_claimed)
	_build_floor_corridors()
	_build_room_hazards()
	_clear_transients()
	room_active = bool(snap.room_active)
	if room_active:
		rng.seed = run_seed + floor_i * 997 + room_i * 37 + 11
		_spawn_room()
	camera_center = _room_center(room_i)
	state = STATE_PLAY
	camp_msg = ""
	input_grace = 0.3
	lobby_msg = ""
	return true


func _settle_run(win: bool) -> void:
	if run_reward_claimed:
		return
	run_reward_claimed = true
	var gained: int = int(rng.randi_range(3, 7)) + floor_i * 2 + (2 if win else 0) + mini(2, int(int(run_stats.rooms_cleared) / 4))
	run_shard_gain = gained
	profile.shards = int(profile.shards) + gained
	profile.runs = int(profile.runs) + 1
	if win:
		profile.wins = int(profile.wins) + 1
	profile.run = ""
	lobby_msg = "本次演出结算：获得 %d 枚升级碎片。" % run_shard_gain
	_save_profile()


func _sanitize_run_nights(value) -> Array:
	if value is Array and value.size() == D.RUN_ACTS:
		var picked: Array = []
		var valid := true
		for v in value:
			var n := int(v)
			if n < 0 or n >= D.FLOORS.size() or picked.has(n):
				valid = false
				break
			picked.append(n)
		if valid:
			return picked
	return [0, 1, 2]


func _roll_run_nights() -> Array:
	var local_rng := RandomNumberGenerator.new()
	local_rng.randomize()
	var pool: Array = []
	for i in range(D.FLOORS.size()):
		pool.append(i)
	for i in range(pool.size() - 1, 0, -1):
		var j := local_rng.randi_range(0, i)
		var tmp = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	return pool.slice(0, D.RUN_ACTS)


func _night_index_at(act: int) -> int:
	if run_nights.size() != D.RUN_ACTS:
		run_nights = [0, 1, 2]
	return int(run_nights[clampi(act, 0, D.RUN_ACTS - 1)])


func _loading_target_act() -> int:
	return clampi(floor_i + 1, 0, D.RUN_ACTS - 1) if loading_next_floor else 0


func _ensure_loading_overlay() -> void:
	if is_instance_valid(loading_overlay):
		return
	var script = load("res://src/loading_screen.gd")
	if script == null:
		return
	loading_overlay = script.new()
	loading_overlay.name = "LoadingScene"
	loading_overlay.game = self
	loading_overlay.z_index = 120
	add_child(loading_overlay)


func _begin_loading_transition() -> void:
	loading_total = 4.35 if loading_next_floor else 4.9
	run_loading = 0.001
	_ensure_loading_overlay()
	if is_instance_valid(loading_overlay):
		loading_overlay.open(_loading_target_act(), loading_total)


func _abandon_to_lobby() -> void:
	if state == STATE_PAUSE and not profile.get("run", "").is_empty():
		pass
	var had_run: bool = not player.is_empty() and not run_reward_claimed and int(run_stats.get("rooms_cleared", 0)) > 0
	if had_run:
		_settle_run(false)
	elif not run_reward_claimed:
		run_shard_gain = 0
		profile.run = ""
		_save_profile()
	lobby_msg = "本次登场获得 %d 枚升级碎片。" % run_shard_gain
	player = {}
	enemies.clear()
	_go_lobby()


func _setup_3d_stage() -> void:
	var layer := CanvasLayer.new()
	layer.name = "StageLayer"
	layer.layer = -1
	add_child(layer)
	var container := SubViewportContainer.new()
	container.name = "Stage3D"
	container.stretch = true
	container.position = Vector2.ZERO
	container.size = Vector2(1280, 720)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(container)
	stage_view = SubViewport.new()
	stage_view.name = "StageView"
	stage_view.own_world_3d = true
	stage_view.transparent_bg = false
	stage_view.msaa_3d = Viewport.MSAA_2X
	stage_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	stage_view.size = Vector2i(1280, 720)
	container.add_child(stage_view)
	diorama = preload("res://src/diorama.gd").new()
	diorama.name = "Diorama"
	diorama.game = self
	stage_view.add_child(diorama)


func _make_fonts() -> void:
	f_sans = SystemFont.new()
	f_sans.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC",
		"Source Han Sans SC", "SimHei", "sans-serif",
	])
	f_sans.font_weight = 500
	f_sans.allow_system_fallback = true
	f_display = SystemFont.new()
	f_display.font_names = PackedStringArray([
		"KaiTi", "STKaiti", "Kaiti SC", "SimSun", "Songti SC", "Noto Serif CJK SC",
		"Microsoft YaHei", "serif",
	])
	f_display.font_weight = 700
	f_display.allow_system_fallback = true
	f_mono = SystemFont.new()
	f_mono.font_names = PackedStringArray([
		"Cascadia Mono", "Consolas", "JetBrains Mono", "Microsoft YaHei UI", "monospace",
	])
	f_mono.font_weight = 600
	f_mono.allow_system_fallback = true


# ---------- real CC0 sound bank (Kenney packs, see assets/sfx/CREDITS.md) ----------
const SFX_ROOT := "res://assets/sfx/kenney/"


func _build_sfx() -> void:
	for i in range(18):
		var p = AudioStreamPlayer.new()
		add_child(p)
		audio_players.append(p)
	var bank := {
		"click": ["sfx_click_1.wav", "sfx_click_2.wav", "sfx_click_3.wav", "sfx_click_4.wav"],
		"tick": ["sfx_tick_1.wav", "sfx_tick_2.wav", "sfx_tick_3.wav", "sfx_tick_4.wav"],
		"down": ["sfx_drop_1.wav", "sfx_drop_2.wav", "sfx_drop_3.wav", "sfx_drop_4.wav"],
		"clear": ["sfx_confirm_1.wav", "sfx_confirm_2.wav", "sfx_confirm_3.wav"],
		"firework": ["sfx_glass_1.wav", "sfx_glass_2.wav", "sfx_glass_3.wav"],
		"deflect": ["sfx_glass_4.wav", "sfx_glass_5.wav"],
		"bell": ["sfx_bell_1.ogg", "sfx_bell_2.ogg", "sfx_bell_3.ogg", "sfx_bell_4.ogg", "sfx_bell_5.ogg"],
		"hit": ["sfx_punch_1.ogg", "sfx_punch_2.ogg", "sfx_punch_3.ogg", "sfx_punch_4.ogg", "sfx_punch_5.ogg"],
		"hurt": ["sfx_heavy_1.ogg", "sfx_heavy_2.ogg", "sfx_heavy_3.ogg"],
		"beat": ["sfx_soft_1.ogg", "sfx_soft_2.ogg", "sfx_soft_3.ogg", "sfx_soft_4.ogg", "sfx_soft_5.ogg"],
		"swing": ["sfx_swing_1.ogg", "sfx_swing_2.ogg", "sfx_swing_3.ogg", "sfx_swing_4.ogg", "sfx_swing_5.ogg"],
		"thread": ["sfx_thread_1.ogg", "sfx_thread_2.ogg"],
		"cloth": ["sfx_cloth_1.ogg", "sfx_cloth_2.ogg", "sfx_cloth_3.ogg", "sfx_cloth_4.ogg"],
		"skill": ["sfx_power_1.ogg", "sfx_power_2.ogg", "sfx_power_3.ogg", "sfx_power_4.ogg"],
		"dash": ["sfx_jump_1.ogg", "sfx_jump_2.ogg", "sfx_jump_3.ogg"],
		"raw_zap": ["sfx_zap_1.ogg", "sfx_zap_2.ogg"],
		"thunder": ["sfx_thunder_1.ogg", "sfx_thunder_2.ogg", "sfx_thunder_3.ogg"],
		"warn": ["sfx_error_1.wav", "sfx_error_2.wav", "sfx_low_tone.ogg"],
		"boss": ["sfx_boss_1.ogg", "sfx_boss_2.ogg", "sfx_bong.wav"],
	}
	for key in bank:
		var variants: Array = []
		for file_name in bank[key]:
			var resource = load(SFX_ROOT + String(file_name))
			if resource is AudioStream:
				variants.append(resource)
			else:
				push_warning("Missing sound asset: %s" % file_name)
		if not variants.is_empty():
			sfx[key] = variants
	# 惊蛰 v1.14: the wand is a rising electric laser, and its hit is a dry
	# crack. Both are synthesized here so no flying-hat recording remains.
	if not sfx.has("wand_fire"):
		sfx["wand_fire"] = [
			_make_wave(1180.0, 3100.0, 0.095, 0.16, 0.38),
			_make_wave(1440.0, 2850.0, 0.105, 0.20, 0.36),
		]
	if not sfx.has("wand_zap"):
		sfx["wand_zap"] = [
			_make_wave(2100.0, 420.0, 0.11, 0.55, 0.30),
			_make_wave(1700.0, 380.0, 0.12, 0.50, 0.28),
		]


# ---------- original looping score (synthesized for LAST ENCORE) ----------
func _build_bgm() -> void:
	var file_for := {"menu": "menu_nocturne.wav", "run": "run_caper.wav", "boss": "boss_last_encore.wav"}
	for key in ["menu", "run", "boss"]:
		var loaded = load("res://assets/music/%s" % String(file_for[key]))
		if loaded is AudioStreamWAV:
			var track: AudioStreamWAV = loaded.duplicate()
			track.loop_mode = AudioStreamWAV.LOOP_FORWARD
			track.loop_begin = 0
			track.loop_end = int(round(track.get_length() * float(track.mix_rate)))
			bgm_tracks[key] = track
	bgm_player = AudioStreamPlayer.new()
	bgm_player.name = "OriginalScore"
	bgm_player.bus = "SFX"
	bgm_player.volume_db = -4.0
	add_child(bgm_player)


func _bgm_wanted() -> String:
	match state:
		STATE_MENU, STATE_SETTINGS, STATE_LOBBY, STATE_VICTORY:
			return "menu"
		STATE_PLAY, STATE_PAUSE, STATE_REWARD, STATE_CURTAIN, STATE_DEAD:
			for enemy in enemies:
				if bool(enemy.get("is_boss", false)):
					return "boss"
			return "run"
	return ""


func _sync_bgm() -> void:
	var wanted := _bgm_wanted()
	if wanted == bgm_key or not bgm_tracks.has(wanted):
		return
	bgm_key = wanted
	bgm_player.stream = bgm_tracks[wanted]
	bgm_player.play()


func _make_wave(f0: float, f1: float, dur: float, noise: float, vol: float) -> AudioStreamWAV:
	var rate = 22050
	var n = int(rate * dur)
	var data = PackedByteArray()
	data.resize(n * 2)
	var phase = 0.0
	for i in range(n):
		var k = float(i) / float(n)
		var f = lerp(f0, f1, k)
		phase += TAU * f / float(rate)
		var env = pow(1.0 - k, 1.55) * min(1.0, k * 24.0)
		var v = sin(phase) * (1.0 - noise) + sfx_rng.randf_range(-1.0, 1.0) * noise
		data.encode_s16(i * 2, int(clamp(v * env * vol, -1.0, 1.0) * 32767.0))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream


func _play_sfx(sound: String, pitch: float = 1.0, db: float = 0.0) -> void:
	if not sfx.has(sound) or audio_players.is_empty():
		return
	var variants: Array = sfx[sound]
	if variants.is_empty():
		return
	var pick: int = sfx_rng.randi_range(0, variants.size() - 1)
	if variants.size() > 1 and pick == int(sfx_last_variant.get(sound, -1)):
		pick = (pick + 1) % variants.size()
	sfx_last_variant[sound] = pick
	var p = audio_players[sfx_cursor % audio_players.size()]
	sfx_cursor += 1
	p.stream = variants[pick]
	# Real recordings already carry their own pitch. Keep intended call-site
	# differences, but add only a tiny variation so repeated hits breathe.
	var jitter: float = 0.0
	if sound != "click" and sound != "tick":
		jitter = sfx_rng.randf_range(-0.025, 0.025)
	p.pitch_scale = clampf(pitch + jitter, 0.55, 1.8)
	p.volume_db = db
	p.play()


# ---------- input ----------
func _unhandled_input(event: InputEvent) -> void:
	if run_loading > 0.0:
		return
	if is_instance_valid(victory_cinematic) and victory_cinematic.has_method("is_running") and victory_cinematic.is_running():
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
			victory_cinematic.skip_victory()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_on_key(event.keycode)
	elif event is InputEventMouseMotion and state == STATE_SETTINGS and setting_drag >= 0:
		_set_setting_drag(event.position.x)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_click(event.position)
	elif event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and setting_drag >= 0:
		setting_drag = -1
		_save_profile()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if state == STATE_PLAY and not map_open and not stats_open:
			_use_skill()


func _on_key(key: int) -> void:
	if key == KEY_F11:
		profile.settings.fullscreen = DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN
		_apply_window_settings()
		_save_profile()
		return
	if key == KEY_F8 and (state == STATE_MENU or state == STATE_LOBBY):
		_dev_unlock_all()
		return
	match state:
		STATE_MENU:
			if key == KEY_ENTER or key == KEY_KP_ENTER:
				_read_save_from_title()
			elif key == KEY_N:
				_request_new_game()
			elif key == KEY_O:
				settings_from = STATE_MENU
				state = STATE_SETTINGS
		STATE_LOBBY:
			if lobby_selecting:
				if key == KEY_A or key == KEY_LEFT:
					_lobby_step(-1)
				elif key == KEY_D or key == KEY_RIGHT:
					_lobby_step(1)
				elif key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
					_confirm_lobby_actor()
				elif key == KEY_ESCAPE:
					_save_profile()
					_go_title()
			elif lobby_panel == "mirror":
				if key == KEY_ESCAPE or key == KEY_C:
					lobby_panel = ""
					lobby_msg = ""
				elif key == KEY_E:
					_upgrade_selected()
					_play_sfx("click", 1.0, -5.0)
			elif lobby_panel == "wardrobe":
				if key == KEY_ESCAPE or key == KEY_C:
					lobby_panel = ""
					lobby_msg = ""
			elif stats_open:
				if key == KEY_C or key == KEY_ESCAPE:
					stats_open = false
					_play_sfx("click", 1.08, -6.0)
			elif key == KEY_C:
				stats_open = true
				_play_sfx("click", 1.08, -6.0)
			elif key == KEY_E:
				_lobby_interact()
			elif key == KEY_ESCAPE:
				_save_profile()
				_go_title()
		STATE_SETTINGS:
			if key == KEY_ESCAPE or key == KEY_ENTER or key == KEY_KP_ENTER:
				state = settings_from
				_save_profile()
		STATE_PLAY:
			if key == KEY_ESCAPE:
				if map_open:
					map_open = false
					input_grace = 0.12
				elif stats_open:
					stats_open = false
					input_grace = 0.12
				else:
					state = STATE_PAUSE
				_play_sfx("click", 0.8, -4.0)
			elif key == KEY_TAB:
				map_open = not map_open
				stats_open = false
				if not map_open:
					input_grace = 0.12
				_play_sfx("click", 1.06, -6.0)
			elif key == KEY_C:
				stats_open = not stats_open
				map_open = false
				input_grace = 0.12
				_play_sfx("click", 1.08, -6.0)
			elif key == KEY_SPACE:
				_try_dash()
			elif key == KEY_E and not map_open and not stats_open and room_i == 0 and not room_active:
				_try_rest()
			elif key == KEY_E and portal_active:
				_use_portal()
		STATE_CURTAIN:
			if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
				_advance_floor()
		STATE_PAUSE:
			if key == KEY_ESCAPE or key == KEY_ENTER or key == KEY_KP_ENTER:
				state = STATE_PLAY
				input_grace = 0.12
			elif key == KEY_M:
				_save_run_snapshot()
				_go_title()
			elif key == KEY_L:
				_abandon_to_lobby()
		STATE_DEAD:
			if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
				_go_lobby()
			elif key == KEY_ESCAPE:
				_go_title()
		STATE_VICTORY:
			if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE or key == KEY_ESCAPE:
				_go_lobby()


func _on_click(pos: Vector2) -> void:
	match state:
		STATE_MENU:
			if ui.TITLE_CONTINUE.has_point(pos):
				_read_save_from_title()
			elif ui.TITLE_DEV.has_point(pos):
				_dev_unlock_all()
			elif ui.TITLE_NEW.has_point(pos):
				_request_new_game()
			elif ui.TITLE_SETTINGS.has_point(pos):
				settings_from = STATE_MENU
				title_confirm_new = false
				state = STATE_SETTINGS
				_play_sfx("click", 1.0, -4.0)
			elif ui.TITLE_QUIT.has_point(pos):
				_save_profile()
				get_tree().quit()
			else:
				title_confirm_new = false
		STATE_LOBBY:
			if lobby_selecting:
				if ui.LOBBY_SELECT_OK.has_point(pos):
					_confirm_lobby_actor()
				else:
					for i in range(D.CHARS.size()):
						if ui.roster_rect(i).has_point(pos):
							_lobby_pick_char(i)
							break
				return
			if lobby_panel == "mirror":
				if ui.LOBBY_BACK.has_point(pos):
					lobby_panel = ""
					lobby_msg = ""
					return
				if ui.MIRROR_UPGRADE_RECT.has_point(pos) and int(profile.levels[selected_char]) < D.MAX_CHAR_LEVEL:
					_upgrade_selected()
				return
			if lobby_panel == "wardrobe":
				if ui.LOBBY_BACK.has_point(pos):
					lobby_panel = ""
					lobby_msg = ""
					return
				for i in range(D.SKILL_SETS[D.CHARS[selected_char].id].size()):
					if ui.WARDROBE_OPTION_RECTS[i].has_point(pos):
						_select_skill(selected_char, i)
						return
				return
			if stats_open:
				stats_open = false
				return
			for station in ui.lobby_click_rects.keys():
				if (ui.lobby_click_rects[station] as Rect2).has_point(pos):
					_lobby_open_station(String(station))
					return
			if ui.LOBBY_DEV_RECT.has_point(pos):
				_dev_unlock_all()
				return
			if ui.LOBBY_STATS_RECT.has_point(pos):
				stats_open = true
				_play_sfx("click", 1.08, -6.0)
				return
		STATE_SETTINGS:
			for i in range(2):
				var track: Rect2 = ui.setting_slider_rect(i)
				if track.grow(12.0).has_point(pos):
					setting_drag = i
					_set_setting_drag(pos.x)
					return
			if ui.SETTING_DMGNUM.has_point(pos):
				profile.settings.damage_numbers = not bool(profile.settings.damage_numbers)
				_save_profile()
				_play_sfx("click", 1.08, -5.0)
			elif ui.SETTING_FULLSCREEN.has_point(pos):
				profile.settings.fullscreen = not bool(profile.settings.fullscreen)
				_apply_window_settings()
				_save_profile()
				_play_sfx("click", 1.0, -5.0)
			elif ui.SETTING_SHAKE.has_point(pos):
				profile.settings.screen_shake = not bool(profile.settings.screen_shake)
				_save_profile()
				_play_sfx("click", 1.04, -5.0)
			elif ui.SETTING_RESOLUTION.has_point(pos):
				profile.settings.resolution = (int(profile.settings.resolution) + 1) % WINDOW_RESOLUTIONS.size()
				_apply_window_settings()
				_save_profile()
				_play_sfx("click", 1.04, -5.0)
			elif ui.SETTING_BACK.has_point(pos):
				state = settings_from
				_save_profile()
				_play_sfx("click", 0.95, -5.0)
		STATE_REWARD:
			var options = reward.get("options", [])
			for i in range(options.size()):
				if _reward_rect(i).has_point(pos):
					_choose_reward(i)
					return
		STATE_PLAY:
			if room_i == 0 and not room_active and not map_open and not stats_open and ui.REST_BUTTON_RECT.has_point(pos):
				_try_rest()
				return
		STATE_CURTAIN:
			if CURTAIN_BUTTON_RECT.has_point(pos):
				_advance_floor()
		STATE_PAUSE:
			if PAUSE_RESUME_RECT.has_point(pos):
				state = STATE_PLAY
				input_grace = 0.12
				_play_sfx("click", 1.0, -4.0)
			elif PAUSE_QUIT_RECT.has_point(pos):
				_save_run_snapshot()
				_go_title()
			elif ui.PAUSE_ABANDON.has_point(pos):
				_abandon_to_lobby()
		STATE_DEAD:
			if DEAD_BUTTON_RECT.has_point(pos):
				_go_lobby()
		STATE_VICTORY:
			if VICTORY_BUTTON_RECT.has_point(pos) or MENU_START_RECT.has_point(pos):
				_go_lobby()


func _move_input() -> Vector2:
	var mv = Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		mv.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		mv.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		mv.y += 1.0
	return mv.normalized() if mv.length_squared() > 0.0 else Vector2.ZERO


func _mouse() -> Vector2:
	return get_local_mouse_position()


func _aim_world() -> Vector2:
	# The board is now much larger than the camera. Convert the desktop mouse
	# from screen space to board space through the real 3D camera.
	if is_instance_valid(diorama) and diorama.has_method("world_from_screen"):
		return diorama.world_from_screen(get_viewport().get_mouse_position())
	return camera_center + (get_viewport().get_mouse_position() - Vector2(640.0, 360.0))


func _menu_index_at(pos: Vector2) -> int:
	for i in range(3):
		if _menu_card_rect(i).has_point(pos):
			return i
	return -1


func _menu_card_rect(i: int) -> Rect2:
	var total = 3.0 * D.MENU_CARD_W + 2.0 * D.MENU_CARD_GAP
	var left = (1280.0 - total) * 0.5
	return Rect2(left + i * (D.MENU_CARD_W + D.MENU_CARD_GAP), D.MENU_CARD_Y, D.MENU_CARD_W, D.MENU_CARD_H)


func _reward_rect(i: int) -> Rect2:
	# Maxed paths retire from the offer, so two (or one) remaining cards are
	# re-centred instead of hugging the left edge of a three-card layout.
	var count: int = clampi(int(reward.get("options", []).size()), 1, 3)
	var total = float(count) * D.REWARD_CARD_W + float(count - 1) * D.REWARD_CARD_GAP
	var left = (1280.0 - total) * 0.5
	return Rect2(left + i * (D.REWARD_CARD_W + D.REWARD_CARD_GAP), D.REWARD_CARD_Y, D.REWARD_CARD_W, D.REWARD_CARD_H)


# ---------- run & room lifecycle ----------
func _clear_transients() -> void:
	enemies.clear()
	p_bullets.clear()
	e_bullets.clear()
	enemy_fx.clear()
	zones.clear()
	waves.clear()
	rings.clear()
	slashes.clear()
	particles.clear()
	floaters.clear()
	flairs.clear()
	reward = {}
	screen_flash = 0.0


func _to_menu() -> void:
	state = STATE_MENU
	map_open = false
	stats_open = false
	_clear_transients()
	_play_sfx("click", 0.8, -4.0)


func _start_run(ci: int) -> void:
	if run_loading > 0.0 or state == STATE_PLAY:
		return
	selected_char = ci
	run_nights = _roll_run_nights()
	loading_next_floor = false
	# 新一局从 00:00 起读：过场在 _begin_run 之前播放，上一局的用时不能串进来。
	run_stats["time"] = 0.0
	_begin_loading_transition()
	_play_sfx("click", 0.9, -5.0)


func _begin_run(ci: int) -> void:
	selected_char = ci
	profile.selected = ci
	profile.run = ""
	run_reward_claimed = false
	run_shard_gain = 0
	stats = {"edge": 0, "guile": 0, "poise": 0}
	run_stats = {
		"kills": 0, "attacks": 0, "damage_dealt": 0.0, "time": 0.0,
		"rooms_cleared": 0, "scrolls": 0, "paths_taken": 0, "hits_taken": 0, "boss_kills": 0, "coins": 8, "camp_heals": 0,
	}
	camp_msg = ""
	hit_stop = 0.0
	camera_shake = 0.0
	hit_chain = 0
	best_hit_chain = 0
	hit_chain_t = 0.0
	hit_chain_flash = 0.0
	sim_time = 0.0
	uid_counter = 0
	run_seed = int(Time.get_ticks_usec()) % 999983 + 17
	_clear_transients()
	player = _make_player(ci)
	floor_i = 0
	room_i = 0
	_enter_floor(0)
	_go_lobby_silent_for_run()


func _go_lobby_silent_for_run() -> void:
	# Keeps the lobby exit sound out of the first frame of a run.
	_save_profile()


func _make_player(ci: int) -> Dictionary:
	var c = D.CHARS[ci]
	var lv := _char_level(ci)
	return {
		"char": ci, "pos": Vector2(640.0, 570.0), "radius": 15.0,
		"facing": Vector2(0.0, -1.0), "weapon": c.weapon,
		"max_hp": _max_hp_for_stats(), "hp": _max_hp_for_stats(), "attack_cd": 0.0, "skill_cd": 0.0,
		"skill_cd_max": _skill_cd(c), "dash_cd": 0.0, "dash_t": 0.0,
		"dash_dir": Vector2(0.0, -1.0), "iframe": 0.0, "walk_t": 0.0, "moving": false,
		"attack_seq": 0, "flash": 0.0, "second_wind": false, "alive": true,
		"skill_id": _equipped_skill(ci).id, "meta_level": lv,
		"encore_t": 0.0, "encore_tick": 0.0, "encore_cycle": 0,
		"charge_t": 0.0, "charge_dir": Vector2.UP, "charge_hit": {},
		"spark_t": 0.0, "spark_dir": Vector2.UP, "spark_hit": {}, "spark_dmg": 0.0, "spark_fx_t": 0.0,
		"tempest_t": 0.0, "tempest_tick": 0.0, "tempest_rate": 0.62,
		"curtain_seq": -1, "curtain_last_uid": -1,
		"fusillade_t": 0.0, "fusillade_tick": 0.0, "fusillade_aim": Vector2.UP, "fusillade_no": 0, "fusillade_duration": 2.0,
		"tune_dmg": 1.0, "tune_rate": 1.0, "tune_knock": 1.0,
		"paths": {}, "rhythm_stack": 0, "rhythm_t": 0.0, "echo_t": 0.0,
		"guard_cd": 0.0, "dash_mark_hit": {}, "tempest_amp": 0, "tempest_finale": false,
		"spark_ended": false,
		"guard_ready": false, "guard_break_seq": 0,
		"silk_slow_t": 0.0,
		"jz_cap_cd": 0.0,
		"twin_volley_seq": -1, "twin_hit_uids": {}, "twin_b0": -1, "twin_b1": -1,
		"twin_bloom_done": false, "twin_link_left": 0, "twin_reserved": {}, "twin_chain_len": 0,
		"twin_expected_main": 0, "twin_main_hits": 0, "twin_boost_volley": false, "twin_bloom_enabled": false,
		"cloth_seq": -1, "cloth_expire": 0.0, "cloth_layers": 0, "cloth_cd": 0.0,
		"streak": 0, "streak_last_seq": -1,
		"hk_combo": 0, "hk_combo_t": 0.0, "hk_echo_t": 0.0, "hk_echo_dir": Vector2.UP,
		"hk_boost": false, "hk_haste_t": 0.0, "hk_step_t": 0.0,
		"hk_shield": 0.0, "hk_shield_t": 0.0, "hk_guard_cd": 0.0, "hk_borrow": false,
		"hk_still_guard": false, "hk_still_t": 0.0,
		"hk_field_t": 0.0, "hk_swing_t": 0.0, "hk_swing_arc": 0.0, "hk_swing_reach": 148.0, "hk_swing_full": false,
		"hk_swing_dir": Vector2.UP,
		"hk_echo_power": 0.0, "hk_echo_pos": Vector2.ZERO, "hk_skill_haste_t": 0.0, "hk_echo_done": true,
	}


func _enter_floor(fi: int) -> void:
	floor_i = fi
	night_i = _night_index_at(floor_i)
	hit_stop = 0.0
	camera_shake = 0.0
	hit_chain = 0
	hit_chain_t = 0.0
	hit_chain_flash = 0.0
	portal_active = false
	room_i = 0
	run_stats["camp_heals"] = 0
	camp_msg = ""
	map_open = false
	stats_open = false
	rng.seed = run_seed + fi * 7013 + 5
	floor_map = _generate_floor_map()
	# 必须在 floor_map 正式赋值之后再摆机关：旧顺序在生成途中就调用，读到的
	# 还是上一层的房间表，导致普通房几乎刷不出柱子/地刺。
	_build_room_hazards()
	_build_floor_corridors()
	room_visited.clear()
	player.second_wind = (player.char == 2)
	player.pos = _room_center(0) + Vector2(0.0, 152.0)
	player.facing = Vector2(0.0, -1.0)
	player.dash_t = 0.0
	player.dash_cd = 0.0
	player.iframe = 0.0
	player.spark_t = 0.0
	player.tempest_t = 0.0
	player.tempest_tick = 0.0
	player.fusillade_t = 0.0
	player.fusillade_tick = 0.0
	player.curtain_seq = -1
	player.jz_cap_cd = 0.0
	player.twin_volley_seq = -1
	player.twin_hit_uids = {}
	player.twin_b0 = -1
	player.twin_b1 = -1
	player.twin_bloom_done = false
	player.twin_link_left = 0
	player.twin_reserved = {}
	player.twin_chain_len = 0
	player.twin_expected_main = 0
	player.twin_main_hits = 0
	player.twin_boost_volley = false
	player.twin_bloom_enabled = false
	player.cloth_seq = -1
	player.cloth_expire = 0.0
	player.cloth_layers = 0
	player.cloth_cd = 0.0
	player.streak = 0
	player.streak_last_seq = -1
	for key in ["hk_combo", "hk_combo_t", "hk_echo_t", "hk_haste_t", "hk_step_t", "hk_skill_haste_t", "hk_shield", "hk_shield_t", "hk_guard_cd", "hk_field_t", "hk_swing_t", "hk_echo_power"]:
		player[key] = 0.0
	player.hk_still_guard = false
	player.hk_still_t = 0.0
	player.hk_boost = false
	player.hk_borrow = false
	player.hk_swing_full = false
	player.hk_echo_done = true
	player.hk_guard_cd = 8.0
	camera_center = _room_center(0)
	_enter_room(0, Vector2i.ZERO, true)


func _generate_floor_map() -> Array:
	var layout: Dictionary = D.FLOOR_LAYOUTS[rng.randi_range(0, D.FLOOR_LAYOUTS.size() - 1)]
	map_name = String(layout.name)
	var rows: Array = layout.rows
	var start_cell := Vector2i.ZERO
	var cells: Array = []
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			if row[x] == "S":
				start_cell = Vector2i(x, y)
	for y in range(rows.size()):
		var row2: String = rows[y]
		for x in range(row2.length()):
			if row2[x] == "#":
				cells.append(Vector2i(x, y))
	cells.push_front(start_cell)
	var lookup: Dictionary = {}
	for i in range(cells.size()):
		lookup[cells[i]] = i
	room_graph.clear()
	for i in range(cells.size()):
		room_graph[i] = []
	for i in range(cells.size()):
		for off in [Vector2i(1, 0), Vector2i(0, 1)]:
			var j: int = int(lookup.get(cells[i] + off, -1))
			if j >= 0:
				room_graph[i].append(j)
				room_graph[j].append(i)
	room_depth = _bfs_rooms(0)
	big_boss_idx = 0
	var far: int = -1
	for i in range(cells.size()):
		if int(room_depth.get(i, 0)) > far:
			far = int(room_depth.get(i, 0))
			big_boss_idx = i
	var from_end = _bfs_rooms(big_boss_idx)
	mini_boss_idx = 0
	var center_score: int = -1
	for i in range(1, cells.size()):
		if i == big_boss_idx:
			continue
		var score: int = mini(int(room_depth.get(i, 0)), int(from_end.get(i, 0)))
		if score > center_score:
			center_score = score
			mini_boss_idx = i
	room_optional.clear()
	for i in range(cells.size()):
		room_optional[i] = i != 0 and i != big_boss_idx and i != mini_boss_idx and _rooms_connected_without(i)
	room_loot.clear()
	for i in range(cells.size()):
		if i == mini_boss_idx or i == big_boss_idx:
			# 戏路只由头目战给出：一夜两次选择，三夜共六次，凑不满九幕。
			room_loot[i] = "path"
		elif i != 0 and int(room_depth.get(i, 0)) % 3 == 0:
			# 只有三分之一的普通房间有调音奖励；其余房间清场后直接开门。
			room_loot[i] = "weapon"
		else:
			room_loot[i] = "none"
	return cells


func _build_room_hazards() -> void:
	# Each room rolls its own layout: the number of columns / spike plates and
	# their positions both change, while a side RNG still keeps a saved run
	# stable when it is reopened. Nothing is placed in the outer margin, so a
	# prop always has meaningful walk-around space instead of hugging a wall.
	room_pillars.clear()
	room_spikes.clear()
	var hr = RandomNumberGenerator.new()
	hr.seed = run_seed + floor_i * 7919 + 313
	for ri in range(floor_map.size()):
		var rr: Rect2 = _room_rect(ri)
		var c: Vector2 = rr.get_center()
		if ri == big_boss_idx:
			# 每一夜的场主房保证四根柱子；前后两排的间距与高低随本夜种子
			# 变化，仍然避开边缘和中心走位区，每场都能借柱拆招。
			var wide_top: bool = hr.randf() < 0.5
			var wide_x: float = rr.size.x * hr.randf_range(0.285, 0.33)
			var tight_x: float = rr.size.x * hr.randf_range(0.19, 0.235)
			var top_x: float = wide_x if wide_top else tight_x
			var bottom_x: float = tight_x if wide_top else wide_x
			var top_y: float = rr.size.y * hr.randf_range(-0.205, -0.165)
			var bottom_y: float = rr.size.y * hr.randf_range(0.135, 0.185)
			var flip: float = -1.0 if hr.randf() < 0.5 else 1.0
			room_pillars[ri] = [
				{"pos": c + Vector2(-top_x * flip, top_y), "radius": 44.0},
				{"pos": c + Vector2(top_x * flip, top_y), "radius": 44.0},
				{"pos": c + Vector2(-bottom_x * flip, bottom_y), "radius": 44.0},
				{"pos": c + Vector2(bottom_x * flip, bottom_y), "radius": 44.0},
			]
			continue
		if ri == 0 or ri == mini_boss_idx:
			continue
		var roll: float = hr.randf()
		var pcount := 0
		var scount := 0
		if roll < 0.34:
			pcount = hr.randi_range(1, 3)
		elif roll < 0.70:
			scount = hr.randi_range(1, 3)
		else:
			pcount = hr.randi_range(1, 2)
			scount = hr.randi_range(1, 2)
		var placed: Array = []
		if pcount > 0:
			var pillars: Array = []
			for j in range(pcount):
				var pr: float = hr.randf_range(42.0, 48.0)
				var pp := _room_hazard_pos(rr, pr, placed, hr)
				var item := {"pos": pp, "radius": pr}
				pillars.append(item)
				placed.append(item)
			room_pillars[ri] = pillars
		if scount > 0:
			var plates: Array = []
			for j in range(scount):
				var sr: float = hr.randf_range(46.0, 52.0)
				var sp := _room_hazard_pos(rr, sr, placed, hr)
				var spike := {"pos": sp, "radius": sr, "phase": hr.randf() * 3.4, "hit_stamp": -1}
				plates.append(spike)
				placed.append(spike)
			room_spikes[ri] = plates


func _room_hazard_pos(rr: Rect2, radius: float, placed: Array, hr: RandomNumberGenerator) -> Vector2:
	# Rejection sampling in a generously inset field. The props themselves must
	# keep at least ~100 px of free floor between their collider and the wall.
	var c: Vector2 = rr.get_center()
	var x0: float = rr.position.x + radius + 112.0
	var x1: float = rr.end.x - radius - 112.0
	var y0: float = rr.position.y + radius + 104.0
	var y1: float = rr.end.y - radius - 104.0
	for attempt in range(160):
		var p := Vector2(hr.randf_range(x0, x1), hr.randf_range(y0, y1))
		# Keep the shared entrance lane friendly: no prop sitting on the
		# default arrival point, and keep a clear path around the room centre.
		if p.distance_to(c + Vector2(0.0, 152.0)) < radius + 72.0:
			continue
		var clear := true
		for item in placed:
			if p.distance_to(item.pos) < radius + float(item.radius) + 70.0:
				clear = false
				break
		if clear:
			return p
	# Practically unreachable, but keeps the generator total and deterministic.
	var fallbacks: Array = [
		c + Vector2(-rr.size.x * 0.29, -rr.size.y * 0.16),
		c + Vector2(rr.size.x * 0.30, rr.size.y * 0.13),
		c + Vector2(rr.size.x * 0.30, -rr.size.y * 0.19),
		c + Vector2(-rr.size.x * 0.24, rr.size.y * 0.20),
	]
	for fp in fallbacks:
		var ok := true
		for item in placed:
			if fp.distance_to(item.pos) < radius + float(item.radius) + 40.0:
				ok = false
				break
		if ok:
			return fp
	return c


func _bfs_rooms(source: int, blocked: int = -1) -> Dictionary:
	var dist: Dictionary = {source: 0}
	var queue: Array = [source]
	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		for nb in room_graph.get(cur, []):
			if int(nb) == blocked or dist.has(nb):
				continue
			dist[int(nb)] = int(dist[cur]) + 1
			queue.append(int(nb))
	return dist


func _rooms_connected_without(blocked: int) -> bool:
	var seen: Dictionary = {0: true}
	var queue: Array = [0]
	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		for nb in room_graph.get(cur, []):
			if int(nb) == blocked or seen.has(nb):
				continue
			seen[int(nb)] = true
			queue.append(int(nb))
	return seen.has(big_boss_idx)


func _room_rect(ri: int) -> Rect2:
	if ri < 0 or ri >= floor_map.size():
		return Rect2()
	var cell: Vector2i = floor_map[ri]
	return Rect2(ARENA.position + Vector2(cell.x * CELL_W, cell.y * CELL_H), ARENA.size)


func _room_center(ri: int) -> Vector2:
	return _room_rect(ri).get_center()


func _build_floor_corridors() -> void:
	floor_corridors.clear()
	for i in range(floor_map.size()):
		for j in room_graph.get(i, []):
			if int(j) <= i:
				continue
			var a: Rect2 = _room_rect(i)
			var b: Rect2 = _room_rect(int(j))
			var delta: Vector2i = floor_map[int(j)] - floor_map[i]
			var rect := Rect2()
			if delta.x == 1:
				rect = Rect2(a.end.x - 12.0, a.get_center().y - CORRIDOR_HALF, b.position.x - a.end.x + 24.0, CORRIDOR_HALF * 2.0)
			elif delta.y == 1:
				rect = Rect2(a.get_center().x - CORRIDOR_HALF, a.end.y - 12.0, CORRIDOR_HALF * 2.0, b.position.y - a.end.y + 24.0)
			if rect.size.x > 0.0:
				floor_corridors.append({"a": i, "b": int(j), "dir": delta, "rect": rect})


func _walkable(p: Vector2, radius: float = 0.0) -> bool:
	# A cleared room plus the real connecting passages are one continuous floor.
	for rect in _walk_rects(radius):
		if Rect2(rect).has_point(p):
			return true
	return false


func _room_index_at(p: Vector2) -> int:
	for i in range(floor_map.size()):
		if _room_rect(i).has_point(p):
			return i
	return -1


func _walk_rects(radius: float) -> Array:
	# While a fight is live the room is sealed. Once it is cleared, every
	# adjoining passage up to the next room's inner threshold can be walked.
	var rects: Array = [_room_rect(room_i).grow(-radius)]
	if room_active or pending_clear_reward or not reward.is_empty():
		return rects
	var here: Rect2 = _room_rect(room_i)
	var half: float = CORRIDOR_HALF - radius
	for co in floor_corridors:
		var other: int = -1
		if int(co.a) == room_i:
			other = int(co.b)
		elif int(co.b) == room_i:
			other = int(co.a)
		else:
			continue
		var there: Rect2 = _room_rect(other)
		var delta: Vector2 = there.get_center() - here.get_center()
		if absf(delta.x) > absf(delta.y):
			var x0: float = (here.end.x if delta.x > 0.0 else there.end.x) - radius - 6.0
			var x1: float = (there.position.x if delta.x > 0.0 else here.position.x) + radius + 6.0
			rects.append(Rect2(x0, here.get_center().y - half, x1 - x0, half * 2.0))
		else:
			var y0: float = (here.end.y if delta.y > 0.0 else there.end.y) - radius - 6.0
			var y1: float = (there.position.y if delta.y > 0.0 else here.position.y) + radius + 6.0
			rects.append(Rect2(here.get_center().x - half, y0, half * 2.0, y1 - y0))
	return rects


func _project_to_walk_rects(p: Vector2, rects: Array) -> Vector2:
	# Project onto the nearest point of the union. It lets movement slide along
	# passage walls and around door jambs without ever stepping into the void.
	var best: Vector2 = p
	var best_d: float = INF
	for item in rects:
		var rect: Rect2 = item
		var q := Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))
		var d: float = p.distance_squared_to(q)
		if d < best_d:
			best_d = d
			best = q
	return best


func _constrain_player(candidate: Vector2) -> Vector2:
	var r: float = float(player.radius)
	if floor_map.is_empty():
		return candidate
	var rects: Array = _walk_rects(r)
	var out: Vector2 = _project_to_walk_rects(candidate, rects)
	for pass_i in range(3):
		out = _push_out_pillars(out, r)
		if not _walkable(out, r):
			out = _project_to_walk_rects(out, rects)
	return out


func _push_out_pillars(pp: Vector2, pr: float) -> Vector2:
	var out := pp
	for ri in range(floor_map.size()):
		for pillar in room_pillars.get(ri, []):
			var delta: Vector2 = out - pillar.pos
			var min_d: float = float(pillar.radius) + pr
			if delta.length_squared() < min_d * min_d:
				if delta.length_squared() < 0.01:
					delta = Vector2.DOWN
				out = pillar.pos + delta.normalized() * min_d
	return out


func _pillar_segment_hit(a: Vector2, b: Vector2, extra_radius: float) -> Dictionary:
	# Swept circle-vs-pillar test for the frame's travel segment. Checking only
	# the end point lets a fast shot tunnel through a column between frames.
	var d: Vector2 = b - a
	var aa: float = d.dot(d)
	for pillar in room_pillars.get(room_i, []):
		var rr: float = float(pillar.radius) + extra_radius
		var f: Vector2 = a - pillar.pos
		var cc: float = f.dot(f) - rr * rr
		if cc <= 0.0:
			return {"pos": a}
		if aa < 0.0001:
			continue
		var half_b: float = f.dot(d)
		var disc: float = half_b * half_b - aa * cc
		if disc < 0.0:
			continue
		var t: float = (-half_b - sqrt(disc)) / aa
		if t >= 0.0 and t <= 1.0:
			return {"pos": a + d * t}
	return {}


func _enemy_clamp(p: Vector2, r: float) -> Vector2:
	var out: Vector2 = _arena_clamp(p, r)
	for pass_i in range(2):
		out = _push_out_pillars(out, r)
		out = _arena_clamp(out, r)
	return out


## All physical doorways of the current room.  Doors stay shut while enemies live.
func _room_links() -> Array:
	var links: Array = []
	if floor_map.is_empty():
		return links
	for n in room_graph.get(room_i, []):
		var delta: Vector2i = floor_map[n] - floor_map[room_i]
		links.append({"idx": n, "dir": Vector2i(signi(delta.x), signi(delta.y)), "locked": room_active})
	return links


func _in_door_zone(dir: Vector2i, p: Vector2) -> bool:
	var rr: Rect2 = _room_rect(room_i)
	var c: Vector2 = rr.get_center()
	var r: float = float(player.get("radius", 15.0))
	var guard: float = r + 18.0
	if dir == Vector2i(-1, 0):
		return p.x <= rr.position.x + guard and absf(p.y - c.y) < 82.0
	if dir == Vector2i(1, 0):
		return p.x >= rr.end.x - guard and absf(p.y - c.y) < 82.0
	if dir == Vector2i(0, -1):
		return p.y <= rr.position.y + guard and absf(p.x - c.x) < 82.0
	return p.y >= rr.end.y - guard and absf(p.x - c.x) < 82.0


func _door_arrival(travel_dir: Vector2i) -> Vector2:
	# 相对房间左上角的落点；_enter_room 会再加上本房间的 rect.position。
	var half: Vector2 = ARENA.size * 0.5
	if travel_dir == Vector2i(0, -1):
		return Vector2(half.x, ARENA.size.y - 82.0)
	if travel_dir == Vector2i(0, 1):
		return Vector2(half.x, 104.0)
	if travel_dir == Vector2i(1, 0):
		return Vector2(86.0, half.y)
	return Vector2(ARENA.size.x - 86.0, half.y)


func _exit_under_player() -> Dictionary:
	if room_active or pending_clear_reward or not reward.is_empty():
		return {}
	for link in _room_links():
		if not link.locked and _in_door_zone(link.dir, player.pos):
			return link
	return {}


func _walked_into_room() -> Dictionary:
	# Crossing is a real walk: only once the player's feet enter the next
	# room's interior does that room become current. The passage itself keeps
	# the same position, camera and physics — no teleport across the doorway.
	if room_active or pending_clear_reward or not reward.is_empty():
		return {}
	var r: float = float(player.radius)
	for i in range(floor_map.size()):
		if i == room_i or not _room_rect(i).grow(-r).has_point(player.pos):
			continue
		var delta: Vector2i = floor_map[i] - floor_map[room_i]
		return {"idx": i, "dir": Vector2i(signi(delta.x), signi(delta.y))}
	return {}


func _enter_room(ri: int, travel_dir: Vector2i = Vector2i.ZERO, keep_position: bool = false) -> void:
	var first_visit: bool = not room_visited.has(ri)
	room_i = ri
	room_visited[ri] = true
	state = STATE_PLAY
	map_open = false
	stats_open = false
	door_armed = false
	camp_msg = ""
	room_active = first_visit and ri != 0
	pending_clear_reward = false
	clear_wait = 0.0
	input_grace = 0.24
	_clear_transients()
	if not keep_position:
		if travel_dir != Vector2i.ZERO:
			player.pos = _room_rect(ri).position + _door_arrival(travel_dir)
			player.facing = Vector2(travel_dir)
		else:
			player.pos = _room_center(ri) + Vector2(0.0, 152.0)
			player.facing = Vector2(0.0, -1.0)
		camera_center = _room_center(ri)
	player.attack_cd = 0.0
	player.skill_cd = 0.0
	player.skill_cd_max = _skill_cd(D.CHARS[player.char])
	player.dash_cd = 0.0
	player.dash_t = 0.0
	player.iframe = 0.35
	player.flash = 0.0
	rng.seed = run_seed + floor_i * 997 + room_i * 37 + 11
	if first_visit and room_active:
		_spawn_room()
		_add_ring(player.pos, 18.0, 88.0, D.FLOORS[night_i].accent, 0.38, 2.5)
	_play_sfx("click", 0.82, -8.0)


const REST_BASE_COST := 8
const REST_COST_STEP := 6
const REST_HEAL_RATIO := 0.35
const ROOM_CLEAR_COINS := 1
const MINI_CLEAR_COINS := 3
const BIG_CLEAR_COINS := 5
# Enemy attack recovery. Dash and silk already cost commitment; the other
# openers end sooner, especially after a sandbag has landed or a mirror dropped.
const SANDBAG_LEAP_TIME := 0.34
const SANDBAG_IMPACT_TIME := 0.14
const SANDBAG_RECOVER_TIME := 0.45
const MIRROR_RECOVER_TIME := 0.72
const DANCER_RECOVER_TIME := 0.80
const SILK_HOOK_REST_TIME := 1.15
const SILK_MISS_REST_TIME := 0.85
const SPIKE_PUSH_TIME := 0.34
const SPIKE_PUSH_SPEED := 320.0


func _rest_pos() -> Vector2:
	# Inside room zero, away from the player's entrance and the four exits.
	return _room_center(0) + Vector2(-205.0, 2.0)


func _rest_cost() -> int:
	return REST_BASE_COST + REST_COST_STEP * int(run_stats.get("camp_heals", 0))


func _try_rest() -> bool:
	# Room zero is safe and remains walkable. Rest is optional: step up to the
	# tea urn and press E (or click the prompt); costs rise for that night.
	if state != STATE_PLAY or room_i != 0 or room_active or map_open or stats_open or player.is_empty():
		return false
	if float(player.hp) >= float(player.max_hp) - 0.5:
		camp_msg = "生命已满，不必修整"
		_play_sfx("tick", 0.9, -8.0)
		return false
	var cost: int = _rest_cost()
	var coins: int = int(run_stats.get("coins", 0))
	if coins < cost:
		camp_msg = "彩筹不足，还差 %d" % (cost - coins)
		_play_sfx("tick", 0.9, -8.0)
		return false
	var before_hp: float = float(player.hp)
	run_stats.coins = coins - cost
	run_stats["camp_heals"] = int(run_stats.get("camp_heals", 0)) + 1
	# 茶案只把已经丢掉的体力慢慢补回来，按损失量回复，不在满血时凭空加最大生命。
	_heal((float(player.max_hp) - before_hp) * REST_HEAL_RATIO)
	var restored: int = int(round(float(player.hp) - before_hp))
	camp_msg = "热茶修整：生命 +%d  ·  下一次 %d 彩筹" % [restored, _rest_cost()]
	_add_ring(player.pos, 18.0, 92.0, D.POISE_COLOR, 0.5, 2.4)
	_burst(player.pos + Vector2(0, -24), D.GOLD, 10, 120.0, 0.55, 2.6)
	_play_sfx("down", 1.0, -4.0)
	queue_redraw()
	return true


func _advance_floor() -> void:
	if state != STATE_CURTAIN:
		return
	if floor_i < D.RUN_ACTS - 1:
		_play_sfx("click", 1.1, -4.0)
		loading_next_floor = true
		_begin_loading_transition()
	else:
		state = STATE_VICTORY
		_begin_victory_sequence()


func _ensure_victory_cinematic() -> void:
	if is_instance_valid(victory_cinematic):
		return
	var script = load("res://src/victory_cinematic.gd")
	if script == null:
		return
	victory_cinematic = script.new()
	victory_cinematic.name = "VictoryCinematic"
	victory_cinematic.game = self
	victory_cinematic.z_index = 140
	add_child(victory_cinematic)


func _begin_victory_sequence() -> void:
	_settle_run(true)
	input_grace = 0.0
	screen_flash = 1.0
	flash_color = D.GOLD
	victory_cinematic_done = false
	_ensure_victory_cinematic()
	if is_instance_valid(victory_cinematic) and victory_cinematic.has_method("play_victory"):
		victory_cinematic.play_victory()
	else:
		victory_cinematic_done = true


func _use_portal() -> void:
	if not portal_active or player.pos.distance_to(portal_pos) > 76.0:
		return
	if portal_done:
		portal_active = false
		state = STATE_VICTORY
		_begin_victory_sequence()
		_play_sfx("clear", 0.85, 0.0)
	else:
		_burst(portal_pos, D.GOLD, 40, 420.0, 0.8, 3.4)
		_play_sfx("down", 1.2, -3.0)
		portal_active = false
		loading_next_floor = true
		_begin_loading_transition()


# ---------- reward generation ----------
func _make_reward(kind: String, cleared_room: int) -> void:
	var f = D.FLOORS[night_i]
	var path_options: Array = []
	if kind != "weapon":
		for p in D.ACTOR_PATHS.get(int(player.char), []):
			var rank: int = _path_rank(String(p.id))
			if rank >= 3:
				continue
			var tier: Dictionary = p.levels[rank]
			path_options.append({
				"kind": "path", "path_id": String(p.id), "next": rank + 1,
				"glyph": String(p.glyph), "title": String(p.name), "tier": String(tier.name),
				"desc": String(tier.desc), "color": p.color, "tag": "第 %d 幕  ·  %s" % [rank + 1, String(tier.name)],
			})
	if kind != "weapon" and not path_options.is_empty():
		var eyebrow = "专属戏路"
		var title = "下一幕，往哪儿演？"
		var subtitle = "%s  ·  三条戏路，选一条继续" % String(D.CHARS[player.char].name)
		var after = "play"
		if cleared_room == mini_boss_idx:
			eyebrow = "暖场小胜"
			subtitle = "%s  ·  已回复 20%% 生命" % String(D.CHARS[player.char].name)
		elif cleared_room == big_boss_idx:
			eyebrow = "大幕暂落"
			subtitle = "%s  ·  已回复 30%% 生命" % String(D.CHARS[player.char].name)
			if floor_i < D.RUN_ACTS - 1:
				after = "curtain"
			else:
				after = "victory"
				eyebrow = "终场谢幕"
		reward = {"type": "path", "eyebrow": eyebrow, "title": title, "subtitle": subtitle, "options": path_options, "after": after}
		state = STATE_REWARD
		_play_sfx("clear", 1.0, -4.0)
		return
	if kind == "weapon" or path_options.is_empty():
		# Every actor has one signature instrument. Reward rooms tune that
		# instrument instead of replacing it with somebody else's gimmick.
		var wk = D.WEAPONS[player.weapon]
		reward = {
			"type": "weapon",
			"eyebrow": "专属武器调音",
			"title": "给武器调个音",
			"subtitle": "%s  ·  三选一" % String(wk.name),
			"options": [
				{"kind": "tune", "glyph": "重", "title": "加一层重响", "tag": "调音 · 伤害",
					"desc": "把武器的共鸣调厚。\n今夜所有普攻都更有分量。", "stats": "所有专属武器伤害 +15%", "color": D.GOLD, "add_dmg": 0.15},
				{"kind": "tune", "glyph": "疾", "title": "再催紧半拍", "tag": "调音 · 攻速",
					"desc": "把拍子催得更紧。\n每一次出手都更早到来。", "stats": "所有专属武器攻击间隔 -12%", "color": D.GUILE_COLOR, "rate_mult": 0.88},
				{"kind": "tune", "glyph": "退", "title": "让退场更响", "tag": "调音 · 击退",
					"desc": "让余响把观众推出危险区。\n顺便坐下喘口气。", "stats": "所有普攻击退 +25%  ·  恢复 16 生命",
					"color": D.POISE_COLOR, "add_knock": 0.25, "heal": 16.0},
			],
			"after": "play",
		}
		if kind != "weapon":
			reward.subtitle = "%s  ·  三条戏路已满" % String(wk.name)
	state = STATE_REWARD
	_play_sfx("clear", 1.0, -4.0)


func _choose_reward(index: int) -> void:
	if state != STATE_REWARD:
		return
	var options = reward.get("options", [])
	if index < 0 or index >= options.size():
		return
	var opt = options[index]
	var after = reward.get("after", "play")
	match opt.kind:
		"weapon":
			player.weapon = opt.id
			var w = D.WEAPONS[player.weapon]
			_add_float(player.pos + Vector2(0, -42), w.name, w.color, 20, 1.15)
			_play_sfx("down", 1.05, -4.0)
		"heal":
			_heal(opt.amount)
			_play_sfx("down", 0.8, -5.0)
		"tune":
			player.tune_dmg = float(player.get("tune_dmg", 1.0)) + float(opt.get("add_dmg", 0.0))
			player.tune_rate = float(player.get("tune_rate", 1.0)) * float(opt.get("rate_mult", 1.0))
			player.tune_knock = float(player.get("tune_knock", 1.0)) + float(opt.get("add_knock", 0.0))
			if float(opt.get("heal", 0.0)) > 0.0:
				_heal(float(opt.heal))
			_add_float(player.pos + Vector2(0.0, -44.0), "调音生效  ·  " + String(opt.title), D.GOLD, 18, 1.05)
			_play_sfx("beat", 1.15, -5.0)
		"path":
			_apply_path(opt)
		"scroll":
			_apply_scroll(opt.stat)
	reward = {}
	if after == "curtain" or after == "victory":
		# Boss defeated, act not necessarily over: a portal appears at the
		# room's centre. Optional rooms remain reachable for backtracking.
		portal_active = true
		portal_done = after == "victory"
		portal_pos = _room_center(room_i)
		player.pos = portal_pos + Vector2(0.0, 116.0)
		player.facing = Vector2.UP
		state = STATE_PLAY
		input_grace = 0.22
		screen_flash = 0.9
		flash_color = D.GOLD
		_add_ring(portal_pos, 12.0, 190.0, D.GOLD, 0.7, 5.0)
		_burst(portal_pos, D.GOLD, 32, 320.0, 0.9, 3.4)
		_play_sfx("clear", 0.85, -1.0)
	else:
		# Stay in the room you just cleared.  Doors are open now: walk through
		# the lit doorway to enter the next room (or backtrack freely).
		state = STATE_PLAY
		input_grace = 0.22
		door_armed = false
		_add_float(player.pos + Vector2(0, -48), "门禁已解除", D.GOLD, 18, 1.05)
		_play_sfx("click", 1.08, -8.0)


func _apply_scroll(stat: String) -> void:
	stats[stat] += 1
	run_stats.scrolls += 1
	var old_max = player.max_hp
	var new_max = _max_hp_for_stats()
	player.max_hp = new_max
	var gain = max(0.0, new_max - old_max)
	player.hp = min(new_max, player.hp + gain)
	var sc = D.SCROLLS[stat]
	_add_float(player.pos + Vector2(0, -44), "%s · %s +1" % [sc.name, sc.title], sc.color, 20, 1.15)
	_add_ring(player.pos, 20.0, 120.0, sc.color, 0.4, 3.0)
	_burst(player.pos, sc.color, 18, 260.0, 0.65, 3.0)
	_play_sfx("down", 1.0, -4.0)


func _path_rank(id: String) -> int:
	if player.is_empty():
		return 0
	return int(player.get("paths", {}).get(id, 0))


func _apply_path(opt: Dictionary) -> void:
	var id: String = String(opt.path_id)
	var rank: int = _path_rank(id)
	if rank >= 3:
		return
	if not player.has("paths"):
		player.paths = {}
	player.paths[id] = rank + 1
	run_stats.paths_taken = int(run_stats.get("paths_taken", 0)) + 1
	var col: Color = opt.color
	_add_float(player.pos + Vector2(0.0, -46.0), "第%d幕 · %s" % [rank + 1, String(opt.tier)], col, 21, 1.2)
	_add_ring(player.pos, 20.0, 136.0, col, 0.48, 3.6)
	_burst(player.pos, col.lightened(0.12), 24, 310.0, 0.7, 3.2)
	player.skill_cd = maxf(0.0, player.skill_cd - 1.2)
	_play_sfx("down", 1.05, -4.0)


func _add_rhythm(layers: int = 1) -> void:
	player.rhythm_stack = mini(6, int(player.get("rhythm_stack", 0)) + layers)
	player.rhythm_t = 2.5


# ---------- 回刻：三刻回响、时刃余拍、石台与护拍 ----------
func _huike_mark(e: Dictionary) -> void:
	if player.is_empty() or int(player.get("char", -1)) != 5 or e.dead or e.hp <= 0.0:
		return
	e["hk_marks"] = mini(3, int(e.get("hk_marks", 0)) + 1)
	e["hk_mark_t"] = 5.0
	if int(e.hk_marks) < 3:
		return
	e["hk_marks"] = 0
	e["hk_mark_t"] = 0.0
	var accent: Color = D.CHARS[5].accent
	var at: Vector2 = e.pos
	_add_ring(at, 10.0, float(e.radius) + 64.0, D.GUILE_COLOR.lightened(0.16), 0.28, 3.0)
	_add_ring(at, 4.0, float(e.radius) + 38.0, accent, 0.24, 2.4)
	_burst(at, D.GUILE_COLOR.lightened(0.24), 14, 260.0, 0.38, 2.7)
	_flair("clock", at, player.facing.angle() + anim_time * 2.2, D.GUILE_COLOR.lightened(0.2), 56.0, 0.34)
	_add_float(player.pos + Vector2(0.0, -44.0), "三刻回响！", accent, 17, 0.65)
	_play_sfx("tick", 1.52, -8.0)
	_play_sfx("bell", 1.34, -17.0)
	player.hk_haste_t = maxf(float(player.get("hk_haste_t", 0.0)), 2.0)
	var e_uid: int = int(e.uid)
	var bonus: float = 24.0 + _weapon_damage(_weapon()) * 0.55
	if not e.dead and e.hp > 0.0:
		_damage_enemy(e, bonus, accent, false, false)
	_add_ring(player.pos, 12.0, 48.0, accent, 0.2, 2.5)


func _huike_afterimage() -> void:
	if player.is_empty() or int(player.get("char", -1)) != 5:
		return
	var at: Vector2 = player.get("hk_echo_pos", player.pos)
	var aim: Vector2 = player.get("hk_echo_dir", Vector2.UP)
	if aim.length_squared() < 0.01:
		aim = Vector2.UP
	aim = aim.normalized()
	var reach: float = 172.0 * 1.10
	var arc: float = 1.58 * 0.96
	var col: Color = D.GUILE_COLOR.lightened(0.18)
	_add_slash(at, aim.angle(), reach, arc, col, 0.24)
	_add_ring(at + aim * 48.0, 16.0, 92.0, col, 0.2, 2.4)
	var hit_any := false
	for e in enemies.duplicate():
		if e.dead or e.hp <= 0.0:
			continue
		if not _in_cone(e.pos, e.radius, at, aim, reach, arc):
			continue
		hit_any = true
		var before: float = e.hp
		_damage_enemy(e, float(player.get("hk_echo_power", 0.0)), col, true, false)
		if e.dead or e.hp <= 0.0:
			continue
		_knock(e, (e.pos - at).normalized(), 120.0)
		_huike_mark(e)
		if _path_rank("hk_tempo") >= 3:
			player.skill_cd = maxf(0.0, float(player.skill_cd) - 0.45)
			if not e.dead and e.hp > 0.0:
				_huike_mark(e)
		_burst(e.pos, col, 5, 170.0, 0.22, 2.2)
	if hit_any:
		_play_sfx("swing", 1.3, -15.0)


func _huike_cast_rewind(aim: Vector2, wd: float, sp: float) -> void:
	var dir: Vector2 = aim.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	p_bullets.append({
		"kind": "chrono", "vis": "chrono", "pos": player.pos + dir * 26.0,
		"vel": dir * 684.0, "damage": (20.0 + wd * 0.85) * sp, "radius": 16.0 * REWIND_SIZE,
		"knock": 110.0, "color": D.GOLD.lightened(0.13), "base_color": D.GOLD.lightened(0.13),
		"hit_ids": {}, "hits_left": 99, "life": 2.6, "age": 0.0,
		"returning": false, "dwelling": false, "dwell_t": 0.0, "dwell_duration": 0.36,
		"hit_counts": {}, "rot": dir.angle(), "spin": 8.0,
		"range_left": 360.0, "return_speed": 765.0, "return_mult": 1.4,
		"return_slow": 1.25, "turn_pulse": 0.0,
	})
	_add_ring(player.pos, 12.0 * REWIND_SIZE, 52.0 * REWIND_SIZE, D.GUILE_COLOR.lightened(0.15), 0.22, 2.8)
	_burst(player.pos + dir * 24.0, D.GUILE_COLOR.lightened(0.22), 7, 180.0, 0.24, 2.3)
	_play_sfx("swing", 1.18, -13.0)


func _huike_cast_field(aim: Vector2, wd: float, sp: float) -> void:
	var target: Vector2 = _clamped_cursor(250.0, 70.0)
	# “停格石台”不造成任何伤害：只负责延迟定身、自护盾与给时刃附着余韵。
	zones.append({
		"kind": "hk_field", "pos": target, "radius": 112.0, "life": 1.66, "max_life": 1.66,
		"delay": 1.30, "age": 0.0, "spin": 0.0, "triggered": false,
		"color": D.GUILE_COLOR.lightened(0.12), "tick": 0.0, "tick_rate": 1.0,
	})
	_add_ring(target, 20.0, 128.0, D.GUILE_COLOR.lightened(0.1), 0.38, 3.2)
	_burst(target, D.GUILE_COLOR.lightened(0.22), 12, 180.0, 0.42, 2.4)
	_add_float(target + Vector2(0.0, -34.0), "停格", D.CREAM, 16, 0.72)
	_play_sfx("tick", 0.82, -12.0)


func _huike_cast_step() -> void:
	var from_pos: Vector2 = player.pos
	var target: Vector2 = _clamped_cursor(260.0, 30.0)
	if target.distance_to(from_pos) < 36.0:
		target = _constrain_player(from_pos + player.facing.normalized() * 230.0)
	var travel: Vector2 = target - from_pos
	var col: Color = D.CHARS[5].accent
	player.pos = target
	player.iframe = maxf(player.iframe, 0.30)
	player.dash_t = 0.0
	player.hk_boost = true
	player.hk_skill_haste_t = 1.5
	if _path_rank("hk_flow") >= 2:
		player.hk_step_t = 2.0
	for k in range(1, 5):
		var at: Vector2 = from_pos.lerp(target, float(k) / 4.0)
		_flair("clock", at, travel.angle(), D.GUILE_COLOR.lightened(0.24 - 0.03 * float(k)), 34.0 - 3.0 * float(k), 0.30)
		_add_ring(at, 6.0, 36.0, col, 0.18, 2.2)
	_add_slash(from_pos, travel.angle(), 98.0, 1.55, col.lightened(0.1), 0.26)
	_add_slash(target, travel.angle() + PI, 150.0, 2.35, D.GUILE_COLOR.lightened(0.18), 0.24)
	_burst(from_pos, col, 9, 190.0, 0.26, 2.4)
	_burst(target, D.GUILE_COLOR.lightened(0.2), 14, 250.0, 0.34, 2.6)
	_add_float(player.pos + Vector2(0.0, -44.0), "抢拍！", col.lightened(0.12), 16, 0.48)
	_play_sfx("dash", 1.34, -9.0)


func _update_hk_field(z: Dictionary, dt: float) -> void:
	z.life -= dt
	z.age = float(z.get("age", 0.0)) + dt
	z.spin += dt * 1.8
	if not bool(z.get("triggered", false)) and z.age >= float(z.get("delay", 1.30)):
		z.triggered = true
		z.life = 0.36
		z.max_life = 0.36
		var col: Color = z.color
		_add_ring(z.pos, 30.0, float(z.radius) + 24.0, col, 0.36, 4.6)
		_add_ring(z.pos, 12.0, float(z.radius) * 0.72, D.GOLD.lightened(0.12), 0.28, 3.0)
		_burst(z.pos, col, 20, 290.0, 0.46, 3.0)
		_flair("finale", z.pos, z.spin, col, float(z.radius) + 14.0, 0.46)
		screen_flash = maxf(screen_flash, 0.24)
		flash_color = col
		_play_sfx("bell", 0.74, -9.0)
		var frozen: int = 0
		for e in enemies.duplicate():
			if e.dead or e.hp <= 0.0:
				continue
			if e.pos.distance_to(z.pos) <= float(z.radius) + float(e.radius):
				_apply_stun(e, 0.95)
				_huike_mark(e)
				_burst(e.pos, col.lightened(0.15), 6, 160.0, 0.3, 2.2)
				frozen += 1
		# 石台只立一面“挡一次”的护盾，与护拍戏路那面耐久盾分开记账。
		# 它不依赖命中数，空放也稳定获得；若没挨打，2.5 秒后自行消散。
		player.hk_still_guard = true
		player.hk_still_t = 2.5
		player.hk_field_t = maxf(float(player.get("hk_field_t", 0.0)), 4.0)
		_add_ring(player.pos, 8.0, 54.0, D.GUILE_COLOR.lightened(0.15), 0.28, 3.0)
		_add_float(player.pos + Vector2(0.0, -46.0), "石台护盾 · 一击即碎", col.lightened(0.12), 15, 0.7)
	if z.life <= 0.0:
		_burst(z.pos, z.color, 8, 150.0, 0.26, 2.1)


func _huike_break_shield() -> void:
	var at: Vector2 = player.pos
	var rank: int = _path_rank("hk_guard")
	var col: Color = D.GUILE_COLOR.lightened(0.16)
	_add_ring(at, 12.0, 62.0 if rank < 3 else 146.0, col, 0.26, 3.2)
	_burst(at, col, 9 if rank < 3 else 15, 220.0, 0.32, 2.4)
	_play_sfx("tick", 0.85, -9.0)
	if rank >= 3:
		var wd: float = _weapon_damage(_weapon())
		for e in enemies.duplicate():
			if e.dead or e.hp <= 0.0:
				continue
			if e.pos.distance_to(at) <= 142.0 + float(e.radius):
				_damage_enemy(e, wd * 0.6, col, false, false)
				if e.dead or e.hp <= 0.0:
					continue
				_knock(e, (e.pos - at).normalized(), 280.0)
				e.slow_t = maxf(e.slow_t, 0.8)
				_burst(e.pos, col, 5, 170.0, 0.25, 2.2)


func _nearest_unhit(b: Dictionary, from_e: Dictionary, max_range: float = 430.0) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_range * max_range
	for e in enemies:
		if e.dead or e.hp <= 0.0 or e.uid == from_e.uid or b.hit_ids.has(e.uid):
			continue
		var d: float = e.pos.distance_squared_to(from_e.pos)
		if d < best_d:
			best_d = d
			best = e
	return best


func _inside_rain(who) -> bool:
	# 敌人传字典，玩家传 Vector2；两种调用都按同一个 110 半径的彩屑区结算。
	var at: Vector2 = who.pos if who is Dictionary else who
	var body: float = float(who.get("radius", 0.0)) if who is Dictionary else 0.0
	for z in zones:
		if (z.kind == "confetti" and not bool(z.get("hostile", false)) or z.kind == "petal_screen") and at.distance_to(z.pos) <= float(z.radius) + body:
			return true
	return false


func _in_knot(e: Dictionary) -> bool:
	for z in zones:
		if z.kind == "knot" and e.pos.distance_to(z.pos) <= float(z.radius) + e.radius:
			return true
	return false


func _spawn_knot(at: Vector2, power: float) -> void:
	zones.append({
		"kind": "knot", "pos": at, "radius": 78.0, "life": 2.0, "max_life": 2.0,
		"tick": 0.0, "tick_rate": 1.0, "spin": 0.0, "triggered": false,
		"color": D.POISE_COLOR, "power": power * 0.55,
	})
	_add_ring(at, 8.0, 82.0, D.POISE_COLOR, 0.26, 2.6)
	_burst(at, D.POISE_COLOR, 10, 170.0, 0.36, 2.2)


func _heavy_echo(e: Dictionary, hit_dmg: float, dir: Vector2) -> void:
	var accent: int = _path_rank("ati_accent")
	if accent >= 2:
		for other in enemies.duplicate():
			if other.dead or other.hp <= 0.0 or other.uid == e.uid:
				continue
			if other.pos.distance_to(e.pos) <= 110.0 + other.radius:
				var d: Vector2 = (other.pos - e.pos).normalized()
				if d.length_squared() < 0.01:
					d = dir
				_damage_enemy(other, hit_dmg * 0.4, D.GOLD, false, false)
				_knock(other, d, 170.0)
		_add_ring(e.pos, 16.0, 122.0, D.GOLD, 0.26, 3.4)
		_burst(e.pos, D.GOLD, 12, 250.0, 0.34, 2.6)
	if accent >= 3:
		for side in [-1.0, 1.0]:
			_spawn_player_bullet(_weapon(), dir.angle() + side * 0.95, _weapon_damage(_weapon()) * 0.55)
			var wb = p_bullets[p_bullets.size() - 1]
			wb.pos = e.pos + Vector2.from_angle(float(wb.rot)) * 16.0
			wb.color = D.GOLD.lightened(0.1)


func _spark_end_ring() -> void:
	var at: Vector2 = player.pos
	var c: Dictionary = D.CHARS[3]
	var dmg: float = (28.0 + _weapon_damage(_weapon()) * 0.9) * 0.7
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(at) <= 132.0 + e.radius:
			_damage_enemy(e, dmg, c.accent, false, false)
			_apply_stun(e, 0.25)
			_knock(e, (e.pos - at).normalized(), 170.0)
	_add_ring(at, 18.0, 138.0, c.accent, 0.28, 3.4)
	_flair("thunder_ring", at, 0.0, D.GUILE_COLOR.lightened(0.2), 138.0, 0.3)
	_burst(at, D.GUILE_COLOR.lightened(0.2), 18, 300.0, 0.4, 2.8)


func _tempest_finale() -> void:
	var at: Vector2 = player.pos
	var c: Dictionary = D.CHARS[3]
	var dmg: float = _weapon_damage(_weapon()) * 1.8
	_flair("thunder_burst", at, 0.0, c.accent, 330.0, 0.6)
	_flair("thunder_ring", at, 0.0, D.GUILE_COLOR.lightened(0.2), 330.0, 0.48)
	_add_ring(at, 24.0, 334.0, c.accent, 0.48, 5.0)
	_burst(at, c.accent, 40, 460.0, 0.65, 3.4)
	for e in enemies.duplicate():
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(at) <= 330.0 + e.radius:
			_damage_enemy(e, dmg, c.accent, false, false)
			if not e.dead and e.hp > 0.0:
				_apply_storm_mark(e)
				_apply_stun(e, 0.4)
	screen_flash = maxf(screen_flash, 0.75)
	flash_color = D.GUILE_COLOR
	_play_sfx("boss", 1.15, -11.0)


func _finale_bloom(e: Dictionary, hit_dmg: float) -> void:
	_flair("finale", e.pos, 0.0, D.CHARS[4].accent, 90.0, 0.38)
	_add_ring(e.pos, 14.0, 78.0, D.CHARS[4].accent, 0.26, 3.2)
	_burst(e.pos, D.CHARS[4].accent, 18, 300.0, 0.42, 2.6)
	for other in enemies.duplicate():
		if other.dead or other.hp <= 0.0 or other.uid == e.uid:
			continue
		if other.pos.distance_to(e.pos) <= 70.0 + other.radius:
			_damage_enemy(other, hit_dmg * 0.5, D.CHARS[4].accent, false, false)
			_knock(other, (other.pos - e.pos).normalized(), 190.0)


func _max_hp_for_stats() -> float:
	var ci := int(player.get("char", selected_char))
	var c = D.CHARS[ci]
	return roundf(c.hp * (1.0 + 0.06 * float(_char_level(ci) - 1)))


func _heal(amount: float) -> void:
	if player.is_empty():
		return
	var before = player.hp
	player.hp = min(player.max_hp, player.hp + amount)
	var gained = player.hp - before
	if gained > 0.5:
		_add_float(player.pos + Vector2(8, -34), "+%d" % int(round(gained)), D.POISE_COLOR, 18, 0.95)


func _weapon() -> Dictionary:
	return D.WEAPONS[player.weapon]


func _weapon_damage(w: Dictionary) -> float:
	var meta := 1.0 + 0.03 * float(_char_level(int(player.get("char", selected_char))) - 1)
	return float(w.damage) * meta * float(player.get("tune_dmg", 1.0))


func _weapon_cd(w: Dictionary) -> float:
	var factor: float = float(player.get("tune_rate", 1.0))
	if _path_rank("ati_tempo") >= 1 and w.kind == "drumwave":
		factor *= 1.0 - 0.04 * float(player.get("rhythm_stack", 0))
	if float(player.get("echo_t", 0.0)) > 0.0:
		factor *= 0.82
	if _path_rank("hk_tempo") >= 1 and w.kind == "staff":
		factor *= 1.0 - 0.07 * float(player.get("hk_combo", 0))
	return float(w.cooldown) * factor


func _weapon_knock(w: Dictionary) -> float:
	return float(w.knock) * float(player.get("tune_knock", 1.0))


func _weapon_speed(w: Dictionary) -> float:
	return float(w.speed)


func _skill_power() -> float:
	return 1.0


func _skill_cd(c: Dictionary) -> float:
	var ci := int(player.get("char", selected_char))
	var def: Dictionary = _equipped_skill(ci)
	return float(def.cd)


func _skill_damage_preview(ci: int, sid: String, lev: int) -> Dictionary:
	# A read-only preview for the backstage wardrobe. It mirrors the numbers
	# in _use_skill, without any in-run scroll bonus: 1 point of 机变 raises
	# every skill by 20%, so the wardrobe shows the clean level baseline.
	var w: Dictionary = D.WEAPONS[String(D.CHARS[ci].weapon)]
	var wd: float = float(w.damage) * (1.0 + 0.03 * float(lev - 1))
	var value: float = 0.0
	var caption: String = ""
	var notes: Array = []
	match sid:
		"forte":
			value = 34.0 + wd * 1.05
			caption = "单次命中"
			notes = ["范围内每名敌人结算 1 次"]
		"sync":
			value = 28.0 + wd
			var small: float = value * 0.42
			caption = "直击伤害"
			notes = ["撞墙裂成 3 枚：每枚 %.1f 伤害" % small, "首轮合计：%.1f（直击 + 三枚分裂；小音符可再反弹 2 次）" % (value + small * 3.0)]
		"encore":
			value = 16.0 + wd * 0.42
			caption = "每拍伤害"
			notes = ["四拍逐拍扩张 · 四拍全中合计 %.1f" % (value * 4.65), "尾拍重击 %.1f（×1.65）" % (value * 1.65)]
		"snare":
			value = 9.5
			caption = "每跳伤害"
			notes = ["每 0.36 秒 1 跳 · 持续 3.2 秒共 9 跳", "九跳全中合计 85.5 · 每秒 26.7 伤害"]
		"needles":
			value = 10.0 + wd * 0.28
			caption = "单针伤害"
			notes = ["九针全中合计：%.1f（单目标）" % (value * 9.0), "每根针可穿透 3 名敌人"]
		"curtaincall":
			value = 72.0 + wd * 1.55
			caption = "贯穿命中"
			notes = ["对生命 ≤35%% 的目标：%.1f（×1.6）" % (value * 1.6)]
		"trapdoor":
			value = 30.0 + wd * 0.5
			caption = "单次触发"
			notes = ["每名敌人结算 1 次 · 延迟 0.62 秒"]
		"ram":
			value = 22.0 + wd * 0.55
			caption = "每次冲撞命中"
			notes = ["沿途每名敌人结算 1 次 · 冲撞中免伤"]
		"curtaindrop":
			value = 34.0 + wd * 0.8
			caption = "每次闸线命中"
			notes = ["可命中多名敌人 · 每名敌人只结算 1 次"]
		"shuriken":
			value = 19.0 + wd * 0.55
			caption = "单次命中"
			notes = ["带雷签目标：%.1f（×1.25）" % (value * 1.25), "至多穿透 3 名敌人"]
		"thunderstep":
			value = 28.0 + wd * 0.9
			caption = "每次命中"
			notes = ["带雷签目标：%.1f（×1.25）" % (value * 1.25), "沿途每名敌人只结算 1 次"]
		"tempest":
			value = 13.0 + wd * 0.32
			caption = "每次雷击"
			notes = ["带雷签目标：%.1f（×1.25）" % (value * 1.25), "4.2 秒共 7 次雷击 · 每次最多命中 2 人"]
		"duet":
			value = 22.0 + wd * 0.82
			caption = "第一响伤害"
			notes = ["第二响伤害：%.1f（×1.55）" % (value * 1.55), "两响全中合计：%.1f" % (value * 2.55)]
		"rain":
			value = 8.0
			caption = "每跳伤害"
			notes = ["每 0.32 秒 1 跳 · 持续 2.6 秒共 9 跳", "九跳全中合计 72.0 · 每秒 27.7 伤害"]
		"fusillade":
			value = 4.0 + wd * 0.16
			caption = "单发礼花伤害"
			notes = ["2 秒共 53 发 + 5 发收束齐射（齐射单发 ×2.6）", "全中合计：%.0f（越近，命中数量越多）" % (value * 66.0)]
		"rewind":
			value = 20.0 + wd * 0.85
			caption = "去程单次命中"
			notes = ["回程伤害 %.1f（×1.4），并再减速 1.25 秒" % (value * 1.4), "去回各命中一次 · 每段都能叠刻印"]
		"stillfield":
			value = 0.0
			caption = "伤害"
			notes = ["延迟 1.3 秒 · 场内眩晕约 0.95 秒", "自身得 32 点护身盾 · 4 秒时刃余韵"]
		"stealstep":
			value = wd * 0.5
			caption = "下一次横扫增伤"
			notes = ["下一击 +50% · 移速 +35% 持续 1.5 秒", "抢前半拍位移 · 途中短暂无敌"]
	return {"value": "%.1f" % value, "caption": caption, "notes": notes}


func _taken_multiplier() -> float:
	return 1.0


func _fmt_time(t: float) -> String:
	return "%02d:%02d" % [int(t) / 60, int(t) % 60]


# ---------- simulation: top-level ----------
func _process(delta: float) -> void:
	# Menus and inspection panels are a held breath: the diorama and every
	# idle / pulse / floating number behind them stays on the same frame.
	_sync_bgm()
	var presentation_held: bool = state in [STATE_PAUSE, STATE_REWARD, STATE_CURTAIN, STATE_DEAD, STATE_VICTORY]
	if state == STATE_LOBBY and (stats_open or lobby_panel != ""):
		presentation_held = true
	elif state == STATE_PLAY and (stats_open or map_open):
		presentation_held = true
	if not presentation_held:
		anim_time += delta
	if run_loading > 0.0:
		run_loading += delta
		if is_instance_valid(loading_overlay) and loading_overlay.has_method("advance"):
			loading_overlay.advance(run_loading, loading_total)
		if run_loading >= loading_total + 0.32:
			run_loading = 0.0
			if is_instance_valid(loading_overlay) and loading_overlay.has_method("close"):
				loading_overlay.close()
			if loading_next_floor:
				loading_next_floor = false
				_enter_floor(mini(floor_i + 1, D.RUN_ACTS - 1))
			else:
				_begin_run(selected_char)
		queue_redraw()
		return
	if state == STATE_PLAY and not map_open and not stats_open:
		_update_play(minf(delta, 0.04))
	elif state == STATE_LOBBY:
		_update_lobby(minf(delta, 0.04))
	if state != STATE_LOBBY and not player.is_empty() and not floor_map.is_empty():
		var goal: Vector2 = player.pos
		if state == STATE_PLAY and not map_open and not stats_open:
			goal += player.facing * 16.0
		camera_center = camera_center.lerp(goal, 1.0 - exp(-delta * 7.5))
	queue_redraw()


func _update_lobby(dt: float) -> void:
	if lobby_actors.size() != D.CHARS.size():
		return
	var active: Dictionary = lobby_actors[int(selected_char)]
	if lobby_selecting:
		active.pos = LOBBY_SPOTS[int(selected_char)]
		active.facing = Vector2(0.0, 1.0)
		active.moving = false
		active.walk_t = 0.0
		lobby_near = ""
		return
	var movement_locked: bool = stats_open or lobby_panel != ""
	var mv: Vector2 = _move_input() if not movement_locked else Vector2.ZERO
	if mv.length_squared() > 0.005:
		active.pos = _constrain_lobby(active.pos + mv * 228.0 * dt)
		active.facing = mv
		active.walk_t += dt * 11.0
		active.moving = true
	else:
		# Idle actors stay perfectly still; the walk clock is reset so the
		# next step starts from a clean stride.
		active.moving = false
		active.walk_t = 0.0
	if movement_locked:
		active.moving = false
		active.walk_t = 0.0
		return
	lobby_near = ""
	var near_d: float = 92.0
	for item in [["mirror", LOBBY_MIRROR], ["wardrobe", LOBBY_WARDROBE], ["exit", LOBBY_EXIT]]:
		var d: float = active.pos.distance_to(item[1])
		if d < near_d:
			near_d = d
			lobby_near = String(item[0])


func _constrain_lobby(pos: Vector2) -> Vector2:
	# The rehearsal room is a physical place: performers cannot walk through
	# each other or through the solid dressing table and costume rack.
	var out: Vector2 = pos
	var own_r: float = LOBBY_ACTOR_RADIUS
	for pass_i in range(3):
		for i in range(lobby_actors.size()):
			if i == int(selected_char) or lobby_selecting:
				continue
			var other: Vector2 = lobby_actors[i].pos
			var delta: Vector2 = out - other
			var min_d: float = own_r + LOBBY_ACTOR_RADIUS
			if delta.length_squared() < min_d * min_d:
				if delta.length_squared() < 0.01:
					delta = Vector2.DOWN
				out = other + delta.normalized() * min_d
		for item in LOBBY_FURNITURE:
			var solid: Rect2 = item
			var q := Vector2(clampf(out.x, solid.position.x, solid.end.x), clampf(out.y, solid.position.y, solid.end.y))
			var away: Vector2 = out - q
			if solid.has_point(out):
				out.y = solid.end.y + own_r
			elif away.length_squared() < own_r * own_r:
				if away.length_squared() < 0.01:
					away = Vector2.DOWN
				out = q + away.normalized() * own_r
		out.x = clampf(out.x, LOBBY_BOUNDS.position.x, LOBBY_BOUNDS.end.x)
		out.y = clampf(out.y, LOBBY_BOUNDS.position.y, LOBBY_BOUNDS.end.y)
	return out


func _update_play(dt: float) -> void:
	# Combat never freezes the simulation on impact. Hit feedback lives in the
	# sprite flash, particles and brief camera give, so held movement stays smooth.
	hit_stop = 0.0
	sim_time += dt
	run_stats.time += dt
	if hit_chain > 0:
		hit_chain_t = maxf(0.0, hit_chain_t - dt)
		if hit_chain_t <= 0.0:
			hit_chain = 0
	hit_chain_flash = maxf(0.0, hit_chain_flash - dt * 7.0)
	camera_shake = maxf(0.0, camera_shake - dt * 14.0)
	if pending_clear_reward:
		clear_wait -= dt
		if clear_wait <= 0.0:
			clear_wait = 0.0
			pending_clear_reward = false
			_open_room_reward()
			if state != STATE_PLAY:
				return
	_update_player(dt)
	if state != STATE_PLAY:
		return
	if not room_active:
		# Walk the real passage first. Only reaching the next room's inner
		# floor engages its fight; the old rim-to-rim teleport is gone.
		var arrived: Dictionary = _walked_into_room()
		if not arrived.is_empty():
			player.facing = Vector2(arrived.dir)
			_enter_room(int(arrived.idx), Vector2i(arrived.dir), true)
			return
	_update_room_hazards()
	if state != STATE_PLAY:
		return
	_update_enemies(dt)
	if state != STATE_PLAY:
		return
	_update_player_bullets(dt)
	if state != STATE_PLAY:
		return
	_update_enemy_bullets(dt)
	if state != STATE_PLAY:
		return
	_update_enemy_fx(dt)
	if state != STATE_PLAY:
		return
	_update_zones(dt)
	_update_waves(dt)
	_update_effects(dt)
	screen_flash = max(0.0, screen_flash - dt * 3.8)
	_cleanup_dead()
	if state == STATE_PLAY and room_active and enemies.is_empty():
		_on_room_cleared()


func _update_room_hazards() -> void:
	# Hazards stay live after the room is cleared: the floor is still part of
	# the theatre and a careless step on a spike still hurts.
	if player.is_empty() or not player.alive:
		return
	for spike in room_spikes.get(room_i, []):
		var cycle_t: float = fposmod(sim_time + float(spike.phase), 3.4)
		if cycle_t < 0.68:
			var stamp: int = int(floor((sim_time + float(spike.phase)) / 3.4))
			if int(spike.get("hit_stamp", -1)) != stamp:
				if player.pos.distance_to(spike.pos) <= float(spike.radius) + float(player.radius) * 0.42:
					spike.hit_stamp = stamp
					if _damage_player(15.0, spike.pos, 0.0):
						# A short controlled shove out of the hazard, never a
						# one-frame teleport. It keeps moving for 0.34 seconds.
						var away: Vector2 = player.pos - spike.pos
						if away.length_squared() < 1.0:
							away = Vector2.DOWN
						# If that would only pin the player against the nearest
						# wall, shove toward the open room instead.
						if _constrain_player(player.pos + away.normalized() * 100.0).distance_to(player.pos) < 60.0:
							away = _room_center(room_i) - spike.pos
						player.spike_push = away.normalized()
						player.spike_push_t = SPIKE_PUSH_TIME


func _cleanup_dead() -> void:
	var alive: Array = []
	for e in enemies:
		if not e.dead and e.hp > 0.0:
			alive.append(e)
	enemies = alive


func _on_room_cleared() -> void:
	room_active = false
	run_stats.rooms_cleared += 1
	# 彩筹只按“清场”结算：普通房 1、小头目 3、场主 5。以前每只小怪都会
	# 掉一枚，一晚刷几十枚，修整几乎无限。现在每夜总收入约 17–19 枚，
	# 加上跨夜余款也只够在最缺血的几个节点坐下喝两三回。
	var coin_gain: int = ROOM_CLEAR_COINS
	if room_i == mini_boss_idx:
		coin_gain = MINI_CLEAR_COINS
	elif room_i == big_boss_idx:
		coin_gain = BIG_CLEAR_COINS
	run_stats["coins"] = int(run_stats.get("coins", 0)) + coin_gain
	_add_float(player.pos + Vector2(0.0, -58.0), "+%d 彩筹" % coin_gain, D.GOLD.lightened(0.15), 17, 0.95, 30.0)
	var f = D.FLOORS[night_i]
	# The frozen bullets dissolve into harmless confetti once the last enemy falls.
	for b in e_bullets:
		if fx_rng.randf() < 0.35:
			_burst(b.pos, b.color, 2, 120.0, 0.4, 2.2)
	enemies.clear()
	p_bullets.clear()
	e_bullets.clear()
	enemy_fx.clear()
	zones.clear()
	waves.clear()
	slashes.clear()
	_add_ring(player.pos, 28.0, 190.0, f.accent2, 0.55, 4.5)
	_burst(player.pos, f.accent2, 22, 340.0, 0.75, 3.4)
	screen_flash = 0.85
	flash_color = f.accent2
	pending_clear_reward = true
	clear_wait = 1.05


func _open_room_reward() -> void:
	if room_i == mini_boss_idx:
		_heal(player.max_hp * 0.20)
		_make_reward("scroll", room_i)
	elif room_i == big_boss_idx:
		_heal(player.max_hp * 0.30)
		_make_reward("scroll", room_i)
	else:
		var loot: String = String(room_loot.get(room_i, "none"))
		if loot != "none":
			_make_reward(loot, room_i)


# ---------- spawning ----------
func _room_composition() -> Array:
	# 每夜五位常驻演员，按房号轮换；编制只随本场第几幕变化，
	# 与房间深度和抽到的是哪一夜无关。
	var count: int = _room_enemy_count()
	var comp: Array = []
	var roster: Array = D.FLOOR_ENEMY_ROSTER[night_i]
	var cursor: int = (room_i * 2 + floor_i) % roster.size()
	while comp.size() < count:
		var species: String = String(roster[cursor % roster.size()])
		cursor += 1
		comp.append(species)
	# 红线、拉拽、地刺同时读条会变成不合理的瞬杀：有丝线的戏台就不长地刺。
	if comp.any(func(other): return _species_behavior(String(other)) == "silkpull"):
		room_spikes.erase(room_i)
	return comp


func _room_enemy_count() -> int:
	var bounds: Array = D.ROOM_ENEMY_COUNTS[clampi(floor_i, 0, D.ROOM_ENEMY_COUNTS.size() - 1)]
	return rng.randi_range(int(bounds[0]), int(bounds[1]))


func _species_behavior(species: String) -> String:
	if D.ENEMY_BASE.has(species):
		return String(D.ENEMY_BASE[species].get("kind", species))
	return species


func _spawn_room() -> void:
	puppet_turn_uid = -1
	puppet_gap_t = 0.0
	if room_i == mini_boss_idx or room_i == big_boss_idx:
		_spawn_boss(room_i == mini_boss_idx, _room_center(room_i) + Vector2(0.0, -102.0))
		# 首领房的助演也计入“所有房间的小怪”，按本幕 4–6 / 6–8 / 6–10 随机。
		var support: Array = D.BOSS_SUPPORT[night_i].duplicate()
		var roster: Array = D.FLOOR_ENEMY_ROSTER[night_i]
		var count: int = _room_enemy_count()
		for pick in roster:
			if support.size() >= count:
				break
			if not support.has(pick):
				support.append(String(pick))
		var fill_i: int = 0
		while support.size() < count:
			support.append(String(roster[fill_i % roster.size()]))
			fill_i += 1
		for k in range(count):
			var add = _spawn_enemy(String(support[k]), _pick_spawn_point())
			add.spawn_t = 0.6 + k * 0.14
		return
	var comp = _room_composition()
	for i in range(comp.size()):
		var pos = _pick_spawn_point()
		var e = _spawn_enemy(comp[i], pos)
		e.spawn_t = 0.32 + i * 0.1
		_add_ring(pos, 6.0, 38.0, D.FLOORS[night_i].accent, 0.32, 2.2)


func _pick_spawn_point() -> Vector2:
	var rect: Rect2 = _room_rect(room_i)
	var x0 = rect.position.x + 72.0
	var x1 = rect.end.x - 72.0
	var y0 = rect.position.y + 92.0
	var y1 = rect.end.y - 110.0
	for attempt in range(70):
		var p = Vector2(rng.randf_range(x0, x1), rng.randf_range(y0, y1))
		if p.distance_to(player.pos) < 238.0:
			continue
		var ok = true
		for e in enemies:
			if e.pos.distance_to(p) < 64.0:
				ok = false
				break
		if ok:
			for hazard in room_pillars.get(room_i, []) + room_spikes.get(room_i, []):
				if p.distance_to(hazard.pos) < float(hazard.radius) + 30.0:
					ok = false
					break
		if ok:
			return p
	return Vector2(rect.position.x + 206.0 + (enemies.size() % 4) * 250.0, rect.position.y + 190.0)


func _base_enemy_fields(kind: String, pos: Vector2, floor_idx: int) -> Dictionary:
	var f = D.FLOORS[floor_idx]
	return {
		"uid": 0, "kind": kind, "name": "", "species": "", "pos": pos, "radius": 16.0,
		"hp": 1.0, "max_hp": 1.0, "speed": 80.0, "contact_dmg": 0.0,
		"dash_dmg": 0.0, "bullet_dmg": 0.0, "attack_t": 1.5, "touch_cd": 0.0,
		"ai": "chase", "ai_t": 0.0, "dir": Vector2(0.0, 1.0), "flash": 0.0,
		"stun_t": 0.0, "slow_t": 0.0, "knock": Vector2.ZERO, "phase": 0.0,
		"stitch": 0, "stitch_t": 0.0, "floor": floor_idx, "is_boss": false,
		"ai_tier": 0,
		"storm_marks": 0, "storm_t": 0.0,
		"boss_mini": false, "pattern": "", "title": "", "dead": false, "spawn_t": 0.35,
		"dormant": false, "paper_shield": 0.0, "paper_shield_from": -1, "shield_cd": 0.0, "whirl_hit": false,
		"whiffed": false, "dash_left": 0, "dash_hit": false, "dash_speed": 0.0,
		"air_h": 0.0, "color": f.accent,
		# Boss-only fields are always present so the AI never touches a missing key.
		"mode": 0, "mode_t": 0.0, "charge_cd": 99.0, "bursts_left": 0,
		"burst_t": 0.0, "spin": 0.0, "spiral_left": 0.0, "spiral_cd": 99.0,
		"spiral_fire_t": 0.0, "phase_i": 1, "pattern_i": 0,
	}


func _spawn_enemy(kind: String, pos: Vector2) -> Dictionary:
	var base = D.ENEMY_BASE[kind]
	# e.kind 是驱动招式与判定的九种行为模板；kind / e.species / e.model
	# 才是本夜独有的演员身份。这样新面孔能完整复用验证过的招式。
	var behavior: String = String(base.get("kind", kind))
	var e = _base_enemy_fields(behavior, pos, night_i)
	uid_counter += 1
	e.uid = uid_counter
	e.name = String(base.name)
	e.species = kind
	e.model = kind
	e.radius = base.radius * 1.18
	e.ai_tier = 0
	e.hp = base.hp * ENEMY_HP_REF
	e.max_hp = e.hp
	e.speed = base.speed * ENEMY_SPEED_REF
	e.contact_dmg = base.contact * ENEMY_DMG_REF
	e.dash_dmg = base.dash * ENEMY_DMG_REF
	e.bullet_dmg = base.bullet * ENEMY_DMG_REF
	e.phase = fx_rng.randf_range(0.0, TAU)
	e.attack_t = rng.randf_range(0.9, 1.8)
	if behavior == "puppet":
		e.marked = false
		e.mark_pos = pos
		e.stalled_t = 0.0
		e.ai = "wait"
		e.attack_t = rng.randf_range(0.6, 1.3)
	elif behavior == "sandbag":
		e.ai = "track"
		e.attack_t = 1.15 + e.phase * 0.14
	elif behavior == "prompter":
		e.ai = "chase"
		e.shield_cd = 0.9 + e.phase * 0.12
		e.shield_uid = -1
	elif behavior == "dancer":
		e.ai = "glide"
		e.attack_t = 1.25 + e.phase * 0.16
		e.dormant = false
	elif behavior == "alarm":
		e.ai = "chase"
		e.attack_t = 1.9 + e.phase * 0.14
		e.dormant = false
	elif behavior == "mirrorservant":
		e.ai = "open"
		e.ai_t = 0.85 + e.phase * 0.12
		e.guard_dir = Vector2.DOWN
		e.guard_ping = 0.0
	elif behavior == "silkpull":
		e.ai = "seek"
		e.attack_t = 0.9 + e.phase * 0.1
		e.hook_dir = Vector2.ZERO
		e.hook_len = 0.0
		e.hook_max = 410.0
		e.hook_hit = false
	else:
		e.ai = "chase"
	if kind in THEMED_AI_SPECIES:
		e.ai = "chase"
		e.ai_t = 0.0
		e.attack_t = 0.68 + e.phase * 0.18
		e.dormant = false
	enemies.append(e)
	return e


func _spawn_boss(mini: bool, pos: Vector2) -> void:
	var cfg = D.BOSSES[night_i]["mini" if mini else "big"]
	var f = D.FLOORS[night_i]
	var e = _base_enemy_fields("boss", pos, night_i)
	uid_counter += 1
	e.uid = uid_counter
	e.name = cfg.name
	e.title = cfg.title
	e.is_boss = true
	e.boss_mini = mini
	e.pattern = cfg.pattern
	e.model = String(cfg.get("model", cfg.pattern))
	e.radius = cfg.radius * 1.12
	var hp: float = float(D.BOSS_HP_BY_ACT[clampi(floor_i, 0, D.BOSS_HP_BY_ACT.size() - 1)]["mini" if mini else "big"])
	e.hp = hp
	e.max_hp = hp
	e.speed = cfg.speed
	e.contact_dmg = cfg.contact
	e.dash_dmg = cfg.dash
	e.bullet_dmg = cfg.bullet
	e.color = f.accent
	e.phase = fx_rng.randf_range(0.0, TAU)
	e.spawn_t = 1.25
	e.attack_t = 1.55
	if e.pattern == "bell":
		e.attack_t = 1.25
	elif e.pattern == "lantern":
		e.attack_t = 1.45
	elif e.pattern == "choir":
		e.spiral_cd = 1.7
		e.attack_t = 1.2
	elif e.pattern == "curtain":
		e.charge_cd = 3.1
		e.attack_t = 1.8
	elif e.pattern == "referee":
		e.charge_cd = 1.6
		e.attack_t = 1.3
	elif e.pattern == "finale":
		e.spiral_cd = 1.8
		e.attack_t = 1.4
	enemies.append(e)
	_add_ring(pos, 30.0, 240.0, f.accent2, 0.65, 5.0)
	_burst(pos, f.accent2, 28, 360.0, 0.8, 3.5)
	screen_flash = 0.9
	flash_color = f.accent2
	_play_sfx("boss", 0.9, -2.0)
	_add_float(pos + Vector2(0.0, -e.radius - 34.0), "“%s”登场" % e.name, f.accent2, 20, 1.5)


# ---------- enemy brains ----------
func _update_enemies(dt: float) -> void:
	puppet_gap_t = maxf(0.0, puppet_gap_t - dt)
	if puppet_turn_uid >= 0:
		var holder_alive: bool = false
		for o in enemies:
			if o.uid == puppet_turn_uid and not o.dead and String(o.ai) in ["windup", "dash", "rearm"]:
				holder_alive = true
				break
		if not holder_alive:
			puppet_turn_uid = -1
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		e.flash = max(0.0, e.flash - dt)
		e.touch_cd = max(0.0, e.touch_cd - dt)
		e.stun_t = max(0.0, e.stun_t - dt)
		e.slow_t = max(0.0, e.slow_t - dt)
		if e.stitch_t > 0.0:
			e.stitch_t = max(0.0, e.stitch_t - dt)
			if e.stitch_t <= 0.0:
				e.stitch = 0
		if float(e.get("storm_t", 0.0)) > 0.0:
			e.storm_t = max(0.0, float(e.storm_t) - dt)
			if float(e.storm_t) <= 0.0:
				e.storm_marks = 0
		if float(e.get("hk_mark_t", 0.0)) > 0.0:
			e.hk_mark_t = maxf(0.0, float(e.hk_mark_t) - dt)
			if float(e.hk_mark_t) <= 0.0:
				e.hk_marks = 0
		if e.knock.length_squared() > 16.0:
			e.pos += e.knock * dt
			e.knock = e.knock.move_toward(Vector2.ZERO, 1550.0 * dt)
		else:
			e.knock = Vector2.ZERO
		if e.spawn_t > 0.0:
			e.spawn_t -= dt
			e.pos = _enemy_clamp(e.pos, e.radius)
			continue
		if e.stun_t > 0.0:
			if e.kind == "alarm" and e.ai == "fuse":
				# 打晕催场闹铃可以掐断引爆，必须让控制技能有明确回报。
				e.ai = "chase"
				e.ai_t = 0.0
				e.attack_t = 2.6
				e.dormant = false
				_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "走音 · 中止！", D.GOLD, 16, 0.72)
			elif e.kind == "mirrorservant" and e.ai == "guard":
				e.ai = "lowered"
				e.ai_t = MIRROR_RECOVER_TIME
				e.guard_dir = (player.pos - e.pos).normalized()
				e.dir = e.guard_dir
			e.pos = _enemy_clamp(e.pos, e.radius)
			continue
		var slow_factor = 1.0
		if e.slow_t > 0.0:
			slow_factor = 0.72 if e.is_boss else 0.55
		var sp = e.speed * slow_factor
		# Enemy clocks run a touch hotter: cooldowns, dashes and pursuers all
		# breathe with the same tempo multiplier.
		var ai_dt: float = dt * float(D.ENEMY_TEMPO)
		if e.is_boss:
			if not e.boss_mini and e.spawn_t <= 0.0:
				var phase_step: int = 2 if float(e.hp) / maxf(1.0, float(e.max_hp)) < 0.34 else (1 if float(e.hp) / maxf(1.0, float(e.max_hp)) < 0.67 else 0)
				while int(e.get("reinforce_i", 0)) < phase_step:
					e.reinforce_i = int(e.get("reinforce_i", 0)) + 1
					for rk in D.BOSS_REINFORCE[night_i]:
						var back = _spawn_enemy(String(rk), _pick_spawn_point())
						back.spawn_t = 0.34
					_add_ring(e.pos, 24.0, 145.0, D.FLOORS[night_i].accent, 0.38, 3.6)
					_add_float(e.pos + Vector2(0.0, -e.radius - 38.0), "加场！", D.GOLD, 19, 0.8)
					_play_sfx("bell", 1.05, -9.0)
			_update_boss(e, ai_dt, sp)
		else:
			if String(e.species) in THEMED_AI_SPECIES:
				# Telegraphed fields age in real seconds, so their brains must too.
				# Keep the tempo boost on locomotion only; otherwise the enemy
				# finishes its wind-up before the warning on the floor does.
				_ai_themed_actor(e, dt, sp * float(D.ENEMY_TEMPO))
			elif e.kind == "puppet":
				_ai_puppet(e, ai_dt, sp)
			elif e.kind == "usher":
				_ai_usher(e, ai_dt, sp)
			elif e.kind in ["sandbag", "prompter", "mirrorservant", "silkpull", "alarm", "dancer"]:
				_ai_feature_actor(e, dt, sp)
			else:
				_ai_heckler(e, ai_dt, sp)
		e.pos = _enemy_clamp(e.pos, e.radius)
		if e.contact_dmg > 0.0 and e.touch_cd <= 0.0 and not bool(e.get("dormant", false)):
			if e.pos.distance_to(player.pos) <= e.radius + player.radius - 2.0:
				if _damage_player(e.contact_dmg, e.pos):
					e.touch_cd = 0.78
				else:
					e.touch_cd = 0.22


func _ai_heckler(e: Dictionary, dt: float, sp: float) -> void:
	var to = player.pos - e.pos
	var d = maxf(to.length(), 0.001)
	var dir = to / d
	if d > e.radius + player.radius + 4.0:
		e.pos += dir * sp * dt
	# A little elliptical wobble gives the crowd a tipsy, hand-drawn gait.
	e.pos += Vector2(-dir.y, dir.x) * sin(sim_time * 5.2 + e.phase * 1.7) * sp * 0.22 * dt
	e.dir = dir
	e.attack_t = maxf(0.0, e.attack_t - dt)
	if e.attack_t <= 0.0 and d < 260.0:
		e.attack_t = 1.7 + e.phase * 0.35
		_flair("jeer", e.pos, dir.angle(), e.color.lightened(0.22), e.radius * 2.5, 0.3)


func _ai_puppet_legacy(e: Dictionary, dt: float, sp: float) -> void:
	e.attack_t = max(0.0, e.attack_t - dt)
	var to = player.pos - e.pos
	var d = maxf(to.length(), 0.001)
	match e.ai:
		"chase":
			if d > 78.0:
				e.pos += (to / d) * sp * dt
			if e.attack_t <= 0.0 and d < 315.0 and d > 48.0:
				e.ai = "prepare"
				e.ai_t = 0.9
				e.dir = to / d
				e.mark_pos = player.pos
				e.marked = false
				_add_ring(e.mark_pos, 8.0, 68.0, D.ROSE.lightened(0.16), 0.86, 3.0)
				_flair("puppet", e.pos, e.dir.angle(), D.ROSE.lightened(0.2), 68.0, 0.82)
		"prepare":
			e.ai_t -= dt
			e.dir = (e.mark_pos - e.pos).normalized()
			if e.ai_t <= 0.0:
				e.ai = "dash"
				e.ai_t = 0.42
				e.stalled_t = 0.0
				_flair("puppet", e.pos, e.dir.angle(), D.CREAM, 104.0, 0.3)
				_add_ring(e.pos, 6.0, 30.0, D.ROSE, 0.18, 2.0)
				_play_sfx("warn", 1.05, -10.0)
		"dash":
			e.pos += e.dir * (750.0 + 25.0 * e.floor) * dt
			e.ai_t -= dt
			if e.touch_cd <= 0.0 and e.pos.distance_to(player.pos) <= e.radius + player.radius + 3.0:
				if _damage_player(e.dash_dmg, e.pos):
					e.touch_cd = 0.55
			if e.ai_t <= 0.0:
				var missed: bool = player.pos.distance_to(e.mark_pos) > 66.0
				if missed:
					e.ai = "stalled"
					e.ai_t = 1.25
					e.marked = true
					_add_ring(e.pos, 10.0, 82.0, D.GOLD.lightened(0.15), 0.32, 3.2)
					_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "扯线 · 破绽", D.GOLD, 16, 0.85)
					_play_sfx("tick", 1.3, -10.0)
				else:
					e.ai = "recover"
					e.ai_t = 0.42
		"recover":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 1.8
		"stalled":
			e.ai_t -= dt
			e.stalled_t = e.ai_t
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.marked = false
				e.attack_t = 1.5
		_:
			e.ai = "chase"
	if e.ai in ["chase", "prepare", "stalled", "recover"]:
		if e.ai != "prepare":
			e.dir = to / d


func _puppet_start_windup(e: Dictionary, dir: Vector2, wind_time: float) -> void:
	e.ai = "windup"
	e.ai_t = wind_time
	e.dir = dir
	e.dash_hit = false
	e.whiffed = false
	e.mark_pos = e.pos + dir * 168.0
	puppet_turn_uid = e.uid
	_flair("puppet", e.pos, dir.angle(), D.ROSE.lightened(0.2), 60.0, 0.8)
	_add_ring(e.pos, 8.0, 58.0, D.ROSE.lightened(0.14), 0.28, 2.6)


func _puppet_finish_dash(e: Dictionary) -> void:
	e.dash_left = 0
	e.whiffed = not bool(e.get("dash_hit", false))
	e.ai = "recover"
	e.ai_t = 0.82 if e.whiffed else 0.32
	puppet_turn_uid = -1
	puppet_gap_t = 0.35
	if e.whiffed:
		_add_ring(e.pos, 10.0, 82.0, D.GOLD.lightened(0.15), 0.32, 3.2)
		_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "断线 · 易伤", D.GOLD, 16, 0.85)
		_play_sfx("tick", 1.3, -10.0)


func _ai_puppet(e: Dictionary, dt: float, sp: float) -> void:
	# 提词木偶共享一个冲刺令牌。蓄力时锁死方向，命中框略收窄；
	# 空挥会断线，停下更久且更脆。第二夜起，每次冲刺可短停后改向再冲一次。
	var to: Vector2 = player.pos - e.pos
	var d: float = maxf(to.length(), 0.001)
	var dir: Vector2 = to / d
	e.attack_t = maxf(0.0, float(e.attack_t) - dt)
	match String(e.ai):
		"wait":
			e.dir = dir
			if d > e.radius + player.radius + 8.0:
				e.pos += dir * sp * 0.78 * dt
			if e.attack_t <= 0.0 and d < 335.0 and d > 48.0 and puppet_turn_uid < 0 and puppet_gap_t <= 0.0:
				e.dash_left = 1
				_puppet_start_windup(e, dir, 0.70)
		"windup":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "dash"
				e.ai_t = 0.28
				e.dash_hit = false
				e.dash_speed = 590.0 * clampf(sp / maxf(float(e.speed), 1.0), 0.3, 1.0)
				_add_ring(e.pos, 5.0, 28.0, D.ROSE, 0.16, 2.0)
				_play_sfx("warn", 1.05, -10.0)
		"dash":
			var next_pos: Vector2 = e.pos + e.dir * float(e.dash_speed) * dt
			var blocked: bool = not _room_rect(room_i).grow(-float(e.radius)).has_point(next_pos)
			if not blocked:
				for pillar in room_pillars.get(room_i, []):
					if next_pos.distance_to(pillar.pos) < float(pillar.radius) + float(e.radius):
						blocked = true
						break
			if blocked:
				e.ai_t = 0.0
				_burst(next_pos, D.GOLD.lightened(0.1), 8, 180.0, 0.28, 2.4)
				_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "撞柱 · 断线", D.GOLD, 15, 0.62)
				camera_shake = maxf(camera_shake, 0.025)
			else:
				e.pos = next_pos
			e.touch_cd = 0.0
			if not bool(e.get("dash_hit", false)) and e.pos.distance_to(player.pos) <= e.radius + player.radius - 2.0:
				if _damage_player(e.dash_dmg, e.pos):
					e.dash_hit = true
					e.touch_cd = 0.55
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				if blocked:
					e.dash_left = 0
				if int(e.dash_left) > 1:
					e.dash_left = int(e.dash_left) - 1
					e.ai = "rearm"
					e.ai_t = 0.22
				else:
					_puppet_finish_dash(e)
		"rearm":
			e.ai_t -= dt
			e.dir = dir
			if e.ai_t <= 0.0:
				_puppet_start_windup(e, dir, 0.32)
		"recover":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "wait"
				e.whiffed = false
				e.attack_t = 3.2
		_:
			e.ai = "wait"


func _ai_usher(e: Dictionary, dt: float, sp: float) -> void:
	var to = player.pos - e.pos
	var d = maxf(to.length(), 0.001)
	var dir = to / d
	e.dir = dir
	if e.ai == "windup":
		e.ai_t -= dt
		if e.ai_t <= 0.0:
			var base_ang = dir.angle()
			_enemy_bullet(e.pos + dir * (e.radius + 5.0), Vector2.from_angle(base_ang) * 238.0, e.bullet_dmg, 7.0, e.color, true)
			_add_ring(e.pos, e.radius * 0.4, e.radius * 1.4, e.color, 0.2, 2.0)
			_flair("lantern", e.pos, base_ang, e.color.lightened(0.2), 72.0, 0.3)
			_play_sfx("tick", 1.05, -10.0)
			e.ai = "chase"
			e.attack_t = 2.0
		return
	e.attack_t = max(0.0, e.attack_t - dt)
	if d < 200.0:
		e.pos -= dir * sp * dt
	elif d > 355.0:
		e.pos += dir * sp * dt
	else:
		var side = 1.0 if int(e.phase * 7.0) % 2 == 0 else -1.0
		e.pos += Vector2(-dir.y, dir.x) * side * sp * 0.55 * dt
	if e.attack_t <= 0.0 and d < 540.0:
		e.ai = "windup"
		e.ai_t = 0.44
		_flair("lantern", e.pos, dir.angle(), e.color.lightened(0.24), 38.0, 0.44)


func _ai_new_actor(e: Dictionary, dt: float, sp: float) -> void:
	# 六种新敌人共用一套短状态机，但读条、位移与命中规则各自独立。
	var to: Vector2 = player.pos - e.pos
	var d: float = maxf(to.length(), 0.001)
	var dir: Vector2 = to / d
	match String(e.kind):
		"sandbag":
			if e.ai == "chase":
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				e.dir = dir
				if d > 152.0:
					e.pos += dir * sp * dt
				if e.attack_t <= 0.0 and d < 335.0:
					e.ai = "windup"
					e.ai_t = 0.78
					e.dir = dir
					_flair("jeer", e.pos, dir.angle(), D.ROSE.lightened(0.2), 92.0, 0.78)
					_play_sfx("warn", 0.9, -12.0)
			elif e.ai == "windup":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "swing"
					e.ai_t = 0.38
					e.touch_cd = 0.0
					_add_ring(e.pos, 8.0, e.radius * 2.0, D.GOLD, 0.24, 2.4)
					_play_sfx("swing", 0.82, -8.0)
			elif e.ai == "swing":
				e.pos += e.dir * sp * 2.5 * dt
				e.ai_t -= dt
				if e.touch_cd <= 0.0 and _in_cone(player.pos, player.radius, e.pos, e.dir, e.radius + 108.0, 1.18):
					if _damage_player(e.dash_dmg, e.pos):
						e.touch_cd = 0.65
				if e.ai_t <= 0.0:
					e.ai = "recover"
					e.ai_t = 0.86
			else:
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "chase"
					e.attack_t = 2.15
		"prompter":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			if e.ai == "windup":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					var shots: int = 2 + (1 if e.floor >= 1 else 0) + (1 if e.floor >= 2 else 0)
					_fire_fan(e.pos + dir * (e.radius + 5.0), dir.angle(), shots, 0.23, 205.0 + 12.0 * e.floor,
						e.bullet_dmg, D.CREAM, 6.0, false)
					_flair("lantern", e.pos, dir.angle(), D.CREAM, 52.0, 0.28)
					e.ai = "reload"
					e.ai_t = 0.72
					e.attack_t = 2.15 - 0.06 * e.floor
					_play_sfx("tick", 1.14, -11.0)
				return
			e.dir = dir
			if e.ai == "reload":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "chase"
				return
			if d < 215.0:
				e.pos -= dir * sp * dt
			elif d > 335.0:
				e.pos += dir * sp * dt
			else:
				var side: float = 1.0 if int(e.phase * 5.0) % 2 == 0 else -1.0
				e.pos += Vector2(-dir.y, dir.x) * side * sp * 0.50 * dt
			if e.attack_t <= 0.0 and d < 520.0:
				e.ai = "windup"
				e.ai_t = 0.62
				e.dir = dir
				_flair("page", e.pos, dir.angle(), D.CREAM, 54.0, 0.62)
		"mirrorservant":
			if bool(e.get("is_clone", false)):
				e.clone_t = float(e.get("clone_t", 4.0)) - dt
				e.dir = dir
				if d > 95.0:
					e.pos += dir * sp * dt
				if e.clone_t <= 0.0:
					_kill_enemy(e)
				return
			e.mirror_hint_t = maxf(0.0, float(e.get("mirror_hint_t", 0.0)) - dt)
			if float(e.get("exposed_t", 0.0)) > 0.0:
				# 倒影全部打碎或自然消散后，侍从本体才露出破绽。
				e.exposed_t = maxf(0.0, float(e.get("exposed_t", 0.0)) - dt)
				e.ai = "exposed"
				e.ai_t = float(e.exposed_t)
				if e.exposed_t <= 0.0:
					e.ai = "chase"
					e.attack_t = 1.5
				return
			if e.ai == "charge":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					var clones: int = 0
					for o in enemies:
						if not o.dead and bool(o.get("is_clone", false)):
							clones += 1
					if clones < 2:
						var across: Vector2 = player.pos + (player.pos - e.pos) * 0.82
						across = _arena_clamp(across, e.radius * 0.82 + 14.0)
						var c = _spawn_enemy("mirrorservant", across)
						c.is_clone = true
						c.ai = "mirror_clone"
						c.clone_t = 4.0 + rng.randf_range(0.0, 0.5)
						c.max_hp = 22.0 + 7.0 * floor_i
						c.hp = c.max_hp
						c.contact_dmg = e.dash_dmg
						c.speed = e.speed * 1.42
						c.radius = e.radius * 0.78
						c.spawn_t = 0.30
						c.attack_t = 999.0
						_burst(across, D.GUILE_COLOR.lightened(0.25), 16, 240.0, 0.32, 2.6)
						_add_ring(across, 10.0, 68.0, D.GUILE_COLOR.lightened(0.18), 0.3, 2.6)
						_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "镜像登台", D.GUILE_COLOR.lightened(0.2), 16, 0.62)
					e.ai = "recover"
					e.ai_t = 0.6
					e.attack_t = 3.0
				return
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			if e.ai == "recover":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "chase"
				return
			e.dir = dir
			if d > 248.0:
				e.pos += dir * sp * dt
			elif d < 145.0:
				e.pos -= dir * sp * dt
			if e.attack_t <= 0.0 and d < 470.0:
				e.ai = "charge"
				e.ai_t = 0.82
				e.dir = dir
				_flair("thunder_ring", e.pos, 0.0, D.GUILE_COLOR, e.radius * 2.0, 0.62)
		"silkpull":
			if e.ai == "chase":
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				e.dir = dir
				if d > 186.0:
					e.pos += dir * sp * dt
				if e.attack_t <= 0.0 and d < 440.0:
					e.ai = "rise"
					e.ai_t = 0.34
					e.land_pos = _arena_clamp(player.pos, float(e.radius) + 8.0)
					_add_ring(e.land_pos, 6.0, 68.0, D.GUILE_COLOR.lightened(0.1), 0.86, 3.0)
					_play_sfx("thread", 1.22, -11.0)
			elif e.ai == "rise":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "drop"
					e.ai_t = 0.48
			elif e.ai == "drop":
				e.ai_t -= dt
				var t: float = clampf(1.0 - float(e.ai_t) / 0.48, 0.0, 1.0)
				e.pos = e.pos.lerp(e.land_pos, t)
				if e.ai_t <= 0.0:
					e.pos = e.land_pos
					_burst(e.land_pos, D.GUILE_COLOR.lightened(0.2), 18, 280.0, 0.38, 2.8)
					_add_ring(e.land_pos, 12.0, 82.0, D.GUILE_COLOR.lightened(0.12), 0.28, 3.4)
					if player.pos.distance_to(e.land_pos) <= 69.0 + float(player.radius):
						_damage_player(e.dash_dmg, e.land_pos)
					zones.append({
						"kind": "silk", "pos": e.land_pos, "radius": 68.0, "life": 2.2, "max_life": 2.2,
						"tick": 0.25, "tick_rate": 0.42, "spin": 0.0, "power": 3.8 + 1.2 * floor_i,
						"color": D.GUILE_COLOR.lightened(0.05),
					})
					_play_sfx("thread", 0.86, -7.0)
					e.ai = "rest"
					e.ai_t = 0.95
			elif e.ai == "rest":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "chase"
					e.attack_t = 2.25
		"alarm":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			if e.ai == "windup":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					for k in range(3):
						var a: float = dir.angle() + (float(k) - 1.0) * 0.82
						_enemy_bullet(e.pos + Vector2.from_angle(a) * (e.radius + 4.0), Vector2.from_angle(a) * 92.0,
							e.bullet_dmg, 8.0, D.GOLD, false)
						var hb = e_bullets[e_bullets.size() - 1]
						hb.homing = true
						hb.home_t = 0.82
						hb.speed = 265.0
					_flair("bell", e.pos, dir.angle(), D.GOLD.lightened(0.2), 64.0, 0.34)
					e.ai = "chase"
					e.attack_t = 2.15
					_play_sfx("bell", 1.38, -10.0)
				return
			e.dir = dir
			if d > 108.0:
				e.pos += dir * sp * dt
			if e.attack_t <= 0.0 and d < 310.0:
				e.ai = "windup"
				e.ai_t = 0.38
				e.dir = dir
				_add_ring(e.pos, 6.0, 36.0, D.GOLD, 0.42, 2.4)
		"dancer":
			if e.ai == "spin":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "dance_dash"
					e.ai_t = 0.36
					e.dir = dir
					e.touch_cd = 0.0
					_add_ring(e.pos, 6.0, 30.0, D.ROSE.lightened(0.1), 0.22, 2.0)
					_play_sfx("warn", 1.1, -10.0)
			elif e.ai == "dance_dash":
				e.pos += e.dir * sp * 4.7 * dt
				e.ai_t -= dt
				e.dash_tick = float(e.get("dash_tick", 0.0)) - dt
				if e.dash_tick <= 0.0:
					e.dash_tick = 0.055
					_add_ring(e.pos, e.radius * 0.64, e.radius * 1.55, D.ROSE.lightened(0.12), 0.22, 2.2)
				if e.touch_cd <= 0.0 and e.pos.distance_to(player.pos) <= e.radius + player.radius + 3.0:
					if _damage_player(e.dash_dmg, e.pos):
						e.touch_cd = 0.5
				if e.ai_t <= 0.0:
					var land_at: Vector2 = _arena_clamp(e.pos, float(e.radius) + 4.0)
					e.pos = land_at
					zones.append({
						"kind": "confetti", "pos": land_at, "radius": 94.0, "life": 1.45, "max_life": 1.45,
						"tick": 0.0, "tick_rate": 0.32, "spin": 0.0, "triggered": false,
						"rain_rank": 0, "color": D.ROSE.lightened(0.18),
						"slow": 0.28, "dmg": 5.0 + 1.2 * float(floor_i), "hostile": true, "clear_cap": 0,
					})
					_burst(land_at, D.ROSE.lightened(0.2), 20, 300.0, 0.42, 2.8)
					_add_ring(land_at, 12.0, 108.0, D.ROSE.lightened(0.18), 0.32, 3.4)
					_play_sfx("swing", 0.78, -8.0)
					e.ai = "recover"
					e.ai_t = 0.55
			elif e.ai == "recover":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "chase"
					e.attack_t = 2.35
			else:
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				e.dir = dir
				if d > 64.0:
					e.pos += dir * sp * dt
				if e.attack_t <= 0.0 and d < 375.0:
					e.ai = "spin"
					e.ai_t = 0.35
					e.dir = dir
					_flair("page", e.pos, dir.angle(), D.ROSE.lightened(0.18), 58.0, 0.35)


func _ai_feature_actor_legacy(e: Dictionary, dt: float, sp: float) -> void:
	# The six specialty enemies use readable, bounded state machines. Each
	# counter-play is explicit: leave the circle, guard-side, break the page
	# shield, dash through the thread, interrupt the fuse, or step behind.
	var to: Vector2 = player.pos - e.pos
	var d: float = maxf(to.length(), 0.001)
	var dir: Vector2 = to / d
	var kind: String = String(e.kind)
	if kind == "sandbag":
		match String(e.ai):
			"track":
				e.dir = dir
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 112.0:
					e.pos += dir * sp * dt
				if e.attack_t <= 0.0 and d < 345.0:
					e.ai = "mark"
					e.ai_t = 0.75
					e.mark_pos = e.pos
					e.slam_hit = false
					_add_ring(e.pos, 18.0, 128.0, D.ROSE.lightened(0.18), 0.75, 3.4)
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "落锤！", D.GOLD.lightened(0.12), 16, 0.66)
					_play_sfx("warn", 0.86, -11.0)
			"mark":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "slam"
					e.ai_t = 0.38
					e.slam_hit = false
					e.touch_cd = 0.0
					_add_ring(e.pos, 20.0, 132.0, D.GOLD.lightened(0.18), 0.26, 4.0)
					_play_sfx("swing", 0.72, -6.0)
			"slam":
				e.ai_t -= dt
				if not bool(e.get("slam_hit", false)):
					e.slam_hit = true
					if player.pos.distance_to(e.pos) <= 128.0:
						_damage_player(e.dash_dmg, e.pos)
					_burst(e.pos, D.GOLD, 18, 280.0, 0.38, 2.8)
					camera_shake = maxf(camera_shake, 0.035)
				if e.ai_t <= 0.0:
					e.ai = "lift"
					e.ai_t = 0.82
			"lift":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "track"
					e.attack_t = maxf(1.55, 2.35 - 0.12 * float(e.ai_tier))
			_:
				e.ai = "track"
	elif kind == "dancer":
		match String(e.ai):
			"glide":
				e.dir = dir
				e.dormant = false
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 126.0:
					e.pos += dir * sp * dt
				if e.attack_t <= 0.0:
					e.ai = "warning"
					e.ai_t = 0.68
					e.dir = dir
					_play_sfx("warn", 1.02, -11.0)
			"warning":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "whirl"
					e.ai_t = 0.48
					e.whirl_hit = false
					_add_ring(e.pos, 12.0, 104.0, D.ROSE.lightened(0.15), 0.42, 3.0)
					_play_sfx("swing", 0.96, -9.0)
			"whirl":
				e.ai_t -= dt
				if not bool(e.get("whirl_hit", false)) and player.pos.distance_to(e.pos) <= 96.0:
					if _damage_player(e.dash_dmg, e.pos):
						e.whirl_hit = true
						player.dancer_slow_t = maxf(float(player.get("dancer_slow_t", 0.0)), 0.80)
						_add_float(player.pos + Vector2(0.0, -34.0), "慢了半拍", D.ROSE.lightened(0.15), 16, 0.68, 30.0)
						_add_ring(player.pos, 18.0, 76.0, D.ROSE, 0.25, 2.4)
				if e.ai_t <= 0.0:
					e.ai = "recover"
					e.ai_t = 1.5
					e.dormant = true
			"recover":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "glide"
					e.dormant = false
					e.attack_t = maxf(1.9, 2.65 - 0.14 * float(e.ai_tier))
			_:
				e.ai = "glide"
	elif kind == "prompter":
		e.shield_cd = maxf(0.0, float(e.get("shield_cd", 0.0)) - dt)
		e.dir = dir
		var linked: Dictionary = {}
		var shield_owner: int = int(e.get("shield_uid", -1))
		if shield_owner >= 0:
			for o in enemies:
				if o.uid == shield_owner and not o.dead and o.hp > 0.0 and float(o.get("paper_shield", 0.0)) > 0.0:
					linked = o
					break
			if linked.is_empty():
				e.shield_uid = -1
		if String(e.ai) == "focus":
			e.ai_t -= dt
			if not linked.is_empty():
				e.dir = (linked.pos - e.pos).normalized()
			if e.ai_t <= 0.0:
				var target: Dictionary = {}
				for o in enemies:
					if o.uid == int(e.get("shield_target_uid", -1)) and not o.dead and o.hp > 0.0 and o.uid != e.uid:
						target = o
						break
				if not target.is_empty():
					var paper_amount: float = float(target.max_hp) * 0.25
					target.paper_shield = maxf(float(target.get("paper_shield", 0.0)), paper_amount)
					e.shield_uid = target.uid
					_add_ring(target.pos, 8.0, float(target.radius) + 44.0, D.CREAM, 0.32, 3.0)
					_burst(target.pos, D.CREAM, 12, 190.0, 0.4, 2.4)
					_add_float(target.pos + Vector2(0.0, -float(target.radius) - 34.0), "纸页护盾", D.CREAM, 16, 0.72, 28.0)
					_play_sfx("tick", 1.24, -12.0)
				e.ai = "chase"
				e.shield_cd = 2.4
			return
		if String(e.ai) == "paper":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				_enemy_bullet(e.pos + e.dir * (e.radius + 5.0), e.dir * 168.0, e.bullet_dmg * 0.9, 5.5, D.CREAM, false)
				_add_ring(e.pos, 5.0, 30.0, D.CREAM, 0.2, 2.0)
				_play_sfx("tick", 1.18, -13.0)
				e.ai = "chase"
				e.shield_cd = 2.1
			return
		if d < 230.0:
			e.pos -= dir * sp * dt
		elif d > 395.0:
			e.pos += dir * sp * dt
		else:
			var side: float = 1.0 if int(e.phase * 5.0) % 2 == 0 else -1.0
			e.pos += Vector2(-dir.y, dir.x) * side * sp * 0.54 * dt
		if e.shield_cd <= 0.0 and linked.is_empty():
			var best: Dictionary = {}
			for o in enemies:
				if o.dead or o.hp <= 0.0 or o.uid == e.uid or bool(o.get("dormant", false)):
					continue
				if best.is_empty() or float(o.max_hp) > float(best.max_hp):
					best = o
			if not best.is_empty():
				e.ai = "focus"
				e.ai_t = 0.42
				e.shield_target_uid = best.uid
				e.dir = (best.pos - e.pos).normalized()
				_add_ring(e.pos, 6.0, 32.0, D.CREAM, 0.3, 2.2)
				_play_sfx("tick", 0.9, -14.0)
			elif d < 610.0:
				e.ai = "paper"
				e.ai_t = 0.36
				e.dir = dir
				_add_ring(e.pos, 4.0, 28.0, D.CREAM, 0.28, 1.8)
	elif kind == "mirrorservant":
		e.guard_ping = maxf(0.0, float(e.get("guard_ping", 0.0)) - dt)
		match String(e.ai):
			"open":
				e.ai_t -= dt
				e.dir = dir
				if d > 148.0:
					e.pos += dir * sp * 0.6 * dt
				if e.ai_t <= 0.0:
					e.ai = "guard"
					e.ai_t = 3.0
					e.guard_dir = dir
					e.dir = dir
					e.guard_ping = 0.3
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "照见你了", D.GUILE_COLOR.lightened(0.22), 16, 0.65, 28.0)
					_play_sfx("tick", 0.94, -12.0)
			"guard":
				e.ai_t -= dt
				e.dir = e.guard_dir
				if e.ai_t <= 0.0:
					e.ai = "lowered"
					e.ai_t = 1.4
					_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "收盾 · 换气", D.CREAM, 16, 0.66, 26.0)
					_add_ring(e.pos, 12.0, 60.0, D.GUILE_COLOR.lightened(0.14), 0.26, 2.4)
			"lowered":
				e.ai_t -= dt
				e.dir = dir
				if d > 128.0:
					e.pos += dir * sp * dt
				if e.ai_t <= 0.0:
					e.ai = "guard"
					e.ai_t = 3.0
					e.guard_dir = dir
					e.dir = dir
					e.guard_ping = 0.3
					_play_sfx("tick", 0.98, -13.0)
			_:
				e.ai = "open"
				e.ai_t = 0.75
	elif kind == "silkpull":
		match String(e.ai):
			"seek":
				e.dir = dir
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 334.0:
					e.pos += dir * sp * 0.82 * dt
				elif d < 258.0:
					e.pos -= dir * sp * 0.72 * dt
				else:
					var drift: float = 1.0 if int(e.phase * 3.0) % 2 == 0 else -1.0
					e.pos += Vector2(-dir.y, dir.x) * drift * sp * 0.24 * dt
				if e.attack_t <= 0.0 and d >= 250.0 and d <= 380.0:
					e.ai = "aim"
					e.ai_t = 0.70
					e.hook_dir = dir
					e.hook_max = 410.0
					e.hook_len = 0.0
					e.dir = dir
					_play_sfx("thread", 1.18, -11.0)
			"aim":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "hook"
					e.hook_len = float(e.radius) + 4.0
					e.hook_hit = false
					_play_sfx("thread", 1.36, -9.0)
			"hook":
				var old_len: float = float(e.hook_len)
				var new_len: float = minf(old_len + 980.0 * dt, float(e.get("hook_max", 410.0)))
				var hdir: Vector2 = e.hook_dir
				var steps: int = maxi(1, int(ceil(maxf(new_len - old_len, 0.01) / 8.0)))
				var end_len: float = new_len
				var hit_player: bool = false
				var stopped: bool = false
				for k in range(1, steps + 1):
					var idx: float = float(k) / float(steps)
					var probe_len: float = lerpf(old_len, new_len, idx)
					var probe: Vector2 = e.pos + hdir * probe_len
					if not _room_rect(room_i).grow(-4.0).has_point(probe):
						end_len = probe_len
						stopped = true
						break
					for pillar in room_pillars.get(room_i, []):
						if probe.distance_to(pillar.pos) < float(pillar.radius) + 4.0:
							stopped = true
							break
					if stopped:
						end_len = probe_len
						break
					if not hit_player and probe.distance_to(player.pos) <= float(player.radius) + 6.0:
						if _damage_player(e.bullet_dmg * 0.9, e.pos):
							hit_player = true
							end_len = probe_len
							break
				e.hook_len = end_len
				if hit_player:
					var pull: Vector2 = e.pos - player.pos
					if pull.length_squared() > 0.01:
						player.pos = _constrain_player(player.pos + pull.normalized() * 128.0)
					e.touch_cd = maxf(e.touch_cd, 0.45)
					e.hook_hit = true
					e.ai = "rest"
					e.ai_t = 1.5
					_add_ring(player.pos, 10.0, 58.0, D.GUILE_COLOR.lightened(0.18), 0.25, 2.4)
					_add_float(player.pos + Vector2(0.0, -34.0), "被牵了一步", D.GUILE_COLOR.lightened(0.15), 16, 0.7, 28.0)
					_play_sfx("thread", 0.74, -7.0)
				elif stopped or new_len >= float(e.get("hook_max", 410.0)) - 0.01:
					e.ai = "rest"
					e.ai_t = 1.5
					_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "空钩 · 垂下歇气", D.CREAM, 15, 0.72, 26.0)
					_burst(e.pos + hdir * end_len, D.GUILE_COLOR.lightened(0.2), 8, 130.0, 0.3, 2.2)
			"rest":
				e.ai_t -= dt
				e.dir = e.hook_dir if e.get("hook_dir", Vector2.ZERO).length_squared() > 0.01 else dir
				if e.ai_t <= 0.0:
					e.ai = "seek"
					e.attack_t = maxf(2.0, 2.55 - 0.12 * float(e.ai_tier))
			_:
				e.ai = "seek"
	elif kind == "alarm":
		match String(e.ai):
			"chase":
				e.dir = dir
				e.dormant = false
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d < 185.0:
					e.pos -= dir * sp * dt
				elif d > 290.0:
					e.pos += dir * sp * dt
				if e.attack_t <= 0.0 and d < 360.0:
					e.ai = "fuse"
					e.ai_t = 1.6
					e.dir = dir
					_add_ring(e.pos, 34.0, 112.0, D.GOLD.lightened(0.12), 0.44, 2.0)
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "响铃 · 快打断", D.GOLD.lightened(0.16), 16, 0.72, 28.0)
					_play_sfx("warn", 1.0, -10.0)
			"fuse":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					for k in range(3):
						_add_ring(e.pos, 20.0, 112.0 + float(k) * 10.0, D.GOLD.lightened(0.15), 0.32 + float(k) * 0.03, 3.4)
					_burst(e.pos, D.GOLD, 28, 360.0, 0.5, 3.2)
					screen_flash = maxf(screen_flash, 0.35)
					flash_color = D.GOLD
					camera_shake = maxf(camera_shake, 0.075)
					_play_sfx("bell", 0.66, 0.0)
					if player.pos.distance_to(e.pos) <= 112.0:
						_damage_player(e.bullet_dmg * 1.15, e.pos)
					for o in enemies.duplicate():
						if o.uid == e.uid or o.dead or o.hp <= 0.0:
							continue
						if o.pos.distance_to(e.pos) <= 112.0 + float(o.radius) * 0.4:
							_damage_enemy(o, e.bullet_dmg * 0.95, D.GOLD, false, false, e.pos)
							_knock(o, (o.pos - e.pos).normalized(), 170.0)
					e.ai = "broken"
					e.ai_t = 4.0
					e.dormant = true
					e.attack_t = 0.0
			"broken":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "chase"
					e.dormant = false
					e.attack_t = maxf(2.2, 2.95 - 0.14 * float(e.ai_tier))
					_add_ring(e.pos, 12.0, 74.0, D.GOLD.lightened(0.14), 0.28, 2.6)
					_burst(e.pos, D.GOLD, 10, 180.0, 0.36, 2.4)
					_play_sfx("tick", 1.3, -12.0)
			_:
				e.ai = "chase"
	else:
		e.ai = "chase"


func _ai_feature_actor(e: Dictionary, dt: float, sp: float) -> void:
	# Six specialty enemies, each with a visible answer:
	# leave the drop circle / break the paper shield / step behind the mirror /
	# step off the red thread / interrupt the fuse / punish the puppet's whiff.
	var to: Vector2 = player.pos - e.pos
	var d: float = maxf(to.length(), 0.001)
	var dir: Vector2 = to / d
	var kind: String = String(e.kind)
	if kind == "sandbag":
		match String(e.ai):
			"track":
				e.dir = dir
				e.air_h = 0.0
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 240.0:
					e.pos += dir * sp * 0.82 * dt
				if e.attack_t <= 0.0:
					e.ai = "mark"
					e.ai_t = 0.80
					e.mark_pos = _arena_clamp(player.pos, e.radius)
					e.slam_hit = false
					e.air_h = 0.0
					_add_ring(e.mark_pos, 14.0, 75.0, D.ROSE.lightened(0.18), 0.80, 3.4)
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "坠景 · 离开落点", D.GOLD.lightened(0.12), 16, 0.72)
					_play_sfx("warn", 0.86, -11.0)
			"mark":
				e.ai_t -= dt
				e.air_h = 0.0
				if e.ai_t <= 0.0:
					e.ai = "leap"
					e.ai_t = SANDBAG_LEAP_TIME
					e.slam_from = e.pos
					e.slam_hit = false
					_play_sfx("swing", 0.72, -6.0)
			"leap":
				# 抛出去的是沙袋本身：从起跳点沿抛物线砸到锁定落点。
				e.ai_t -= dt
				var flight: float = clampf(1.0 - e.ai_t / SANDBAG_LEAP_TIME, 0.0, 1.0)
				var start_pos: Vector2 = e.get("slam_from", e.pos)
				e.pos = start_pos.lerp(e.mark_pos, flight * flight * (3.0 - 2.0 * flight))
				e.air_h = sin(PI * flight) * 1.52
				if (e.mark_pos - start_pos).length_squared() > 1.0:
					e.dir = (e.mark_pos - start_pos).normalized()
				if e.ai_t <= 0.0:
					e.ai = "slam"
					e.ai_t = SANDBAG_IMPACT_TIME
					e.pos = e.mark_pos
					e.air_h = 0.0
					e.slam_hit = false
			"slam":
				e.ai_t -= dt
				e.air_h = 0.0
				if not bool(e.get("slam_hit", false)):
					e.slam_hit = true
					var mark: Vector2 = e.mark_pos
					_add_ring(mark, 22.0, 86.0, D.GOLD.lightened(0.18), 0.28, 4.0)
					_burst(mark, D.GOLD, 20, 290.0, 0.4, 2.8)
					camera_shake = maxf(camera_shake, 0.04)
					if player.pos.distance_to(mark) <= 75.0:
						_damage_player(e.dash_dmg, mark)
				if e.ai_t <= 0.0:
					e.ai = "recover"
					e.ai_t = SANDBAG_RECOVER_TIME
					e.dormant = true
					_add_float(e.pos + Vector2(0.0, -e.radius - 26.0), "落地 · 短暂僵直", D.GOLD, 15, 0.68, 26.0)
			"recover":
				e.ai_t -= dt
				e.air_h = 0.0
				if e.ai_t <= 0.0:
					e.ai = "track"
					e.dormant = false
					e.attack_t = maxf(1.55, 2.20 - 0.12 * float(e.ai_tier))
			_:
				e.ai = "track"
	elif kind == "dancer":
		match String(e.ai):
			"glide":
				e.dir = dir
				e.dormant = false
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 150.0:
					e.pos += dir * sp * dt
				if e.attack_t <= 0.0 and d <= 150.0:
					e.ai = "warning"
					e.ai_t = 0.80
					e.dir = dir
					_add_ring(e.pos, 16.0, 110.0, D.ROSE.lightened(0.15), 0.80, 3.2)
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "旋步将起", D.GOLD.lightened(0.12), 16, 0.72)
					_play_sfx("warn", 1.02, -11.0)
			"warning":
				e.ai_t -= dt
				e.dir = dir
				if e.ai_t <= 0.0:
					e.ai = "whirl"
					e.ai_t = 0.48
					e.whirl_hit = false
					_add_ring(e.pos, 18.0, 110.0, D.ROSE.lightened(0.15), 0.46, 3.6)
					_play_sfx("swing", 0.96, -9.0)
			"whirl":
				e.ai_t -= dt
				if not bool(e.get("whirl_hit", false)) and player.pos.distance_to(e.pos) <= 110.0:
					if _damage_player(e.dash_dmg, e.pos):
						e.whirl_hit = true
						player.dancer_slow_t = maxf(float(player.get("dancer_slow_t", 0.0)), 0.80)
						_add_float(player.pos + Vector2(0.0, -34.0), "慢了半拍", D.ROSE.lightened(0.15), 16, 0.68, 30.0)
						_add_ring(player.pos, 18.0, 76.0, D.ROSE, 0.25, 2.4)
				if e.ai_t <= 0.0:
					e.ai = "recover"
					e.ai_t = DANCER_RECOVER_TIME
					e.dormant = true
					_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "脱力 · 受伤加重", D.GOLD, 16, 0.74, 27.0)
					_add_ring(e.pos, 8.0, float(e.radius) + 40.0, D.GOLD, 0.3, 2.8)
			"recover":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "glide"
					e.dormant = false
					e.attack_t = 0.55
			_:
				e.ai = "glide"
	elif kind == "prompter":
		e.shield_cd = maxf(0.0, float(e.get("shield_cd", 0.0)) - dt)
		e.dir = dir
		var linked: Dictionary = {}
		var shield_owner: int = int(e.get("shield_uid", -1))
		if shield_owner >= 0:
			for o in enemies:
				if o.uid == shield_owner and not o.dead and o.hp > 0.0 and float(o.get("paper_shield", 0.0)) > 0.0:
					linked = o
					break
			if linked.is_empty():
				e.shield_uid = -1
		if String(e.ai) == "focus":
			e.ai_t -= dt
			if not linked.is_empty():
				e.dir = (linked.pos - e.pos).normalized()
			elif int(e.get("shield_target_uid", -1)) >= 0:
				for o in enemies:
					if o.uid == int(e.shield_target_uid) and not o.dead and o.hp > 0.0:
						e.dir = (o.pos - e.pos).normalized()
						break
			if e.ai_t <= 0.0:
				var target: Dictionary = {}
				var best_d: float = INF
				for o in enemies:
					if o.uid == e.uid or o.dead or o.hp <= 0.0 or bool(o.get("is_boss", false)):
						continue
					if float(o.get("paper_shield", 0.0)) > 0.0:
						continue
					var sd: float = o.pos.distance_squared_to(e.pos)
					if sd < best_d:
						best_d = sd
						target = o
				if not target.is_empty():
					var paper_amount: float = float(target.max_hp) * 0.25
					target.paper_shield = maxf(float(target.get("paper_shield", 0.0)), paper_amount)
					target.paper_shield_from = e.uid
					e.shield_uid = target.uid
					e.shield_cd = 4.5
					_add_ring(target.pos, 8.0, float(target.radius) + 44.0, D.CREAM, 0.32, 3.0)
					_burst(target.pos, D.CREAM, 12, 190.0, 0.4, 2.4)
					_add_float(target.pos + Vector2(0.0, -float(target.radius) - 34.0), "纸页护盾", D.CREAM, 16, 0.72, 28.0)
					_play_sfx("tick", 1.24, -12.0)
				else:
					e.shield_cd = 1.0
				e.ai = "chase"
			return
		if String(e.ai) == "paper":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				_enemy_bullet(e.pos + e.dir * (e.radius + 5.0), e.dir * 168.0, e.dash_dmg * 0.85, 5.0, D.CREAM, false)
				_add_ring(e.pos, 5.0, 30.0, D.CREAM, 0.2, 2.0)
				_play_sfx("tick", 1.18, -13.0)
				e.ai = "chase"
				e.shield_cd = 1.9
			return
		if d < 230.0:
			e.pos -= dir * sp * dt
		elif d > 395.0:
			e.pos += dir * sp * dt
		else:
			var side: float = 1.0 if int(e.phase * 5.0) % 2 == 0 else -1.0
			e.pos += Vector2(-dir.y, dir.x) * side * sp * 0.54 * dt
		if e.shield_cd <= 0.0 and linked.is_empty():
			var best: Dictionary = {}
			var best_d2: float = INF
			for o in enemies:
				if o.dead or o.hp <= 0.0 or o.uid == e.uid or bool(o.get("is_boss", false)):
					continue
				var sd2: float = o.pos.distance_squared_to(e.pos)
				if sd2 < best_d2:
					best_d2 = sd2
					best = o
			if not best.is_empty():
				e.ai = "focus"
				e.ai_t = 0.42
				e.shield_target_uid = best.uid
				e.dir = (best.pos - e.pos).normalized()
				_add_ring(e.pos, 6.0, 32.0, D.CREAM, 0.3, 2.2)
				_play_sfx("tick", 0.9, -14.0)
			elif d < 610.0:
				e.ai = "paper"
				e.ai_t = 0.36
				e.dir = dir
				_add_ring(e.pos, 4.0, 28.0, D.CREAM, 0.28, 1.8)
	elif kind == "mirrorservant":
		e.guard_ping = maxf(0.0, float(e.get("guard_ping", 0.0)) - dt)
		match String(e.ai):
			"open":
				e.ai_t -= dt
				e.dir = dir
				if d > 148.0:
					e.pos += dir * sp * 0.55 * dt
				if e.ai_t <= 0.0:
					e.ai = "guard"
					e.ai_t = 3.15 - 0.12 * float(maxi(0, int(e.ai_tier) - 1))
					e.guard_dir = dir
					e.dir = dir
					e.guard_ping = 0.3
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "镜面举起来了", D.GUILE_COLOR.lightened(0.22), 16, 0.65, 28.0)
					_play_sfx("tick", 0.94, -12.0)
			"guard":
				e.ai_t -= dt
				# 举镜期间一直面向玩家；最后甩出的三枚镜片也跟着最后的朝向走。
				e.guard_dir = dir
				e.dir = dir
				if e.ai_t <= 0.0:
					var glass := Color("#b9ddff")
					for k in range(3):
						var a: float = e.guard_dir.angle() + (float(k) - 1.0) * 0.24
						var shot_dir: Vector2 = Vector2.from_angle(a)
						_enemy_bullet(e.pos + shot_dir * (e.radius + 10.0), shot_dir * (182.0 + 8.0 * float(e.ai_tier)), e.bullet_dmg, 6.5, glass, false, "shard")
					_add_ring(e.pos, 10.0, 52.0, glass, 0.28, 2.6)
					_play_sfx("thread", 1.12, -11.0)
					e.ai = "lowered"
					e.ai_t = MIRROR_RECOVER_TIME
					_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "收镜 · 短暂破绽", D.GOLD, 16, 0.7, 26.0)
			"lowered":
				e.ai_t -= dt
				# 收镜破绽很短，但足够正面一套反击；身体朝向随玩家重新找回目标。
				e.dir = dir
				if d > 148.0:
					e.pos += e.dir * sp * 0.38 * dt
				if e.ai_t <= 0.0:
					e.ai = "guard"
					e.ai_t = 3.15 - 0.12 * float(maxi(0, int(e.ai_tier) - 1))
					e.guard_dir = e.dir
					e.guard_ping = 0.3
					_play_sfx("tick", 0.98, -13.0)
			_:
				e.ai = "open"
				e.ai_t = 0.85
	elif kind == "silkpull":
		match String(e.ai):
			"seek":
				e.dir = dir
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 334.0:
					e.pos += dir * sp * 0.82 * dt
				elif d < 258.0:
					e.pos -= dir * sp * 0.72 * dt
				else:
					var drift: float = 1.0 if int(e.phase * 3.0) % 2 == 0 else -1.0
					e.pos += Vector2(-dir.y, dir.x) * drift * sp * 0.24 * dt
				if e.attack_t <= 0.0 and d >= 250.0 and d <= 380.0:
					e.ai = "aim"
					e.ai_t = 0.70
					e.hook_dir = dir
					e.hook_max = 410.0
					e.hook_len = 0.0
					e.dir = dir
					_play_sfx("thread", 1.18, -11.0)
			"aim":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					e.ai = "hook"
					e.hook_len = float(e.radius) + 4.0
					e.hook_hit = false
					_play_sfx("thread", 1.36, -9.0)
			"hook":
				var old_len: float = float(e.hook_len)
				var new_len: float = minf(old_len + 980.0 * dt, float(e.get("hook_max", 410.0)))
				var hdir: Vector2 = e.hook_dir
				var steps: int = maxi(1, int(ceil(maxf(new_len - old_len, 0.01) / 8.0)))
				var end_len: float = new_len
				var hit_player: bool = false
				var stopped: bool = false
				for k in range(1, steps + 1):
					var idx: float = float(k) / float(steps)
					var probe_len: float = lerpf(old_len, new_len, idx)
					var probe: Vector2 = e.pos + hdir * probe_len
					if not _room_rect(room_i).grow(-4.0).has_point(probe):
						end_len = probe_len
						stopped = true
						break
					for pillar in room_pillars.get(room_i, []):
						if probe.distance_to(pillar.pos) < float(pillar.radius) + 4.0:
							stopped = true
							break
					if stopped:
						end_len = probe_len
						break
					if not hit_player and probe.distance_to(player.pos) <= float(player.radius) + 6.0:
						if _damage_player(e.dash_dmg, e.pos):
							hit_player = true
							end_len = probe_len
							break
				e.hook_len = end_len
				if hit_player:
					var pull: Vector2 = e.pos - player.pos
					if pull.length_squared() > 0.01:
						player.pos = _constrain_player(player.pos + pull.normalized() * 128.0)
					e.touch_cd = maxf(e.touch_cd, 0.45)
					e.hook_hit = true
					e.ai = "rest"
					player.silk_slow_t = maxf(float(player.get("silk_slow_t", 0.0)), 0.72)
					e.ai_t = SILK_HOOK_REST_TIME
					_add_ring(player.pos, 10.0, 58.0, D.GUILE_COLOR.lightened(0.18), 0.25, 2.4)
					_add_float(player.pos + Vector2(0.0, -34.0), "被牵了一步", D.GUILE_COLOR.lightened(0.15), 16, 0.7, 28.0)
					_play_sfx("thread", 0.74, -7.0)
				elif stopped or new_len >= float(e.get("hook_max", 410.0)) - 0.01:
					e.ai = "rest"
					e.ai_t = SILK_MISS_REST_TIME
					_add_float(e.pos + Vector2(0.0, -e.radius - 28.0), "空钩 · 垂下歇气", D.CREAM, 15, 0.72, 26.0)
					_burst(e.pos + hdir * end_len, D.GUILE_COLOR.lightened(0.2), 8, 130.0, 0.3, 2.2)
			"rest":
				e.ai_t -= dt
				e.dir = e.hook_dir if e.get("hook_dir", Vector2.ZERO).length_squared() > 0.01 else dir
				if e.ai_t <= 0.0:
					e.ai = "seek"
					e.attack_t = maxf(2.0, 2.55 - 0.12 * float(e.ai_tier))
			_:
				e.ai = "seek"
	elif kind == "alarm":
		match String(e.ai):
			"chase":
				e.dir = dir
				e.dormant = false
				e.attack_t = maxf(0.0, float(e.attack_t) - dt)
				if d > 160.0:
					e.pos += dir * sp * dt
				if d <= 160.0 and e.attack_t <= 0.0:
					e.ai = "fuse"
					e.ai_t = 1.60
					e.dir = dir
					e.dormant = true
					_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "上发条 · 快打断", D.GOLD.lightened(0.16), 17, 0.8, 28.0)
					_play_sfx("warn", 1.0, -10.0)
			"fuse":
				e.ai_t -= dt
				if e.ai_t <= 0.0:
					var blast_pos: Vector2 = e.pos
					for k in range(3):
						_add_ring(blast_pos, 20.0, 98.0 + float(k) * 8.0, D.GOLD.lightened(0.15), 0.32 + float(k) * 0.03, 3.4)
					_burst(blast_pos, D.GOLD, 28, 360.0, 0.5, 3.2)
					screen_flash = maxf(screen_flash, 0.35)
					flash_color = D.GOLD
					camera_shake = maxf(camera_shake, 0.085)
					_play_sfx("bell", 0.66, 0.0)
					if player.pos.distance_to(blast_pos) <= 90.0:
						_damage_player(e.dash_dmg, blast_pos)
					for o in enemies.duplicate():
						if o.uid == e.uid or o.dead or o.hp <= 0.0:
							continue
						if o.pos.distance_to(blast_pos) <= 90.0 + float(o.radius) * 0.4:
							_damage_enemy(o, e.dash_dmg * 0.9, D.GOLD, false, false, blast_pos)
							_knock(o, (o.pos - blast_pos).normalized(), 170.0)
					_kill_enemy(e)
			_:
				e.ai = "chase"
	else:
		e.ai = "chase"


func _update_boss(e: Dictionary, dt: float, sp: float) -> void:
	var f = D.FLOORS[night_i]
	var to = player.pos - e.pos
	var dist = maxf(to.length(), 0.001)
	var ang = to.angle()
	var ratio = e.hp / e.max_hp
	var shape = true
	e.dir = to / dist
	match e.pattern:
		"bell":
			e.attack_t -= dt
			var orbit = e.phase + sim_time * 0.5
			var desired = player.pos + Vector2(cos(orbit), sin(orbit)) * 232.0
			e.pos = e.pos.move_toward(_arena_clamp(desired, e.radius + 18.0), sp * dt)
			if e.attack_t <= 0.0:
				e.pattern_i += 1
				if e.pattern_i % 3 == 0:
					_fire_fan(e.pos, ang, 4 if ratio > 0.5 else 5, 0.19, 190.0, e.bullet_dmg, f.accent2, 7.0)
				else:
					var n = 10 if ratio > 0.5 else 12
					_fire_ring(e.pos, n, e.pattern_i * 0.33 + sim_time * 0.06, 182.0, e.bullet_dmg, f.accent, 7.5, false)
				_flair("bell", e.pos, ang, f.accent2.lightened(0.12), 88.0, 0.46)
				e.attack_t = 1.62 if ratio > 0.5 else 1.28
		"curtain":
			e.attack_t -= dt
			if e.mode == 1:
				e.mode_t -= dt
				if e.mode_t <= 0.0:
					e.mode = 2
					e.mode_t = 0.34
					_play_sfx("boss", 0.8, -3.0)
			elif e.mode == 2:
				e.mode_t -= dt
				e.pos += e.dir * 585.0 * dt
				if e.touch_cd <= 0.0 and e.pos.distance_to(player.pos) <= e.radius + player.radius + 2.0:
					if _damage_player(e.dash_dmg, e.pos):
						e.touch_cd = 0.7
				if e.mode_t <= 0.0:
					e.mode = 0
					e.charge_cd = 3.7
					_fire_ring(e.pos, 12, sim_time * 0.4, 186.0, e.bullet_dmg, f.accent, 8.0, false)
					_add_ring(e.pos, 28.0, 160.0, f.accent, 0.35, 4.0)
					_flair("curtain", e.pos, e.dir.angle(), f.accent2.lightened(0.12), 150.0, 0.46)
			else:
				e.charge_cd -= dt
				if dist > 228.0:
					e.pos += e.dir * sp * dt
				elif dist < 155.0:
					e.pos -= e.dir * sp * 0.5 * dt
				if e.charge_cd <= 0.0 and dist < 560.0:
					e.mode = 1
					e.mode_t = 0.62
					_add_float(e.pos + Vector2(0.0, -e.radius - 23.0), "大幕来了！", f.accent2, 16, 0.85)
					_flair("curtain", e.pos, ang, f.accent2, 132.0, 0.6)
					_play_sfx("warn", 0.7, -3.0)
				elif e.attack_t <= 0.0:
					_fire_fan(e.pos, ang, 5, 0.16, 200.0, e.bullet_dmg, f.accent2, 7.5)
					_flair("curtain", e.pos, ang, f.accent2, 106.0, 0.42)
					e.attack_t = 1.8
		"lantern":
			var orbit2 = e.phase + sim_time * 0.48
			var desired2 = player.pos + Vector2(cos(orbit2), sin(orbit2)) * 248.0
			e.pos = e.pos.move_toward(_arena_clamp(desired2, e.radius + 18.0), sp * dt)
			if e.bursts_left > 0:
				e.burst_t -= dt
				if e.burst_t <= 0.0:
					_fire_fan(e.pos, ang, 3, 0.16, 238.0, e.bullet_dmg, f.accent2, 7.0)
					_flair("lantern", e.pos, ang, f.accent2.lightened(0.16), 80.0, 0.32)
					e.bursts_left -= 1
					e.burst_t = 0.2
			else:
				e.attack_t -= dt
				if e.attack_t <= 0.0:
					e.pattern_i += 1
					e.bursts_left = 2 if ratio > 0.5 else 3
					e.burst_t = 0.05
					e.attack_t = 2.15 if ratio > 0.5 else 1.85
					if e.pattern_i % 3 == 0:
						_fire_ring(e.pos, 8, e.phase + sim_time * 0.3, 178.0, e.bullet_dmg, f.accent, 7.0, true)
						_flair("lantern", e.pos, ang, f.accent.lightened(0.15), 122.0, 0.42)
		"choir":
			var home3: Vector2 = _room_center(room_i)
			var desired3 = Vector2(home3.x + sin(sim_time * 0.42 + e.phase) * 172.0, home3.y - 124.0 + sin(sim_time * 0.33 + e.phase) * 30.0)
			e.pos = e.pos.move_toward(desired3, sp * dt)
			if e.spiral_left > 0.0:
				e.spiral_left -= dt
				e.spiral_fire_t -= dt
				if e.spiral_fire_t <= 0.0:
					e.spiral_fire_t = 0.135
					var arms = 3 if ratio > 0.5 else 4
					e.spin += 0.27
					for k in range(arms):
						var a = e.spin + TAU * float(k) / float(arms)
						_enemy_bullet(e.pos + Vector2.from_angle(a) * 23.0, Vector2.from_angle(a) * 182.0, e.bullet_dmg, 7.5, f.accent2, true)
				if e.spiral_left <= 0.0:
					e.spiral_cd = 2.35
			else:
				e.spiral_cd -= dt
				e.attack_t -= dt
				if e.spiral_cd <= 0.0:
					e.spiral_left = 2.45
					e.spiral_fire_t = 0.03
					e.spin = sim_time
					e.attack_t = maxf(e.attack_t, 0.9)
					_add_float(e.pos + Vector2(0.0, -e.radius - 24.0), "和声！", f.accent2, 17, 0.95)
					_flair("choir", e.pos, ang, f.accent2, 128.0, 0.82)
					_play_sfx("boss", 1.1, -6.0)
				elif e.attack_t <= 0.0:
					_fire_fan(e.pos, ang, 7, 0.14, 218.0, e.bullet_dmg, f.accent, 7.5, false)
					_flair("choir", e.pos, ang, f.accent, 92.0, 0.44)
					e.attack_t = 1.88
		"referee":
			if e.mode == 1:
				e.mode_t -= dt
				if e.mode_t <= 0.0:
					e.mode = 2
					e.mode_t = 0.28
					_play_sfx("dash", 0.7, -5.0)
			elif e.mode == 2:
				e.mode_t -= dt
				e.pos += e.dir * 720.0 * dt
				if e.touch_cd <= 0.0 and e.pos.distance_to(player.pos) <= e.radius + player.radius + 2.0:
					if _damage_player(e.dash_dmg, e.pos):
						e.touch_cd = 0.55
				if e.mode_t <= 0.0:
					e.mode = 0
					e.charge_cd = 2.45
					_fire_ring(e.pos, 8, sim_time * 0.33, 195.0, e.bullet_dmg, f.accent2, 7.5, true)
			else:
				e.charge_cd -= dt
				e.attack_t -= dt
				if dist > 180.0:
					e.pos += e.dir * sp * dt
				elif dist < 100.0:
					e.pos -= e.dir * sp * 0.35 * dt
				else:
					e.pos += Vector2(-e.dir.y, e.dir.x) * sin(sim_time * 1.7 + e.phase) * sp * 0.6 * dt
				if e.charge_cd <= 0.0 and dist < 500.0:
					e.mode = 1
					e.mode_t = 0.43
					_add_ring(e.pos, e.radius + 10.0, e.radius + 58.0, f.accent2, 0.38, 3.0)
					_flair("clock", e.pos, ang, f.accent2.lightened(0.15), e.radius + 62.0, 0.43)
					_play_sfx("warn", 1.2, -6.0)
				elif e.attack_t <= 0.0:
					_fire_fan(e.pos, ang, 4, 0.17, 228.0, e.bullet_dmg, f.accent2, 7.0, true)
					_flair("clock", e.pos, ang, f.accent, 82.0, 0.32)
					e.attack_t = 1.4
		"finale":
			var want_phase = 3 if ratio <= 0.30 else (2 if ratio <= 0.62 else 1)
			if want_phase > e.phase_i:
				e.phase_i = want_phase
				_fire_ring(e.pos, 15 if want_phase == 2 else 21, sim_time * 0.4, 200.0, e.bullet_dmg, f.accent, 8.0, false)
				_add_ring(e.pos, 30.0, 240.0, f.accent2, 0.5, 5.0)
				_flair("finale", e.pos, ang, f.accent2, 230.0, 0.78)
				_add_float(e.pos + Vector2(0.0, -e.radius - 34.0), "“谢幕？”" if want_phase == 2 else "“最后一声。”", f.accent2, 21, 1.4)
				screen_flash = 0.9
				flash_color = f.accent2
				_play_sfx("boss", 0.76, -1.0)
				if want_phase == 2:
					for k in range(2):
						var p = _room_center(room_i) + Vector2(-310.0 if k == 0 else 310.0, -106.0)
						var add = _spawn_enemy(String(D.FLOOR_ENEMY_ROSTER[night_i][k % 2]), _arena_clamp(p, 30.0))
						add.spawn_t = 0.7
						add.pos = _arena_clamp(p, add.radius)
					_burst(e.pos, f.accent2, 24, 380.0, 0.7, 3.5)
			if dist > 258.0:
				e.pos += e.dir * sp * dt
			elif dist < 168.0:
				e.pos -= e.dir * sp * 0.7 * dt
			e.pos += Vector2(-e.dir.y, e.dir.x) * sin(sim_time * 0.75 + e.phase) * sp * 0.4 * dt
			if e.spiral_left > 0.0:
				e.spiral_left -= dt
				e.spiral_fire_t -= dt
				if e.spiral_fire_t <= 0.0:
					e.spiral_fire_t = 0.135 if want_phase > 1 else 0.16
					var arms2 = 2 + want_phase
					e.spin += 0.24 + 0.04 * want_phase
					for k in range(arms2):
						var a2 = e.spin + TAU * float(k) / float(arms2)
						_enemy_bullet(e.pos + Vector2.from_angle(a2) * 27.0, Vector2.from_angle(a2) * (184.0 + 9.0 * want_phase), e.bullet_dmg, 8.0, f.accent2, shape)
				if e.spiral_left <= 0.0:
					e.spiral_cd = 2.1 if want_phase > 1 else 2.8
			else:
				e.spiral_cd -= dt
				e.attack_t -= dt
				if e.spiral_cd <= 0.0:
					e.spiral_left = 2.8 if want_phase >= 3 else 2.4
					e.spiral_fire_t = 0.03
					e.spin = sim_time
					e.attack_t = maxf(e.attack_t, 1.0)
					_flair("finale", e.pos, ang, f.accent2.lightened(0.12), 156.0, 0.66)
					_play_sfx("boss", 1.0, -6.0)
				elif e.attack_t <= 0.0:
					_fire_fan(e.pos, ang, 4 + want_phase, 0.15, 228.0 + 8.0 * want_phase, e.bullet_dmg, f.accent, 8.0, false)
					_flair("finale", e.pos, ang, f.accent, 88.0, 0.4)
					e.attack_t = 1.6 - 0.12 * want_phase


# ---------- player: movement, attacks, skills ----------
func _arena_clamp(p: Vector2, r: float) -> Vector2:
	var rect: Rect2 = _room_rect(room_i)
	var bp := Vector2(
		clampf(p.x, rect.position.x + r, rect.end.x - r),
		clampf(p.y, rect.position.y + r, rect.end.y - r)
	)
	return _push_out_pillars(bp, r)


func _update_player(dt: float) -> void:
	player.flash = maxf(0.0, player.flash - dt)
	player.silk_slow_t = maxf(0.0, float(player.get("silk_slow_t", 0.0)) - dt)
	player.iframe = maxf(0.0, player.iframe - dt)
	player.attack_cd = maxf(0.0, player.attack_cd - dt)
	player.skill_cd = maxf(0.0, player.skill_cd - dt)
	player.dash_cd = maxf(0.0, player.dash_cd - dt)
	player.guard_cd = maxf(0.0, float(player.get("guard_cd", 0.0)) - dt)
	player.echo_t = maxf(0.0, float(player.get("echo_t", 0.0)) - dt)
	player.rhythm_t = maxf(0.0, float(player.get("rhythm_t", 0.0)) - dt)
	player.jz_cap_cd = maxf(0.0, float(player.get("jz_cap_cd", 0.0)) - dt)
	player.cloth_cd = maxf(0.0, float(player.get("cloth_cd", 0.0)) - dt)
	player.hk_combo_t = maxf(0.0, float(player.get("hk_combo_t", 0.0)) - dt)
	if player.hk_combo_t <= 0.0:
		player.hk_combo = 0
	player.hk_echo_t = maxf(0.0, float(player.get("hk_echo_t", 0.0)) - dt)
	player.hk_haste_t = maxf(0.0, float(player.get("hk_haste_t", 0.0)) - dt)
	player.spike_push_t = maxf(0.0, float(player.get("spike_push_t", 0.0)) - dt)
	player.hk_step_t = maxf(0.0, float(player.get("hk_step_t", 0.0)) - dt)
	player.hk_field_t = maxf(0.0, float(player.get("hk_field_t", 0.0)) - dt)
	player.hk_skill_haste_t = maxf(0.0, float(player.get("hk_skill_haste_t", 0.0)) - dt)
	player.hk_swing_t = maxf(0.0, float(player.get("hk_swing_t", 0.0)) - dt)
	if float(player.get("hk_shield_t", 0.0)) > 0.0:
		player.hk_shield_t = maxf(0.0, float(player.hk_shield_t) - dt)
		if player.hk_shield_t <= 0.0:
			player.hk_shield = 0.0
	if bool(player.get("hk_still_guard", false)):
		player.hk_still_t = maxf(0.0, float(player.get("hk_still_t", 0.0)) - dt)
		if float(player.hk_still_t) <= 0.0:
			player.hk_still_guard = false
			_add_ring(player.pos, 8.0, 46.0, D.GUILE_COLOR.lightened(0.12), 0.24, 2.2)
			_burst(player.pos, D.GUILE_COLOR.lightened(0.16), 5, 120.0, 0.26, 1.8)
	if player.char == 5 and _path_rank("hk_guard") >= 1 and float(player.get("hk_shield", 0.0)) <= 0.0 and float(player.get("hk_shield_t", 0.0)) <= 0.0 and float(player.get("hk_guard_cd", 0.0)) <= 0.0:
		player.hk_shield = 26.0
		player.hk_shield_t = 0.0
		_add_float(player.pos + Vector2(0.0, -46.0), "护拍蓄势", D.GUILE_COLOR.lightened(0.14), 14, 0.58)
	if player.char == 5 and float(player.get("hk_echo_t", 0.0)) > 0.0 and float(player.hk_echo_t) <= 0.1 and not bool(player.get("hk_echo_done", false)):
		player.hk_echo_done = true
		_huike_afterimage()
	player.hk_guard_cd = maxf(0.0, float(player.get("hk_guard_cd", 0.0)) - dt)
	if float(player.get("cloth_expire", 0.0)) > 0.0:
		player.cloth_expire = maxf(0.0, float(player.cloth_expire) - dt)
		if player.cloth_expire <= 0.0:
			player.cloth_layers = 0
	if player.rhythm_t <= 0.0:
		player.rhythm_stack = 0
	if player.char == 2 and _path_rank("xiang_guard") >= 1 and player.guard_cd <= 0.0 and not bool(player.get("guard_ready", false)):
		player.guard_ready = true
		player.guard_cd = 12.0
		_add_ring(player.pos, 6.0, 48.0, D.POISE_COLOR, 0.22, 2.6)
		_add_float(player.pos + Vector2(0.0, -44.0), "护台就绪", D.POISE_COLOR.lightened(0.15), 15, 0.55)
	input_grace = maxf(0.0, input_grace - dt)
	var sparking: bool = player.spark_t > 0.0
	var aim_vec = _aim_world() - player.pos
	if aim_vec.length_squared() > 9.0 and player.charge_t <= 0.0 and not sparking:
		player.facing = aim_vec.normalized()
	player.encore_t = maxf(0.0, player.encore_t - dt)
	if player.encore_t > 0.0:
		player.encore_tick -= dt
		# Absorb floating point dust so frame slices never skip the fourth beat.
		while player.encore_tick <= 0.0001 and player.encore_cycle < 4:
			player.encore_tick += 1.0
			_encore_pulse()
	if player.tempest_t > 0.0:
		var tempest_was_active: bool = true
		player.tempest_t = maxf(0.0, player.tempest_t - dt)
		player.tempest_tick -= dt
		while player.tempest_tick <= 0.0001 and player.tempest_t > 0.0:
			player.tempest_tick += float(player.tempest_rate)
			_tempest_strike()
	if player.fusillade_t > 0.0:
		# 谢幕连珠: a held trigger. The gaps shorten and the fan opens as the
		# final curtain falls; the last half second adds a golden closing shot.
		player.fusillade_aim = player.facing.normalized()
		player.fusillade_t = maxf(0.0, player.fusillade_t - dt)
		player.fusillade_tick -= dt
		while player.fusillade_tick <= 0.0001 and player.fusillade_t > 0.0:
			var fire_progress: float = clampf(1.0 - player.fusillade_t / maxf(0.1, float(player.get("fusillade_duration", 2.0))), 0.0, 1.0)
			player.fusillade_tick += lerpf(0.185, 0.092, fire_progress)
			_fire_fusillade()
	var mv = _move_input()
	if player.charge_t > 0.0:
		# 扛台冲撞: a short, steering-locked run that shrugs off damage and shots.
		player.charge_t = maxf(0.0, player.charge_t - dt)
		player.iframe = maxf(player.iframe, 0.1)
		player.pos += player.charge_dir * 840.0 * dt
		player.walk_t += dt * 18.0
		player.moving = true
		var c2: Color = D.CHARS[2].accent
		var ram_dmg: float = (22.0 + _weapon_damage(_weapon()) * 0.55) * _skill_power()
		for e in enemies:
			if e.dead or e.hp <= 0.0 or player.charge_hit.has(e.uid):
				continue
			if e.pos.distance_to(player.pos) <= player.radius + e.radius + 18.0:
				player.charge_hit[e.uid] = true
				if _damage_enemy(e, ram_dmg, c2, false, false) > 0.0:
					_knock(e, player.charge_dir, 520.0)
					_apply_stun(e, 0.25)
					_burst(e.pos, c2, 12, 280.0, 0.36, 2.8)
					_add_ring(e.pos, 12.0, 72.0, D.GOLD, 0.24, 3.0)
					_play_sfx("hit", 0.8, -5.0)
		for bi in range(e_bullets.size() - 1, -1, -1):
			if e_bullets[bi].pos.distance_to(player.pos) <= player.radius + float(e_bullets[bi].radius) + 22.0:
				_burst(e_bullets[bi].pos, c2, 4, 160.0, 0.25, 2.2)
				e_bullets.remove_at(bi)
		_add_ring(player.pos, 13.0, 42.0, c2, 0.2, 3.0)
	elif sparking:
		# 雷光换场: hold the chosen direction and cut straight through anything on the line.
		var old_pos: Vector2 = player.pos
		var cyan: Color = D.CHARS[3].accent
		player.spark_t = maxf(0.0, player.spark_t - dt)
		player.iframe = maxf(player.iframe, 0.08)
		player.pos += player.spark_dir * 1040.0 * dt
		player.walk_t += dt * 20.0
		player.moving = true
		for e in enemies:
			if e.dead or e.hp <= 0.0 or player.spark_hit.has(e.uid):
				continue
			if e.pos.distance_to(player.pos) <= player.radius + e.radius + 34.0:
				player.spark_hit[e.uid] = true
				var spark_bonus: float = 1.25 if int(e.get("storm_marks", 0)) > 0 else 1.0
				if _damage_enemy(e, float(player.spark_dmg) * spark_bonus, cyan, false, false) > 0.0:
					_knock(e, player.spark_dir, 180.0)
					_burst(e.pos, cyan, 10, 250.0, 0.32, 2.7)
					_add_ring(e.pos, 8.0, 56.0, D.GUILE_COLOR, 0.2, 2.6)
					screen_flash = maxf(screen_flash, 0.28)
					flash_color = cyan
					_play_sfx("tick", 1.1, -8.0)
		for bi in range(e_bullets.size() - 1, -1, -1):
			if e_bullets[bi].pos.distance_to(player.pos) <= player.radius + float(e_bullets[bi].radius) + 30.0:
				_burst(e_bullets[bi].pos, cyan, 4, 160.0, 0.24, 2.2)
				e_bullets.remove_at(bi)
		player.spark_fx_t -= dt
		if player.spark_fx_t <= 0.0:
			player.spark_fx_t = 0.045
			_burst(player.pos, D.GUILE_COLOR.lightened(0.2), 5, 190.0, 0.28, 2.4)
		if old_pos.distance_to(player.pos) > 1.0:
			_flair("storm_trail", old_pos, player.spark_dir.angle(), cyan, old_pos.distance_to(player.pos) + 18.0, 0.18)
	elif player.dash_t > 0.0:
		player.dash_t -= dt
		player.pos += player.dash_dir * 1120.0 * dt
		player.walk_t += dt * 18.0
		player.moving = true
		if player.char == 3 and _path_rank("jz_step") >= 2:
			for e in enemies:
				if e.dead or e.hp <= 0.0 or player.dash_mark_hit.has(e.uid):
					continue
				if e.pos.distance_to(player.pos) <= player.radius + e.radius + 28.0:
					player.dash_mark_hit[e.uid] = true
					_apply_storm_mark(e)
					if _path_rank("jz_step") >= 3:
						player.skill_cd = maxf(0.0, player.skill_cd - 0.25)
		# 疾电换场: every dash, not only the lightning skill, closes with a ring.
		if player.char == 3 and _path_rank("jz_step") >= 1 and player.dash_t <= 0.0 and not bool(player.get("dash_ring_done", false)):
			player.dash_ring_done = true
			_spark_end_ring()
	elif mv.length_squared() > 0.0:
		var walk_speed := float(D.CHARS[player.char].speed) * (1.0 + 0.03 * float(_char_level(player.char) - 1))
		if player.char == 5:
			if float(player.get("hk_skill_haste_t", 0.0)) > 0.0:
				walk_speed *= 1.35
			elif float(player.get("hk_haste_t", 0.0)) > 0.0 or (_path_rank("hk_flow") >= 2 and float(player.get("hk_step_t", 0.0)) > 0.0):
				walk_speed *= 1.2
		if float(player.get("silk_slow_t", 0.0)) > 0.0:
			walk_speed *= 0.58
		if player.fusillade_t > 0.0:
			walk_speed *= 0.74
		player.pos += mv * walk_speed * dt
		player.walk_t += dt * 11.0
		player.moving = true
	else:
		# No idle rocking. The walk cycle only advances on real movement.
		player.moving = false
		player.walk_t = 0.0
	if float(player.get("spike_push_t", 0.0)) > 0.0 and player.get("spike_push", Vector2.ZERO) != Vector2.ZERO:
		player.pos += (player.spike_push as Vector2) * SPIKE_PUSH_SPEED * dt
		player.moving = true
		player.walk_t += dt * 8.0
	player.pos = _constrain_player(player.pos)
	if input_grace <= 0.0 and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and player.attack_cd <= 0.0 and player.fusillade_t <= 0.0:
		_do_attack()


func _in_cone(point: Vector2, point_radius: float, origin: Vector2, dir: Vector2, reach: float, arc: float) -> bool:
	var delta = point - origin
	var dist = delta.length()
	if dist - point_radius > reach:
		return false
	if dist <= point_radius:
		return true
	var angular = absf(dir.angle_to(delta / dist))
	var allowance = arc * 0.5 + asin(clampf(point_radius / dist, 0.0, 1.0))
	return angular <= allowance


func _do_attack() -> void:
	if player.attack_cd > 0.0:
		return
	var w = _weapon()
	var wd = _weapon_damage(w)
	var aim = player.facing.normalized()
	if aim.length_squared() < 0.01:
		aim = Vector2.UP
	player.attack_cd = _weapon_cd(w)
	player.attack_seq += 1
	run_stats.attacks += 1
	if w.kind == "arc" or w.kind == "staff":
		var hk_staff: bool = w.kind == "staff"
		var hk_swing_reach: float = w.range
		var hk_swing_arc: float = w.arc
		var hk_dmg: float = wd
		var hk_boosted: bool = hk_staff and bool(player.get("hk_boost", false))
		var hk_borrowed: bool = hk_staff and bool(player.get("hk_borrow", false))
		var hk_turning: bool = hk_staff and _path_rank("hk_flow") >= 2 and float(player.get("hk_step_t", 0.0)) > 0.0
		if hk_boosted:
			hk_dmg *= 1.5
			player.hk_boost = false
		if hk_borrowed:
			hk_dmg *= 1.5
			hk_swing_reach *= 1.18
			player.hk_borrow = false
		if hk_turning:
			hk_swing_arc = TAU
			hk_swing_reach *= 1.2
			player.hk_step_t = 0.0
		if hk_staff:
			player.hk_swing_t = 0.24
			player.hk_swing_arc = hk_swing_arc
			player.hk_swing_reach = hk_swing_reach
			player.hk_swing_full = hk_turning
			player.hk_swing_dir = aim
		_add_slash(player.pos, aim.angle(), hk_swing_reach, hk_swing_arc, w.color.lightened(0.08) if hk_staff else w.color, 0.20 if hk_staff else 0.16)
		if hk_staff:
			_add_slash(player.pos, aim.angle() - 0.14, hk_swing_reach * 0.97, hk_swing_arc * 0.86, D.GOLD.lightened(0.12), 0.16)
			_add_ring(player.pos + aim * 30.0, 16.0, hk_swing_reach * 0.62, D.GUILE_COLOR.lightened(0.18), 0.17, 2.2)
		var hk_sweep_hits := 0
		var hk_sweep_hit_any := false
		for e in enemies:
			if e.dead or e.hp <= 0.0:
				continue
			if _in_cone(e.pos, e.radius, player.pos, aim, hk_swing_reach, hk_swing_arc):
				var dir = (e.pos - player.pos).normalized()
				if dir.length_squared() < 0.01:
					dir = aim
				var dealt = _damage_enemy(e, hk_dmg, w.color if not hk_staff else D.GUILE_COLOR.lightened(0.15), true, true)
				if dealt > 0.0:
					hk_sweep_hit_any = true
					hk_sweep_hits += 1
					if player.char == 4:
						_curtain_bonus(e, wd, w.color)
					if player.char == 3:
						_apply_storm_mark(e)
					_knock(e, dir, _weapon_knock(w))
					_burst(e.pos, w.color, 3, 110.0, 0.22, 2.0)
					_play_sfx("hit", 0.97 + fx_rng.randf_range(-0.08, 0.08), -7.0)
					if hk_staff and not e.dead and e.hp > 0.0:
						_huike_mark(e)
						if hk_borrowed and not e.dead and e.hp > 0.0:
							_huike_mark(e)
						if float(player.get("hk_field_t", 0.0)) > 0.0:
							var extra: float = wd * 0.32
							_damage_enemy(e, extra, D.GOLD.lightened(0.16), false, false)
							_add_ring(e.pos, 6.0, 42.0, D.GOLD.lightened(0.14), 0.16, 2.0)
				elif hk_staff:
					# A fully absorbed hit can still count as touching the beat.
					hk_sweep_hit_any = true
					hk_sweep_hits += 1
		# Every red/green melee swing can parry incoming shots with its actual arc.
		var cut := 0
		for bi in range(e_bullets.size() - 1, -1, -1):
			var shot = e_bullets[bi]
			if _in_cone(shot.pos, float(shot.radius) + 4.0, player.pos, aim, w.range + 18.0, w.arc + 0.22):
				_burst(shot.pos, w.color.lightened(0.15), 5, 150.0, 0.28, 2.2)
				e_bullets.remove_at(bi)
				cut += 1
		if cut > 0:
			_add_ring(player.pos, w.range * 0.35, w.range + 12.0, D.CREAM, 0.16, 2.2)
			_play_sfx("tick", 1.25, -9.0)
		_play_sfx("swing", 0.95 + fx_rng.randf_range(-0.08, 0.08), -11.0)
		if hk_staff and hk_sweep_hit_any:
			if _path_rank("hk_tempo") >= 1:
				player.hk_combo = mini(3, int(player.get("hk_combo", 0)) + 1)
				player.hk_combo_t = 2.4
			if _path_rank("hk_tempo") >= 2 and int(player.get("hk_combo", 0)) >= 3:
				player.hk_echo_t = 0.14
				player.hk_echo_done = false
				player.hk_echo_dir = aim
				player.hk_echo_pos = player.pos
				player.hk_echo_power = wd * 0.55
			if _path_rank("hk_flow") >= 1:
				player.dash_cd = maxf(0.0, float(player.dash_cd) - 0.28)
			if hk_turning and _path_rank("hk_flow") >= 2:
				player.hk_haste_t = maxf(float(player.get("hk_haste_t", 0.0)), 1.5)
				if _path_rank("hk_flow") >= 3:
					player.dash_cd = maxf(0.0, float(player.dash_cd) - 0.25 * float(hk_sweep_hits))
					if hk_sweep_hits >= 2:
						player.hp = minf(float(player.max_hp), float(player.hp) + float(player.max_hp) * 0.03)
						_add_float(player.pos + Vector2(0.0, -48.0), "回身续拍 +%d" % int(round(float(player.max_hp) * 0.03)), D.POISE_COLOR, 14, 0.55)
	elif w.kind == "bullet" or w.kind == "drumwave" or w.kind == "silkline" or w.kind == "cubebolt":
		_spawn_player_bullet(w, aim.angle(), wd)
		if w.kind == "drumwave":
			_add_ring(player.pos + aim * 30.0, 12.0, 58.0, w.color, 0.2, 3.6)
			_burst(player.pos + aim * 32.0, w.color, 6, 150.0, 0.22, 2.2)
			_play_sfx("beat", 1.5, -17.0)
		elif w.kind == "silkline":
			_burst(player.pos + aim * 28.0, w.color, 4, 170.0, 0.16, 1.8)
			_play_sfx("thread", 1.65, -19.0)
		elif w.kind == "cubebolt":
			_add_ring(player.pos + aim * 3.0, 4.0, 36.0, w.color, 0.18, 2.8)
			_burst(player.pos + aim * 30.0, w.color, 7, 160.0, 0.24, 2.4)
			_play_sfx("swing", 0.7, -13.0)
		else:
			_add_ring(player.pos + aim * 24.0, 5.0, 26.0, w.color, 0.16, 2.0)
			_play_sfx("swing", 0.8, -9.0)
	elif w.kind == "twin":
		# 双响礼花枪: two narrow shots, one from each hand. The small angle
		# between them rewards standing at a sensible range.
		var prev_seq: int = int(player.get("twin_volley_seq", -1))
		var prev_expected: int = int(player.get("twin_expected_main", 0))
		if prev_seq == int(player.attack_seq) - 1 and prev_expected > 0 and int(player.get("twin_main_hits", 0)) < prev_expected:
			player.streak = 0
		var streak_now: int = int(player.get("streak", 0))
		var boosted: bool = _path_rank("fl_finale") >= 2 and streak_now >= 2
		var spare_pearl: bool = _path_rank("fl_finale") >= 1 and streak_now >= 1 and not boosted
		player.twin_volley_seq = int(player.attack_seq)
		player.twin_hit_uids = {}
		player.twin_b0 = -1
		player.twin_b1 = -1
		player.twin_bloom_done = false
		player.twin_link_left = (2 if _path_rank("fl_luck") >= 2 else 0)
		player.twin_reserved = {}
		player.twin_chain_len = 0
		player.twin_main_hits = 0
		player.twin_boost_volley = boosted
		player.twin_bloom_enabled = _path_rank("fl_luck") >= 1
		if boosted:
			player.streak = 0
		var main_count: int = 4 if boosted else (3 if spare_pearl else 2)
		player.twin_expected_main = main_count
		for k in range(main_count):
			var off: float = (float(k) - float(main_count - 1) * 0.5) * float(w.spread)
			if boosted:
				off = (float(k) - 1.5) * float(w.spread) * 1.85
			elif spare_pearl:
				off = (float(k) - 1.0) * float(w.spread) * 1.15
			_spawn_player_bullet(w, aim.angle() + off, wd if k < 2 else wd * (0.55 if spare_pearl and not boosted else 0.72))
			var shot = p_bullets[p_bullets.size() - 1]
			shot["barrel"] = k
			shot["streak_required"] = true
			shot["volley_seq"] = int(player.attack_seq)
			shot["pearl_shot"] = spare_pearl and not boosted and k == 2
			if shot.pearl_shot:
				shot.color = D.CREAM
				shot.spin = 3.0
		if boosted and _path_rank("fl_finale") >= 3:
			_fire_curtain_finale(w, aim.angle(), wd)
		_add_ring(player.pos + aim * 24.0, 5.0, 27.0, w.color, 0.16, 2.0)
		_burst(player.pos + aim * 28.0, w.color.lightened(0.12), 4, 120.0, 0.2, 2.0)
		_play_sfx("swing", 1.24, -10.0)
	elif w.kind == "fan":
		for k in range(w.count):
			var a = aim.angle() + (float(k) - float(w.count - 1) * 0.5) * w.spread
			_spawn_player_bullet(w, a, wd)
		_add_ring(player.pos + aim * 24.0, 5.0, 30.0, w.color, 0.16, 2.0)
		_play_sfx("swing", 1.1, -10.0)
	elif w.kind == "wand":
		_fire_jz_wand(aim, wd)
	if w.kind == "drumwave" and player.char == 0:
		if _path_rank("ati_accent") >= 1 and player.attack_seq % 4 == 0 and not p_bullets.is_empty():
			p_bullets[p_bullets.size() - 1]["heavy"] = true
		if _path_rank("ati_tempo") >= 3 and int(player.rhythm_stack) >= 6:
			for side in [-1.0, 1.0]:
				_spawn_player_bullet(w, aim.angle() + side * 0.28, wd * 0.65)
				p_bullets[p_bullets.size() - 1]["chord"] = true
			player.rhythm_stack = 0
			_add_float(player.pos + Vector2(0.0, -46.0), "满堂响！", D.GOLD, 19, 0.65)
			_play_sfx("tick", 1.35, -7.0)
	if w.kind == "cubebolt" and player.char == 2 and _path_rank("xiang_fan") >= 1:
		if player.attack_seq % (2 if _path_rank("xiang_fan") >= 3 else 3) == 0:
			for side in [-1.0, 1.0]:
				_spawn_player_bullet(w, aim.angle() + side * 0.24, wd * 0.6)
				var extra = p_bullets[p_bullets.size() - 1]
				extra["small_cube"] = true
				extra.radius = maxf(8.0, float(extra.radius) * 0.74)
				extra.life *= 0.7
				extra.hits_left = 0
			_add_float(player.pos + Vector2(0.0, -46.0), "机关连响", D.GOLD, 17, 0.55)
	if player.char == 0 and player.attack_seq % (2 if _path_rank("ati_tempo") >= 2 else 3) == 0:
		_do_afterbeat()


func _spawn_player_bullet(w: Dictionary, ang: float, wd: float) -> void:
	var dir = Vector2.from_angle(ang)
	var vis = "note"
	if w.kind == "fan":
		vis = "paper"
	elif w.kind == "twin":
		vis = "salute"
	elif w.kind == "drumwave":
		vis = "wave"
	elif w.kind == "silkline":
		vis = "silkline"
	elif w.kind == "cubebolt":
		vis = "cubebolt"
	var pierce_bonus: int = 1 if (w.kind == "silkline" and player.char == 1 and _path_rank("white_needle") >= 1) else 0
	p_bullets.append({
		"kind": w.kind, "vis": vis, "pos": player.pos + dir * 24.0, "vel": dir * _weapon_speed(w),
		"damage": wd, "radius": w.radius, "knock": _weapon_knock(w), "color": w.color, "base_color": w.color,
		"hit_ids": {}, "hits_left": int(w.pierce) + pierce_bonus, "life": w.range / maxf(1.0, _weapon_speed(w)),
		"age": 0.0, "returning": false, "rot": ang, "spin": (5.0 if w.kind == "fan" else 0.0),
	})


# ---------- v1.5: 回风拖云 / 彩幕 / 头彩连门 / 压轴连珠 ----------
func _handle_twin_hit(e: Dictionary, b: Dictionary, hit_dmg: float) -> void:
	if player.char != 4:
		return
	_curtain_bonus(e, hit_dmg, b.color)
	if int(b.get("volley_seq", -1)) != int(player.get("twin_volley_seq", -2)):
		return
	var uid: int = int(e.uid)
	var is_new: bool = not player.twin_hit_uids.has(uid)
	if is_new:
		player.twin_hit_uids[uid] = true
		player.twin_chain_len = int(player.get("twin_chain_len", 0)) + 1
	var barrel: int = int(b.get("barrel", -1))
	var is_link: bool = bool(b.get("chain_shot", false))
	if not is_link and (barrel == 0 or barrel == 1):
		if barrel == 0:
			player.twin_b0 = uid
			player.twin_b0_pos = e.pos
		else:
			player.twin_b1 = uid
			player.twin_b1_pos = e.pos
		player.twin_pair_hits = int(player.get("twin_pair_hits", 0)) + 1
		if int(player.twin_pair_hits) >= 2 and not bool(player.get("twin_pair_done", false)):
			player.twin_pair_done = true
			_on_twin_pair_complete()
	if bool(b.get("streak_required", false)):
		player.twin_main_hits = int(player.get("twin_main_hits", 0)) + 1
		if int(player.get("twin_expected_main", 0)) > 0 and int(player.twin_main_hits) >= int(player.twin_expected_main):
			if not bool(player.get("twin_boost_volley", false)):
				player.streak = int(player.get("streak", 0)) + 1
				var s: int = int(player.streak)
				if s > 0:
					_add_float(player.pos + Vector2(0.0, -54.0), "连拍 ×%d" % s, D.GOLD, 15, 0.52)
	if bool(player.get("twin_bloom_enabled", false)) and not bool(player.get("twin_bloom_done", false)) and not is_link:
		if int(player.get("twin_b0", -1)) >= 0 and int(player.get("twin_b1", -1)) >= 0 and int(player.twin_b0) != int(player.twin_b1):
			_twin_luck_bloom()
	if _path_rank("fl_luck") >= 3 and int(player.get("twin_chain_len", 0)) >= 3 and not bool(player.get("twin_bloom_done", false)):
		_twin_luck_payoff(e.pos)


func _on_twin_pair_complete() -> void:
	var cloth_rank: int = _path_rank("fl_rain")
	if cloth_rank < 1:
		return
	var c: Dictionary = D.CHARS[4]
	var before: int = int(player.get("cloth_layers", 0))
	var added: int = 0
	if before < 2:
		player.cloth_layers = before + 1
		added = 1
	player.cloth_expire = 5.0
	if added > 0:
		_add_float(player.pos + Vector2(0.0, -58.0), "彩幕 ×%d" % int(player.cloth_layers), D.CREAM, 15, 0.52)
		_add_ring(player.pos, 20.0, 66.0, c.accent, 0.24, 3.0)
		_burst(player.pos, c.accent, 9, 190.0, 0.3, 2.2)
	if cloth_rank >= 3 and float(player.get("cloth_cd", 0.0)) <= 0.0 and _inside_rain(player.pos):
		if int(player.cloth_layers) < 2:
			player.cloth_layers = int(player.cloth_layers) + 1
			_add_float(player.pos + Vector2(0.0, -74.0), "满幕再加一层", D.GUILE_COLOR.lightened(0.22), 15, 0.55)
			_add_ring(player.pos, 12.0, 86.0, D.GUILE_COLOR.lightened(0.2), 0.24, 3.0)
		player.cloth_cd = 1.0
		player.cloth_expire = 5.0


func _twin_luck_bloom() -> void:
	player.twin_bloom_done = true
	var c: Dictionary = D.CHARS[4]
	var wd: float = _weapon_damage(_weapon())
	var pos_list: Array[Vector2] = []
	for slot in [0, 1]:
		var uid: int = int(player.get("twin_b%d" % slot, -1))
		if uid < 0:
			continue
		var at: Vector2 = player.get("twin_b%d_pos" % slot, player.pos)
		pos_list.append(at)
		for e in enemies:
			if not e.dead and int(e.uid) == uid:
				at = e.pos
				pos_list[pos_list.size() - 1] = at
				_damage_enemy(e, wd * 0.50, D.GOLD, false, false)
				break
		_add_ring(at, 10.0, 76.0, D.GOLD.lightened(0.12), 0.3, 3.2)
		_burst(at, c.accent, 12, 250.0, 0.36, 2.6)
		_flair("twin_bloom", at, fx_rng.randf_range(0.0, TAU), D.CREAM, 72.0, 0.42)
	_add_float(player.pos + Vector2(0.0, -52.0), "开彩！", D.GOLD.lightened(0.12), 19, 0.62)
	_play_sfx("firework", 1.08, -7.0)
	if _path_rank("fl_luck") < 2 or int(player.get("twin_link_left", 0)) <= 0:
		return
	var reserved: Dictionary = player.get("twin_reserved", {})
	for j in range(pos_list.size()):
		if int(player.get("twin_link_left", 0)) <= 0:
			break
		var best: Dictionary = {}
		var best_d: float = 340.0
		for e in enemies:
			if e.dead or e.hp <= 0.0 or player.twin_hit_uids.has(e.uid) or reserved.has(e.uid):
				continue
			var d: float = pos_list[j].distance_to(e.pos)
			if d <= best_d:
				best_d = d
				best = e
		if best.is_empty():
			continue
		reserved[best.uid] = true
		player.twin_link_left = int(player.twin_link_left) - 1
		_spawn_luck_link(pos_list[j], best.pos, j)
	player.twin_reserved = reserved


func _spawn_luck_link(from_at: Vector2, target_at: Vector2, slot: int) -> void:
	var c: Dictionary = D.CHARS[4]
	var w = _weapon()
	var dir: Vector2 = target_at - from_at
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT
	dir = dir.normalized()
	var speed: float = _weapon_speed(w) * 1.06
	var dist: float = from_at.distance_to(target_at)
	p_bullets.append({
		"kind": "twin", "vis": "salute", "pos": from_at + dir * 26.0, "vel": dir * speed,
		"damage": _weapon_damage(w) * 0.55, "radius": 8.0, "knock": _weapon_knock(w) * 0.5,
		"color": D.CREAM, "base_color": c.accent, "hit_ids": {}, "hits_left": 0,
		"life": clampf(dist / speed + 0.12, 0.26, 0.9), "age": 0.0, "returning": false,
		"rot": dir.angle(), "spin": 2.2, "barrel": 4 + slot, "chain_shot": true,
		"volley_seq": int(player.attack_seq), "streak_required": false,
	})
	_add_ring(from_at, 8.0, 52.0, D.GOLD.lightened(0.15), 0.2, 2.4)
	_burst(from_at + dir * 20.0, D.GOLD.lightened(0.12), 8, 200.0, 0.28, 2.3)
	_flair("twin_link", from_at, dir.angle(), D.GOLD.lightened(0.15), 75.0, 0.28)


func _twin_luck_payoff(at: Vector2) -> void:
	var c: Dictionary = D.CHARS[4]
	zones.append({
		"kind": "luck_payoff", "pos": at, "radius": 88.0, "life": 0.52, "max_life": 0.52,
		"tick": 0.0, "tick_rate": 99.0, "spin": anim_time, "triggered": false, "color": D.GOLD,
	})
	_add_float(at + Vector2(0.0, -32.0), "头彩 · 满堂！", D.GOLD.lightened(0.16), 20, 0.72)
	_play_sfx("firework", 0.86, -5.0)


func _jz_wand_tip(aim: Vector2) -> Vector2:
	var f: Vector2 = aim.normalized()
	if f.length_squared() < 0.01:
		f = Vector2.UP
	# Matches diorama._populate_jingzhe(): the left-hand baton tip is at local
	# (-0.716, 1.057, 0.425), and player_view is scaled by 1.22. With the
	# player's yaw mapping, local x points along (f.y, -f.x) in the play plane.
	return player.pos + (Vector2(f.y, -f.x) * -0.716 + f * 0.425) * 1.22


func _fire_jz_wand(aim: Vector2, wd: float) -> void:
	# v1.14: 惊蛰's normal attack is a single, non-piercing lightning laser.
	# All damage/slow/mark resolution is instant; the p_bullet record below is
	# a short-lived render record only (never enters the generic collision loop).
	var w: Dictionary = _weapon()
	var dir: Vector2 = aim.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.UP
	var origin: Vector2 = _jz_wand_tip(dir)
	var width: float = maxf(4.0, float(w.radius))
	var reach: float = float(w.range)
	var bounds: Rect2 = _room_rect(room_i).grow(-2.0)
	var wall_t := 1000000.0
	if absf(dir.x) > 0.0001:
		wall_t = minf(wall_t, ((bounds.end.x if dir.x > 0.0 else bounds.position.x) - origin.x) / dir.x)
	if absf(dir.y) > 0.0001:
		wall_t = minf(wall_t, ((bounds.end.y if dir.y > 0.0 else bounds.position.y) - origin.y) / dir.y)
	if wall_t > 0.0 and wall_t < reach:
		reach = wall_t
	var post_hit: Dictionary = _pillar_segment_hit(origin, origin + dir * reach, width)
	if not post_hit.is_empty():
		reach = clampf(origin.distance_to(post_hit.pos), 4.0, reach)
	var best: Dictionary = {}
	var best_t := INF
	var best_along := 0.0
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		var rel: Vector2 = e.pos - origin
		var along: float = rel.dot(dir)
		var rr: float = float(e.radius) + width
		if along + rr < 0.0 or along - rr > reach:
			continue
		var across: float = absf(rel.x * dir.y - rel.y * dir.x)
		if across > rr:
			continue
		var t_hit: float = along - sqrt(maxf(0.0, rr * rr - across * across))
		if t_hit < best_t:
			best_t = t_hit
			best = e
			best_along = along
	var end_pos: Vector2 = origin + dir * reach
	var slowdown_radius: float = float(w.get("slow_radius", 64.0))
	if not best.is_empty():
		# Stop on the first enemy: the beam endpoint is its ray projection.
		end_pos = origin + dir * clampf(best_along, 0.0, reach)
		var hit_pos: Vector2 = best.pos
		var dealt: float = _damage_enemy(best, float(wd), w.color, true, true)
		if dealt > 0.0:
			for other in enemies.duplicate():
				if other.dead or other.hp <= 0.0:
					continue
				if other.pos.distance_to(hit_pos) <= slowdown_radius + float(other.radius):
					other.slow_t = maxf(other.slow_t, float(w.get("slow", 0.85)))
					if int(player.char) == 3:
						_apply_storm_mark(other)
			_burst(hit_pos, w.color, 8, 210.0, 0.26, 2.4)
			_add_ring(hit_pos, 6.0, slowdown_radius, D.GUILE_COLOR.lightened(0.2), 0.24, 2.4)
			_flair("thunder_spark", hit_pos, fx_rng.randf_range(0.0, TAU), w.color, float(best.radius) + 25.0, 0.22)
			_play_sfx("wand_zap", 1.0 + fx_rng.randf_range(-0.05, 0.05), -8.0)
			if _path_rank("jz_cloud") >= 2 and float(player.get("jz_cap_cd", 0.0)) <= 0.0:
				player.jz_cap_cd = 0.16
				_jz_wand_guard(hit_pos)
	if _path_rank("jz_cloud") >= 1:
		var beam_len: float = origin.distance_to(end_pos)
		if beam_len > 12.0:
			for frac in [0.35, 0.65, 0.95]:
				_spawn_jz_trail(origin + dir * beam_len * frac, false)
	p_bullets.append({
		"kind": "wand_laser", "vis": "wand_laser", "pos": origin, "origin": origin, "end": end_pos,
		"age": 0.0, "life": 0.20, "max_life": 0.20, "rot": dir.angle(), "spin": 0.0,
		"color": w.color, "base_color": w.color, "radius": width, "knock": 0.0, "damage": wd,
		"hit_ids": {}, "hits_left": 0, "seed": fx_rng.randi_range(0, 1073741823),
	})
	_play_sfx("wand_fire", 1.0 + fx_rng.randf_range(-0.04, 0.04), -7.0)


func _fire_curtain_finale(w: Dictionary, ang: float, wd: float) -> void:
	var c: Dictionary = D.CHARS[4]
	var dir: Vector2 = Vector2.from_angle(ang)
	p_bullets.append({
		"kind": "twin", "vis": "salute", "pos": player.pos + dir * 32.0, "vel": dir * (_weapon_speed(w) * 1.22),
		"damage": wd * 1.30, "radius": 15.0, "knock": _weapon_knock(w) * 1.4, "color": D.CREAM,
		"base_color": c.accent, "hit_ids": {}, "hits_left": 3, "life": 0.76, "age": 0.0,
		"returning": false, "rot": ang, "spin": 3.2, "barrel": 9, "volley_seq": int(player.attack_seq),
		"streak_required": false, "final_big": true,
	})
	_add_float(player.pos + Vector2(0.0, -66.0), "压轴！", D.GOLD.lightened(0.16), 22, 0.66)
	_add_ring(player.pos + dir * 26.0, 6.0, 62.0, D.CREAM, 0.24, 3.0)
	_burst(player.pos + dir * 32.0, D.CREAM, 14, 290.0, 0.34, 2.8)
	_play_sfx("firework", 0.78, -4.0)


func _find_enemy_by_uid(uid: int) -> Dictionary:
	for e in enemies:
		if int(e.uid) == uid:
			return e
	return {}


func _spawn_jz_trail(at: Vector2, returning: bool) -> void:
	zones.append({
		"kind": "jz_wake", "pos": at, "radius": 46.0, "life": 1.5, "max_life": 1.5,
		"tick": 0.14, "tick_rate": 0.5, "spin": fx_rng.randf_range(0.0, TAU),
		"color": D.GUILE_COLOR, "dmg": 3.2 + _weapon_damage(_weapon()) * 0.14,
		"marked": {}, "side": (1.0 if returning else -1.0), "age": 0.0,
	})


func _spawn_jz_cloud(at: Vector2) -> void:
	zones.append({
		"kind": "jz_cloud", "pos": at, "radius": 112.0, "life": 2.0, "max_life": 2.0,
		"tick": 0.22, "tick_rate": 0.5, "spin": fx_rng.randf_range(0.0, TAU),
		"color": D.GUILE_COLOR, "dmg": 4.4 + _weapon_damage(_weapon()) * 0.16,
	})
	_add_ring(at, 12.0, 120.0, D.GUILE_COLOR.lightened(0.18), 0.3, 3.0)
	_burst(at, D.GUILE_COLOR.lightened(0.2), 14, 210.0, 0.42, 2.4)
	_add_float(at + Vector2(0.0, -38.0), "雷云落下", D.GUILE_COLOR.lightened(0.2), 16, 0.58)
	_play_sfx("thunder", 1.12, -8.0)


func _jz_wand_guard(at: Vector2) -> void:
	var c: Dictionary = D.CHARS[3]
	var radius: float = 124.0
	var wd: float = _weapon_damage(_weapon())
	var hit_any: bool = false
	for e in enemies.duplicate():
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(at) <= radius + e.radius:
			_damage_enemy(e, 10.0 + wd * 0.24, D.GUILE_COLOR.lightened(0.22), false, false)
			if e.dead or e.hp <= 0.0:
				continue
			if int(player.char) == 3:
				_apply_storm_mark(e)
			hit_any = true
	var cleared: int = 0
	for bi in range(e_bullets.size() - 1, -1, -1):
		if e_bullets[bi].pos.distance_to(at) <= radius + float(e_bullets[bi].radius):
			_burst(e_bullets[bi].pos, D.CREAM, 4, 180.0, 0.24, 2.2)
			e_bullets.remove_at(bi)
			cleared += 1
	_add_ring(at, 24.0, radius + 10.0, D.GUILE_COLOR.lightened(0.25), 0.34, 4.4)
	_add_ring(at, 8.0, 66.0, D.CREAM, 0.22, 2.8)
	_burst(at, D.GUILE_COLOR.lightened(0.25), 22, 330.0, 0.36, 2.7)
	_flair("jz_catch", at, 0.0, D.GUILE_COLOR, radius, 0.38)
	screen_flash = maxf(screen_flash, 0.28)
	flash_color = c.accent
	if hit_any or cleared > 0:
		_add_float(at + Vector2(0.0, -54.0), "引雷护身", D.GUILE_COLOR.lightened(0.25), 17, 0.55)
	if cleared > 0:
		_play_sfx("deflect", 1.1, -7.0)
	_play_sfx("wand_zap", 1.05, -7.0)


func _break_curtain_cloth() -> void:
	var c: Dictionary = D.CHARS[4]
	player.cloth_layers = maxi(0, int(player.get("cloth_layers", 0)) - 1)
	player.iframe = maxf(player.iframe, 0.24)
	var at: Vector2 = player.pos
	_add_ring(at, 18.0, 96.0, c.accent, 0.32, 3.6)
	_burst(at, c.color, 18, 300.0, 0.4, 2.7)
	_flair("cloth_burst", at, anim_time, D.CREAM, 104.0, 0.38)
	_add_float(at + Vector2(0.0, -54.0), "彩幕碎了", D.CREAM, 18, 0.62)
	_play_sfx("cloth", 1.0, -6.0)
	if _path_rank("fl_rain") >= 2:
		zones.append({
			"kind": "petal_screen", "pos": at, "radius": 110.0, "life": 2.0, "max_life": 2.0,
			"tick": 0.1, "tick_rate": 0.4, "spin": anim_time, "triggered": false,
			"color": c.color, "slow": 0.9, "dmg": 4.0 + _weapon_damage(_weapon()) * 0.14,
		})


func _do_afterbeat(encore: bool = false) -> void:
	var reach = 108.0 * (1.35 if _path_rank("ati_refrain") >= 3 else 1.0)
	var wd = _weapon_damage(_weapon())
	var dmg = (wd * 0.55 + 4.0) * (1.15 if _path_rank("ati_refrain") >= 3 else 1.0)
	var hits: int = 0
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(player.pos) <= reach + e.radius:
			var dir = (e.pos - player.pos).normalized()
			if dir.length_squared() < 0.01:
				dir = player.facing
			if _damage_enemy(e, dmg, D.GOLD, false, false) > 0.0:
				_knock(e, dir, 190.0)
				hits += 1
	var glow: Color = D.GOLD.lightened(0.14) if encore else D.GOLD
	if hits > 0 and _path_rank("ati_tempo") >= 1:
		_add_rhythm(hits)
	if hits > 0 and _path_rank("ati_refrain") >= 1:
		player.skill_cd = maxf(0.0, player.skill_cd - minf(float(hits) * 0.3, 1.8))
	_add_ring(player.pos, 22.0, reach + 16.0, D.GOLD, 0.3, 4.0)
	_burst(player.pos, glow, 10 if not encore else 16, 190.0 if not encore else 270.0, 0.35, 2.4)
	_flair("drum", player.pos, player.facing.angle(), glow, reach * 0.8, 0.34)
	_play_sfx("beat", 0.95, -7.0)


func _curtain_bonus(e: Dictionary, base_dmg: float, col: Color) -> void:
	# 接彩: once per swing, hitting a different target from the previous swing
	# earns a small golden encore. It never triggers from skills or from the
	# same target twice in one attack.
	if player.char != 4 or e.dead or e.hp <= 0.0:
		return
	if int(player.curtain_seq) == int(player.attack_seq):
		return
	player.curtain_seq = int(player.attack_seq)
	if int(player.curtain_last_uid) == int(e.uid):
		return
	player.curtain_last_uid = int(e.uid)
	var bonus: float = base_dmg * 0.30
	if _damage_enemy(e, bonus, D.CREAM, false, false) <= 0.0:
		return
	var c = D.CHARS[4]
	_burst(e.pos, c.accent, 5, 170.0, 0.24, 2.2)
	_add_ring(e.pos, 5.0, float(e.radius) + 22.0, D.CREAM, 0.2, 2.2)
	_add_float(e.pos + Vector2(0.0, -e.radius - 26.0), "接彩", c.accent.lightened(0.16), 13, 0.52, 30.0)
	_flair("petal_spark", e.pos, anim_time * 1.8, c.accent, float(e.radius) + 20.0, 0.25)


func _fire_fusillade() -> void:
	if player.is_empty() or not player.alive or state != STATE_PLAY:
		return
	var c = D.CHARS[player.char]
	var wd: float = _weapon_damage(_weapon())
	var sp: float = _skill_power()
	var progress: float = clampf(1.0 - float(player.fusillade_t) / maxf(0.1, float(player.get("fusillade_duration", 2.0))), 0.0, 1.0)
	var aim: Vector2 = player.fusillade_aim.normalized()
	if aim.length_squared() < 0.01:
		aim = player.facing.normalized()
	var base_ang: float = aim.angle()
	var volley: int = 3 if progress < 0.52 else 4
	var spread: float = lerpf(0.175, 0.335, progress)
	var pellet: float = (4.0 + wd * 0.16) * sp
	var origin: Vector2 = player.pos + aim * 28.0
	for k in range(volley):
		var u: float = 0.0
		if volley > 1:
			u = float(k) / float(volley - 1) * 2.0 - 1.0
		var ang: float = base_ang + u * spread + fx_rng.randf_range(-0.012, 0.012)
		var dir: Vector2 = Vector2.from_angle(ang)
		var tone: Color = c.accent if (k + int(player.fusillade_no)) % 2 == 0 else c.color.lightened(0.16)
		p_bullets.append({
			"kind": "fusillade", "vis": "petal", "pos": origin + dir * (4.0 + float(k % 2) * 3.0),
			"vel": dir * 980.0, "damage": pellet, "radius": 5.5, "knock": 38.0, "color": tone,
			"hit_ids": {}, "hits_left": 0, "life": 0.61, "age": 0.0, "returning": false,
			"rot": ang, "spin": 0.0, "petal": k,
		})
	# A closing golden shot every beat in the last half second.
	if progress > 0.72:
		var final_count: int = 1
		for fk in range(final_count):
			var final_off: float = (float(fk) - float(final_count - 1) * 0.5) * 0.075
			var dir2: Vector2 = Vector2.from_angle(base_ang + final_off + fx_rng.randf_range(-0.013, 0.013))
			p_bullets.append({
				"kind": "fusillade", "vis": "salute_final", "pos": origin + aim * 8.0,
				"vel": dir2 * 1050.0, "damage": pellet * 2.6, "radius": 10.0, "knock": 100.0,
				"color": D.CREAM, "hit_ids": {}, "hits_left": 1, "life": 0.62, "age": 0.0,
				"returning": false, "rot": dir2.angle(), "spin": 0.0, "petal": fk,
			})
		_add_ring(origin, 8.0, 48.0, D.CREAM, 0.18, 2.4)
		_play_sfx("tick", 1.38, -9.0)
	player.fusillade_no = int(player.fusillade_no) + 1
	_burst(origin, c.accent if progress < 0.52 else D.CREAM, 3, 130.0, 0.17, 1.8)


func _duet_next_target(from_enemy: Dictionary, visited: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = 340.0
	for e in enemies:
		if e.dead or e.hp <= 0.0 or visited.has(e.uid):
			continue
		var d: float = from_enemy.pos.distance_to(e.pos)
		if d <= best_dist:
			best_dist = d
			best = e
	return best


func _try_dash() -> void:
	if state != STATE_PLAY or player.dash_cd > 0.0 or player.dash_t > 0.0 or player.spark_t > 0.0:
		return
	var mv = _move_input()
	var dir = mv if mv.length_squared() > 0.0 else player.facing.normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.UP
	var c = D.CHARS[player.char]
	player.dash_dir = dir
	player.dash_t = 0.16
	player.dash_mark_hit = {}
	player.dash_ring_done = false
	player.dash_cd = 1.1
	if player.char == 5 and _path_rank("hk_flow") >= 2:
		player.hk_step_t = 2.0
	player.iframe = maxf(player.iframe, 0.23)
	_add_ring(player.pos, 6.0, 44.0, c.accent, 0.22, 2.5)
	_burst(player.pos, c.color, 8, 190.0, 0.3, 2.2)
	_play_sfx("dash", 0.95, -8.0)


func _clamped_cursor(max_dist: float, margin: float) -> Vector2:
	var vec = _aim_world() - player.pos
	if vec.length_squared() < 36.0:
		vec = player.facing * minf(max_dist, 100.0)
	vec = vec.limit_length(max_dist)
	var target = player.pos + vec
	var rect: Rect2 = _room_rect(room_i)
	target.x = clampf(target.x, rect.position.x + margin, rect.end.x - margin)
	target.y = clampf(target.y, rect.position.y + margin + 30.0, rect.end.y - margin)
	return target


func _use_skill() -> bool:
	var used: bool = _use_skill_impl()
	if used and not player.is_empty() and state == STATE_PLAY:
		if player.char == 0:
			var refrain: int = _path_rank("ati_refrain")
			if refrain >= 2:
				player.echo_t = 4.0
				_add_rhythm(2)
				_add_float(player.pos + Vector2(0.0, -50.0), "连演拍", D.GUILE_COLOR.lightened(0.15), 17, 0.55)
			if refrain >= 3:
				_do_afterbeat(true)
	return used


func _use_skill_impl() -> bool:
	if state != STATE_PLAY or player.is_empty() or player.skill_cd > 0.0:
		return false
	var ci = player.char
	var c = D.CHARS[ci]
	var def: Dictionary = _equipped_skill(ci)
	var sid := String(def.id)
	player.skill_id = sid
	var cd = _skill_cd(c)
	player.skill_cd = cd
	player.skill_cd_max = cd
	player.spark_ended = false
	var sp = _skill_power()
	var wd = _weapon_damage(_weapon())
	var aim = player.facing.normalized()
	if sid == "forte":
		# 强拍: a directional opening beat that also clears shots in its fan.
		var cone_reach := 190.0
		var cone_arc := 1.72
		var hits := 0
		for e in enemies:
			if e.dead or e.hp <= 0.0:
				continue
			if _in_cone(e.pos, e.radius, player.pos, aim, cone_reach, cone_arc):
				var hit_dir = (e.pos - player.pos).normalized()
				if hit_dir.length_squared() < 0.01:
					hit_dir = aim
				if _damage_enemy(e, (34.0 + wd * 1.05) * sp, c.accent, false, false) > 0.0:
					_knock(e, hit_dir, 620.0)
					_apply_stun(e, 0.8)
					_burst(e.pos, D.GOLD, 8, 230.0, 0.34, 2.7)
					hits += 1
		for bi in range(e_bullets.size() - 1, -1, -1):
			var shot = e_bullets[bi]
			if _in_cone(shot.pos, float(shot.radius) + 4.0, player.pos, aim, cone_reach + 18.0, cone_arc + 0.2):
				_burst(shot.pos, D.GOLD, 4, 150.0, 0.26, 2.2)
				e_bullets.remove_at(bi)
		_add_slash(player.pos, aim.angle(), cone_reach, cone_arc, c.accent, 0.26)
		_add_ring(player.pos, 24.0, cone_reach * 0.58, D.GOLD, 0.23, 3.2)
		_burst(player.pos + aim * 54.0, D.GOLD, 18, 330.0, 0.4, 3.0)
		_flair("drum", player.pos, aim.angle(), D.GOLD, cone_reach + 12.0, 0.38)
		if hits > 0:
			_add_float(player.pos + Vector2(0.0, -48.0), "强拍！", D.GOLD, 20, 0.65)
		screen_flash = 0.72
		flash_color = c.accent
		_play_sfx("beat", 0.9, 0.0)
		_play_sfx("swing", 0.78, -3.0)
	elif sid == "sync":
		# 切分音: a single loud note crosses the room. It changes key when it
		# hits a wall: three softer little notes carry on, each with two bounces.
		p_bullets.append({
			"kind": "note_core", "vis": "note", "pos": player.pos + aim * 30.0,
			"vel": aim * 900.0, "damage": (28.0 + wd * 1.0) * sp, "radius": 14.0,
			"knock": 180.0, "color": D.GOLD, "hit_ids": {}, "hits_left": 9999,
			"life": 1.6, "age": 0.0, "returning": false, "rot": aim.angle(), "spin": 2.0,
		})
		_add_ring(player.pos + aim * 26.0, 8.0, 50.0, c.accent, 0.2, 3.0)
		_burst(player.pos + aim * 24.0, D.GOLD, 10, 220.0, 0.3, 2.5)
		_add_float(player.pos + Vector2(0.0, -48.0), "起音", D.GOLD, 17, 0.5)
		_play_sfx("tick", 1.1, -7.0)
	elif sid == "encore":
		player.encore_t = 3.25
		player.encore_tick = 1.0
		player.encore_cycle = 0
		_encore_pulse()
	elif sid == "shuriken":
		# 惊雷请柬: a piercing, spinning invitation that signs whoever it touches.
		p_bullets.append({
			"kind": "shuriken", "vis": "shuriken", "pos": player.pos + aim * 28.0,
			"vel": aim * 1020.0, "damage": (19.0 + wd * 0.55) * sp, "radius": 17.0,
			"knock": 110.0, "color": c.accent, "hit_ids": {}, "hits_left": 2,
			"life": 0.76, "age": 0.0, "returning": false, "rot": aim.angle(), "spin": 20.0,
		})
		_add_ring(player.pos + aim * 26.0, 6.0, 42.0, c.accent, 0.19, 3.0)
		_burst(player.pos + aim * 26.0, D.GUILE_COLOR.lightened(0.2), 10, 250.0, 0.3, 2.5)
		_flair("thunder_spark", player.pos + aim * 30.0, aim.angle(), c.accent, 38.0, 0.17)
		_play_sfx("tick", 1.45, -7.0)
		_play_sfx("swing", 0.72, -10.0)
	elif sid == "thunderstep":
		# 雷光换场: commit to one direction, pass through the crowd and electronise every shot on the way.
		player.spark_dir = aim
		player.spark_t = 0.28
		player.spark_hit = {}
		player.spark_fx_t = 0.0
		player.spark_dmg = (28.0 + wd * 0.9) * sp
		player.facing = aim
		player.iframe = maxf(player.iframe, 0.42)
		_add_ring(player.pos, 12.0, 76.0, c.accent, 0.24, 3.6)
		_burst(player.pos - aim * 8.0, c.accent, 16, 280.0, 0.36, 2.9)
		_flair("thunder_spark", player.pos + aim * 30.0, aim.angle(), c.accent, 66.0, 0.24)
		_add_float(player.pos + Vector2(0.0, -50.0), "换场！", D.CREAM, 20, 0.58)
		_play_sfx("thread", 0.65, -3.0)
		_play_sfx("tick", 0.9, -7.0)
	elif sid == "tempest":
		# 满堂雷动: leave a moving thundercloud over the stage. It prefers targets carrying 雷签.
		player.tempest_t = 4.2
		player.tempest_rate = 0.62
		player.tempest_tick = 0.62
		player.tempest_amp = 0
		player.tempest_finale = false
		_add_ring(player.pos, 18.0, 310.0, D.GUILE_COLOR, 0.38, 4.6)
		_add_ring(player.pos, 8.0, 114.0, c.accent, 0.3, 3.2)
		_burst(player.pos, D.GUILE_COLOR.lightened(0.28), 34, 430.0, 0.6, 3.4)
		_flair("thunder_ring", player.pos, 0.0, D.GUILE_COLOR.lightened(0.2), 310.0, 0.48)
		screen_flash = 0.95
		flash_color = D.GUILE_COLOR
		_play_sfx("boss", 1.35, -13.0)
		_play_sfx("tick", 0.85, -4.0)
		_tempest_strike()
	elif sid == "duet":
		# 一箭双簧: the headlining shot, then a brighter second beat on the
		# nearest other audience member it can reach.
		var duet_dmg: float = (22.0 + wd * 0.82) * sp
		p_bullets.append({
			"kind": "duet", "vis": "salute", "pos": player.pos + aim * 30.0,
			"vel": aim * 1080.0, "damage": duet_dmg, "radius": 15.0,
			"knock": 170.0, "color": c.accent, "hit_ids": {}, "hits_left": 1,
			"life": 0.62, "age": 0.0, "returning": false, "rot": aim.angle(), "spin": 0.0,
			"bounced": false, "bounce_mult": 1.55, "bounce_range": 340.0,
			"chains_done": 0,
		})
		_add_ring(player.pos + aim * 28.0, 6.0, 42.0, c.color, 0.2, 3.0)
		_burst(player.pos + aim * 30.0, c.accent, 12, 240.0, 0.3, 2.6)
		_add_float(player.pos + Vector2(0.0, -44.0), "头彩！", c.accent.lightened(0.16), 18, 0.58)
		_play_sfx("swing", 0.95, -6.0)
		_play_sfx("tick", 1.25, -9.0)
	elif sid == "rain":
		# 满台彩雨: an area that damages and slows on every beat, and knocks
		# down one hostile projectile per beat. It is an area the player can
		# move around, not another burst in front of her.
		var rain_at = _clamped_cursor(255.0, 60.0)
		zones.append({
			"kind": "confetti", "pos": rain_at, "radius": 128.0, "life": 2.6, "max_life": 2.6,
			"tick": 0.0, "tick_rate": 0.32, "spin": 0.0, "triggered": false,
			"color": c.color, "slow": 0.48,
		})
		_add_ring(rain_at, 16.0, 132.0, c.accent, 0.32, 3.2)
		_add_ring(rain_at, 4.0, 86.0, D.GUILE_COLOR.lightened(0.18), 0.28, 2.4)
		_burst(rain_at + Vector2(0.0, -24.0), c.accent, 22, 310.0, 0.48, 2.8)
		_add_float(rain_at + Vector2(0.0, -36.0), "彩雨开场", D.CREAM, 17, 0.7)
		_play_sfx("thread", 1.08, -3.0)
		_play_sfx("tick", 1.1, -8.0)
	elif sid == "fusillade":
		# 谢幕连珠: a held trigger for two seconds. Normal firing is suspended;
		# movement is slowed while the squad keeps firing and the fan accelerates.
		var fus_duration: float = 2.0
		player.fusillade_duration = fus_duration
		player.fusillade_t = fus_duration
		player.fusillade_tick = 0.0
		player.fusillade_aim = aim
		player.fusillade_no = 0
		player.facing = aim
		player.iframe = maxf(player.iframe, 0.16)
		_add_ring(player.pos, 16.0, 112.0, c.color, 0.28, 3.8)
		_add_ring(player.pos, 8.0, 64.0, D.CREAM, 0.24, 2.8)
		_burst(player.pos + aim * 30.0, c.accent, 20, 280.0, 0.38, 2.8)
		_add_float(player.pos + Vector2(0.0, -48.0), "谢幕连珠！", D.CREAM, 20, 0.65)
		screen_flash = 0.55
		flash_color = c.color
		_play_sfx("beat", 0.95, -7.0)
		_play_sfx("swing", 0.8, -5.0)
	elif sid == "snare":
		var target = _clamped_cursor(225.0, 60.0)
		zones.append({
			"kind": "thread", "pos": target, "radius": 86.0, "life": 3.2, "max_life": 3.2,
			"tick": 0.05, "tick_rate": 0.36, "spin": 0.0, "triggered": false, "color": c.accent,
		})
		_add_ring(target, 10.0, 86.0, c.accent, 0.32, 3.0)
		_burst(target, c.accent, 12, 190.0, 0.4, 2.4)
		_flair("snare_weave", target, 0.0, c.accent, 86.0, 0.4)
		_play_sfx("thread", 1.0, -2.0)
	elif sid == "needles":
		var base_ang: float = aim.angle()
		for k in range(9):
			var ang: float = base_ang + float(k - 4) * 0.135 + fx_rng.randf_range(-0.025, 0.025)
			var dir = Vector2.from_angle(ang)
			p_bullets.append({
				"kind": "bullet", "vis": "needle", "pos": player.pos + dir * 26.0,
				"vel": dir * 720.0, "damage": (10.0 + wd * 0.28) * sp,
				"radius": 8.0, "knock": 55.0, "color": c.accent, "hit_ids": {}, "hits_left": 3,
				"life": 0.92, "age": 0.0, "returning": false, "rot": ang, "spin": 0.0,
			})
		_add_ring(player.pos + aim * 26.0, 8.0, 58.0, c.accent, 0.22, 3.2)
		_burst(player.pos + aim * 20.0, D.CREAM, 14, 280.0, 0.34, 2.4)
		_flair("needle_fan", player.pos, base_ang, c.accent, 160.0, 0.28)
		_play_sfx("thread", 0.85, -3.0)
		_play_sfx("swing", 1.25, -8.0)
	elif sid == "curtaincall":
		var dist: float = 620.0
		var line_end: Vector2 = player.pos + aim * dist
		for e in enemies:
			if e.dead or e.hp <= 0.0:
				continue
			var t: float = clampf((e.pos - player.pos).dot(aim), 0.0, dist)
			var near: Vector2 = player.pos + aim * t
			if e.pos.distance_to(near) <= e.radius + 30.0:
				var finisher: bool = e.hp <= e.max_hp * 0.35
				var cut_damage: float = (72.0 + wd * 1.55) * sp * (1.6 if finisher else 1.0)
				_damage_enemy(e, cut_damage, c.accent, false, false)
				if finisher:
					_add_float(e.pos + Vector2(0.0, -e.radius - 26.0), "处决", D.GOLD, 17, 0.72)
				_knock(e, aim, 460.0)
				_apply_stun(e, 0.42)
		_add_ring(player.pos, 16.0, 88.0, D.CREAM, 0.24, 4.0)
		_add_slash(player.pos, aim.angle(), dist * 0.72, 0.12, c.accent, 0.3)
		_burst(line_end, c.accent, 26, 360.0, 0.52, 3.2)
		_flair("curtain_cut", player.pos, aim.angle(), c.accent.lightened(0.22), dist, 0.5)
		for k in range(9):
			_burst(player.pos + aim * (60.0 + float(k) * 64.0), D.CREAM, 3, 170.0, 0.4, 2.2)
		screen_flash = 0.9
		flash_color = c.accent
		_play_sfx("thread", 0.72, 0.0)
		_play_sfx("hit", 0.78, -3.0)
	elif sid == "trapdoor":
		var target2 = _clamped_cursor(195.0, 60.0)
		zones.append({
			"kind": "trap", "pos": target2, "radius": 100.0, "life": 0.62, "max_life": 0.62,
			"tick": 0.0, "tick_rate": 0.0, "spin": 0.0, "triggered": false, "burst_age": 0.0,
			"color": D.GOLD, "power": 1.0, "kick": 560.0, "stun": 0.75,
		})
		_burst(target2, D.GOLD, 8, 120.0, 0.28, 2.2)
		_flair("drum", target2, 0.0, D.GOLD.darkened(0.12), 70.0, 0.25)
		_play_sfx("tick", 0.75, -3.0)
	elif sid == "ram":
		player.charge_dir = aim
		player.charge_t = 0.28
		player.charge_hit = {}
		player.facing = aim
		player.iframe = maxf(player.iframe, 0.34)
		_add_ring(player.pos, 16.0, 78.0, c.accent, 0.24, 4.0)
		_burst(player.pos - aim * 16.0, c.accent, 14, 260.0, 0.35, 2.8)
		_add_float(player.pos + Vector2(0.0, -48.0), "借过！", D.GOLD, 20, 0.62)
		_play_sfx("swing", 0.72, -3.0)
		_play_sfx("beat", 1.1, -8.0)
	elif sid == "curtaindrop":
		waves.append({
			"pos": player.pos + aim * 34.0, "dir": aim, "speed": 700.0, "width": 72.0,
			"half_len": 170.0, "damage": (34.0 + wd * 0.8) * sp, "knock": 460.0,
			"stun": 0.8, "life": 0.55, "age": 0.0, "color": c.accent, "hit_ids": {}, "fx_t": 0.0,
		})
		_add_ring(player.pos, 20.0, 124.0, c.accent, 0.3, 4.2)
		_burst(player.pos + aim * 44.0, c.accent, 20, 320.0, 0.48, 3.2)
		_flair("drum", player.pos + aim * 36.0, aim.angle(), D.GOLD, 132.0, 0.36)
		screen_flash = 0.72
		flash_color = c.accent
		_play_sfx("beat", 0.66, -2.0)
		_play_sfx("thread", 0.85, -5.0)
	elif sid == "rewind":
		_huike_cast_rewind(aim, wd, sp)
	elif sid == "stillfield":
		_huike_cast_field(aim, wd, sp)
	elif sid == "stealstep":
		_huike_cast_step()
	return true


func _encore_pulse() -> void:
	var c: Dictionary = D.CHARS[player.char]
	var cycle: int = int(player.encore_cycle)
	var final: bool = cycle >= 3
	var reach: float = 158.0 + float(cycle) * 23.0
	var wd: float = _weapon_damage(_weapon())
	var dmg: float = (16.0 + wd * 0.42) * _skill_power() * (1.65 if final else 1.0)
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(player.pos) <= reach + e.radius:
			var dir: Vector2 = e.pos - player.pos
			if dir.length_squared() < 0.01:
				dir = Vector2.UP
			if _damage_enemy(e, dmg, D.GOLD if final else c.accent, false, false) > 0.0:
				_knock(e, dir.normalized(), 640.0 if final else 320.0)
				_apply_stun(e, 0.95 if final else 0.16)
				_burst(e.pos, D.GOLD if final else c.accent, 8 if final else 5, 230.0, 0.36, 2.6)
	_add_ring(player.pos, 26.0, reach + 10.0, D.GOLD if final else c.accent, 0.34 if final else 0.25, 5.0 if final else 3.2)
	_burst(player.pos, D.GOLD if final else D.CREAM, 28 if final else 12, 360.0 if final else 230.0, 0.5, 3.4 if final else 2.6)
	_flair("drum", player.pos, -PI * 0.5, D.GOLD if final else c.accent, reach + 12.0, 0.38)
	if final:
		_flair("finale", player.pos, anim_time, D.GOLD, reach + 24.0, 0.6)
		_add_float(player.pos + Vector2(0.0, -52.0), "安可！", D.GOLD, 22, 0.7)
		screen_flash = 0.85
		flash_color = c.accent
		_play_sfx("boss", 1.18, -13.0)
	_play_sfx("beat", 0.92 + 0.07 * float(cycle), -5.0)
	player.encore_cycle = cycle + 1


func _apply_storm_mark(e: Dictionary, from_cloud: bool = false) -> void:
	if e.dead or e.hp <= 0.0:
		return
	e.storm_marks = int(e.get("storm_marks", 0)) + 1
	e.storm_t = 6.0
	var c: Dictionary = D.CHARS[3]
	_burst(e.pos, D.GUILE_COLOR.lightened(0.25), 5, 150.0, 0.28, 2.2)
	_flair("storm_mark", e.pos, 0.0, c.accent, float(e.radius) + 16.0, 0.26)
	if int(e.storm_marks) >= (2 if _path_rank("jz_ink") >= 2 else 4):
		_storm_detonate(e, not from_cloud)


func _storm_detonate(center_e: Dictionary, allow_cloud: bool = true) -> void:
	var c: Dictionary = D.CHARS[3]
	var at: Vector2 = center_e.pos
	center_e.storm_marks = 0
	center_e.storm_t = 0.0
	var ink: int = _path_rank("jz_ink")
	var blast_radius: float = 118.0 * (1.3 if ink >= 1 else 1.0)
	var dmg: float = (24.0 + _weapon_damage(_weapon()) * 0.85) * _skill_power() * (1.3 if ink >= 1 else 1.0)
	_add_float(at + Vector2(0.0, -center_e.radius - 30.0), "雷签炸场", c.accent, 19, 0.84)
	_flair("thunder_burst", at, fx_rng.randf_range(0.0, TAU), c.accent, blast_radius, 0.44)
	_flair("thunder_ring", at, 0.0, D.GUILE_COLOR.lightened(0.2), blast_radius, 0.38)
	_add_ring(at, 8.0, blast_radius + 6.0, c.accent, 0.32, 4.4)
	_add_ring(at, 20.0, 88.0, D.CREAM, 0.23, 2.4)
	_burst(at, c.accent, 28, 390.0, 0.46, 3.2)
	_burst(at, D.GUILE_COLOR.lightened(0.3), 18, 250.0, 0.38, 2.6)
	screen_flash = maxf(screen_flash, 0.62)
	flash_color = D.GUILE_COLOR
	_play_sfx("boss", 1.5, -14.0)
	_play_sfx("tick", 0.95, -4.0)
	for other in enemies.duplicate():
		if other.dead or other.hp <= 0.0:
			continue
		var dist: float = other.pos.distance_to(at)
		if dist > blast_radius + other.radius:
			continue
		var hit_dmg: float = dmg if other.uid == center_e.uid else dmg * 0.62
		var dir: Vector2 = (other.pos - at).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector2.UP
		_damage_enemy(other, hit_dmg, c.accent, false, false)
		if other.dead or other.hp <= 0.0:
			continue
		_apply_stun(other, 1.0 if other.uid == center_e.uid else 0.55)
		_knock(other, dir, 380.0 if other.uid == center_e.uid else 190.0)
		if other.uid != center_e.uid:
			_burst(other.pos, c.accent, 5, 200.0, 0.3, 2.4)
			_flair("storm_bolt", other.pos, fx_rng.randf_range(0.0, TAU), D.GUILE_COLOR.lightened(0.15), float(other.radius) + 14.0, 0.2)
			if ink >= 3 and not other.dead:
				other.storm_marks = mini(3, int(other.get("storm_marks", 0)) + 1)
				other.storm_t = 6.0
	if allow_cloud and _path_rank("jz_cloud") >= 3:
		_spawn_jz_cloud(at)


func _tempest_strike() -> void:
	if player.is_empty() or int(player.get("char", -1)) != 3:
		return
	var c: Dictionary = D.CHARS[3]
	var origin: Vector2 = player.pos
	var reach: float = 300.0
	var picks: Array = []
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(origin) <= reach + e.radius:
			picks.append(e)
	picks.sort_custom(func(a, b):
		var ma: int = int(a.get("storm_marks", 0))
		var mb: int = int(b.get("storm_marks", 0))
		if ma != mb:
			return ma > mb
		return a.pos.distance_squared_to(origin) < b.pos.distance_squared_to(origin)
	)
	var strikes: int = mini(2, picks.size())
	if strikes > 0:
		_add_ring(origin, 34.0, reach + 8.0, D.GUILE_COLOR, 0.28, 2.6)
	for i in range(strikes):
		var e = picks[i]
		if e.dead or e.hp <= 0.0:
			continue
		var dmg: float = (13.0 + _weapon_damage(_weapon()) * 0.32) * _skill_power()
		if int(e.get("storm_marks", 0)) > 0:
			dmg *= 1.25
		var target_point: Vector2 = e.pos + Vector2(fx_rng.randf_range(-6.0, 6.0), fx_rng.randf_range(-3.0, 3.0))
		_flair("storm_bolt", target_point, fx_rng.randf_range(0.0, TAU), c.accent, float(e.radius) + 19.0, 0.26)
		_damage_enemy(e, dmg, c.accent, false, false)
		if e.dead or e.hp <= 0.0:
			_burst(e.pos, c.accent, 10, 240.0, 0.35, 2.6)
			continue
		_burst(e.pos, D.GUILE_COLOR.lightened(0.3), 7, 180.0, 0.3, 2.4)
		_add_ring(e.pos, 6.0, float(e.radius) + 44.0, D.GUILE_COLOR.lightened(0.22), 0.2, 2.2)
	if picks.is_empty():
		# Idle thunder flickers across the cloud even when nobody is in range.
		var flick: Vector2 = origin + Vector2.from_angle(fx_rng.randf_range(0.0, TAU)) * fx_rng.randf_range(130.0, 260.0)
		_flair("thunder_spark", flick, fx_rng.randf_range(0.0, TAU), D.GUILE_COLOR.lightened(0.25), 32.0, 0.15)
	_play_sfx("tick", 1.25 + fx_rng.randf_range(-0.12, 0.12), -14.0)


# ---------- damage, healing & death ----------
func _knock(e: Dictionary, dir: Vector2, force: float) -> void:
	if e.dead or dir.length_squared() < 0.001:
		return
	var factor = 0.15 if e.is_boss else 1.0
	e.knock += dir.normalized() * force * factor


func _apply_stun(e: Dictionary, seconds: float) -> void:
	if e.dead:
		return
	e.stun_t = maxf(e.stun_t, seconds * (0.35 if e.is_boss else 1.0))


func _apply_stitch(e: Dictionary) -> void:
	e.stitch_t = 4.0
	e.stitch += 1
	var cut: int = _path_rank("white_cut")
	if e.stitch < (2 if cut >= 2 else 3):
		return
	e.stitch = 1 if cut >= 2 else 0
	var col = D.CHARS[1].accent
	_add_float(e.pos + Vector2(0.0, -e.radius - 24.0), "锁边", col, 18, 0.75)
	var lock_radius: float = 78.0 * (1.3 if _path_rank("white_knot") >= 3 else 1.0)
	_add_ring(e.pos, 10.0, lock_radius, col, 0.28, 3.0)
	_burst(e.pos, col, 10, 230.0, 0.36, 2.5)
	var burst_damage = 7.0 + _weapon_damage(_weapon()) * 0.55
	for other in enemies:
		if other.dead or other.hp <= 0.0:
			continue
		if other.pos.distance_to(e.pos) <= lock_radius + other.radius:
			_damage_enemy(other, burst_damage, col, false, false)
	if cut >= 3:
		var target_e: Dictionary = {}
		var nearest: float = 1e9
		for other in enemies:
			if other.dead or other.hp <= 0.0 or other.uid == e.uid:
				continue
			var d: float = other.pos.distance_to(e.pos)
			if d < nearest and d < 620.0:
				nearest = d
				target_e = other
		var aim: Vector2 = (target_e.pos - e.pos).normalized() if not target_e.is_empty() else player.facing.normalized()
		if aim.length_squared() < 0.01:
			aim = Vector2.UP
		_spawn_player_bullet(_weapon(), aim.angle(), _weapon_damage(_weapon()) * 1.8)
		if not p_bullets.is_empty():
			var final_cut = p_bullets[p_bullets.size() - 1]
			final_cut.pos = e.pos + aim * 14.0
			final_cut.color = D.ROSE.lightened(0.15)
			final_cut.life = 0.82
			_flair("curtain_cut", e.pos, aim.angle(), D.ROSE.lightened(0.15), 120.0, 0.25)
			_add_float(e.pos + Vector2(0.0, -e.radius - 38.0), "落幕剪！", D.ROSE.lightened(0.15), 16, 0.6)
	_play_sfx("hit", 1.35, -5.0)


func _is_guard_blocking(e: Dictionary, source_pos: Vector2) -> bool:
	if e.kind != "mirrorservant" or String(e.ai) != "guard":
		return false
	var incoming: Vector2 = source_pos - e.pos
	if incoming.length_squared() < 0.01:
		return false
	# 镜面只偏折正前方的伤害（120° 扇面内只吃 25%），不反弹，也不无敌。
	return e.dir.dot(incoming.normalized()) >= cos(deg_to_rad(60.0))


func _damage_enemy(e: Dictionary, amount: float, color: Color = Color(0, 0, 0, 0), is_weapon: bool = false, allow_stitch: bool = true, source_pos: Variant = null) -> float:
	if e.dead or e.hp <= 0.0:
		return 0.0
	var origin: Vector2 = player.pos if source_pos == null else Vector2(source_pos)
	var guarded: bool = _is_guard_blocking(e, origin)
	var amount_f = float(amount)
	if guarded:
		amount_f *= 0.25
		if float(e.get("guard_ping", 0.0)) <= 0.0:
			e.guard_ping = 0.42
			_play_sfx("tick", 0.86, -10.0)
			_add_ring(e.pos, float(e.radius) * 0.7, float(e.radius) + 32.0, D.GUILE_COLOR.lightened(0.2), 0.2, 2.4)
			_add_float(e.pos + Vector2(0.0, -e.radius - 29.0), "镜面偏折 · 绕背打满", D.GUILE_COLOR.lightened(0.18), 15, 0.72, 24.0)
	if e.kind == "puppet" and bool(e.get("whiffed", false)):
		amount_f *= 1.25
	if e.kind == "dancer" and String(e.ai) == "recover":
		amount_f *= 1.25
	if String(e.species) == "wisteria_maid" and String(e.ai) == "vine_recover":
		amount_f *= 1.5
	# 提词鬼的纸页盾：独立血条，可被任意伤害打穿；持盾者倒下或施法者倒下即散。
	var paper = float(e.get("paper_shield", 0.0))
	if paper > 0.0:
		var absorbed: float = minf(paper, amount_f)
		e.paper_shield = paper - absorbed
		amount_f -= absorbed
		_add_float(e.pos + Vector2(fx_rng.randf_range(-8.0, 8.0), -e.radius - 18.0), "纸页 -%d" % int(round(absorbed)), D.CREAM, 14, 0.52)
		_burst(e.pos, D.CREAM, 5, 140.0, 0.26, 2.0)
		_play_sfx("tick", 0.9, -14.0)
		if float(e.paper_shield) <= 0.0:
			e.paper_shield = 0.0
			e.paper_shield_from = -1
			for caster in enemies:
				if caster.kind == "prompter" and int(caster.get("shield_uid", -1)) == e.uid:
					caster.shield_uid = -1
			_burst(e.pos + Vector2(0.0, -e.radius * 0.45), D.CREAM, 16, 220.0, 0.38, 2.4)
			_add_ring(e.pos, 8.0, float(e.radius) + 48.0, D.CREAM, 0.24, 2.8)
			_add_float(e.pos + Vector2(0.0, -e.radius - 38.0), "破页！", D.GOLD.lightened(0.12), 19, 0.65, 26.0)
			_play_sfx("swing", 1.32, -9.0)
		if amount_f <= 0.0:
			return absorbed
	e.hp -= amount_f
	e.flash = 0.12
	run_stats.damage_dealt += amount_f
	hit_chain += 1
	best_hit_chain = maxi(best_hit_chain, hit_chain)
	hit_chain_t = 2.2
	hit_chain_flash = minf(1.0, hit_chain_flash + 0.8)
	# Keep hit weight in flashes/particles/sound. Only larger single hits nudging
	# the camera slightly avoids a rattling frame while holding movement keys.
	if amount_f >= 32.0:
		camera_shake = maxf(camera_shake, clampf(amount_f * 0.00028, 0.0, 0.022))
	if hit_chain > 0 and hit_chain % 12 == 0:
		player.skill_cd = maxf(0.0, float(player.skill_cd) - 0.75)
		_add_float(player.pos + Vector2(0.0, -42.0), "全场喝彩！技能冷却 -0.75s", D.GOLD, 16, 0.95, 30.0)
		_add_ring(player.pos, 26.0, 62.0, D.GOLD, 0.3, 2.4)
		_play_sfx("tick", 1.4, -5.0)
	var col = color if color.a > 0.0 else D.CREAM
	_add_float(e.pos + Vector2(fx_rng.randf_range(-10.0, 10.0), -e.radius - 7.0), str(int(round(amount_f))), col, 15, 0.66)
	if e.hp <= 0.0:
		_kill_enemy(e)
		return amount_f
	if is_weapon and allow_stitch and player.char == 1:
		_apply_stitch(e)
	return amount_f


func _detonate_puppet(e: Dictionary) -> void:
	if e.dead or not bool(e.get("marked", false)):
		return
	e.marked = false
	var blast_dmg: float = 32.0
	_add_ring(e.pos, 12.0, 108.0, D.GOLD.lightened(0.18), 0.34, 4.6)
	_burst(e.pos, D.GOLD, 24, 330.0, 0.5, 3.1)
	_add_float(e.pos + Vector2(0.0, -e.radius - 34.0), "断线爆响！", D.GOLD.lightened(0.15), 18, 0.72)
	_play_sfx("bell", 1.28, -7.0)
	for o in enemies.duplicate():
		if o.uid == e.uid or o.dead or o.hp <= 0.0:
			continue
		if o.pos.distance_to(e.pos) <= 102.0 + float(o.radius):
			_damage_enemy(o, blast_dmg, D.GOLD, false, false)
			_knock(o, (o.pos - e.pos).normalized(), 200.0)


func _kill_enemy(e: Dictionary) -> void:
	if e.dead:
		return
	e.dead = true
	e.hp = 0.0
	# 提词鬼倒台，自己写的纸页护盾也要一起消失，不能留下无法解释的无敌血条。
	if e.kind == "prompter":
		for o in enemies:
			if o.uid != e.uid and not o.dead and int(o.get("paper_shield_from", -1)) == e.uid:
				o.paper_shield = 0.0
				o.paper_shield_from = -1
				_add_float(o.pos + Vector2(0.0, -o.radius - 32.0), "纸页飘散", D.CREAM, 15, 0.72, 26.0)
				_burst(o.pos, D.CREAM, 10, 180.0, 0.34, 2.2)
	if bool(e.get("is_clone", false)):
		_burst(e.pos, D.GUILE_COLOR.lightened(0.25), 18, 290.0, 0.42, 2.6)
		_add_ring(e.pos, 8.0, 74.0, D.GUILE_COLOR.lightened(0.2), 0.26, 2.8)
		_play_sfx("thread", 1.42, -8.0)
		var still_mirrored: bool = false
		for c in enemies:
			if not c.dead and bool(c.get("is_clone", false)):
				still_mirrored = true
				break
		if not still_mirrored:
			for m in enemies:
				if m.dead or m.kind != "mirrorservant" or bool(m.get("is_clone", false)):
					continue
				m.exposed_t = 3.1
				m.ai = "exposed"
				m.ai_t = 3.1
				m.attack_t = 2.2
				m.flash = 0.16
				_add_float(m.pos + Vector2(0.0, -m.radius - 30.0), "破绽！", D.GUILE_COLOR.lightened(0.24), 22, 0.95)
				_add_ring(m.pos, 10.0, 108.0, D.GUILE_COLOR.lightened(0.24), 0.34, 3.8)
				_burst(m.pos, D.GUILE_COLOR.lightened(0.24), 22, 310.0, 0.45, 2.8)
				_play_sfx("tick", 0.86, -6.0)
				break
		return
	run_stats.kills += 1
	if e.is_boss:
		camera_shake = maxf(camera_shake, 0.14)
	else:
		camera_shake = maxf(camera_shake, 0.055)
	var f = D.FLOORS[night_i]
	if e.is_boss:
		run_stats.boss_kills += 1
		_burst(e.pos, f.accent2, 48, 480.0, 0.95, 4.6)
		_burst(e.pos, f.accent, 24, 260.0, 0.9, 3.6)
		_add_ring(e.pos, 24.0, 330.0, f.accent2, 0.8, 5.5)
		screen_flash = 1.0
		flash_color = f.accent2
		_play_sfx("boss", 0.65, 0.0)
		_play_sfx("down", 0.8, -2.0)
		_add_float(e.pos + Vector2(0.0, -18.0), "大 幕 落 下", f.accent2, 25, 1.6)
		var others = []
		for o in enemies:
			if o.uid != e.uid and not o.dead:
				others.append(o)
		for o in others:
			_kill_enemy(o)
	else:
		_burst(e.pos, e.color, 11, 250.0, 0.45, 2.8)
		_add_ring(e.pos, e.radius * 0.4, e.radius * 2.2, D.GOLD, 0.3, 2.5)
		_play_sfx("down", 0.95 + fx_rng.randf_range(-0.08, 0.08), -10.0)


func _damage_player(amount: float, from_pos: Vector2, push_distance: float = 15.0) -> bool:
	if state != STATE_PLAY or not player.alive or player.iframe > 0.0:
		return false
	if player.char == 5 and bool(player.get("hk_still_guard", false)):
		# 停格石台的一击护盾：整次攻击（无论原本多少伤害）都由它吃下。
		# 与普通耐久盾分开结算，避免把整次伤害继续扣进生命。
		player.hk_still_guard = false
		player.hk_still_t = 0.0
		player.iframe = maxf(player.iframe, 0.16)
		_huike_break_shield()
		_add_float(player.pos + Vector2(0.0, -42.0), "石台 · 一击碎盾", D.GUILE_COLOR.lightened(0.2), 15, 0.62)
		_burst(player.pos, D.GUILE_COLOR.lightened(0.24), 10, 210.0, 0.3, 2.4)
		_play_sfx("tick", 0.92, -9.0)
		return true
	if player.char == 5 and float(player.get("hk_shield", 0.0)) > 0.0:
		var hk_used: float = minf(float(player.hk_shield), amount)
		player.hk_shield = float(player.hk_shield) - hk_used
		amount -= hk_used
		if _path_rank("hk_guard") >= 2 and hk_used > 0.0:
			player.hk_borrow = true
		_add_float(player.pos + Vector2(0.0, -42.0), "护拍 -%d" % int(round(hk_used)), D.GUILE_COLOR.lightened(0.18), 15, 0.55)
		_burst(player.pos, D.GUILE_COLOR.lightened(0.22), 7, 170.0, 0.28, 2.2)
		if float(player.hk_shield) <= 0.001:
			player.hk_shield = 0.0
			player.hk_shield_t = 0.0
			player.hk_guard_cd = 8.0
			_huike_break_shield()
		if amount <= 0.001:
			player.iframe = maxf(player.iframe, 0.16)
			_play_sfx("tick", 0.86, -12.0)
			return true
	if player.char == 4 and _path_rank("fl_rain") >= 1 and int(player.get("cloth_layers", 0)) > 0 and float(player.get("cloth_expire", 0.0)) > 0.0:
		_break_curtain_cloth()
		return true
	if player.char == 2 and _path_rank("xiang_guard") >= 1 and bool(player.get("guard_ready", false)):
		player.guard_ready = false
		player.guard_cd = 12.0
		player.iframe = maxf(player.iframe, 0.25)
		_break_guard()
		return true
	var dmg = amount * _taken_multiplier()
	player.hp -= dmg
	run_stats.hits_taken += 1
	player.flash = 0.2
	player.iframe = 0.62
	hit_chain = 0
	hit_chain_t = 0.0
	camera_shake = maxf(camera_shake, 0.075)
	screen_flash = 0.5
	flash_color = D.ROSE
	_add_float(player.pos + Vector2(0.0, -30.0), "-%d" % int(round(dmg)), D.ROSE, 17, 0.85)
	_burst(player.pos, D.ROSE, 7, 210.0, 0.36, 2.8)
	_play_sfx("hurt", 1.0, -2.0)
	var push = player.pos - from_pos
	if push.length_squared() > 1.0:
		if push_distance > 0.0:
			player.pos = _constrain_player(player.pos + push.normalized() * push_distance)
	if player.hp <= 0.0:
		if player.char == 2 and player.second_wind:
			player.hp = 1.0
			player.second_wind = false
			player.iframe = 1.2
			_add_float(player.pos + Vector2(0.0, -50.0), "压箱底！", D.GOLD, 24, 1.25)
			_add_ring(player.pos, 20.0, 185.0, D.GOLD, 0.48, 5.5)
			_burst(player.pos, D.GOLD, 32, 420.0, 0.7, 3.6)
			var blast = 36.0
			for e in enemies:
				if e.dead or e.hp <= 0.0:
					continue
				if e.pos.distance_to(player.pos) <= 185.0 + e.radius:
					var dir = (e.pos - player.pos).normalized()
					if dir.length_squared() < 0.01:
						dir = Vector2.UP
					_damage_enemy(e, blast, D.GOLD, false, false)
					_knock(e, dir, 560.0)
					_apply_stun(e, 0.65)
			screen_flash = 1.0
			flash_color = D.GOLD
			_play_sfx("beat", 0.72, 0.0)
		else:
			player.hp = 0.0
			_player_die()
	return true


func _break_guard() -> void:
	var at: Vector2 = player.pos
	var c: Dictionary = D.CHARS[2]
	var guard_rank: int = _path_rank("xiang_guard")
	var guard_power: float = _weapon_damage(_weapon())
	player.guard_break_seq = int(player.get("guard_break_seq", 0)) + 1
	# 浅金冲击圈对应三面小盾的颜色。第二幕起半径正好对上击退判定范围；
	# 第一幕只有格挡，不虚报震开范围。
	var guard_end: float = 144.0 if guard_rank >= 2 else 96.0
	_add_ring(at, 16.0, guard_end, D.GOLD.lightened(0.14), 0.34, 4.0)
	_burst(at, D.GOLD.lightened(0.28), 20 if guard_rank >= 2 else 14, 300.0, 0.42, 2.8)
	_add_float(at + Vector2(0.0, -44.0), "护台碎了！", D.GOLD.lightened(0.18), 19, 0.65)
	camera_shake = maxf(camera_shake, 0.13 if guard_rank >= 2 else 0.065)
	_play_sfx("hit", 1.05, -6.0)
	if guard_rank >= 2:
		for e in enemies.duplicate():
			if e.dead or e.hp <= 0.0:
				continue
			if e.pos.distance_to(at) <= 144.0 + e.radius:
				var dir: Vector2 = (e.pos - at).normalized()
				if dir.length_squared() < 0.01:
					dir = Vector2.UP
				_damage_enemy(e, guard_power * 0.6, D.POISE_COLOR, false, false)
				_knock(e, dir, 260.0)
				_apply_stun(e, 0.35)
	if guard_rank >= 3:
		_heal(player.max_hp * 0.08)
		player.iframe = maxf(player.iframe, 0.9)
		var aim: Vector2 = player.facing.normalized()
		if aim.length_squared() < 0.01:
			aim = Vector2.UP
		_spawn_player_bullet(_weapon(), aim.angle(), guard_power * 1.5)
		if not p_bullets.is_empty():
			var big = p_bullets[p_bullets.size() - 1]
			big.guard_cube = true
			big.radius = float(big.radius) * 1.35
			big.life = float(big.life) * 1.35
			big.color = D.GOLD.lightened(0.18)
			big.knock = _weapon_knock(_weapon()) * 1.5
			_add_float(at + Vector2(0.0, -62.0), "压不垮！", D.GOLD.lightened(0.12), 20, 0.7)
		_flair("thunder_ring", at, 0.0, D.GOLD, 116.0, 0.32)


func _player_die() -> void:
	player.alive = false
	state = STATE_DEAD
	_settle_run(false)
	var c = D.CHARS[player.char]
	_burst(player.pos, c.color, 32, 330.0, 0.9, 4.0)
	_add_ring(player.pos, 18.0, 190.0, c.accent, 0.55, 4.0)
	_play_sfx("hurt", 0.62, -1.0)
	_play_sfx("boss", 0.6, -7.0)


# ---------- enemy projectiles ----------
func _fire_ring(origin: Vector2, count: int, offset: float, speed: float, dmg: float, color: Color, radius: float = 7.5, floor_shape: bool = true) -> void:
	for k in range(count):
		var a = offset + TAU * float(k) / float(count)
		_enemy_bullet(origin + Vector2.from_angle(a) * 26.0, Vector2.from_angle(a) * speed, dmg, radius, color, floor_shape)


func _fire_fan(origin: Vector2, angle: float, count: int, spread: float, speed: float, dmg: float, color: Color, radius: float = 7.0, floor_shape: bool = true) -> void:
	for k in range(count):
		var a = angle + (float(k) - float(count - 1) * 0.5) * spread
		_enemy_bullet(origin + Vector2.from_angle(a) * 23.0, Vector2.from_angle(a) * speed, dmg, radius, color, floor_shape)


func _enemy_bullet(pos: Vector2, vel: Vector2, dmg: float, radius: float, color: Color, floor_shape: bool = true, shape_override: String = "") -> Dictionary:
	var shape_id = shape_override if shape_override != "" else (D.BULLET_SHAPES[night_i] if floor_shape else "note")
	var shot := {
		"pos": pos, "vel": vel, "damage": dmg, "radius": radius, "color": color,
		"shape": shape_id, "life": 5.2, "age": 0.0, "rot": vel.angle(),
		"spin": (2.1 if shape_id == "gear" else -1.2 if shape_id == "moon" else 0.0),
	}
	e_bullets.append(shot)
	return shot


func _update_enemy_bullets(dt: float) -> void:
	for i in range(e_bullets.size() - 1, -1, -1):
		var b = e_bullets[i]
		var old_pos: Vector2 = b.pos
		b.age += dt
		b.life -= dt
		if bool(b.get("bubble_fly", false)):
			if b.age < float(b.get("fly_time", 0.0)):
				b.pos = old_pos + b.vel * dt
			else:
				b.pos = Vector2(b.pop_pos)
			b.rot += b.spin * dt
			if b.age >= float(b.get("arrive_at", 0.6)):
				e_bullets.remove_at(i)
				_enemy_fx_add("circle", Vector2(b.pop_pos), 0.12, 0.14, 0.22, float(b.damage), b.color, {"radius": 52.0, "look": "bubble"})
				_play_sfx("firework", 0.8, -14.0)
			continue
		if bool(b.get("boomerang", false)):
			if b.age < float(b.get("out_time", 0.62)):
				b.vel = b.vel.rotated(float(b.get("curve", 0.0)) * dt)
			else:
				var home_pos: Vector2 = Vector2(b.get("origin", old_pos))
				for owner in enemies:
					if int(owner.uid) == int(b.get("owner_uid", -1)) and not owner.dead:
						home_pos = owner.pos
						break
				var back_vec: Vector2 = home_pos - b.pos
				if back_vec.length() <= 30.0:
					e_bullets.remove_at(i)
					continue
				b.vel = b.vel.move_toward(back_vec.normalized() * float(b.get("return_speed", 430.0)), 2200.0 * dt)
			b.pos = old_pos + b.vel * dt
			b.rot += (b.vel.angle() - float(b.get("rot", 0.0))) * 0.55 + dt * 5.4
			if b.age > float(b.get("max_age", 2.4)):
				e_bullets.remove_at(i)
				continue
			if not bool(b.get("hit_player", false)) and b.pos.distance_to(player.pos) <= b.radius + player.radius - 2.0:
				if _damage_player(b.damage, b.pos - b.vel.normalized() * 12.0):
					b.hit_player = true
			continue
		if bool(b.get("homing", false)):
			b.home_t = maxf(0.0, float(b.get("home_t", 0.0)) - dt)
			if b.home_t > 0.0:
				var seek: Vector2 = player.pos - b.pos
				if seek.length_squared() > 0.01:
					# 限角转向，保留速度；不要每帧归一化原始速度，否则反向目标会永远转不过来。
					var home_dir: Vector2 = seek.normalized()
					var current_dir: Vector2 = b.vel.normalized() if b.vel.length_squared() > 0.01 else home_dir
					var turn: float = clampf(current_dir.angle_to(home_dir), -dt * 6.5, dt * 6.5)
					b.vel = current_dir.rotated(turn) * float(b.get("speed", 265.0))
		b.pos += b.vel * dt
		b.rot += b.spin * dt
		if int(b.get("bounce_left", -1)) >= 0:
			var wr: Rect2 = _room_rect(room_i).grow(-float(b.radius))
			var wn := Vector2.ZERO
			if b.pos.x < wr.position.x:
				b.pos.x = wr.position.x
				wn = Vector2.RIGHT
			elif b.pos.x > wr.end.x:
				b.pos.x = wr.end.x
				wn = Vector2.LEFT
			if b.pos.y < wr.position.y:
				b.pos.y = wr.position.y
				wn = Vector2.DOWN
			elif b.pos.y > wr.end.y:
				b.pos.y = wr.end.y
				wn = Vector2.UP
			if wn != Vector2.ZERO:
				b.vel = b.vel.bounce(wn)
				b.rot = b.vel.angle()
				b.bounce_left = int(b.bounce_left) - 1
				_play_sfx("tick", 1.35, -15.0)
				if int(b.bounce_left) <= 0:
					e_bullets.remove_at(i)
					continue
		if b.life <= 0.0 or not _room_rect(room_i).grow(24.0).has_point(b.pos):
			e_bullets.remove_at(i)
			continue
		var pillar_hit: Dictionary = _pillar_segment_hit(old_pos, b.pos, float(b.radius))
		if not pillar_hit.is_empty():
			if int(b.get("bounce_left", -1)) >= 0:
				var bn: Vector2 = (pillar_hit.pos - b.pos)
				if bn.length_squared() < 0.01:
					bn = -b.vel.normalized()
				bn = bn.normalized()
				b.vel = b.vel.bounce(bn)
				b.pos = pillar_hit.pos + bn * (float(b.radius) + 1.5)
				b.rot = b.vel.angle()
				b.bounce_left = int(b.bounce_left) - 1
				_play_sfx("tick", 1.35, -15.0)
				if int(b.bounce_left) <= 0:
					e_bullets.remove_at(i)
				continue
			_burst(pillar_hit.pos, b.color, 4, 130.0, 0.22, 2.0)
			_play_sfx("tick", 1.5, -17.0)
			e_bullets.remove_at(i)
			continue
		if b.pos.distance_to(player.pos) <= b.radius + player.radius - 2.0:
			if _damage_player(b.damage, b.pos - b.vel.normalized() * 12.0):
				_burst(b.pos, b.color, 4, 130.0, 0.24, 2.1)
				e_bullets.remove_at(i)


func _enemy_fx_add(shape_id: String, center: Vector2, windup: float, active: float, linger: float, dmg: float, color: Color, opts: Dictionary = {}) -> Dictionary:
	var f: Dictionary = opts.duplicate(true)
	f["id"] = enemy_fx_seq
	enemy_fx_seq += 1
	f["shape"] = shape_id
	f["pos"] = center
	f["windup"] = maxf(0.0, windup)
	f["active"] = maxf(0.001, active)
	f["linger"] = maxf(0.0, linger)
	f["dmg"] = dmg
	f["color"] = color
	f["age"] = 0.0
	f["hit"] = false
	if shape_id == "sector":
		f["cur_ang"] = float(f.get("ang", 0.0))
	elif shape_id == "ring_gap":
		f["cur_r"] = float(f.get("r0", 60.0))
		f["cur_gap"] = float(f.get("gap0", 0.0))
	enemy_fx.append(f)
	return f


func _enemy_fx_hit_test(f: Dictionary, point: Vector2) -> bool:
	var shape: String = String(f.shape)
	var v: Vector2 = point - Vector2(f.pos)
	var pr: float = float(player.radius)
	var dist: float = v.length()
	if shape == "circle" or shape == "drop":
		return v.length() <= float(f.get("radius", 50.0)) + pr * 0.65
	if shape == "sector":
		if dist > float(f.r1) + pr * 0.5 or dist < float(f.get("r0", 0.0)) - pr * 0.5:
			return false
		return absf(angle_difference(float(f.cur_ang), v.angle())) <= float(f.half)
	if shape == "ring_gap":
		# The mesh grows outward from r0 to r1, so its visible thickness grows
		# with its current radius. Match that instead of promising the r1 band
		# width while the ring is still small.
		var band: float = float(f.get("thick", 20.0)) * float(f.cur_r) / maxf(float(f.r1), 1.0) + pr * 0.65
		if absf(dist - float(f.cur_r)) > band:
			return false
		return absf(angle_difference(v.angle(), float(f.cur_gap))) > float(f.gap) * 0.5
	if shape == "cross":
		for k in range(int(f.get("arms", 4))):
			var a: float = float(f.ang) + TAU * float(k) / float(f.arms)
			var axis: Vector2 = Vector2.from_angle(a)
			var along: float = v.dot(axis)
			if along < 0.0 or along > float(f.length):
				continue
			if absf(v.dot(Vector2.from_angle(a + PI * 0.5))) <= float(f.halfwidth):
				return true
		return false
	if shape == "spikes":
		for pt in f.get("points", []):
			if point.distance_to(Vector2(pt)) <= float(f.get("radius", 24.0)) + pr * 0.6:
				return true
		return false
	return false


func _update_enemy_fx(dt: float) -> void:
	for i in range(enemy_fx.size() - 1, -1, -1):
		var f: Dictionary = enemy_fx[i]
		f.age = float(f.age) + dt
		var windup: float = float(f.windup)
		var active: float = float(f.active)
		var shape: String = String(f.shape)
		if shape == "sector" and f.has("sweep"):
			var st: float = clampf((float(f.age) - windup) / maxf(active, 0.001), 0.0, 1.0)
			f.cur_ang = float(f.ang) + float(f.sweep) * (st - 0.5)
		elif shape == "ring_gap":
			var rt: float = clampf((float(f.age) - windup) / maxf(active, 0.001), 0.0, 1.0)
			f.cur_r = lerpf(float(f.r0), float(f.r1), rt)
			f.cur_gap = float(f.gap0) + float(f.get("spin", 0.0)) * float(f.age)
		if float(f.age) >= windup and float(f.age) <= windup + active and not bool(f.hit) and float(f.dmg) > 0.0:
			if _enemy_fx_hit_test(f, player.pos):
				f.hit = true
				_damage_player(float(f.dmg), f.pos)
		if float(f.age) >= windup + active + float(f.linger):
			enemy_fx.remove_at(i)


func _update_player_bullets(dt: float) -> void:
	for i in range(p_bullets.size() - 1, -1, -1):
		var b = p_bullets[i]
		var old_pos: Vector2 = b.pos
		b.age += dt
		b.life -= dt
		b.rot += b.spin * dt
		var remove_it = false
		if b.kind == "wand_laser":
			# Visual-only record: damage/slow/marks were resolved when the beam
			# was fired. It never chases, bounces, pierces or knocks.
			if b.life <= 0.0:
				p_bullets.remove_at(i)
			continue
		if b.kind == "note_core":
			b.pos += b.vel * dt
			var wall_rect: Rect2 = _room_rect(room_i).grow(-float(b.radius) * 0.45)
			if not wall_rect.has_point(b.pos):
				var wall_hit: Vector2 = Vector2(clampf(b.pos.x, wall_rect.position.x, wall_rect.end.x), clampf(b.pos.y, wall_rect.position.y, wall_rect.end.y))
				var wall_n := Vector2.ZERO
				if b.vel.x > 0.0 and b.pos.x > wall_rect.end.x:
					wall_n.x = -1.0
				elif b.vel.x < 0.0 and b.pos.x < wall_rect.position.x:
					wall_n.x = 1.0
				if b.vel.y > 0.0 and b.pos.y > wall_rect.end.y:
					wall_n.y = -1.0
				elif b.vel.y < 0.0 and b.pos.y < wall_rect.position.y:
					wall_n.y = 1.0
				if wall_n == Vector2.ZERO:
					wall_n = -b.vel.normalized()
				var after_dir: Vector2 = b.vel.normalized().bounce(wall_n).normalized()
				if after_dir.length_squared() < 0.01:
					after_dir = b.vel.normalized().rotated(PI)
				_add_ring(wall_hit, 5.0, 46.0, D.GOLD, 0.24, 2.8)
				_burst(wall_hit, D.CREAM, 12, 220.0, 0.32, 2.4)
				_flair("drum", wall_hit, after_dir.angle(), D.GOLD, 44.0, 0.24)
				for k in range(3):
					var kid_dir: Vector2 = after_dir.rotated((float(k) - 1.0) * 0.36)
					p_bullets.append({
						"kind": "note_small", "vis": "note", "pos": wall_hit + kid_dir * 22.0,
						"vel": kid_dir * 790.0, "damage": float(b.damage) * 0.42, "radius": 10.0,
						"knock": float(b.knock) * 0.55, "color": D.GOLD.lightened(0.12),
						"hit_ids": {}, "hits_left": 9999, "life": 1.8, "age": 0.0,
						"returning": false, "rot": kid_dir.angle(), "spin": 2.4, "bounces_left": 2,
					})
				_play_sfx("tick", 1.4, -8.0)
				_play_sfx("swing", 1.15, -12.0)
				remove_it = true
			elif b.life <= 0.0:
				remove_it = true
		elif b.kind == "note_small":
			b.pos += b.vel * dt
			var bounce_rect: Rect2 = _room_rect(room_i).grow(-float(b.radius) * 0.55)
			var did_bounce := false
			if (b.vel.x > 0.0 and b.pos.x > bounce_rect.end.x) or (b.vel.x < 0.0 and b.pos.x < bounce_rect.position.x):
				b.vel.x = -b.vel.x
				b.pos.x = clampf(b.pos.x, bounce_rect.position.x, bounce_rect.end.x)
				did_bounce = true
			if (b.vel.y > 0.0 and b.pos.y > bounce_rect.end.y) or (b.vel.y < 0.0 and b.pos.y < bounce_rect.position.y):
				b.vel.y = -b.vel.y
				b.pos.y = clampf(b.pos.y, bounce_rect.position.y, bounce_rect.end.y)
				did_bounce = true
			if did_bounce:
				b.bounces_left = int(b.bounces_left) - 1
				b.rot = b.vel.angle()
				b.pos += b.vel.normalized() * 3.0
				_add_ring(b.pos, 4.0, 24.0, D.GOLD, 0.16, 1.8)
				_burst(b.pos, D.GOLD, 4, 120.0, 0.2, 1.8)
				_play_sfx("tick", 1.55, -14.0)
				if int(b.bounces_left) < 0:
					remove_it = true
			if b.life <= 0.0:
				remove_it = true
		elif b.kind == "chrono":
			if not bool(b.get("returning", false)):
				if not bool(b.get("dwelling", false)):
					var wall_rect: Rect2 = _room_rect(room_i).grow(-12.0)
					var step: float = minf((b.vel as Vector2).length() * dt, maxf(float(b.get("range_left", 0.0)), 0.0))
					b.pos += (b.vel as Vector2).normalized() * step
					b["range_left"] = float(b.get("range_left", 0.0)) - step
					var reached_end: bool = float(b.range_left) <= 0.0
					if not wall_rect.has_point(b.pos):
						b.pos = Vector2(clampf(b.pos.x, wall_rect.position.x, wall_rect.end.x), clampf(b.pos.y, wall_rect.position.y, wall_rect.end.y))
						reached_end = true
					if reached_end:
						# 最远处短暂停留：装置自身高速自转；离开此格是一次独立的命中机会。
						b.dwelling = true
						b.dwell_t = 0.0
						b.range_left = 0.0
						b.vel = Vector2.ZERO
						b.hit_ids.clear()
						b.spin = 17.5
						_add_ring(b.pos, 20.0 * REWIND_SIZE, 118.0 * REWIND_SIZE, D.GUILE_COLOR.lightened(0.18), 0.38, 3.8)
						_add_ring(b.pos, 7.0 * REWIND_SIZE, 66.0 * REWIND_SIZE, D.GOLD.lightened(0.14), 0.28, 2.8)
						_burst(b.pos, D.GUILE_COLOR.lightened(0.22), 16, 250.0, 0.38, 2.6)
						_add_float(b.pos + Vector2(0.0, -34.0), "停 · 回拨", D.GOLD.lightened(0.16), 16, 0.46)
						_play_sfx("tick", 0.72, -9.0)
						for e in enemies.duplicate():
							if e.dead or e.hp <= 0.0:
								continue
							if e.pos.distance_to(b.pos) <= 102.0 * REWIND_SIZE + float(e.radius):
								e.slow_t = maxf(e.slow_t, 1.35)
								_huike_mark(e)
				else:
					b.dwell_t = float(b.get("dwell_t", 0.0)) + dt
					if float(b.dwell_t) >= float(b.get("dwell_duration", 0.36)):
						b.dwelling = false
						b.returning = true
						b.hit_ids.clear()
						b.color = D.GUILE_COLOR.lightened(0.25)
						b.spin = 13.0
						_add_ring(b.pos, 10.0 * REWIND_SIZE, 56.0 * REWIND_SIZE, D.GOLD.lightened(0.15), 0.24, 2.6)
						_play_sfx("tick", 1.06, -13.0)
			else:
				var home: Vector2 = player.pos - b.pos
				if home.length() < 30.0:
					_add_ring(player.pos, 8.0 * REWIND_SIZE, 44.0 * REWIND_SIZE, D.GUILE_COLOR.lightened(0.2), 0.2, 2.6)
					remove_it = true
				else:
					b.pos += home.normalized() * float(b.get("return_speed", 900.0)) * dt
			if float(b.get("age", 0.0)) > 3.1:
				remove_it = true
		elif b.kind == "riff":
			var turn_at: float = float(b.get("return_at", 0.42))
			if not b.returning and b.age >= turn_at:
				b.returning = true
				b.hit_ids.clear()
				if b.kind == "riff":
					b.spin = 8.8
					_add_ring(b.pos, 8.0, 50.0, b.color, 0.22, 3.0)
					_burst(b.pos, b.color, 7, 170.0, 0.28, 2.5)
					_add_float(b.pos + Vector2(0.0, -26.0), "回拍", b.color, 14, 0.46)
			if b.returning:
				var delta = player.pos - b.pos
				if delta.length() < 28.0:
					remove_it = true
				else:
					var chase_speed: float = float(b.get("return_speed", 900.0))
					b.pos += delta.normalized() * chase_speed * dt
			else:
				b.pos += b.vel * dt
			if b.age > 2.4:
				remove_it = true
			if b.kind == "riff" and (b.life <= 0.0 or not _room_rect(room_i).grow(34.0).has_point(b.pos)):
				remove_it = true
		else:
			b.pos += b.vel * dt
			if b.life <= 0.0 or not _room_rect(room_i).grow(30.0).has_point(b.pos):
				remove_it = true
		var was_bounced: bool = bool(b.get("bounced", false))
		var duet_chained: bool = false
		var twin_chained: bool = false
		if not remove_it:
			var p_hit: Dictionary = _pillar_segment_hit(old_pos, b.pos, float(b.radius))
			if not p_hit.is_empty():
				_burst(p_hit.pos, b.color, 5, 150.0, 0.24, 2.2)
				_add_ring(p_hit.pos, 4.0, 28.0, b.color.lightened(0.12), 0.2, 2.2)
				_play_sfx("tick", 1.48, -17.0)
				remove_it = true
		if not remove_it:
			for e in enemies:
				if e.dead or e.hp <= 0.0:
					continue
				if b.pos.distance_to(e.pos) > b.radius + e.radius:
					continue
				if b.hit_ids.has(e.uid):
					continue
				if b.kind == "chrono" and int(b.get("hit_counts", {}).get(e.uid, 0)) >= 2:
					continue
				b.hit_ids[e.uid] = true
				if b.kind == "chrono":
					b.hit_counts[e.uid] = int(b.hit_counts.get(e.uid, 0)) + 1
				var hit_dmg: float = float(b.damage)
				if bool(b.get("returning", false)):
					hit_dmg *= float(b.get("return_mult", 1.0))
				if b.kind == "shuriken" and int(e.get("storm_marks", 0)) > 0:
					hit_dmg *= 1.25
				if b.vis == "silkline" and player.char == 1:
					if _path_rank("white_cut") >= 1 and e.hp <= e.max_hp * 0.30:
						hit_dmg *= 1.3
					if _path_rank("white_knot") >= 3 and _in_knot(e):
						hit_dmg *= 1.3
				var dealt = _damage_enemy(e, hit_dmg, b.color, true, true)
				if dealt > 0.0:
					if b.kind == "chrono" and not e.dead and e.hp > 0.0:
						e.slow_t = maxf(e.slow_t, float(b.get("return_slow", 1.25)) if bool(b.get("returning", false)) else 0.75)
						_huike_mark(e)
					if b.kind == "twin" and player.char == 4:
						b["hit_any"] = true
						_handle_twin_hit(e, b, hit_dmg)
					var dir = (e.pos - b.pos).normalized()
					if dir.length_squared() < 0.01:
						dir = Vector2.from_angle(b.rot)
					_knock(e, dir, b.knock)
					_burst(e.pos, b.color, 3, 110.0, 0.24, 2.0)
					if b.kind == "drumwave" and player.char == 0:
						if bool(b.get("heavy", false)) and not bool(b.get("heavy_done", false)):
							b.heavy_done = true
							_knock(e, dir, float(b.knock) * 0.35)
							_apply_stun(e, 0.35)
							_add_float(e.pos + Vector2(0.0, -e.radius - 24.0), "重音！", D.GOLD, 18, 0.58)
							_heavy_echo(e, hit_dmg, dir)
						if _path_rank("ati_tempo") >= 1:
							_add_rhythm(1)
					if b.vis == "silkline" and player.char == 1:
						var was_slowed: bool = e.slow_t > 0.0 and not e.dead
						if _path_rank("white_needle") >= 1:
							e.slow_t = maxf(e.slow_t, 1.1 if _path_rank("white_needle") >= 2 else 0.6)
						if was_slowed and _path_rank("white_knot") >= 1:
							player.dash_cd = maxf(0.0, player.dash_cd - 0.35)
						if was_slowed and _path_rank("white_knot") >= 2 and not bool(b.get("knot_proc", false)) and not e.dead:
							b.knot_proc = true
							_spawn_knot(e.pos, hit_dmg)
						if _path_rank("white_needle") >= 2 and int(b.get("needle_speedups", 0)) < 3:
							b.needle_speedups = int(b.get("needle_speedups", 0)) + 1
							b.vel *= 1.16
						if _path_rank("white_needle") >= 3 and int(b.get("chains_done", 0)) < 1:
							var nt: Dictionary = _nearest_unhit(b, e)
							if not nt.is_empty():
								var nd: Vector2 = (nt.pos - e.pos).normalized()
								b.chains_done = 1
								b.hit_ids.erase(e.uid)
								b.damage = hit_dmg * 0.6
								b.vel = nd * maxf(620.0, b.vel.length())
								b.rot = nd.angle()
								b.hits_left = maxi(int(b.hits_left), 1)
								b.color = D.CREAM
								_add_ring(e.pos, 6.0, 36.0, D.CREAM, 0.2, 2.4)
					if b.kind == "cubebolt" and player.char == 2:
						var is_small: bool = bool(b.get("small_cube", false))
						if _path_rank("xiang_weight") >= 1 and (not is_small or _path_rank("xiang_fan") >= 3):
							e.crush_stacks = int(e.get("crush_stacks", 0)) + 1
							if int(e.crush_stacks) >= 3 and not e.dead:
								e.crush_stacks = 0
								var crush_dmg: float = hit_dmg * 0.6
								_damage_enemy(e, crush_dmg, D.POISE_COLOR, false, false)
								_apply_stun(e, 0.35)
								_add_float(e.pos + Vector2(0.0, -e.radius - 26.0), "压场！", D.POISE_COLOR, 18, 0.62)
								_add_ring(e.pos, 10.0, 104.0, D.POISE_COLOR, 0.28, 3.6)
								if _path_rank("xiang_weight") >= 2:
									for other in enemies.duplicate():
										if other.dead or other.hp <= 0.0 or other.uid == e.uid:
											continue
										if other.pos.distance_to(e.pos) <= 128.0 + other.radius:
											_damage_enemy(other, crush_dmg * 0.55, D.POISE_COLOR, false, false)
											_knock(other, (other.pos - e.pos).normalized(), 230.0)
											other.slow_t = maxf(other.slow_t, 0.8)
								if _path_rank("xiang_weight") >= 3:
									var missing_hp: float = maxf(0.0, float(player.max_hp) - float(player.hp))
									if missing_hp > 0.0:
										_heal(minf(6.0, missing_hp * 0.04))
									player.dash_cd = 0.0
						if is_small and _path_rank("xiang_fan") >= 2 and not bool(b.get("cube_chain", false)):
							var nx: Dictionary = _nearest_unhit(b, e)
							if not nx.is_empty():
								var nd2: Vector2 = (nx.pos - e.pos).normalized()
								b.cube_chain = true
								b.hit_ids.erase(e.uid)
								b.damage = hit_dmg * 0.5
								b.vel = nd2 * maxf(640.0, b.vel.length())
								b.rot = nd2.angle()
								b.hits_left = maxi(int(b.hits_left), 1)
								_add_ring(e.pos, 5.0, 32.0, D.GOLD, 0.18, 2.2)
					if b.kind == "shuriken":
						_flair("thunder_spark", e.pos, fx_rng.randf_range(0.0, TAU), b.color, float(e.radius) + 25.0, 0.22)
						_burst(e.pos, D.GUILE_COLOR.lightened(0.25), 6, 200.0, 0.3, 2.4)
						_add_ring(e.pos, 5.0, float(e.radius) + 34.0, b.color, 0.18, 2.4)
					elif player.char == 3 and b.kind != "jz_finish":
						# 雷签只由普通攻击（扇形鼓槌或远程武器）叠层。
						_apply_storm_mark(e)
					if b.kind == "duet":
						_burst(e.pos, D.CREAM, 7, 210.0, 0.3, 2.5)
						_add_ring(e.pos, 6.0, float(e.radius) + 32.0, b.color, 0.22, 2.6)
					elif b.kind == "fusillade":
						_burst(e.pos, b.color.lightened(0.12), 3, 135.0, 0.24, 2.0)
					if bool(b.get("returning", false)):
						var slow_for: float = float(b.get("return_slow", 0.0))
						if slow_for > 0.0:
							e.slow_t = maxf(e.slow_t, slow_for)
						if b.kind == "riff":
							_add_ring(e.pos, 8.0, 46.0, b.color, 0.18, 2.5)
					_play_sfx("hit", 0.98 + fx_rng.randf_range(-0.08, 0.08), -8.0)
					if b.kind == "duet" and not was_bounced:
						# 一箭双簧's own two-beat bounce stays independent of the new paths.
						var max_chains: int = 2
						var chains_done: int = int(b.get("chains_done", 0))
						if chains_done < max_chains - 1:
							var next_e: Dictionary = _duet_next_target(e, b.hit_ids)
							if not next_e.is_empty():
								if not b.has("duet_base"):
									b["duet_base"] = float(b.damage)
								var bounce_dir: Vector2 = (next_e.pos - b.pos).normalized()
								if bounce_dir.length_squared() < 0.01:
									bounce_dir = Vector2.from_angle(b.rot)
								b.bounced = true
								duet_chained = true
								b.chains_done = chains_done + 1
								b.damage = float(b.duet_base) * 1.55 * pow(0.85, float(chains_done))
								b.vel = bounce_dir * 1140.0
								b.rot = bounce_dir.angle()
								b.hits_left = 1
								b.life = maxf(float(b.life), 0.46)
								b.color = D.CHARS[4].accent.lightened(0.15)
								var beat_name: String = "头彩！" if chains_done == 0 else "双响！"
								_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), beat_name, D.CREAM, 17, 0.55, 30.0)
								_add_ring(e.pos, 12.0, float(e.radius) + 52.0, D.CREAM, 0.24, 3.0)
								_burst(e.pos, D.CHARS[4].color, 11, 250.0, 0.3, 2.5)
								_play_sfx("tick", 1.46, -7.0)
				if b.kind == "duet":
					if not duet_chained:
						b.hits_left = -1
						remove_it = true
						break
				elif b.kind != "riff":
					b.hits_left -= 1
					if b.hits_left < 0:
						remove_it = true
						break
		if remove_it:
			if b.kind == "twin" and player.char == 4 and bool(b.get("streak_required", false)) and not bool(b.get("hit_any", false)) and int(b.get("volley_seq", -1)) == int(player.get("twin_volley_seq", -2)):
				player.streak = 0
			p_bullets.remove_at(i)


# ---------- thread snare, trapdoor zones & the moving curtain gate ----------
func _update_waves(dt: float) -> void:
	for i in range(waves.size() - 1, -1, -1):
		var w = waves[i]
		var dir: Vector2 = w.dir
		var reach_side: float = float(w.half_len)
		var half_width: float = float(w.width) * 0.5
		w.age += dt
		w.life -= dt
		w.pos += dir * float(w.speed) * dt
		for e in enemies:
			if e.dead or e.hp <= 0.0 or w.hit_ids.has(e.uid):
				continue
			var delta: Vector2 = e.pos - w.pos
			if absf(delta.dot(dir)) <= half_width + e.radius and absf(delta.x * dir.y - delta.y * dir.x) <= reach_side + e.radius:
				w.hit_ids[e.uid] = true
				if _damage_enemy(e, w.damage, w.color, false, false) > 0.0:
					_knock(e, dir, float(w.knock))
					_apply_stun(e, float(w.stun))
					_burst(e.pos, D.GOLD, 14, 320.0, 0.48, 3.2)
					_add_ring(e.pos, 14.0, 92.0, D.GOLD, 0.28, 3.6)
					_add_float(e.pos + Vector2(0.0, -e.radius - 24.0), "落闸", D.GOLD, 18, 0.72)
					_play_sfx("hit", 0.72, -4.0)
		for bi in range(e_bullets.size() - 1, -1, -1):
			var shot = e_bullets[bi]
			var bd: Vector2 = shot.pos - w.pos
			if absf(bd.dot(dir)) <= half_width + float(shot.radius) and absf(bd.x * dir.y - bd.y * dir.x) <= reach_side + float(shot.radius):
				_burst(shot.pos, w.color, 4, 170.0, 0.28, 2.5)
				e_bullets.remove_at(bi)
		w.fx_t -= dt
		if w.fx_t <= 0.0:
			w.fx_t = 0.05
			var side_vec: Vector2 = Vector2(-dir.y, dir.x)
			var spark_pos: Vector2 = w.pos + side_vec * fx_rng.randf_range(-reach_side, reach_side) + dir * fx_rng.randf_range(-half_width, half_width)
			_burst(spark_pos, D.GOLD, 2, 150.0, 0.34, 2.4)
		if w.life <= 0.0:
			waves.remove_at(i)


func _update_zones(dt: float) -> void:
	for i in range(zones.size() - 1, -1, -1):
		var z = zones[i]
		z.spin += dt
		if z.kind == "hk_field":
			_update_hk_field(z, dt)
			if z.life <= 0.0:
				zones.remove_at(i)
			continue
		if z.kind == "jz_wake" or z.kind == "jz_cloud":
			z.life -= dt
			z.tick -= dt
			z.age = float(z.get("age", 0.0)) + dt
			if z.kind == "jz_wake":
				z.pos += Vector2(0.0, float(z.get("side", 1.0)) * 6.0 * dt)
				z.spin += dt * 1.4
			else:
				z.spin += dt * 0.6
			if z.tick <= 0.0 and z.life > 0.0:
				z.tick = z.tick_rate
				var storm_hits: int = 0
				for e in enemies.duplicate():
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) > float(z.radius) + float(e.radius):
						continue
					_damage_enemy(e, float(z.dmg), D.GUILE_COLOR.lightened(0.2), false, false)
					if e.dead or e.hp <= 0.0:
						continue
					storm_hits += 1
					if z.kind == "jz_cloud":
						_apply_storm_mark(e, true)
					elif not z.marked.has(e.uid):
						z.marked[e.uid] = true
						_apply_storm_mark(e, true)
				if storm_hits > 0:
					_flair("jz_wake_pulse" if z.kind == "jz_wake" else "jz_cloud_tick", z.pos, z.spin, D.GUILE_COLOR.lightened(0.27), float(z.radius), 0.24)
					_burst(z.pos, D.GUILE_COLOR.lightened(0.28), 5 if z.kind == "jz_wake" else 11, 150.0 if z.kind == "jz_wake" else 250.0, 0.26, 2.0)
					if fx_rng.randf() < 0.5:
						_play_sfx("raw_zap", 1.3 + fx_rng.randf_range(-0.12, 0.12), -19.0 if z.kind == "jz_wake" else -15.0)
			if z.life <= 0.0:
				zones.remove_at(i)
		elif z.kind == "petal_screen":
			z.life -= dt
			z.tick -= dt
			z.spin += dt * 1.6
			if z.tick <= 0.0 and z.life > 0.0:
				z.tick = z.tick_rate
				var screen_hits: int = 0
				for e in enemies.duplicate():
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) <= float(z.radius) + e.radius:
						_damage_enemy(e, float(z.dmg), z.color.lightened(0.15), false, false)
						if not e.dead and e.hp > 0.0:
							e.slow_t = maxf(e.slow_t, float(z.get("slow", 0.9)))
							screen_hits += 1
				var cleared_cloth: int = 0
				for bi in range(e_bullets.size() - 1, -1, -1):
					if e_bullets[bi].pos.distance_to(z.pos) <= float(z.radius) + float(e_bullets[bi].radius) * 0.5:
						_burst(e_bullets[bi].pos, D.CREAM, 4, 170.0, 0.24, 2.2)
						e_bullets.remove_at(bi)
						cleared_cloth += 1
				if screen_hits > 0 or cleared_cloth > 0:
					_play_sfx("cloth", 1.3 + fx_rng.randf_range(-0.08, 0.08), -17.0)
			if z.life <= 0.0:
				_burst(z.pos, z.color.lightened(0.1), 14, 230.0, 0.35, 2.4)
				_add_ring(z.pos, 24.0, float(z.radius) + 4.0, D.CREAM, 0.24, 2.4)
				zones.remove_at(i)
		elif z.kind == "luck_payoff":
			z.life -= dt
			if z.life <= 0.0:
				zones.remove_at(i)
				var payoff_col: Color = D.GOLD
				var payoff_dmg: float = _weapon_damage(_weapon()) * 0.95
				for e in enemies.duplicate():
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) <= float(z.radius) + e.radius:
						_damage_enemy(e, payoff_dmg, payoff_col, false, false)
						if e.dead or e.hp <= 0.0:
							continue
						var pdir: Vector2 = (e.pos - z.pos).normalized()
						if pdir.length_squared() < 0.01:
							pdir = Vector2.UP
						_knock(e, pdir, 330.0)
						_burst(e.pos, D.CREAM, 9, 230.0, 0.32, 2.5)
				_add_ring(z.pos, 14.0, float(z.radius) + 26.0, payoff_col, 0.34, 4.2)
				_add_ring(z.pos, 6.0, float(z.radius) * 0.62, D.CREAM, 0.23, 2.8)
				_burst(z.pos, D.GOLD, 30, 380.0, 0.48, 3.0)
				_flair("twin_finale_boom", z.pos, z.spin, D.CREAM, float(z.radius) + 18.0, 0.46)
				screen_flash = maxf(screen_flash, 0.42)
				flash_color = D.GOLD
				_play_sfx("firework", 0.72, -3.0)
				camera_shake = maxf(camera_shake, 0.09)
		elif z.kind == "thread":
			z.life -= dt
			z.tick -= dt
			if z.tick <= 0.0 and z.life > 0.0:
				z.tick = z.tick_rate
				var dmg = 9.5 * _skill_power()
				for e in enemies:
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) <= z.radius + e.radius:
						_damage_enemy(e, dmg, z.color, false, false)
						e.slow_t = maxf(e.slow_t, 0.36)
				_play_sfx("tick", 1.15, -15.0)
			if z.life <= 0.0:
				zones.remove_at(i)
		elif z.kind == "confetti":
			z.life -= dt
			z.tick -= dt
			if z.tick <= 0.0 and z.life > 0.0:
				z.tick = z.tick_rate
				if bool(z.get("hostile", false)):
					# 发条舞姬的彩屑雨：只伤玩家，不替玩家清弹或伤其他敌人。
					var hurt: bool = false
					if player.pos.distance_to(z.pos) <= float(z.radius) + float(player.radius) * 0.42:
						if _damage_player(float(z.get("dmg", 6.0)), z.pos):
							hurt = true
							player.silk_slow_t = maxf(float(player.get("silk_slow_t", 0.0)), 0.22)
					var enemy_sprinkle: Vector2 = Vector2(fx_rng.randf_range(-58.0, 58.0), fx_rng.randf_range(-40.0, 40.0))
					_burst(z.pos + enemy_sprinkle, z.color if hurt else D.CREAM, 2, 95.0, 0.28, 1.8)
					if hurt:
						_play_sfx("tick", 1.18, -15.0)
					if z.life <= 0.0:
						zones.remove_at(i)
					continue
				var rain_dmg: float = 8.0
				var hit_count: int = 0
				for e in enemies.duplicate():
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) <= z.radius + e.radius:
						_damage_enemy(e, rain_dmg, z.color, false, false)
						e.slow_t = maxf(e.slow_t, float(z.get("slow", 0.48)))
						hit_count += 1
				# One hostile shot is washed out per beat; it gives the rain a
				# defensive use without deleting an entire bullet pattern.
				var cleared: int = 0
				var clear_cap: int = 1
				for bi in range(e_bullets.size() - 1, -1, -1):
					if e_bullets[bi].pos.distance_to(z.pos) <= z.radius and cleared < clear_cap:
						_burst(e_bullets[bi].pos, D.CREAM, 4, 160.0, 0.25, 2.2)
						e_bullets.remove_at(bi)
						hit_count += 1
						cleared += 1
				if hit_count > 0:
					_play_sfx("tick", 1.18, -15.0)
				var sprinkle: Vector2 = Vector2(fx_rng.randf_range(-62.0, 62.0), fx_rng.randf_range(-46.0, 46.0))
				_burst(z.pos + sprinkle, z.color if hit_count > 0 else D.CREAM, 2, 95.0, 0.28, 1.8)
			if z.life <= 0.0:
				zones.remove_at(i)
		elif z.kind == "silk":
			z.life -= dt
			z.spin += dt * 1.35
			z.tick -= dt
			if z.life > 0.0 and player.pos.distance_to(z.pos) <= float(z.radius) + float(player.radius) * 0.38:
				player.silk_slow_t = maxf(float(player.get("silk_slow_t", 0.0)), 0.24)
				if z.tick <= 0.0:
					z.tick = z.tick_rate
					if _damage_player(float(z.power), z.pos):
						_add_float(player.pos + Vector2(0.0, -34.0), "缠丝", z.color.lightened(0.18), 13, 0.48)
			if z.life <= 0.0:
				zones.remove_at(i)
		elif z.kind == "knot":
			z.life -= dt
			z.tick -= dt
			if z.tick <= 0.0 and z.life > 0.0:
				z.tick = z.tick_rate
				for e in enemies:
					if e.dead or e.hp <= 0.0:
						continue
					if e.pos.distance_to(z.pos) <= float(z.radius) + e.radius:
						_damage_enemy(e, float(z.power), z.color, false, false)
						e.slow_t = maxf(e.slow_t, 0.7)
				_add_ring(z.pos, 10.0, float(z.radius) + 8.0, z.color, 0.2, 2.0)
				_play_sfx("thread", 1.25, -15.0)
			if z.life <= 0.0:
				zones.remove_at(i)
		else:
			z.life -= dt
			if not z.triggered and z.life <= 0.0:
				z.triggered = true
				z.life = 0.34
				z["burst_age"] = 0.0
				_trigger_trap(z)
			elif z.triggered:
				z["burst_age"] = float(z.get("burst_age", 0.0)) + dt
				if z.life <= 0.0:
					zones.remove_at(i)


func _trigger_trap(z: Dictionary) -> void:
	var power: float = float(z.get("power", 1.0))
	var color: Color = z.get("color", D.GOLD)
	var dmg = (30.0 + _weapon_damage(_weapon()) * 0.5) * _skill_power() * power
	var kick: float = float(z.get("kick", 520.0))
	var stun_for: float = float(z.get("stun", 0.65))
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		if e.pos.distance_to(z.pos) <= z.radius + e.radius:
			var dir = (e.pos - z.pos).normalized()
			if dir.length_squared() < 0.01:
				dir = Vector2.UP
			_damage_enemy(e, dmg, color, false, false)
			_knock(e, dir, kick)
			_apply_stun(e, stun_for)
	_add_ring(z.pos, 24.0, z.radius + 36.0, color, 0.32, 4.2)
	_burst(z.pos, color, 27 if power < 1.5 else 44, 390.0, 0.56, 3.3)
	if power >= 1.5:
		_add_ring(z.pos, 24.0, z.radius * 1.26, D.CREAM, 0.52, 6.0)
		_flair("finale", z.pos, anim_time, D.GOLD.lightened(0.15), z.radius + 48.0, 0.58)
	screen_flash = 0.85
	flash_color = color
	_play_sfx("beat", 0.84, 0.0)
	_play_sfx("hit", 0.82, -5.0)


# ---------- transient effects ----------
func _add_float(pos: Vector2, text: String, color: Color, size: int = 15, life: float = 0.8, vy: float = 42.0) -> void:
	if not bool(profile.settings.get("damage_numbers", true)) and (text.is_valid_int() or text.begins_with("+")):
		return
	floaters.append({"pos": pos, "text": text, "color": color, "size": size, "life": life, "max_life": life, "vy": vy})


func _add_ring(pos: Vector2, r0: float, r1: float, color: Color, life: float = 0.35, width: float = 3.0) -> void:
	rings.append({"pos": pos, "r0": r0, "r1": r1, "color": color, "life": life, "max_life": life, "width": width})


func _add_slash(pos: Vector2, ang: float, reach: float, arc: float, color: Color, life: float = 0.16) -> void:
	slashes.append({"pos": pos, "ang": ang, "range": reach, "arc": arc, "color": color, "life": life, "max_life": life})


func _burst(pos: Vector2, color: Color, count: int = 8, speed: float = 180.0, life: float = 0.45, size: float = 3.2) -> void:
	for i in range(count):
		var a = fx_rng.randf_range(0.0, TAU)
		var spd = speed * fx_rng.randf_range(0.25, 1.0)
		particles.append({
			"pos": pos + Vector2.from_angle(a) * fx_rng.randf_range(0.0, 8.0),
			"vel": Vector2.from_angle(a) * spd, "life": life * fx_rng.randf_range(0.65, 1.1),
			"max_life": life, "color": color, "size": size * fx_rng.randf_range(0.6, 1.25),
			"gravity": 80.0, "drag": 2.2,
		})


func _flair(kind: String, pos: Vector2, ang: float, color: Color, radius: float = 70.0, life: float = 0.4) -> void:
	flairs.append({"kind": kind, "pos": pos, "ang": ang, "color": color, "radius": radius,
		"life": life, "max_life": life})


func _update_effects(dt: float) -> void:
	for i in range(rings.size() - 1, -1, -1):
		rings[i].life -= dt
		if rings[i].life <= 0.0:
			rings.remove_at(i)
	for i in range(slashes.size() - 1, -1, -1):
		slashes[i].life -= dt
		if slashes[i].life <= 0.0:
			slashes.remove_at(i)
	for i in range(floaters.size() - 1, -1, -1):
		var f = floaters[i]
		f.life -= dt
		f.pos.y -= f.vy * dt
		if f.life <= 0.0:
			floaters.remove_at(i)
	for i in range(flairs.size() - 1, -1, -1):
		flairs[i].life -= dt
		if flairs[i].life <= 0.0:
			flairs.remove_at(i)
	for i in range(particles.size() - 1, -1, -1):
		var p = particles[i]
		p.life -= dt
		if p.life <= 0.0:
			particles.remove_at(i)
			continue
		p.vel.y += p.gravity * dt
		p.vel *= maxf(0.0, 1.0 - p.drag * dt)
		p.pos += p.vel * dt


# ---------- drawing primitives ----------
func _alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


func _fill_round(rect: Rect2, color: Color, radius: int = 12, border: Color = Color(0, 0, 0, 0), border_w: int = 1) -> void:
	ui_style.bg_color = color
	ui_style.corner_radius_top_left = radius
	ui_style.corner_radius_top_right = radius
	ui_style.corner_radius_bottom_left = radius
	ui_style.corner_radius_bottom_right = radius
	var bw = border_w if border.a > 0.0 else 0
	ui_style.border_width_left = bw
	ui_style.border_width_right = bw
	ui_style.border_width_top = bw
	ui_style.border_width_bottom = bw
	ui_style.border_color = border
	draw_style_box(ui_style, rect)


func _txt(font: Font, pos: Vector2, text: String, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(font, pos, text, align, width, size, color)


func _tw(font: Font, text: String, size: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _center(font: Font, text: String, cx: float, y: float, size: int, color: Color) -> void:
	var w = _tw(font, text, size)
	draw_string(font, Vector2(cx - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _center_shadow(font: Font, text: String, cx: float, y: float, size: int, color: Color, shadow: Color = Color("#070710")) -> void:
	var w = _tw(font, text, size)
	draw_string(font, Vector2(cx - w * 0.5 + 3.0, y + 4.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, shadow)
	draw_string(font, Vector2(cx - w * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _center_block(font: Font, text: String, cx: float, base_y: float, size: int, color: Color, line_h: float) -> void:
	var lines = text.split("\n")
	for i in range(lines.size()):
		_center(font, lines[i], cx, base_y + i * line_h, size, color)


func _left_block(font: Font, text: String, x: float, base_y: float, size: int, color: Color, line_h: float) -> void:
	var lines = text.split("\n")
	for i in range(lines.size()):
		_txt(font, Vector2(x, base_y + i * line_h), lines[i], size, color)


func _oval_pts(center: Vector2, rx: float, ry: float, rot: float = 0.0, n: int = 24) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(n):
		var a = TAU * float(i) / float(n)
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	return pts


func _oval(center: Vector2, rx: float, ry: float, color: Color, rot: float = 0.0) -> void:
	draw_colored_polygon(_oval_pts(center, rx, ry, rot), color)


func _poly(points: Array, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array(points), color)


func _polyline(points: Array, color: Color, width: float = 2.0, closed: bool = false) -> void:
	var pts = PackedVector2Array(points)
	if closed and pts.size() > 1:
		pts.append(pts[0])
	draw_polyline(pts, color, width, true)


func _keycap(x: float, y: float, label: String, size: int = 12, color: Color = D.CREAM) -> float:
	var w = maxf(30.0, _tw(f_mono, label, size) + 16.0)
	_fill_round(Rect2(x, y, w, 24.0), _alpha(color, 0.12), 6, _alpha(color, 0.5), 1)
	_center(f_mono, label, x + w * 0.5, y + 16.5, size, color)
	return w


func _draw_shadow(pos: Vector2, radius: float, alpha: float = 0.3) -> void:
	draw_set_transform(pos + Vector2(0.0, radius * 0.52), 0.0, Vector2(1.0, 0.36))
	draw_circle(Vector2.ZERO, radius * 1.12, Color(0.02, 0.02, 0.05, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ---------- main draw entry ----------
func _draw() -> void:
	if state == STATE_MENU:
		ui.draw_title()
	elif state == STATE_LOBBY:
		ui.draw_lobby_scene()
		if stats_open:
			ui.draw_lobby_stats()
		elif lobby_panel != "":
			ui.draw_lobby_panel()
	elif state == STATE_SETTINGS:
		ui.draw_settings()
	else:
		_draw_world_fx_3d()
		if portal_active:
			_draw_portal()
		ui.draw_hud()
		match state:
			STATE_REWARD:
				ui.draw_reward()
			STATE_CURTAIN:
				ui.draw_curtain()
			STATE_PAUSE:
				ui.draw_pause()
			STATE_DEAD:
				ui.draw_dead()
			STATE_VICTORY:
				ui.draw_victory()
		if state == STATE_PLAY:
			if stats_open:
				ui.draw_stats_panel()
			elif map_open:
				ui.draw_big_map_graph()
			else:
				_draw_reticle()
				_draw_hit_chain()
				if room_i == 0 and not room_active:
					ui.draw_rest_prompt()
			if pending_clear_reward:
				_draw_clear_banner()
	if run_loading > 0.0 and not is_instance_valid(loading_overlay):
		_draw_run_loading()


func _draw_run_loading() -> void:
	var p: float = clampf(run_loading / loading_total, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 1280, 720), Color("#080a12"))
	var nf = D.FLOORS[_night_index_at(_loading_target_act())]
	_center(f_display, "正在转场" if loading_next_floor else "正在上台", 640.0, 286.0, 46, D.CREAM)
	var nlabel := D.night_label(_loading_target_act())
	_center(f_sans, "%s  ·  %s" % [nlabel, nf.title], 640.0, 348.0, 22, D.GOLD)
	if nf.has("tagline"):
		_center(f_sans, String(nf.tagline), 640.0, 390.0, 15, D.MUTED)
	_center(f_sans, "时间  %s    ·    难度  本轮统一" % _fmt_time(float(run_stats.get("time", 0.0))), 640.0, 412.0, 14, D.CREAM)
	draw_rect(Rect2(390.0, 424.0, 500.0, 6.0), Color("#2b2535"))
	draw_rect(Rect2(390.0, 424.0, 500.0 * p, 6.0), D.GOLD)
	_center(f_mono, "%d%%" % int(p * 100.0), 640.0, 462.0, 13, D.MUTED)


func _draw_clear_banner() -> void:
	var a: float = clampf(clear_wait / 0.18, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.025, 0.04, 0.28 * a))
	draw_rect(Rect2(360.0, 278.0, 560.0, 132.0), Color(0.035, 0.043, 0.075, 0.96 * a))
	draw_line(Vector2(400.0, 302.0), Vector2(880.0, 302.0), _alpha(D.GOLD, 0.8 * a), 1.0)
	_center(f_display, "演 毕", 640.0, 344.0, 44, _alpha(D.CREAM, a))
	_center(f_sans, "本场肃清  ·  下一场奖励即将开场", 640.0, 386.0, 14, _alpha(D.GOLD, a))


func _draw_portal() -> void:
	if diorama == null:
		return
	var pulse: float = 0.5 + 0.5 * sin(anim_time * 4.2)
	var c1: Color = D.GOLD if not portal_done else D.GUILE_COLOR
	# The gate itself is modelled in 3D by diorama (spiked brass dais and
	# ascending light rings). Only its readable prompt remains as UI here.
	var top: Vector2 = diorama.screen_of(portal_pos, 2.13 + pulse * 0.12)
	_center(f_sans, "按 E  " + ("谢幕" if portal_done else "前往下一夜"), top.x, top.y, 17, D.CREAM)
	if player.pos.distance_to(portal_pos) <= 76.0:
		_center(f_sans, "站上传送门并按 E", top.x, top.y - 23.0, 12, c1)


# ---------- projected effects over the 3D stage ----------
func _ring3(center: Vector2, radius: float, segments: int = 32, h: float = 0.045) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments + 1):
		var ang := TAU * float(i) / float(segments)
		pts.append(diorama.screen_of(center + Vector2.from_angle(ang) * radius, h))
	return pts


func _draw_world_fx_3d() -> void:
	if diorama == null or state == STATE_MENU:
		return
	for wv in waves:
		# A rolling iron gate: a translucent band, a bright front line, and
		# short upright light strips that make the direction obvious.
		var wdir: Vector2 = wv.dir
		var wside: Vector2 = Vector2(-wdir.y, wdir.x)
		var wl: float = float(wv.half_len)
		var wa: Vector2 = diorama.screen_of(wv.pos - wside * wl, 0.08)
		var wb: Vector2 = diorama.screen_of(wv.pos + wside * wl, 0.08)
		var wfade: float = clampf(float(wv.life) * 2.8, 0.0, 1.0)
		draw_line(wa, wb, _alpha(wv.color, 0.16 * wfade), maxf(2.0, float(wv.width) * 0.48), true)
		draw_line(wa, wb, _alpha(wv.color, 0.38 * wfade), maxf(2.0, float(wv.width) * 0.18), true)
		draw_line(wa, wb, _alpha(D.CREAM, 0.88 * wfade), 2.8, true)
		for k in range(-8, 9):
			var foot: Vector2 = wv.pos + wside * (wl * float(k) / 8.0) - wdir * float(wv.width) * 0.36
			var head: Vector2 = foot + wdir * float(wv.width) * 0.8
			draw_line(diorama.screen_of(foot, 0.05), diorama.screen_of(head, 0.15), _alpha(D.CREAM, 0.45 * wfade), 1.6, true)
	for z in zones:
		if z.kind == "thread":
			_draw_web_3d(z.pos, z.radius, z.color, 0.88 * clampf(z.life * 4.0, 0.0, 1.0), z.spin * 0.38)
		elif z.kind == "confetti":
			_draw_confetti_rain_3d(z)
		elif z.kind == "silk":
			_draw_web_3d(z.pos, z.radius, z.color, clampf(float(z.life) * 4.0, 0.0, 1.0), z.spin)
		elif z.kind == "knot":
			_draw_web_3d(z.pos, z.radius, z.color, 0.8 * clampf(float(z.life) * 4.0, 0.0, 1.0), z.spin)
	if state == STATE_PLAY and not player.is_empty() and player.alive:
		_draw_jingzhe_fx()
		if player.char == 4:
			_draw_feiling_fx()
		elif player.char == 5:
			_draw_huike_fx()
		_draw_weapon_fx_3d()
	for fl in flairs:
		_draw_flair_3d(fl)
	for r in rings:
		var k = 1.0 - clampf(r.life / r.max_life, 0.0, 1.0)
		var radius = lerpf(r.r0, r.r1, 1.0 - pow(1.0 - k, 2.0))
		var a = clampf(r.life / r.max_life, 0.0, 1.0)
		var pts := _ring3(r.pos, radius, 32)
		draw_polyline(pts, _alpha(r.color, a * 0.9), maxf(1.0, r.width * (0.4 + a * 0.6)), true)
	for s in slashes:
		var a2 = clampf(s.life / s.max_life, 0.0, 1.0)
		var a0 = s.ang - s.arc * 0.5
		var a1 = s.ang + s.arc * 0.5
		var wedge := PackedVector2Array([diorama.screen_of(s.pos, 0.08)])
		for j in range(13):
			wedge.append(diorama.screen_of(s.pos + Vector2.from_angle(lerpf(a0, a1, float(j) / 12.0)) * s.range, 0.08))
		draw_colored_polygon(wedge, _alpha(s.color, a2 * 0.14))
		var rim := PackedVector2Array()
		var inner := PackedVector2Array()
		for j in range(13):
			var ang = lerpf(a0, a1, float(j) / 12.0)
			rim.append(diorama.screen_of(s.pos + Vector2.from_angle(ang) * s.range, 0.09))
			inner.append(diorama.screen_of(s.pos + Vector2.from_angle(ang) * s.range * 0.72, 0.09))
		draw_polyline(rim, _alpha(s.color, a2 * 0.95), 3.0 + 3.0 * a2, true)
		draw_polyline(inner, _alpha(s.color, a2 * 0.35), 1.6, true)
	for p in particles:
		var pa = clampf(p.life / p.max_life, 0.0, 1.0)
		var sp = diorama.screen_of(p.pos, maxf(0.08, float(p.size) * 0.016))
		draw_circle(sp, maxf(0.8, float(p.size) * (0.4 + pa * 0.6)), _alpha(p.color, 0.9 * pa))
	for fl in floaters:
		var fa = clampf(fl.life / fl.max_life, 0.0, 1.0)
		var fsize = int(fl.size)
		var ff = f_display if fsize >= 18 else f_sans
		var w = _tw(ff, fl.text, fsize)
		var base = diorama.screen_of(fl.pos + Vector2(0.0, 8.0), 0.2)
		var fp = Vector2(base.x - w * 0.5, base.y)
		draw_string(ff, fp + Vector2(1.2, 1.5), fl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.03, 0.02, 0.05, minf(0.72, fa * 1.2)))
		draw_string(ff, fp, fl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, _alpha(fl.color, minf(1.0, fa * 1.6)))
	if state == STATE_PLAY and not player.is_empty() and player.alive and player.skill_cd <= 0.0:
		if player.char == 1:
			_draw_cast_preview_3d(D.CHARS[1].accent, 225.0, 86.0)
		elif player.char == 2:
			_draw_cast_preview_3d(D.GOLD, 195.0, 86.0)
	_draw_enemy_feedback_3d()
	if screen_flash > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), _alpha(flash_color, minf(0.16, screen_flash * 0.06)))


func _draw_enemy_feedback_3d() -> void:
	# 提词鬼与垂丝吊伶不使用贴地直条：一个在半空打起电弧，一个在指掌间卷丝。
	# 吊伶只在实际出钩的瞬间画出真正够到人的软鞭丝，预览期不提前泄露整段路。
	if diorama == null or state != STATE_PLAY:
		return
	for e in enemies:
		if bool(e.get("dead", false)) or float(e.get("spawn_t", 0.0)) > 0.0:
			continue
		var kind := String(e.kind)
		if kind == "prompter" and String(e.ai) == "focus":
			_draw_prompt_arcs_3d(e)
		elif kind == "silkpull":
			if String(e.ai) == "aim":
				_draw_silk_wind_3d(e)
			elif String(e.ai) == "hook":
				_draw_silk_whip_3d(e)


func _draw_prompt_arcs_3d(e: Dictionary) -> void:
	var tid := int(e.get("shield_target_uid", -1))
	var target := {}
	for other in enemies:
		if int(other.uid) == tid and not bool(other.get("dead", false)):
			target = other
			break
	if target.is_empty() or (target.pos as Vector2).distance_squared_to(e.pos as Vector2) < 4.0:
		return
	var span: Vector2 = (target.pos as Vector2) - (e.pos as Vector2)
	var k: float = 1.0 - clampf(float(e.ai_t) / 0.42, 0.0, 1.0)
	var grow: float = smoothstep(0.0, 1.0, clampf(k * 1.7, 0.0, 1.0))
	var from: Vector2 = diorama.screen_of(e.pos + span.normalized() * float(e.radius) * 0.2, 0.68)
	var at_target: Vector2 = diorama.screen_of(target.pos, 0.76)
	var to: Vector2 = from.lerp(at_target, grow)
	var axis: Vector2 = (to - from).normalized()
	if axis.length_squared() < 0.5:
		return
	var normal := Vector2(-axis.y, axis.x)
	var frame: float = floor(anim_time * 28.0)
	var uidf := float(int(e.uid))
	# 一层淡紫辉光托住两条交错的抖动电弧；外紫、内金，像扯亮一盏提词灯。
	draw_line(from, to, _alpha(Color("#8d86ff"), 0.16 * grow), 11.0, true)
	_draw_screen_bolt(from, to, frame * 1.713 + uidf * 0.37 + 1.3, Color("#c9b4ff"), 0.88, 2.25)
	_draw_screen_bolt(from.lerp(to, 0.045), to, frame * 2.137 + uidf * 0.51 + 5.6, Color("#ffe9b7"), 0.95, 1.28)
	for i in range(4):
		var phase: float = fposmod(anim_time * (1.8 + 0.3 * float(i)) + 0.13 * float(i), 1.0)
		var bell: float = sin(phase * PI)
		var spark: Vector2 = from.lerp(to, phase) + normal * sin(anim_time * 20.0 + float(i) * 1.7) * 13.0 * bell
		var spark_col: Color = Color("#fff2c8") if i % 2 == 0 else Color("#d8c4ff")
		draw_circle(spark, (1.2 + 2.2 * bell) * (0.55 + 0.45 * grow), _alpha(spark_col, 0.85 * grow))
	if grow > 0.92:
		# 电弧抵达，纸盾将成：在目标周围收一圈纸金色的小转印。
		var turn: float = anim_time * 2.6
		draw_arc(at_target, 17.0 + 3.0 * sin(anim_time * 18.0), turn, turn + TAU * 0.68, 18, _alpha(Color("#ffe6ad"), 0.58), 2.0, true)
		draw_arc(at_target, 24.0 + 2.0 * sin(anim_time * 13.0 + 1.3), turn + 2.4, turn + 2.4 + TAU * 0.42, 16, _alpha(Color("#cab6ff"), 0.50), 1.6, true)


func _draw_silk_wind_3d(e: Dictionary) -> void:
	var dir: Vector2 = e.get("hook_dir", e.dir)
	if dir.length_squared() < 0.01:
		dir = e.dir
	dir = dir.normalized()
	var k: float = 1.0 - clampf(float(e.ai_t) / 0.70, 0.0, 1.0)
	var chest: Vector2 = diorama.screen_of(e.pos + dir * float(e.radius) * 0.10, 0.46)
	var ahead: Vector2 = diorama.screen_of(e.pos + dir * 70.0, 0.46)
	var fwd: Vector2 = (ahead - chest).normalized()
	if fwd.length_squared() < 0.5:
		fwd = Vector2(1.0, 0.0)
	var side := Vector2(-fwd.y, fwd.x)
	var spin: float = anim_time
	# 两只大手的指掌间各卷一团丝线；只画半开的回旋丝弧，不画闭合光环。
	for sd in [-1.0, 1.0]:
		var hub: Vector2 = chest + side * sd * (23.0 + 5.0 * k) + fwd * (3.0 + 5.0 * k)
		draw_circle(hub, 12.0 + 4.0 * k, _alpha(Color("#ffbfd6"), 0.07 + 0.07 * k))
		for j in range(3):
			var rr: float = (8.0 + 4.5 * float(j)) * (0.76 + 0.36 * k)
			var start: float = spin * (5.4 + 0.8 * float(j)) * sd + float(j) * 1.9 + sd * 0.8
			var sweep: float = PI * (0.72 + 0.13 * float(j)) + 0.28 * sin(spin * 6.0 + float(j))
			var arc_col: Color = Color("#ffe4d6") if j == 1 else Color("#ffc4df")
			draw_arc(hub, rr, start, start + sweep, 16, _alpha(arc_col, 0.42 + 0.25 * k), 2.0 + 0.5 * k, true)
		# 抽出来的一截细丝从掌侧游向中前方，像纺锤在收线。
		var thread := PackedVector2Array()
		for i in range(11):
			var t: float = float(i) / 10.0
			var base: Vector2 = hub.lerp(chest + fwd * (12.0 + 8.0 * k), t)
			thread.append(base + side * sd * sin(t * PI * 2.0) * (5.0 + 4.0 * k) * (1.0 - t * 0.35) + fwd * sin(t * PI) * 5.0)
		draw_polyline(thread, _alpha(Color("#ffe9d7"), 0.62 + 0.2 * k), 1.8, true)
	# 胸前的收线花：四片半旋丝叶随着蓄力逐渐收紧。
	var bloom: Vector2 = chest + fwd * (11.0 + 8.0 * k)
	draw_circle(bloom, 19.0 + 6.0 * k, _alpha(Color("#ffcfdc"), 0.045 + 0.035 * k))
	for j in range(4):
		var start2: float = spin * (3.2 + 0.3 * float(j)) + float(j) * TAU / 4.0
		var rr2: float = (11.0 + 6.0 * k) * (1.0 - 0.11 * float(j))
		draw_arc(bloom, rr2, start2, start2 + PI * 0.84, 10, _alpha(Color("#ffe9d2"), 0.5 + 0.28 * k), 2.1, true)
	for i in range(5):
		var a: float = spin * (2.6 + float(i) * 0.27) + float(i) * 1.57
		var p: Vector2 = bloom + Vector2.from_angle(a) * (18.0 + 10.0 * k + sin(spin * 7.0 + float(i)) * 4.0)
		draw_circle(p, 1.2 + 1.6 * k, _alpha(Color("#fff2d6"), 0.6 + 0.28 * k))


func _draw_silk_whip_3d(e: Dictionary) -> void:
	var dir: Vector2 = e.get("hook_dir", e.dir)
	if dir.length_squared() < 0.01:
		dir = e.dir
	dir = dir.normalized()
	var reach: float = float(e.get("hook_len", 0.0))
	if reach <= 1.0:
		return
	var start_base: Vector2 = e.pos + dir * float(e.radius) * 0.45
	var from: Vector2 = diorama.screen_of(start_base, 0.24)
	var to: Vector2 = diorama.screen_of(start_base + dir * reach, 0.24)
	var axis: Vector2 = (to - from).normalized()
	if axis.length_squared() < 0.5:
		return
	var side := Vector2(-axis.y, axis.x)
	var colors: Array = [Color("#fff1da"), Color("#ffc9df"), Color("#c5e8ff")]
	for j in range(3):
		var pts := PackedVector2Array()
		for i in range(23):
			var t: float = float(i) / 22.0
			var h: float = 0.24 + 0.10 * sin(t * PI)
			var p: Vector2 = diorama.screen_of(start_base + dir * (reach * t), h)
			var amp: float = sin(t * PI) * (1.5 + 8.0 * t) * (1.0 + 0.22 * float(j))
			var phase: float = t * TAU * (1.45 + 0.12 * float(j)) - anim_time * (26.0 + 3.0 * float(j)) + float(j) * 2.3
			pts.append(p + side * sin(phase) * amp)
		draw_polyline(pts, _alpha(colors[j], 0.13), 10.0, true)
		draw_polyline(pts, _alpha(colors[j], 0.55), 4.0, true)
		draw_polyline(pts, _alpha((colors[j] as Color).lightened(0.3), 0.92), 1.45, true)
	# 丝鞭尽头的花结：真正甩到的位置才亮起，不提前铺路。
	var tip_screen: Vector2 = diorama.screen_of(start_base + dir * reach, 0.30)
	draw_circle(tip_screen, 12.0, _alpha(Color("#ffdbe6"), 0.18))
	for j in range(6):
		var ang: float = anim_time * 8.0 + float(j) * TAU / 6.0
		var tip: Vector2 = tip_screen + Vector2.from_angle(ang) * (9.0 + 2.5 * sin(anim_time * 18.0 + float(j)))
		draw_line(tip_screen.lerp(tip, 0.25), tip, _alpha(Color("#ffe8c7"), 0.92), 2.0, true)
		draw_circle(tip, 2.0, _alpha(Color("#fff5df"), 0.96))
	draw_circle(tip_screen, 3.2, _alpha(Color("#fff7e5"), 0.98))


func _draw_web_3d(pos: Vector2, radius: float, color: Color, alpha: float, spin: float) -> void:
	if alpha <= 0.005:
		return
	for j in range(3):
		draw_polyline(_ring3(pos, radius * (0.34 + 0.3 * j), 30, 0.035 + 0.018 * j),
			_alpha(color, alpha * (0.78 - 0.15 * j)), 2.4 - 0.4 * j, true)
	for j in range(6):
		var a = spin + float(j) * PI / 6.0
		draw_line(diorama.screen_of(pos, 0.03), diorama.screen_of(pos + Vector2.from_angle(a) * radius, 0.075),
			_alpha(color, alpha * 0.38), 1.0, true)
	for j in range(12):
		var a2 = spin + float(j) * TAU / 12.0
		var b2 = spin + float(j + 3) * TAU / 12.0
		draw_line(diorama.screen_of(pos + Vector2.from_angle(a2) * radius * 0.94, 0.07),
			diorama.screen_of(pos + Vector2.from_angle(b2) * radius * 0.94, 0.07),
			_alpha(color, alpha * 0.42), 1.15, true)
	draw_polyline(_ring3(pos, radius, 42, 0.085), _alpha(color.lightened(0.25), alpha * 0.95), 2.8, true)
	draw_polyline(_ring3(pos, radius * 0.96, 42, 0.09), _alpha(D.CREAM, alpha * 0.35), 1.0, true)
	for j in range(6):
		var tip = pos + Vector2.from_angle(spin * 1.7 + float(j) * TAU / 6.0) * radius * 0.96
		draw_circle(diorama.screen_of(tip, 0.11), 2.8, _alpha(D.CREAM, alpha * 0.9))


func _draw_screen_bolt(a: Vector2, b: Vector2, seed: float, color: Color, alpha: float, width: float = 2.0) -> void:
	if alpha <= 0.005:
		return
	var span: Vector2 = b - a
	var length: float = span.length()
	if length < 2.0:
		return
	var axis: Vector2 = span / length
	var normal: Vector2 = Vector2(-axis.y, axis.x)
	var points := PackedVector2Array()
	var segments: int = 9
	for i in range(segments + 1):
		var t: float = float(i) / float(segments)
		var shape: float = sin(t * PI)
		var shake: float = sin(seed * 2.71 + float(i) * 4.63) * fposmod(seed * 0.37 + float(i) * 0.73, 1.0)
		points.append(a + span * t + normal * shake * shape * minf(18.0, length * 0.13))
	draw_polyline(points, _alpha(color, alpha * 0.16), width * 5.2, true)
	draw_polyline(points, _alpha(color, alpha * 0.62), width * 2.3, true)
	draw_polyline(points, _alpha(color.lightened(0.55), alpha * 0.98), width, true)
	draw_polyline(points, _alpha(D.CREAM, alpha * 0.9), maxf(0.8, width * 0.45), true)
	if length > 76.0:
		var branch_start: Vector2 = points[3]
		var side: float = 1.0 if sin(seed * 3.9) >= 0.0 else -1.0
		var branch_end: Vector2 = branch_start + normal * side * length * 0.18 - axis * length * 0.085
		var fork := PackedVector2Array([branch_start, branch_start.lerp(branch_end, 0.52) + normal * side * 5.0, branch_end])
		draw_polyline(fork, _alpha(color, alpha * 0.26), width * 2.6, true)
		draw_polyline(fork, _alpha(color.lightened(0.45), alpha * 0.9), maxf(1.0, width * 0.65), true)


func _draw_huike_fx() -> void:
	if int(player.char) != 5 or diorama == null:
		return
	var brass: Color = D.GOLD.lightened(0.14)
	var aqua: Color = D.GUILE_COLOR.lightened(0.2)
	var cream: Color = D.CREAM
	# A complete sweep reads as a pale-gold fan with a cyan inner echo.
	var swing: float = float(player.get("hk_swing_t", 0.0))
	if swing > 0.0:
		var aim: Vector2 = player.get("hk_swing_dir", player.facing)
		if aim.length_squared() < 0.01:
			aim = Vector2.RIGHT
		var sweep_arc: float = clampf(float(player.get("hk_swing_arc", 1.58)), 0.5, TAU)
		var sweep_reach: float = float(player.get("hk_swing_reach", D.WEAPONS.staff.range))
		var k: float = 1.0 - clampf(swing / 0.24, 0.0, 1.0)
		var a0: float = aim.angle() - sweep_arc * 0.5
		for j in range(3):
			var rim := PackedVector2Array()
			var rim_r: float = sweep_reach * (0.63 + 0.115 * float(j)) * (1.2 if sweep_arc >= TAU - 0.01 else 1.0)
			for q in range(25):
				var aa: float = a0 + sweep_arc * float(q) / 24.0
				rim.append(diorama.screen_of(player.pos + Vector2.from_angle(aa) * rim_r, 0.11 + 0.035 * float(j)))
			var tone: Color = aqua if j == 0 else (cream if j == 1 else brass)
			draw_polyline(rim, _alpha(tone, (0.32 + 0.22 * k) * (1.0 - 0.18 * float(j))), 2.1, true)
	# 停格石台、回环刻轮与回刻的护盾现在都由 diorama.gd 的真实 3D 模型绘制。
	# Three small beat marks orbit above each marked target.
	for e in enemies:
		if bool(e.get("dead", false)):
			continue
		var mk: int = int(e.get("hk_marks", 0))
		if mk <= 0:
			continue
		var top: Vector2 = diorama.screen_of(e.pos, maxf(0.6, float(e.radius) * 0.016 * 2.35 + 0.15))
		for j in range(mk):
			var pos: Vector2 = top + Vector2((float(j) - 1.0) * 11.0, -6.0 - sin(anim_time * 3.0 + float(j)) * 2.0)
			draw_circle(pos, 4.2, _alpha(D.GOLD, 0.18))
			draw_arc(pos, 3.0, 0.0, TAU, 14, _alpha(D.GOLD.lightened(0.24), 0.98 if j < mk else 0.35), 1.8, true)
			draw_circle(pos + Vector2.from_angle(-anim_time * 2.2) * 1.4, 1.1, _alpha(D.CREAM, 0.86))
func _draw_weapon_fx_3d() -> void:
	# Each actor's signature weapon has its own silhouette instead of sharing
	# one generic glowing pellet. These are projected from the same 3D points
	# the projectiles actually travel through.
	for b in p_bullets:
		var vis: String = String(b.get("vis", ""))
		if vis != "wave" and vis != "silkline" and vis != "cubebolt" and vis != "note":
			continue
		var bpos: Vector2 = b.pos
		var ang: float = float(b.rot)
		var dir := Vector2.from_angle(ang)
		var col: Color = b.get("color", D.GOLD)
		var fade: float = clampf(float(b.life) * 4.0, 0.0, 1.0)
		if vis == "wave":
			var wrad: float = maxf(35.0, float(b.radius) * 2.45)
			for ring_i in range(4):
				var rr: float = wrad * (0.56 + 0.23 * float(ring_i)) + sin(float(b.age) * 30.0 + float(ring_i) * 1.4) * 2.6
				var arcpts := PackedVector2Array()
				for j in range(17):
					var aa: float = ang - 0.64 + 1.28 * float(j) / 16.0
					arcpts.append(diorama.screen_of(bpos + Vector2.from_angle(aa) * rr - dir * (8.0 - float(ring_i) * 4.0), 0.18))
				draw_polyline(arcpts, _alpha(col, (0.26 + float(ring_i) * 0.18) * fade), 2.2 + float(ring_i) * 1.05, true)
			# a short core ripple drifting behind the main crest
			var cpt: Vector2 = diorama.screen_of(bpos - dir * 16.0, 0.18)
			draw_arc(cpt, 10.0 + sin(float(b.age) * 34.0) * 2.5, ang + PI - 0.68, ang + PI + 0.68, 12, _alpha(D.CREAM, 0.56 * fade), 2.4, true)
		elif vis == "silkline":
			var h: Vector2 = diorama.screen_of(bpos, 0.22)
			var t: Vector2 = diorama.screen_of(bpos - dir * 52.0, 0.2)
			draw_line(t, h, _alpha(col, 0.15 * fade), 8.0, true)
			draw_line(t, h, _alpha(col, 0.96 * fade), 2.8, true)
			draw_line(t + Vector2(0.0, 1.0), h + Vector2(0.0, 1.0), _alpha(D.CREAM, 0.72 * fade), 1.1, true)
			draw_circle(h, 2.8, _alpha(D.CREAM, fade))
		elif vis == "cubebolt":
			var c: Vector2 = diorama.screen_of(bpos, 0.2 + sin(float(b.age) * 12.0) * 0.025)
			var side := Vector2(-dir.y, dir.x)
			var ht := 13.0
			var pts := PackedVector2Array([c + dir * ht + side * ht, c + dir * ht - side * ht, c - dir * ht - side * ht, c - dir * ht + side * ht])
			draw_circle(c, 21.0, _alpha(col, 0.15 * fade))
			draw_colored_polygon(pts, col.lightened(0.14))
			var cl := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
			draw_polyline(cl, D.CREAM.darkened(0.12), 2.0, true)
			draw_line(c - side * 5.0, c + side * 5.0, _alpha(Color("#8d652d"), 0.8), 2.0, true)
			draw_line(c - dir * 5.0, c + dir * 5.0, _alpha(D.CREAM, 0.7), 1.8, true)
			draw_circle(c + dir * ht * 0.46 + side * ht * 0.22, 2.4, _alpha(D.CREAM, 0.95))
		elif vis == "note":
			var c2: Vector2 = diorama.screen_of(bpos, 0.29)
			var big: bool = String(b.get("kind", "")) == "note_core"
			var ns: float = 1.72 if big else 1.18
			draw_circle(c2, 18.0 if big else 10.0, _alpha(col, (0.16 if big else 0.1) * fade))
			draw_set_transform(c2, ang, Vector2(ns, ns))
			# dark under-stroke keeps the little note readable over bright sparks
			draw_circle(Vector2(-6.0, 8.0), 8.5, Color(0.08, 0.06, 0.11, 0.7))
			draw_circle(Vector2(-6.0, 8.0), 7.2, col.lightened(0.12))
			draw_circle(Vector2(-7.6, 7.0), 2.7, _alpha(D.CREAM, 0.86))
			draw_line(Vector2(0.4, 6.0), Vector2(0.4, -18.0), col.lightened(0.15), 3.4, true)
			draw_line(Vector2(0.4, -18.0), Vector2(15.0, -12.5), col.lightened(0.15), 3.4, true)
			draw_line(Vector2(15.0, -12.5), Vector2(15.0, -3.2), col.lightened(0.15), 3.4, true)
			draw_circle(Vector2(15.0, -3.2), 2.4, col.lightened(0.25))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_jingzhe_fx() -> void:
	var c: Dictionary = D.CHARS[3]
	var cyan: Color = D.GUILE_COLOR
	if int(player.char) == 3:
		var tempest: float = float(player.get("tempest_t", 0.0))
		if tempest > 0.0:
			var fade: float = clampf(tempest / 0.35, 0.0, 1.0)
			var spin: float = anim_time * 1.1
			var origin: Vector2 = player.pos
			draw_circle(diorama.screen_of(origin, 0.045), 88.0 * fade, Color(0.18, 0.52, 0.9, 0.055 * fade))
			draw_polyline(_ring3(origin, 300.0, 56, 0.06), _alpha(cyan, 0.52 * fade), 2.4, true)
			draw_polyline(_ring3(origin, 286.0, 56, 0.055), _alpha(c.accent, 0.28 * fade), 1.2, true)
			for j in range(18):
				var tick: float = spin * (1.0 if j % 2 == 0 else -0.6) + float(j) * TAU / 18.0
				var inner: Vector2 = origin + Vector2.from_angle(tick) * (282.0 if j % 2 == 0 else 290.0)
				var outer: Vector2 = origin + Vector2.from_angle(tick + 0.016) * 308.0
				draw_line(diorama.screen_of(inner, 0.06), diorama.screen_of(outer, 0.09), _alpha(c.accent, 0.72 * fade), 1.8, true)
			# A drifting little thundercloud follows the caller.
			var cloud: Vector2 = diorama.screen_of(origin, 2.22)
			var drift: Vector2 = Vector2(sin(anim_time * 2.0) * 4.0, sin(anim_time * 3.7) * 2.0)
			for j in range(4):
				var puff: Vector2 = cloud + drift + Vector2((float(j) - 1.5) * 17.0, sin(anim_time * 3.1 + float(j) * 1.8) * 3.0)
				draw_circle(puff, 16.0 - absf(float(j) - 1.5) * 2.6, Color(0.055, 0.10, 0.19, 0.66 * fade))
				draw_arc(puff, 14.0, PI * 1.1, PI * 1.85, 10, _alpha(cyan, 0.34 * fade), 1.2, true)
			if fposmod(anim_time, 0.72) < 0.14:
				draw_line(cloud + Vector2(25.0, 13.0) + drift, cloud + Vector2(12.0, 30.0), _alpha(c.accent, 0.75 * fade), 1.6, true)
				draw_line(cloud + Vector2(12.0, 30.0), cloud + Vector2(25.0, 31.0), _alpha(D.CREAM, 0.65 * fade), 1.2, true)
	# A living spinning bolt for every plain and threshold-return stroke.
	for b in p_bullets:
		if b.kind != "shuriken":
			continue
		var center: Vector2 = diorama.screen_of(b.pos, 0.25)
		var dir: Vector2 = b.vel.normalized()
		var side: Vector2 = Vector2(-dir.y, dir.x)
		for j in range(1, 5):
			var trail: Vector2 = center - dir * float(j) * 11.0 + side * sin(anim_time * 42.0 + float(j) * 1.7) * float(j) * 2.5
			var trail_prev: Vector2 = center - dir * float(j - 1) * 11.0 + side * sin(anim_time * 42.0 + float(j - 1) * 1.7) * float(j - 1) * 2.5
			draw_line(trail, trail_prev, _alpha(cyan.lightened(0.2), 0.58 - 0.1 * float(j)), 2.3 - 0.25 * float(j), true)
		draw_circle(center, 25.0, Color(0.35, 0.77, 1.0, 0.10))
		draw_circle(center, 16.0, Color(0.45, 0.81, 1.0, 0.13))
		var star := PackedVector2Array()
		for j in range(8):
			var a: float = float(b.rot) + float(j) * PI * 0.25
			var rad: float = 23.0 if j % 2 == 0 else 8.0
			star.append(center + Vector2.from_angle(a) * rad)
		star.append(star[0])
		draw_colored_polygon(star, _alpha(c.accent.lightened(0.32), 0.95))
		draw_polyline(star, _alpha(D.CREAM, 0.95), 1.6, true)
		draw_line(center, center + Vector2.from_angle(float(b.rot)) * 16.0, _alpha(D.CREAM, 0.72), 1.6, true)
		draw_circle(center, 3.2, D.CREAM)
		draw_arc(center, 28.0, float(b.rot), float(b.rot) + PI * 1.35, 18, _alpha(cyan, 0.92), 2.1, true)
		draw_arc(center, 19.0, float(b.rot) + PI, float(b.rot) + PI * 1.6, 12, _alpha(D.CREAM, 0.6), 1.2, true)
	# v1.14: projected electric filaments layered over the real 3D wand beam.
	for b in p_bullets:
		if String(b.get("vis", "")) != "wand_laser":
			continue
		var h: float = 1.057 * 1.22
		var sa: Vector2 = diorama.screen_of(b.origin, h)
		var sb: Vector2 = diorama.screen_of(b.end, h)
		var bd: Vector2 = sb - sa
		if bd.length_squared() < 4.0:
			continue
		var bn: Vector2 = bd.normalized()
		var bs: Vector2 = Vector2(-bn.y, bn.x)
		var bcol: Color = b.color
		var bfade: float = clampf(float(b.life) / 0.12, 0.0, 1.0)
		var jitter_seed: float = float(int(b.get("seed", 0)) % 1009) * 0.013
		var flick: float = float(int(float(b.age) * 48.0))
		draw_line(sa, sb, _alpha(bcol, 0.10 * bfade), 24.0, true)
		draw_line(sa, sb, _alpha(bcol, 0.26 * bfade), 11.0, true)
		draw_line(sa, sb, _alpha(bcol.lightened(0.62), 0.88 * bfade), 3.4, true)
		draw_line(sa, sb, _alpha(D.CREAM, 0.95 * bfade), 1.25, true)
		for strand in range(2):
			var pts := PackedVector2Array()
			var segs: int = 16
			var amp: float = 11.0 if strand == 0 else 5.0
			for j in range(segs + 1):
				var k: float = float(j) / float(segs)
				var off: float = sin(k * 21.0 + flick * 1.9 + jitter_seed + float(strand) * 2.2) * amp * sin(k * PI)
				off += sin(k * 51.0 - flick * 2.6 + float(strand)) * amp * 0.35 * sin(k * PI)
				pts.append(sa + bd * k + bs * off)
			draw_polyline(pts, _alpha(bcol.lightened(0.58), (0.78 if strand == 0 else 0.95) * bfade), 2.3 if strand == 0 else 1.5, true)
		for j in range(5):
			var ang2: float = float(b.rot) + float(j) * 1.37 + jitter_seed * 0.3
			var rr: float = 11.0 + float(j % 3) * 8.0
			var sp: Vector2 = sb + Vector2.from_angle(ang2) * rr
			draw_line(sp, sp + Vector2.from_angle(ang2 + 0.7) * 5.0, _alpha(D.CREAM, 0.85 * bfade), 1.4, true)
	# Three 雷签 on an enemy detonate into a close-range thunderclap.
	for e in enemies:
		if e.dead or e.hp <= 0.0:
			continue
		var marks: int = int(e.get("storm_marks", 0))
		if marks <= 0:
			continue
		var top: Vector2 = diorama.screen_of(e.pos, maxf(0.56, float(e.radius) * 0.016 * 2.35 + 0.1))
		var lift: float = top.y - 9.0 + sin(anim_time * 5.0 + e.pos.x * 0.02) * 2.0
		var ring_alpha: float = 0.38 + 0.16 * sin(anim_time * 7.0 + e.pos.y * 0.02)
		draw_polyline(_ring3(e.pos, float(e.radius) + 15.0, 26, 0.06), _alpha(cyan, ring_alpha), 1.7, true)
		for j in range(3):
			var diamond := PackedVector2Array()
			var pc := Vector2(top.x + float(j - 1) * 10.5, lift)
			for corner in [Vector2(0, -4.4), Vector2(4.2, 0), Vector2(0, 4.4), Vector2(-4.2, 0)]:
				diamond.append(pc + corner)
			diamond.append(diamond[0])
			if j < marks:
				draw_colored_polygon(diamond, _alpha(c.accent if j < marks - 1 else D.CREAM, 0.98))
				draw_polyline(diamond, D.CREAM, 1.1, true)
			else:
				draw_polyline(diamond, _alpha(cyan, 0.52), 1.1, true)


func _draw_confetti_rain_3d(z: Dictionary) -> void:
	var pos: Vector2 = z.pos
	var radius: float = z.radius
	var col: Color = z.color
	var spin: float = float(z.get("spin", 0.0))
	var fade: float = clampf(float(z.life) * 3.2, 0.0, 1.0) * clampf(spin * 9.0, 0.0, 1.0)
	if fade <= 0.01:
		return
	# A little constellation of spotlights on the boards: the footprint
	# stays legible against the parquet, without a solid bright disc.
	var floor_glow := _ring3(pos, radius, 44, 0.058)
	draw_colored_polygon(floor_glow, _alpha(col, 0.075 * fade))
	draw_polyline(floor_glow, _alpha(D.CREAM, 0.46 * fade), 2.1, true)
	draw_polyline(_ring3(pos, radius * 0.73, 36, 0.065), _alpha(col.lightened(0.2), 0.58 * fade), 1.8, true)
	for j in range(4):
		var a0: float = spin * 0.85 + float(j) * PI * 0.5
		var arc := PackedVector2Array()
		for k in range(13):
			arc.append(diorama.screen_of(pos + Vector2.from_angle(a0 + float(k) * 0.105) * radius * 0.86, 0.08))
		draw_polyline(arc, _alpha(D.GUILE_COLOR.lightened(0.22), 0.78 * fade), 2.2, true)
		var end_w: Vector2 = pos + Vector2.from_angle(a0 + 1.26) * radius * 0.86
		var star_end: Vector2 = diorama.screen_of(end_w, 0.11)
		draw_circle(star_end, 3.2, _alpha(D.CREAM, 0.86 * fade))
	# Stage light from above: two thin translucent beams cross in the middle.
	var beams := [Vector2(-46.0, -9.0), Vector2(48.0, 12.0)]
	for b in beams:
		var top_pt: Vector2 = diorama.screen_of(pos + b, 2.7)
		var foot_pt: Vector2 = diorama.screen_of(pos + b * 0.22, 0.08)
		draw_line(top_pt, foot_pt, _alpha(col.lightened(0.24), 0.085 * fade), 15.0, true)
		draw_line(top_pt, foot_pt, _alpha(D.CREAM, 0.12 * fade), 2.0, true)
	# Falling paper petals and confetti: each one is a tiny four-corner leaf
	# tumbling down a slightly different lane.
	var tones: Array[Color] = [D.CREAM, D.GOLD, col, D.GUILE_COLOR.lightened(0.2), D.ROSE.lightened(0.12)]
	for k in range(54):
		var lane: float = float((k * 37 + 13) % 101) / 100.0
		var seed_b: float = float((k * 59 + 7) % 89) / 88.0
		var local: Vector2 = Vector2.from_angle(float(k) * 2.399 + seed_b * 1.7) * radius * (0.1 + 0.84 * sqrt(seed_b))
		var fall: float = fposmod(spin * (0.63 + lane * 0.56) + float(k) * 0.317, 1.0)
		var high: Vector2 = diorama.screen_of(pos + local, 0.1 + (1.0 - fall) * 2.68)
		var ground: Vector2 = diorama.screen_of(pos + local, 0.075)
		var tone: Color = tones[(k + int(spin * 2.3)) % tones.size()]
		var size_x: float = 4.1 + lane * 2.6
		var size_y: float = 1.55 + seed_b * 1.15
		var ang: float = float(k) * 0.91 + spin * (1.8 + lane * 2.3)
		var u: Vector2 = Vector2.from_angle(ang)
		var v: Vector2 = Vector2(-u.y, u.x)
		var taper: Vector2 = u * (0.65 + 0.35 * absf(sin(ang * 1.15)))
		var leaf := PackedVector2Array([
			high - taper * size_x,
			high + v * size_y,
			high + taper * size_x,
			high - v * size_y,
			high - taper * size_x,
		])
		var leaf_alpha: float = (1.0 - fall * 0.18) * fade
		draw_line(high - u * size_x * 0.4, high - u * size_x * 3.3, _alpha(tone, 0.19 * leaf_alpha), 1.2, true)
		draw_colored_polygon(leaf, _alpha(tone, 0.94 * leaf_alpha))
		draw_polyline(leaf, _alpha(D.CREAM, 0.56 * leaf_alpha), 0.9, true)
		draw_line(high - u * size_x * 0.58, high + u * size_x * 0.58, _alpha(col.darkened(0.25), 0.42 * leaf_alpha), 0.8, true)
		# The first instant of landing leaves a small expanding ripple.
		if fall > 0.86:
			var hit_k: float = (fall - 0.86) / 0.14
			draw_arc(ground, 2.0 + hit_k * 6.0, 0.0, TAU, 12, _alpha(tone, (1.0 - hit_k) * 0.64 * fade), 1.2, true)
	for k in range(14):
		var g2: float = fposmod(spin * 1.25 + float(k) * 0.137, 1.0)
		var gp: Vector2 = pos + Vector2.from_angle(float(k) * 2.71 + g2 * 1.9) * radius * (0.25 + 0.65 * fposmod(g2 * 2.7, 1.0))
		draw_circle(diorama.screen_of(gp, 0.08 + 0.05 * float(k % 3)), 1.5 + 2.6 * g2, _alpha(tones[k % tones.size()], (1.0 - g2) * 0.58 * fade))


func _draw_feiling_fx() -> void:
	if int(player.char) != 4:
		return
	_draw_feiling_bullets_3d()
	var rose: Color = D.ROSE.lightened(0.12)
	var gold: Color = D.GOLD
	var rain: Color = D.GUILE_COLOR.lightened(0.2)
	# The reticle "baton" marks the last target of the first hit; it turns
	# while the attack sequence is alive so the ricochet has a readable origin.
	var target_uid: int = int(player.get("curtain_last_uid", -1))
	if target_uid >= 0:
		for e in enemies:
			if e.dead or e.hp <= 0.0 or int(e.uid) != target_uid:
				continue
			var target_top: Vector2 = diorama.screen_of(e.pos, maxf(0.6, float(e.radius) * 0.016 * 2.35 + 0.14))
			var turn: float = anim_time * 1.8
			for j in range(3):
				var aa: float = turn + float(j) * TAU / 3.0
				draw_arc(target_top, 15.0 + float(j) * 1.7, aa, aa + 1.35, 12, _alpha(gold, 0.82 - 0.15 * float(j)), 2.0, true)
				draw_line(target_top + Vector2.from_angle(aa + 1.35) * (17.0 + float(j) * 1.7), target_top + Vector2.from_angle(aa + 1.35) * (23.0 + float(j) * 1.7), _alpha(D.CREAM, 0.8), 1.7, true)
			for j in range(4):
				var kr: Vector2 = target_top + Vector2.from_angle(turn * 1.4 + float(j) * PI * 0.5) * 23.0
				draw_circle(kr, 2.2, _alpha(rose, 0.9))
	# Curtain-call fusillade: a spreading cone of tiny pinpoint lights on the
	# boards, three breathing trace lines, and a circular countdown at the feet.
	var ft: float = float(player.get("fusillade_t", 0.0))
	if ft > 0.0:
		var aim: Vector2 = player.get("fusillade_aim", player.facing)
		if aim.length_squared() < 0.01:
			aim = Vector2.RIGHT
		aim = aim.normalized()
		var full: float = maxf(0.1, float(player.get("fusillade_duration", 2.0)))
		var prog: float = clampf(1.0 - ft / full, 0.0, 1.0)
		var spread: float = lerpf(0.175, 0.335, prog)
		var reach: float = 505.0
		var ap: Vector2 = diorama.screen_of(player.pos, 0.045)
		var left: Vector2 = diorama.screen_of(player.pos + aim.rotated(-spread) * reach, 0.055)
		var right: Vector2 = diorama.screen_of(player.pos + aim.rotated(spread) * reach, 0.055)
		var end_c: Vector2 = diorama.screen_of(player.pos + aim * reach, 0.06)
		draw_polyline(PackedVector2Array([ap, left]), _alpha(gold, 0.28), 1.5, true)
		draw_polyline(PackedVector2Array([ap, right]), _alpha(gold, 0.28), 1.5, true)
		draw_polyline(PackedVector2Array([left, end_c, right]), _alpha(rose, 0.22), 1.2, true)
		for j in range(5):
			var lane_t: float = absf(float(j - 2)) / 2.0
			var lane_a: float = aim.angle() + (float(j - 2) * 0.5) * spread
			var pulse: Vector2 = player.pos + Vector2.from_angle(lane_a) * reach * fposmod(anim_time * 1.35 + float(j) * 0.217, 1.0)
			draw_circle(diorama.screen_of(pulse, 0.12), 3.0, _alpha(rose if j % 2 == 0 else gold, 0.72))
			draw_polyline(_ring3(player.pos + Vector2.from_angle(lane_a) * reach * (0.2 + 0.73 * prog), 12.0, 16, 0.06), _alpha(D.CREAM, (1.0 - lane_t) * 0.22), 1.2, true)
		var muzzle_w: Vector2 = player.pos + aim * 29.0
		var muzzle_s: Vector2 = diorama.screen_of(muzzle_w, 0.34)
		var star_radius: float = 13.0 + 3.0 * sin(anim_time * 27.0)
		for j in range(8):
			var ma: float = float(j) * PI * 0.25 + anim_time * 2.8
			var rr: float = star_radius if j % 2 == 0 else star_radius * 0.46
			draw_line(muzzle_s, muzzle_s + Vector2.from_angle(ma) * rr, _alpha(D.CREAM if j % 2 == 0 else rose, 0.86), 1.8, true)
		draw_circle(muzzle_s, 5.4, _alpha(D.CREAM, 0.95))
		draw_circle(muzzle_s, 9.0, _alpha(gold, 0.2))
		var foot_s: Vector2 = diorama.screen_of(player.pos, 0.17)
		draw_arc(foot_s, 39.0, -PI * 0.5, -PI * 0.5 + TAU, 44, _alpha(D.CREAM, 0.18), 2.0, true)
		draw_arc(foot_s, 39.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 40, _alpha(gold, 0.9), 3.2, true)
		draw_circle(foot_s + Vector2.from_angle(-PI * 0.5 + TAU * prog) * 39.0, 3.0, D.CREAM)
	# Decorative, short-lived music-hall notes peeling off the twin pistols'
	# afterimages. They are tied to the attack sequence so idle is quiet.
	if float(player.get("attack_cd", 0.0)) > 0.0 and int(player.char) == 4:
		var a = float(player.get("attack_seq", 0)) * 0.19 + anim_time
		var hand_l: Vector2 = diorama.screen_of(player.pos + player.facing.rotated(0.42) * 23.0, 0.42)
		var hand_r: Vector2 = diorama.screen_of(player.pos + player.facing.rotated(-0.42) * 23.0, 0.42)
		for j in range(2):
			var off: Vector2 = Vector2(sin(a * 3.0 + float(j)) * 5.0, -9.0 - float(j) * 8.0 - absf(sin(a * 5.0 + float(j) * 1.6)) * 5.0)
			var p: Vector2 = (hand_l if j == 0 else hand_r) + off
			draw_arc(p + Vector2(0.0, 3.0), 3.0, 0.0, PI * 1.12, 12, _alpha(gold if j == 0 else rose, 0.55), 1.4, true)
			draw_line(p + Vector2(3.0, 3.0), p + Vector2(3.0, -4.0), _alpha(D.CREAM, 0.52), 1.3, true)


func _draw_feiling_bullets_3d() -> void:
	# The fifth act's lead projectiles are not plain orbs: every twin shot and
	# ricochet is a folded four-petal firework with a satin ribbon behind it,
	# while the curtain-call rain is made of tiny rose and gold rose petals.
	for b in p_bullets:
		var vis: String = String(b.get("vis", ""))
		if vis != "salute" and vis != "salute_final" and vis != "petal":
			continue
		var center: Vector2 = diorama.screen_of(b.pos, 0.27)
		var ang: float = float(b.rot)
		var dir: Vector2 = Vector2.from_angle(ang)
		var col: Color = b.color
		var radius: float = float(b.radius)
		if vis == "salute" or vis == "salute_final":
			var finale: bool = vis == "salute_final"
			var rr: float = maxf(10.0, radius * 0.92)
			if finale:
				rr *= 1.36
			elif String(b.get("kind", "")) == "duet":
				rr *= 1.18
			# A ribbon of fading silk and little drifting sequins.
			for j in range(6):
				var drift: float = float(j) / 6.0
				var behind: Vector2 = center - dir * rr * (0.7 + float(j) * 1.02)
				draw_circle(behind, rr * 0.24 * (1.0 - drift), _alpha(col.lightened(0.28), 0.38 * (1.0 - drift)))
				if j % 2 == 0:
					var side: Vector2 = Vector2(-dir.y, dir.x)
					var sequin: Vector2 = behind + side * sin(anim_time * 31.0 + float(j) * 1.9) * rr * 0.5 * drift
					draw_circle(sequin, maxf(1.2, rr * 0.095 * (1.0 - drift * 0.6)), _alpha(D.CREAM, 0.76 - 0.5 * drift))
			draw_circle(center, rr * 1.92, Color(col.r, col.g, col.b, 0.065))
			draw_circle(center, rr * 1.28, Color(col.r, col.g, col.b, 0.13))
			# Four large outer petals, then a counter-rotated inner blossom.
			for j in range(4):
				var axis: Vector2 = Vector2.from_angle(ang + float(j) * PI * 0.5)
				var ortho: Vector2 = Vector2(-axis.y, axis.x)
				var petal_long: float = rr * (1.52 if j % 2 == 0 else 1.22)
				var petal_wide: float = rr * (0.53 if j % 2 == 0 else 0.4)
				var petal: PackedVector2Array = PackedVector2Array([
					center + axis * rr * 0.16,
					center + axis * petal_long * 0.55 + ortho * petal_wide,
					center + axis * petal_long,
					center + axis * petal_long * 0.55 - ortho * petal_wide,
				])
				var coat: Color = col.lightened(0.26) if (j % 2 == 0 and not finale) else D.CREAM
				draw_colored_polygon(petal, _alpha(coat, 0.96))
				var outline: PackedVector2Array = petal.duplicate()
				outline.append(petal[0])
				draw_polyline(outline, _alpha(D.CREAM if not finale else D.GOLD, 0.82), 1.5, true)
			for j in range(4):
				var axis2: Vector2 = Vector2.from_angle(ang + PI * 0.25 + float(j) * PI * 0.5)
				var ortho2: Vector2 = Vector2(-axis2.y, axis2.x)
				var inner: PackedVector2Array = PackedVector2Array([
					center,
					center + axis2 * rr * 0.56 + ortho2 * rr * 0.18,
					center + axis2 * rr * 0.78,
					center + axis2 * rr * 0.56 - ortho2 * rr * 0.18,
				])
				draw_colored_polygon(inner, _alpha(D.GOLD if j % 2 == 0 else col, 0.92))
			draw_circle(center, rr * 0.27, D.CREAM)
			draw_circle(center, rr * 0.13, col.lightened(0.24))
			if finale:
				draw_arc(center, rr * 1.58, ang - 0.7, ang + PI * 1.4, 24, _alpha(D.CREAM, 0.62), 2.0, true)
		else:
			# Each droplet of 满台彩雨 is a slender falling rose petal rather
			# than a neon dot. It stretches along its current velocity.
			var pr: float = maxf(4.5, radius)
			var petal_len: float = pr * 1.9 + 4.0
			var petal_wide: float = pr * 0.84
			var perp: Vector2 = Vector2(-dir.y, dir.x)
			draw_circle(center, petal_len * 1.55, Color(col.r, col.g, col.b, 0.085))
			for j in range(4):
				var ghost: Vector2 = center - dir * (petal_len * 0.6 + float(j) * petal_len * 0.62)
				draw_circle(ghost, maxf(1.2, petal_wide * (0.42 - float(j) * 0.075)), _alpha(col.lightened(0.24), 0.5 - float(j) * 0.1))
			var leaf: PackedVector2Array = PackedVector2Array([
				center - dir * petal_len * 0.92,
				center + dir * petal_len * 0.12 + perp * petal_wide,
				center + dir * petal_len,
				center + dir * petal_len * 0.12 - perp * petal_wide,
			])
			draw_colored_polygon(leaf, _alpha(col.lightened(0.3), 0.96))
			var leaf_edge: PackedVector2Array = leaf.duplicate()
			leaf_edge.append(leaf[0])
			draw_polyline(leaf_edge, _alpha(D.CREAM, 0.88), 1.25, true)
			draw_line(center - dir * petal_len * 0.72, center + dir * petal_len * 0.78, _alpha(D.CREAM, 0.68), 1.05, true)
			draw_circle(center + dir * petal_len * 0.12, petal_wide * 0.3, _alpha(D.CREAM, 0.58))


func _draw_flair_3d(fl: Dictionary) -> void:
	var k = 1.0 - clampf(float(fl.life) / maxf(float(fl.max_life), 0.001), 0.0, 1.0)
	var col: Color = fl.color
	var ang: float = fl.ang
	var r: float = fl.radius
	var c: Vector2 = fl.pos
	var dir = Vector2.from_angle(ang)
	var perp = Vector2(-dir.y, dir.x)
	match String(fl.kind):
		"drum":
			for j in range(3):
				var t = clampf(k * 1.25 - 0.12 * j, 0.0, 1.0)
				if t <= 0.0:
					continue
				var rad = r * (0.38 + 0.67 * t) * (1.0 - 0.08 * j)
				draw_polyline(_ring3(c, rad, 40, 0.05 + 0.018 * j),
					_alpha(col, (1.0 - t) * (0.9 - 0.16 * j)), 3.6 - 0.7 * j, true)
			if k < 0.86:
				for j in range(12):
					var a = ang + float(j) * TAU / 12.0
					var p0 = c + Vector2.from_angle(a) * r * (0.64 + 0.38 * k)
					var p1 = c + Vector2.from_angle(a) * r * (0.77 + 0.38 * k)
					draw_line(diorama.screen_of(p0, 0.08), diorama.screen_of(p1, 0.08),
						_alpha(D.CREAM, (1.0 - k) * 0.8), 1.8, true)
		"jz_wake_pulse", "jz_cloud_tick":
			var jr: float = r * (0.98 + 0.15 * k)
			draw_polyline(_ring3(c, jr, 38, 0.065), _alpha(col.lightened(0.15), (1.0 - k) * 0.82), 2.4, true)
			draw_polyline(_ring3(c, jr * 0.74, 30, 0.08), _alpha(D.CREAM, (1.0 - k) * 0.38), 1.4, true)
			for j in range(5):
				var ja: float = ang + float(j) * TAU / 5.0
				var jp: Vector2 = c + Vector2.from_angle(ja) * r * (0.28 + 0.56 * k)
				draw_circle(diorama.screen_of(jp, 0.1), maxf(1.4, 3.6 * (1.0 - k)), _alpha(D.CREAM, (1.0 - k) * 0.8))
		"twin_finale_boom":
			for j in range(8):
				var fa: float = ang + float(j) * TAU / 8.0
				var f0: float = r * (0.24 + 0.45 * k)
				var f1: float = r * (0.44 + 0.58 * k)
				draw_line(diorama.screen_of(c + Vector2.from_angle(fa) * f0, 0.08),
					diorama.screen_of(c + Vector2.from_angle(fa) * f1, 0.08),
					_alpha(col, (1.0 - k) * 0.9), 3.0, true)
			draw_polyline(_ring3(c, r * (0.4 + 0.55 * k), 40, 0.07), _alpha(D.GOLD, (1.0 - k) * 0.8), 2.5, true)
		"snare_weave":
			_draw_web_3d(c, r * (0.35 + 0.65 * minf(1.0, k * 3.0)), col, (1.0 - k) * 0.85, k * 2.0)
		"trap_burst":
			var rr = r * (0.32 + 0.68 * k)
			for j in range(4):
				var a0 = PI * 0.25 + float(j) * PI * 0.5
				draw_line(diorama.screen_of(c + Vector2.from_angle(a0) * rr, 0.1),
					diorama.screen_of(c + Vector2.from_angle(a0 + PI * 0.5) * rr, 0.1),
					_alpha(col, (1.0 - k) * 0.9), 3.0, true)
			for j in range(10):
				var a1 = float(j) * TAU / 10.0 + 0.2
				draw_line(diorama.screen_of(c + Vector2.from_angle(a1) * r * 0.32, 0.08),
					diorama.screen_of(c + Vector2.from_angle(a1 + 0.07) * r * (0.58 + 0.4 * k), 0.08),
					_alpha(col.lightened(0.18), (1.0 - k) * 0.8), 2.3, true)
		"jeer":
			for j in range(3):
				var rad = r * (0.5 + 0.17 * j + 0.3 * k)
				for side in [-1.0, 1.0]:
					draw_line(diorama.screen_of(c + dir * rad + perp * side * 5.0, 0.08),
						diorama.screen_of(c + dir * (rad + 11.0) + perp * side * 13.0, 0.08),
						_alpha(col, (1.0 - k) * (0.85 - 0.12 * j)), 2.2, true)
		"puppet":
			for j in range(-1, 2):
				var off = float(j) * r * 0.36
				draw_line(diorama.screen_of(c + perp * off * 0.35 - dir * r * 0.42, 0.2),
					diorama.screen_of(c + perp * off + dir * r * (0.5 + 0.42 * k), 0.2),
					_alpha(col.lightened(0.18), (1.0 - k) * 0.8), 1.5, true)
				draw_line(diorama.screen_of(c + perp * off + dir * r * (0.5 + 0.42 * k) - perp * 8.0, 0.2),
					diorama.screen_of(c + perp * off + dir * r * (0.5 + 0.42 * k) + perp * 8.0, 0.2),
					_alpha(D.CREAM, (1.0 - k) * 0.65), 1.2, true)
		"lantern":
			for j in range(5):
				var a2 = ang + (float(j) - 2.0) * 0.34 + sin(k * 5.0 + float(j)) * 0.12
				var p = c + Vector2.from_angle(a2) * r * (0.55 + 0.3 * k + 0.08 * sin(float(j) * 2.3))
				draw_circle(diorama.screen_of(p, 0.3 + 0.04 * sin(float(j))), maxf(2.2, 3.6 * (1.0 - k) + 1.2),
					_alpha(col.lightened(0.14 + 0.08 * sin(float(j))), (1.0 - k) * 0.9))
			var arc_pts = PackedVector2Array()
			for j in range(13):
				var aa = ang - 0.7 + 1.4 * float(j) / 12.0
				arc_pts.append(diorama.screen_of(c + Vector2.from_angle(aa) * r * (0.35 + 0.45 * k), 0.06))
			draw_polyline(arc_pts, _alpha(col, (1.0 - k) * 0.55), 1.6, true)
		"bell":
			for j in range(3):
				var rad2 = r * (0.32 + 0.25 * j + 0.62 * k)
				var pts = PackedVector2Array()
				for s in range(19):
					var aa2 = ang - 0.84 + 1.68 * float(s) / 18.0
					pts.append(diorama.screen_of(c + Vector2.from_angle(aa2) * rad2, 0.08 + 0.022 * j))
				draw_polyline(pts, _alpha(col, (1.0 - k) * (0.9 - 0.16 * j)), 2.9 - 0.45 * j, true)
		"curtain":
			for j in range(3):
				var pts2 = PackedVector2Array()
				for s in range(17):
					var t2 = float(s) / 16.0
					var lat = sin(t2 * PI) * sin(t2 * PI * (2.0 + 0.3 * j) + k * 4.2) * r * 0.24
					pts2.append(diorama.screen_of(c + dir * r * t2 + perp * lat, 0.1 + 0.03 * j))
				draw_polyline(pts2, _alpha(col, (1.0 - k) * (0.86 - 0.14 * j)), 3.5 - 0.45 * j, true)
		"choir":
			for j in range(3):
				var base = ang + k * 2.1 + float(j) * TAU / 3.0
				for m in range(2):
					var rad3 = r * (0.55 + 0.13 * m + 0.3 * k)
					var pts3 = PackedVector2Array()
					for s in range(11):
						var aa3 = base + 0.07 * m + 0.72 * float(s) / 10.0
						pts3.append(diorama.screen_of(c + Vector2.from_angle(aa3) * rad3, 0.07 + 0.025 * m))
					draw_polyline(pts3, _alpha(col, (1.0 - k) * (0.82 - 0.18 * m)), 2.6 - 0.45 * m, true)
				var tip2 = c + Vector2.from_angle(base + 0.75) * r * (0.55 + 0.3 * k)
				draw_circle(diorama.screen_of(tip2, 0.11), 2.6 * (1.0 - k) + 0.8, _alpha(col.lightened(0.22), (1.0 - k) * 0.9))
		"clock":
			for j in range(16):
				var a3 = float(j) * TAU / 16.0
				var r_in = 0.86 if j % 4 == 0 else 0.91
				draw_line(diorama.screen_of(c + Vector2.from_angle(a3) * r * r_in, 0.07),
					diorama.screen_of(c + Vector2.from_angle(a3) * r, 0.07), _alpha(col, 0.48 + 0.3 * k), 1.6, true)
			draw_polyline(_ring3(c, r, 36, 0.06), _alpha(col, 0.6), 2.0, true)
			draw_polyline(_ring3(c, r * (0.16 + 0.42 * k), 24, 0.065), _alpha(col.lightened(0.25), (1.0 - k) * 0.8), 2.6, true)
			draw_line(diorama.screen_of(c, 0.09), diorama.screen_of(c + Vector2.from_angle(ang) * r * 0.78, 0.09),
				_alpha(col.lightened(0.25), 0.88), 2.4, true)
			draw_line(diorama.screen_of(c, 0.095), diorama.screen_of(c + Vector2.from_angle(ang + PI * 0.5 + k * 1.5) * r * 0.55, 0.095),
				_alpha(D.CREAM, 0.7), 1.8, true)
		"finale":
			for j in range(2):
				var rad4 = r * (0.32 + 0.74 * k) * (1.0 - 0.24 * j)
				draw_polyline(_ring3(c, rad4, 50, 0.05 + 0.035 * j),
					_alpha(col if j == 0 else D.GOLD.lightened(0.2), (1.0 - k) * (0.92 - 0.25 * j)), 3.4 - 0.6 * j, true)
			for j in range(12):
				var a4 = ang + k * 1.3 + float(j) * TAU / 12.0
				var p2 = c + Vector2.from_angle(a4) * r * (0.56 + 0.34 * k)
				var p3 = c + Vector2.from_angle(a4) * r * (0.69 + 0.39 * k)
				draw_line(diorama.screen_of(p2, 0.08), diorama.screen_of(p3, 0.08),
					_alpha(D.GOLD if j % 2 == 0 else col, (1.0 - k) * 0.9), 2.1, true)
		"needle_fan":
			for j in range(9):
				var aa5 = ang + float(j - 4) * 0.135
				var dd5 = Vector2.from_angle(aa5)
				var len5 = r * (0.26 + 0.74 * k)
				var p4 = c + dd5 * len5
				draw_line(diorama.screen_of(c + dd5 * 15.0, 0.07), diorama.screen_of(p4, 0.07),
					_alpha(col, (1.0 - k) * 0.82), 2.4, true)
				draw_circle(diorama.screen_of(p4, 0.12), 3.6 * (1.0 - k) + 1.2, _alpha(D.CREAM, (1.0 - k) * 0.9))
		"curtain_cut":
			var fade5: float = 1.0 - k
			var top5: Vector2 = c + perp * 22.0
			var bot5: Vector2 = c - perp * 22.0
			var end5: Vector2 = c + dir * r
			draw_polyline(PackedVector2Array([diorama.screen_of(top5, 0.12), diorama.screen_of(end5 + perp * 6.0, 0.12)]), _alpha(col, fade5), 3.0, true)
			draw_polyline(PackedVector2Array([diorama.screen_of(bot5, 0.12), diorama.screen_of(end5 - perp * 6.0, 0.12)]), _alpha(D.CREAM, fade5 * 0.9), 2.0, true)
			for j in range(12):
				var tt5: float = float(j) / 11.0
				var mid5: Vector2 = c + dir * r * tt5
				var spread5: float = 24.0 * (1.0 - tt5 * 0.35)
				draw_line(diorama.screen_of(mid5 + perp * spread5, 0.13), diorama.screen_of(mid5 - perp * spread5, 0.13),
					_alpha(D.CREAM, fade5 * (0.8 - 0.45 * tt5)), 1.5, true)
			draw_circle(diorama.screen_of(end5, 0.13), 5.0 * fade5 + 1.5, _alpha(D.CREAM, fade5))
		"thunder_spark":
			var origin_s: Vector2 = diorama.screen_of(c, 0.2)
			for j in range(5):
				var ray: float = ang + float(j) * TAU / 5.0 + k * 0.6
				var tip: Vector2 = origin_s + Vector2.from_angle(ray) * r * (0.55 + 0.6 * k)
				_draw_screen_bolt(origin_s, tip, ang + float(j) * 2.11, col, (1.0 - k) * 0.86, 1.5)
			draw_circle(origin_s, 5.0 * (1.0 - k) + 2.0, _alpha(D.CREAM, (1.0 - k) * 0.9))
		"storm_mark":
			var mark_col: Color = D.GUILE_COLOR.lightened(0.18)
			var mark_a: float = (1.0 - k) * (1.0 - k)
			draw_polyline(_ring3(c, r * (0.55 + 0.45 * k), 26, 0.09), _alpha(mark_col, mark_a * 0.9), 2.2, true)
			for j in range(4):
				var ma: float = ang + k * 1.2 + float(j) * PI * 0.5
				var m0: Vector2 = diorama.screen_of(c + Vector2.from_angle(ma) * r * (0.55 + 0.45 * k), 0.09)
				var m1: Vector2 = diorama.screen_of(c + Vector2.from_angle(ma + 0.13) * r * (0.8 + 0.25 * k), 0.11)
				draw_line(m0, m1, _alpha(D.CREAM, mark_a), 1.8, true)
		"storm_trail":
			var tail_a: float = 1.0 - k
			var t0: Vector2 = diorama.screen_of(c, 0.19)
			var t1: Vector2 = diorama.screen_of(c + dir * r, 0.2)
			var bolt_seed: float = c.x * 0.017 + anim_time * 97.0
			_draw_screen_bolt(t0, t1, bolt_seed, col, tail_a * 0.92, 2.3)
			var branch_base: Vector2 = t0.lerp(t1, 0.46)
			_draw_screen_bolt(branch_base, branch_base + perp * 21.0 + dir * 16.0, bolt_seed + 4.7, D.GUILE_COLOR.lightened(0.24), tail_a * 0.68, 1.35)
		"storm_bolt":
			var fall_a: float = 1.0 - k
			var top: Vector2 = diorama.screen_of(c + Vector2(-22.0, 8.0), 2.15)
			var foot: Vector2 = diorama.screen_of(c, 0.11)
			var seed_a: float = ang * 4.3 + float(fl.life) * 83.0 + c.x * 0.031
			_draw_screen_bolt(top, foot, seed_a, col, fall_a, 2.8)
			_draw_screen_bolt(top + Vector2(8.0, 0.0), foot + Vector2(10.0, 2.0), seed_a + 2.9, D.GUILE_COLOR.lightened(0.35), fall_a * 0.65, 1.3)
			draw_circle(foot + Vector2(0.0, -7.0), 28.0 * (1.0 - k * 0.55), Color(0.46, 0.8, 1.0, 0.16 * fall_a))
			draw_polyline(_ring3(c, r * (0.55 + 0.55 * k), 30, 0.075), _alpha(D.CREAM, fall_a * 0.9), 2.2, true)
			draw_polyline(_ring3(c, r * (0.42 + 0.5 * k), 30, 0.07), _alpha(col, fall_a * 0.85), 1.7, true)
			for j in range(6):
				var sp: Vector2 = c + Vector2.from_angle(ang + float(j) * TAU / 6.0) * r * (0.72 + 0.55 * k)
				var spl: Vector2 = diorama.screen_of(sp, 0.16)
				draw_circle(spl, 2.5 * fall_a + 0.7, _alpha(D.CREAM, fall_a * 0.92))
		"thunder_burst":
			var burst_a: float = 1.0 - k
			var body: Vector2 = diorama.screen_of(c, 0.13)
			draw_circle(body, r * (0.12 + 0.22 * k), Color(0.25, 0.63, 1.0, 0.16 * burst_a))
			for j in range(7):
				var ba: float = ang + float(j) * TAU / 7.0
				var from_w: Vector2 = c + Vector2.from_angle(ba) * r * 0.1
				var to_w: Vector2 = c + Vector2.from_angle(ba + 0.06 * sin(float(j))) * r * (0.42 + 0.65 * k)
				_draw_screen_bolt(diorama.screen_of(from_w, 0.13), diorama.screen_of(to_w, 0.12), ba * 3.0 + float(fl.life) * 67.0, col if j % 2 == 0 else D.GUILE_COLOR.lightened(0.2), burst_a, 2.5)
			for j in range(12):
				var ex: Vector2 = c + Vector2.from_angle(ang + float(j) * TAU / 12.0 + k) * r * (0.45 + 0.86 * k)
				var exs: Vector2 = diorama.screen_of(ex, 0.16 + 0.04 * float(j % 3))
				draw_circle(exs, 2.8 * burst_a + 0.8, _alpha(D.CREAM, burst_a * 0.9))
			draw_polyline(_ring3(c, r * (0.28 + 0.76 * k), 44, 0.095), _alpha(D.CREAM, burst_a * 0.88), 2.8, true)
			draw_polyline(_ring3(c, r * (0.22 + 0.6 * k), 44, 0.08), _alpha(col, minf(1.0, burst_a * 2.0)), 1.6, true)
		"thunder_ring":
			var ring_a: float = 1.0 - k
			var rr2: float = r * (0.16 + 0.84 * k)
			draw_polyline(_ring3(c, rr2, 70, 0.08), _alpha(col, ring_a * 0.86), 3.0 + 1.6 * k, true)
			draw_polyline(_ring3(c, rr2 * 0.97, 70, 0.075), _alpha(D.CREAM, ring_a * 0.75), 1.3, true)
			for j in range(24):
				var ta: float = float(j) * TAU / 24.0 + ang + k * 0.25
				var pa: Vector2 = c + Vector2.from_angle(ta) * rr2
				var pb: Vector2 = c + Vector2.from_angle(ta + 0.07 * sin(float(j) * 2.3)) * (rr2 + (16.0 if j % 3 == 0 else 8.0))
				draw_line(diorama.screen_of(pa, 0.095), diorama.screen_of(pb, 0.11), _alpha(col if j % 3 == 0 else D.CREAM, ring_a * 0.75), 1.6, true)
		"petal_spark":
			# A tiny paper flower opening over the grateful first target.
			var ps_center: Vector2 = diorama.screen_of(c, 0.27)
			var ps_fade: float = 1.0 - k
			draw_circle(ps_center, r * (0.16 + 0.2 * k), Color(1.0, 0.64, 0.72, 0.11 * ps_fade))
			draw_arc(ps_center, r * (0.25 + 0.63 * k), ang + k * 1.7, ang + k * 1.7 + PI * 1.34, 18, _alpha(D.CREAM, ps_fade * 0.78), 1.8, true)
			for j in range(6):
				var ps_a: float = ang + float(j) * TAU / 6.0 + k * 1.6
				var ps_d: Vector2 = Vector2.from_angle(ps_a)
				var ps_v: Vector2 = Vector2(-ps_d.y, ps_d.x)
				var ps_r: float = r * (0.24 + 0.76 * k) * (1.0 - 0.14 * float(j % 2))
				var ps_tip: Vector2 = diorama.screen_of(c + ps_d * ps_r, 0.27 + 0.035 * float(j % 2))
				var ps_bloom := PackedVector2Array([
					ps_center.lerp(ps_tip, 0.12) + ps_v * 3.0,
					ps_center.lerp(ps_tip, 0.61) + ps_v * (4.7 + 1.7 * float(j % 2)),
					ps_tip,
					ps_center.lerp(ps_tip, 0.61) - ps_v * (4.7 + 1.7 * float(j % 2)),
					ps_center.lerp(ps_tip, 0.12) - ps_v * 3.0,
				])
				draw_colored_polygon(ps_bloom, _alpha(col.lightened(0.24) if j % 2 == 0 else col, ps_fade * 0.88))
				draw_polyline(ps_bloom, _alpha(D.CREAM, ps_fade * 0.86), 1.1, true)
				draw_circle(ps_tip, maxf(0.9, 2.2 * ps_fade), _alpha(D.CREAM, ps_fade))
			draw_circle(ps_center, 3.2 * ps_fade + 0.8, _alpha(D.CREAM, ps_fade * 0.95))
			draw_circle(ps_center, 1.6 * ps_fade + 0.6, _alpha(D.GOLD, ps_fade))


func _draw_cast_preview_3d(color: Color, reach: float, radius: float) -> void:
	var target = _clamped_cursor(reach, 60.0)
	var pulse = 0.65 + 0.22 * sin(anim_time * 4.0)
	draw_polyline(_ring3(target, radius, 36), _alpha(color, 0.55 * pulse), 1.8, true)
	draw_polyline(_ring3(target, radius * 0.55, 24, 0.05), _alpha(color, 0.38 * pulse), 1.4, true)
	draw_line(diorama.screen_of(player.pos, 0.06), diorama.screen_of(target, 0.05), _alpha(color, 0.22), 1.2, true)
	draw_circle(diorama.screen_of(target, 0.06), 3.0, _alpha(color, 0.7))


# ---------- main menu ----------
func _draw_menu_backdrop() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#0c0b15"))
	for i in range(8):
		var rr = 610.0 - i * 64.0
		draw_circle(Vector2(280.0, 220.0), rr, Color(0.86, 0.29, 0.39, 0.014))
	# Soft spotlights & dust behind everything.
	_poly([Vector2(270, -30), Vector2(470, -30), Vector2(900, 720), Vector2(480, 720)], Color(0.96, 0.75, 0.51, 0.022))
	_poly([Vector2(900, -30), Vector2(1040, -30), Vector2(1300, 720), Vector2(1060, 720)], Color(0.56, 0.42, 0.9, 0.022))
	for d in dust:
		var yy = fposmod(float(d.y) + anim_time * float(d.sp), 720.0)
		var xx = float(d.x) + sin(anim_time * 0.35 + float(d.ph)) * float(d.amp)
		var a = 0.12 + 0.14 * sin(anim_time * 0.8 + float(d.ph))
		draw_circle(Vector2(xx, yy), float(d.r), Color(0.98, 0.86, 0.67, maxf(0.0, a)))
	# Heavy velvet side curtains.
	var curtain_cols = [Color("#2b1424"), Color("#371a2d"), Color("#261121"), Color("#3c1c32"), Color("#2e1628"), Color("#34192d")]
	for side in range(2):
		for i in range(6):
			var x0 = float(i) * 33.0
			var sway = sin(anim_time * 0.45 + i * 0.7) * 7.0
			var pts = [
				Vector2(x0, 0.0), Vector2(x0 + 38.0, 0.0),
				Vector2(x0 + 42.0 + sway, 720.0), Vector2(x0 - 6.0, 720.0),
			]
			if side == 1:
				for k in range(pts.size()):
					pts[k] = Vector2(1280.0 - pts[k].x, pts[k].y)
			_poly(pts, curtain_cols[(i + side) % curtain_cols.size()])
		# rope tie
		var rope_x = 6.0 if side == 0 else 1274.0
		draw_line(Vector2(rope_x, 108.0), Vector2(rope_x + (145.0 if side == 0 else -145.0), 154.0), _alpha(D.GOLD, 0.22), 2.0, true)
	# Top valance
	draw_rect(Rect2(0, 0, 1280, 25), Color("#160d19"))
	for i in range(22):
		var cx = i * 62.0 + 20.0
		draw_arc(Vector2(cx, 22.0), 30.0, 0.0, PI, 12, Color("#3c1c32"), 6.0, true)
		draw_circle(Vector2(cx, 52.0), 2.6, _alpha(D.GOLD, 0.45))
	# Vignette darkening at bottom corners.
	_poly([Vector2(0, 610), Vector2(350, 720), Vector2(0, 720)], Color(0.02, 0.02, 0.03, 0.38))
	_poly([Vector2(1280, 610), Vector2(930, 720), Vector2(1280, 720)], Color(0.02, 0.02, 0.03, 0.38))


func _draw_menu() -> void:
	# Title block.
	_txt(f_sans, Vector2(64, 36), "终 场 剧 院   呈 献", 12, Color("#d9b57d"))
	_txt(f_mono, Vector2(228, 36), "·   NIGHT 013   ·   ONE PERFORMANCE ONLY", 10, _alpha(D.MUTED, 0.8))
	draw_string(f_display, Vector2(60, 134), "终场铃", HORIZONTAL_ALIGNMENT_LEFT, -1, 94, Color("#070710"))
	draw_string(f_display, Vector2(56, 130), "终场铃", HORIZONTAL_ALIGNMENT_LEFT, -1, 94, D.CREAM)
	draw_string(f_display, Vector2(430, 88), "LAST ENCORE", HORIZONTAL_ALIGNMENT_LEFT, -1, 31, Color("#f1cb8c"))
	draw_line(Vector2(432, 99), Vector2(705, 99), _alpha(D.GOLD, 0.42), 1.5, true)
	_txt(f_sans, Vector2(432, 122), "三夜连台  ·  十五场戏  ·  把自己演回来", 14, Color("#c9b9bc"))
	_txt(f_mono, Vector2(952, 38), "ROGUELIKE VARIETY SHOW", 10, _alpha(D.MUTED, 0.7))
	_txt(f_mono, Vector2(952, 57), "THREE NIGHTS / FIFTEEN ROOMS", 10, _alpha(D.MUTED, 0.55))
	draw_line(Vector2(62, 158), Vector2(1218, 158), _alpha(D.GOLD, 0.2), 1.0, true)
	# Character cards.
	for i in range(3):
		_draw_menu_card(i)
	# Start button.
	var hover = MENU_START_RECT.has_point(_mouse())
	var c = D.CHARS[menu_sel]
	if hover:
		_fill_round(MENU_START_RECT.grow(4.0), _alpha(c.accent, 0.13), 30)
	_fill_round(MENU_START_RECT, Color("#f3d18d") if hover else Color("#efc477"), 26, Color("#fff1cf"), 1)
	_center(f_sans, "登台开演   ·   ENTER", 640.0, 655.0, 19, Color("#1b111a"))
	_center(f_sans, "1 / 2 / 3 选择角色    ·    WASD / 方向键 移动    ·    鼠标瞄准 + 左键挥击    ·    Q 技能    ·    Space 闪步    ·    Esc 暂停", 640.0, 700.0, 12, Color("#b6a8ad"))


func _draw_menu_card(i: int) -> void:
	var c = D.CHARS[i]
	var base = _menu_card_rect(i)
	var rect = base
	var selected = (i == menu_sel)
	var hover = base.has_point(_mouse())
	if selected:
		rect.position.y -= 6.0
	# card shadow + body
	_fill_round(Rect2(rect.position.x + 3.0, rect.position.y + 5.0, rect.size.x, rect.size.y), Color(0.01, 0.01, 0.03, 0.33), 18)
	var bg = Color("#1c1827") if not selected else Color("#272030")
	if hover and not selected:
		bg = Color("#211c2f")
	_fill_round(rect, bg, 18, _alpha(c.color, 0.95 if selected else (0.46 if hover else 0.23)), 2 if selected else 1)
	# top accent bar
	_fill_round(Rect2(rect.position.x + 24.0, rect.position.y + 1.0, 66.0 if selected else 36.0, 3.0), _alpha(c.accent, 0.95), 2)
	# header row
	_txt(f_sans, Vector2(rect.position.x + 24.0, rect.position.y + 35.0), c.role, 15, c.accent)
	_txt(f_mono, Vector2(rect.position.x + 24.0, rect.position.y + 51.0), c.english, 8, _alpha(D.MUTED, 0.8))
	var num_w = _tw(f_display, "01", 30)
	_txt(f_display, Vector2(rect.end.x - 24.0 - num_w, rect.position.y + 49.0), "%02d" % (i + 1), 30, _alpha(c.color, 0.85))
	# little underfoot stage halo + the actor illustration
	var art_pos = rect.position + Vector2(rect.size.x * 0.5, 111.0)
	_oval(art_pos + Vector2(0.0, 37.0), 70.0, 17.0, _alpha(c.color, 0.1))
	draw_arc(art_pos + Vector2(0.0, 37.0), 58.0, 0.12, PI - 0.12, 24, _alpha(c.accent, 0.25), 1.5, true)
	_draw_character(art_pos, -PI * 0.5, i, anim_time * 2.4 + i * 1.3, 0.0, 1.76)
	# name + tagline
	_center(f_display, c.name, rect.position.x + rect.size.x * 0.5, rect.position.y + 207.0, 34, D.CREAM)
	_center(f_sans, c.tagline, rect.position.x + rect.size.x * 0.5, rect.position.y + 230.0, 12, Color("#d2c4bf"))
	draw_line(Vector2(rect.position.x + 24.0, rect.position.y + 246.0), Vector2(rect.end.x - 24.0, rect.position.y + 246.0), _alpha(c.color, 0.3), 1.0, true)
	# Passive
	_txt(f_sans, Vector2(rect.position.x + 24.0, rect.position.y + 270.0), "被动  ·  " + c.passive_name, 14, c.accent)
	_left_block(f_sans, c.passive_text, rect.position.x + 24.0, rect.position.y + 291.0, 12, Color("#d8ccc3"), 17.5)
	# Skill
	_txt(f_sans, Vector2(rect.position.x + 24.0, rect.position.y + 337.0), "Q 技能  ·  " + c.skill_name, 14, Color("#f2c279"))
	_left_block(f_sans, c.skill_line, rect.position.x + 24.0, rect.position.y + 357.0, 12, Color("#d8ccc3"), 17.0)
	_txt(f_sans, Vector2(rect.position.x + 24.0, rect.position.y + 392.0), c.skill_detail, 10, _alpha(c.accent, 0.86))
	# Footer: starting kit.
	var foot_y = rect.position.y + 415.0
	draw_line(Vector2(rect.position.x + 24.0, foot_y - 16.0), Vector2(rect.end.x - 24.0, foot_y - 16.0), _alpha(c.color, 0.18), 1.0, true)
	_txt(f_sans, Vector2(rect.position.x + 24.0, foot_y), "生命 %d    ·    %s    ·    初始：%s" % [int(c.hp), c.traits, D.WEAPONS[c.weapon].name], 11, Color("#aea0ad"))
	if selected:
		_fill_round(Rect2(rect.position.x + rect.size.x - 138.0, rect.position.y + 25.0, 62.0, 21.0), _alpha(c.accent, 0.14), 10, _alpha(c.accent, 0.6), 1)
		_center(f_sans, "已选中", rect.position.x + rect.size.x - 107.0, rect.position.y + 40.0, 11, c.accent)


# ---------- the three midnight performers (procedural cut-out art) ----------
func _draw_character(pos: Vector2, ang: float, ci: int, walk_t: float, flash: float = 0.0, scale: float = 1.0) -> void:
	var c = D.CHARS[ci]
	_draw_shadow(pos, 27.0 * scale, 0.32)
	var bob = sin(walk_t * 2.0) * 1.4 * scale
	draw_set_transform(pos + Vector2(0.0, bob), ang, Vector2(scale, scale))
	match ci:
		0:
			_art_ati(walk_t)
		1:
			_art_white(walk_t)
		2:
			_art_xiang(walk_t)
		3:
			_art_jingzhe(walk_t)
		_:
			_art_feiling(walk_t)
	if flash > 0.0:
		draw_circle(Vector2.ZERO, 26.0, Color(1.0, 0.96, 0.9, minf(0.6, flash * 3.8)))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _art_ati(wt: float) -> void:
	var wave = sin(wt * 1.5) * 4.0
	# ribbon tails
	_poly([Vector2(-17, -13), Vector2(-36, -23 + wave), Vector2(-48, -15 + wave), Vector2(-21, -4)], Color("#a63549"))
	_poly([Vector2(-17, 5), Vector2(-38, 10 - wave), Vector2(-45, 23 - wave), Vector2(-20, 16)], Color("#772d43"))
	# arms and drumsticks
	draw_line(Vector2(0, -17), Vector2(15, -26), Color("#f0cba7"), 5.0, true)
	draw_line(Vector2(0, 17), Vector2(15, 26), Color("#f0cba7"), 5.0, true)
	draw_line(Vector2(15, -26), Vector2(22, -30), Color("#f4c574"), 3.2, true)
	draw_line(Vector2(15, 26), Vector2(22, 30), Color("#f4c574"), 3.2, true)
	draw_circle(Vector2(22, -30), 3.1, Color("#f6ca80"))
	draw_circle(Vector2(22, 30), 3.1, Color("#f6ca80"))
	# upright bass drum seen from above
	draw_circle(Vector2.ZERO, 23.0, Color("#36141f"))
	draw_circle(Vector2.ZERO, 21.0, Color("#b33e51"))
	draw_circle(Vector2.ZERO, 17.2, Color("#edd7b0"))
	draw_arc(Vector2.ZERO, 19.2, 0.0, TAU, 44, Color("#f1c17a"), 2.2, true)
	for k in range(8):
		var a = TAU * float(k) / 8.0 + 0.25
		draw_circle(Vector2.from_angle(a) * 20.0, 1.5, Color("#f8d596"))
	for k in range(4):
		var a1 = TAU * float(k) / 4.0 + 0.15
		var a2 = a1 + 0.36
		draw_line(Vector2.from_angle(a1) * 15.2, Vector2.from_angle(a2) * 9.5, Color("#9b6957"), 1.3, true)
		draw_line(Vector2.from_angle(a2) * 15.2, Vector2.from_angle(a1) * 9.5, Color("#9b6957"), 1.3, true)
	# brass metronome head, pointing forward
	draw_circle(Vector2(16, 0), 12.0, Color("#341520"))
	draw_circle(Vector2(16, 0), 10.5, Color("#e6af5f"))
	draw_arc(Vector2(16, 0), 7.6, PI * 0.62, PI * 1.38, 10, Color("#7a4b23"), 1.4, true)
	var pend = sin(wt * 5.0) * 5.0
	draw_line(Vector2(14.5, 0), Vector2(21.5, pend), Color("#4a2330"), 1.8, true)
	draw_circle(Vector2(21.5, pend), 2.2, Color("#fff0cf"))
	draw_circle(Vector2(24.0, -4.0), 2.0, Color("#28121e"))
	draw_circle(Vector2(24.0, 4.0), 2.0, Color("#28121e"))


func _art_white(wt: float) -> void:
	var wave = sin(wt * 1.4) * 3.5
	# sleeves and hands
	draw_line(Vector2(0, -15), Vector2(15, -23), Color("#48b3a1"), 5.0, true)
	draw_line(Vector2(0, 15), Vector2(15, 23), Color("#48b3a1"), 5.0, true)
	draw_circle(Vector2(16, -24), 3.2, Color("#f2d7bf"))
	draw_circle(Vector2(16, 24), 3.2, Color("#f2d7bf"))
	# trailing measuring-tape ribbon
	var tape = [Vector2(-12, 7), Vector2(-23, 16 + wave), Vector2(-37, 9 - wave), Vector2(-49, 17 + wave * 0.6)]
	draw_polyline(PackedVector2Array(tape), Color("#7e6548"), 6.0, true)
	draw_polyline(PackedVector2Array(tape), Color("#ecd59f"), 4.0, true)
	for j in range(1, tape.size()):
		var tp = tape[j]
		draw_line(tp + Vector2(-1.2, -2.0), tp + Vector2(-1.2, 2.0), Color("#8d6b44"), 1.2, true)
	# layered teal skirt
	_poly([Vector2(-10, -13), Vector2(-27, -23 - wave), Vector2(-30, -13), Vector2(-15, -4)], Color("#1e5a66"))
	_poly([Vector2(-10, 13), Vector2(-27, 25 + wave), Vector2(-32, 13), Vector2(-15, 4)], Color("#1e5a66"))
	_poly([Vector2(-12, -5), Vector2(-34, 0), Vector2(-12, 6)], Color("#1a4c5a"))
	_oval(Vector2(-2, 0), 19.0, 21.0, Color("#16505a"))
	_oval(Vector2(-1, -1), 16.5, 18.0, Color("#2a8a89"))
	_oval(Vector2(1, -2), 11.5, 13.0, Color("#4bbda9"))
	for k in range(5):
		var a = PI * 0.72 + float(k) * PI * 0.14
		draw_circle(Vector2(-2, 0) + Vector2.from_angle(a) * 17.0, 2.3, Color("#9be8d2"))
	# cream collar points
	_poly([Vector2(6, -8), Vector2(14, -3), Vector2(8, 0), Vector2(14, 3), Vector2(6, 8)], Color("#f0e1bd"))
	# tomato pincushion as a head (with pins at the back like a halo)
	var pin_angles = [-2.68, -2.18, -1.68, 1.68, 2.18, 2.68]
	for k in range(pin_angles.size()):
		var pa = float(pin_angles[k]) + sin(wt + k) * 0.035
		var p1 = Vector2(12, 0) + Vector2.from_angle(pa) * 11.0
		var p2 = Vector2(12, 0) + Vector2.from_angle(pa) * 20.5
		draw_line(p1, p2, Color("#ffe3a4"), 1.6, true)
		draw_circle(p2, 2.2, Color("#ffe9b7"))
	draw_circle(Vector2(12, 0), 15.0, Color("#321729"))
	draw_circle(Vector2(12, 0), 13.2, Color("#cf4e66"))
	draw_arc(Vector2(12, 0), 9.8, 0.0, TAU, 24, Color(1.0, 0.68, 0.74, 0.35), 1.2, true)
	draw_polyline(_oval_pts(Vector2(12, 0), 4.0, 12.0), _alpha(Color("#8f2e49"), 0.65), 1.2, true)
	draw_polyline(_oval_pts(Vector2(12, 0), 10.5, 4.8), _alpha(Color("#8f2e49"), 0.45), 1.1, true)
	draw_circle(Vector2(19.5, -4.2), 2.0, Color("#26131f"))
	draw_circle(Vector2(19.5, 4.2), 2.0, Color("#26131f"))
	draw_circle(Vector2(20.1, -4.8), 0.65, Color("#ffe4cf"))
	draw_circle(Vector2(20.1, 3.6), 0.65, Color("#ffe4cf"))


func _art_xiang(wt: float) -> void:
	var rattle = sin(wt * 1.1) * 2.0
	# wind-up key at the back
	draw_line(Vector2(-18, 0), Vector2(-31, 0), Color("#d1a263"), 3.5, true)
	draw_arc(Vector2(-33, 0), 5.0, 0.0, TAU, 16, Color("#efc27b"), 2.8, true)
	draw_arc(Vector2(-24, 0), 4.0, 0.0, TAU, 16, Color("#efc27b"), 2.4, true)
	# little feet behind the cabinet
	draw_circle(Vector2(-12, -16), 5.5, Color("#3a251b"))
	draw_circle(Vector2(-12, 16), 5.5, Color("#3a251b"))
	# arms carrying the day's folding stool
	draw_line(Vector2(2, -20), Vector2(21, -20 + rattle), Color("#b88050"), 5.5, true)
	draw_line(Vector2(2, 20), Vector2(21, 20 - rattle), Color("#b88050"), 5.5, true)
	draw_circle(Vector2(23, -20 + rattle), 4.2, Color("#efd0a8"))
	draw_circle(Vector2(23, 20 - rattle), 4.2, Color("#efd0a8"))
	# wooden cabinet body, top-down octagonal chest
	_poly([Vector2(-22, -18), Vector2(-13, -23), Vector2(12, -23), Vector2(21, -17), Vector2(21, 17), Vector2(12, 23), Vector2(-13, 23), Vector2(-22, 18)], Color("#2a1b15"))
	_poly([Vector2(-19, -16), Vector2(-11, -20), Vector2(10, -20), Vector2(17, -15), Vector2(17, 15), Vector2(10, 20), Vector2(-11, 20), Vector2(-19, 16)], Color("#996438"))
	draw_line(Vector2(-10, -12), Vector2(1, -12), Color("#b78454"), 1.1, true)
	draw_line(Vector2(-10, 10), Vector2(1, 12), Color("#b78454"), 1.1, true)
	draw_line(Vector2(-11, -2), Vector2(1, -1), Color("#b78454"), 1.0, true)
	# the old trapdoor panel at the front
	_poly([Vector2(4, -13), Vector2(18, -11), Vector2(18, 11), Vector2(4, 13)], Color("#aa7749"))
	_polyline([Vector2(4, -13), Vector2(18, -11), Vector2(18, 11), Vector2(4, 13)], Color("#5c3a28"), 2.2, true)
	draw_line(Vector2(8, -12), Vector2(8, 12), Color("#edc077"), 1.6, true)
	draw_line(Vector2(14, -11), Vector2(14, 11), Color("#edc077"), 1.6, true)
	for p in [Vector2(-14, -17), Vector2(13, -17), Vector2(-14, 17), Vector2(13, 17)]:
		draw_circle(p, 2.8, Color("#edbf78"))
		draw_circle(p, 1.1, Color("#6f4a2e"))
	# small stagehand peeking out at the front
	draw_circle(Vector2(22, 0), 10.0, Color("#2e1b16"))
	draw_circle(Vector2(22, 0), 8.6, Color("#e8c096"))
	_oval(Vector2(18.0, 0), 7.5, 9.0, Color("#493025"))
	draw_line(Vector2(22, -8), Vector2(27, -6), Color("#493025"), 2.4, true)
	draw_circle(Vector2(27, -3.3), 1.8, Color("#20141b"))
	draw_circle(Vector2(27, 3.3), 1.8, Color("#20141b"))


func _art_jingzhe(wt: float) -> void:
	var wave = sin(wt * 1.65) * 3.2
	var flicker = sin(wt * 4.4) * 1.4
	# Forks of the swallow-tail coat streaming behind the caller.
	_poly([Vector2(-8, -12), Vector2(-27, -25 + wave), Vector2(-49, -22 + wave * 1.4), Vector2(-34, -8), Vector2(-18, -3)], Color("#112243"))
	_poly([Vector2(-8, 12), Vector2(-25, 25 - wave), Vector2(-45, 25 + wave * 1.3), Vector2(-31, 10), Vector2(-17, 3)], Color("#172e57"))
	_poly([Vector2(-15, -14), Vector2(-36, -30 + wave), Vector2(-42, -25 + wave), Vector2(-20, -8)], Color("#27698b"))
	_poly([Vector2(-15, 14), Vector2(-33, 31 - wave), Vector2(-39, 26 - wave), Vector2(-20, 8)], Color("#1e547b"))
	for side in [-1.0, 1.0]:
		draw_line(Vector2(-18, side * 12), Vector2(-40, side * (22 + wave * 0.3)), Color("#f3c16c"), 1.3, true)
	# Sleeves and gloved hands: one holds a conductor's rod, the other a golden playbill.
	draw_line(Vector2(0, -15), Vector2(14, -25), Color("#274678"), 6.0, true)
	draw_circle(Vector2(15, -26), 3.5, Color("#edf3df"))
	draw_line(Vector2(18, -29), Vector2(38, -35), Color("#f3c16c"), 2.3, true)
	draw_circle(Vector2(38, -35), 2.8, Color("#f6df9d"))
	var star = Vector2(41, -36)
	for j in range(4):
		draw_line(star + Vector2.from_angle(float(j) * PI * 0.5 + anim_time * 1.4) * 3.0,
			star + Vector2.from_angle(float(j) * PI * 0.5 + anim_time * 1.4) * 8.0, Color("#9cecff"), 1.4, true)
	draw_line(Vector2(0, 15), Vector2(13, 23), Color("#274678"), 6.0, true)
	draw_line(Vector2(14, 24), Vector2(29, 28), Color("#f3c16c"), 2.1, true)
	_poly([Vector2(25, 20), Vector2(36, 22), Vector2(37, 35), Vector2(26, 32)], Color("#f5e3bb"))
	draw_line(Vector2(28, 25), Vector2(34, 26), Color("#ba8351"), 1.2, true)
	draw_line(Vector2(28, 29), Vector2(33, 30), Color("#d3a468"), 1.0, true)
	draw_circle(Vector2(33, 33), 1.8, Color("#db5b6d"))
	# Cascade of indigo cloth and its bright piping.
	_poly([Vector2(-19, -18), Vector2(-6, -24), Vector2(6, -20), Vector2(8, 18), Vector2(-4, 23), Vector2(-18, 18), Vector2(-23, 0)], Color("#10172e"))
	_oval(Vector2(-1, 0), 20.0, 25.0, Color("#17284d"))
	_oval(Vector2(2, 0), 15.0, 20.0, Color("#294c80"))
	for side in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([Vector2(-16, side * 16), Vector2(0, side * 21), Vector2(13, side * 13)]), Color("#f0bd6e"), 1.8, true)
		draw_circle(Vector2(4, side * 13), 2.3, Color("#f4d899"))
		draw_circle(Vector2(0, side * 8), 1.5, Color("#a6e6f2"))
	# The lightning sigil in the middle of the coat.
	draw_polyline(PackedVector2Array([Vector2(-7 + flicker, -6), Vector2(0, -3), Vector2(-4, 2), Vector2(5 + flicker, 4)]), Color("#76e6ff"), 2.5, true)
	draw_polyline(PackedVector2Array([Vector2(-5, 7), Vector2(2, 5), Vector2(0, 11)]), Color("#f4c46f"), 1.6, true)
	# High collar points under the mask.
	_poly([Vector2(5, -14), Vector2(18, -20), Vector2(13, -9)], Color("#f4e5c7"))
	_poly([Vector2(5, 14), Vector2(18, 20), Vector2(13, 9)], Color("#f4e5c7"))
	# A wide, slightly tilted broadcast hat. Its cyan band and gold pin read from above.
	draw_circle(Vector2(6, 0), 21.5, Color("#080e1c"))
	draw_circle(Vector2(6, 0), 20.0, Color("#213b67"))
	draw_arc(Vector2(6, 0), 19.2, -1.1, 1.65, 24, Color("#f2c379"), 2.2, true)
	_oval(Vector2(7, 0), 14.5, 16.0, Color("#172b4d"))
	_oval(Vector2(7, 0), 13.5, 15.0, Color("#38b6d5"))
	draw_arc(Vector2(7, 0), 12.0, 0.1, 2.8, 16, Color("#b9f5ff"), 1.2, true)
	draw_polyline(PackedVector2Array([Vector2(3, -8), Vector2(10, -2), Vector2(5 + flicker * 0.3, 1), Vector2(13, 7)]), Color("#f9e5a6"), 2.8, true)
	# The porcelain face sits beneath the brim, with a little theatrical eye paint.
	_oval(Vector2(19, 0), 10.0, 8.4, Color("#f6edd6"))
	draw_arc(Vector2(19, 0), 9.7, 1.4, 4.9, 18, Color("#caa876"), 1.1, true)
	draw_polyline(PackedVector2Array([Vector2(20, -5.2), Vector2(26, -3.1)]), Color("#1f3656"), 1.6, true)
	draw_polyline(PackedVector2Array([Vector2(20, 5.2), Vector2(26, 3.1)]), Color("#1f3656"), 1.6, true)
	draw_line(Vector2(23, -1.3), Vector2(22, 1.5), Color("#d08c51"), 1.1, true)
	draw_arc(Vector2(23, 1.5), 3.2, 0.15, PI - 0.65, 8, Color("#7d3940"), 1.2, true)
	draw_circle(Vector2(17.5, -5.2), 1.4, Color("#f3bb70"))
	draw_circle(Vector2(17.5, 5.2), 1.4, Color("#f3bb70"))
	# Two crackling feather-plumes crown the costume without hiding the brim.
	for side in [-1.0, 1.0]:
		var pl = PackedVector2Array([Vector2(0, side * 6), Vector2(-11, side * (16 + wave)), Vector2(-25, side * (22 + wave * 0.7))])
		draw_polyline(pl, Color("#55c9e8"), 2.2, true)
		draw_circle(pl[2], 2.0, Color("#f7de9b"))
		draw_line(pl[1], pl[1] + Vector2(-3, side * 6), Color("#91eaff"), 1.1, true)


func _art_feiling(wt: float) -> void:
	var sway: float = sin(wt * 1.8) * 2.6
	var gleam: float = 0.5 + 0.5 * sin(anim_time * 3.6)
	# A fan of wine-red showgirl plumes and coat tails trails behind her.
	for side in [-1.0, 1.0]:
		_poly([Vector2(-2, side * 5), Vector2(-24, side * (15 + sway * 0.25)), Vector2(-50, side * (25 + sway)), Vector2(-31, side * 10), Vector2(-11, side * 2)], Color("#752541"))
		_poly([Vector2(-6, side * 3), Vector2(-26, side * (11 + sway * 0.25)), Vector2(-40, side * (20 + sway)), Vector2(-22, side * 5)], Color("#c74a6b"))
		draw_polyline(PackedVector2Array([Vector2(-8, side * 4), Vector2(-29, side * (14 + sway * 0.4)), Vector2(-45, side * (23 + sway))]), Color("#f2bb6f"), 1.6, true)
		for j in range(3):
			var pt: Vector2 = Vector2(-14 - float(j) * 8.0, side * (8.0 + float(j) * 4.6 + sway * 0.5))
			draw_line(pt, pt + Vector2(-2.0, side * 6.0), Color("#f5d391"), 1.3, true)
		# A pin-feather curling outward keeps the silhouette asymmetric and lively.
		draw_polyline(PackedVector2Array([Vector2(-5, side * 4), Vector2(-15, side * (24 + sway * 0.8)), Vector2(-29, side * (31 + sway))]), Color("#f5ce91"), 2.3, true)
		draw_line(Vector2(-29, side * (31 + sway)), Vector2(-35, side * (24 + sway)), Color("#ef6d8d"), 1.5, true)
	# Tiny heeled boots tucked behind the coat.
	for side in [-1.0, 1.0]:
		draw_line(Vector2(-8, side * 9), Vector2(-21, side * (14 + sway * 0.4)), Color("#2d182d"), 6.0, true)
		draw_circle(Vector2(-22, side * (14 + sway * 0.4)), 3.8, Color("#6c324f"))
	# Structured cabaret coat and its wine-glass peplum.
	_oval(Vector2(-4, 0), 23.5, 21.0, Color("#2c172a"))
	_oval(Vector2(-2, 0), 20.8, 18.4, Color("#8e2f50"))
	_oval(Vector2(0, 0), 15.4, 13.5, Color("#d45576"))
	for side in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([Vector2(-15, side * 15), Vector2(-3, side * 19), Vector2(10, side * 12)]), Color("#f2c27a"), 2.0, true)
		draw_circle(Vector2(-8, side * 14), 2.1, Color("#f8dd9b"))
		draw_circle(Vector2(2, side * 12), 1.6, Color("#ffd7da"))
	# Tailored gold star waistcoat, high collar and ruffle.
	_poly([Vector2(4, -9), Vector2(13, -7), Vector2(14, 7), Vector2(4, 9), Vector2(0, 0)], Color("#f2c279"))
	_poly([Vector2(5, -5), Vector2(11, -4), Vector2(11, 4), Vector2(5, 5), Vector2(2, 0)], Color("#40243a"))
	draw_circle(Vector2(7.5, 0), 2.4, Color("#ffe2a1"))
	for side in [-1.0, 1.0]:
		_poly([Vector2(9, side * 5), Vector2(16, side * 12), Vector2(12, side * 3)], Color("#f8dfb3"))
		# Puffed sleeves with epaulettes.
		draw_line(Vector2(0, side * 17), Vector2(14, side * 24), Color("#63233e"), 7.0, true)
		draw_line(Vector2(1, side * 17), Vector2(14, side * 24), Color("#ba4261"), 4.6, true)
		draw_circle(Vector2(3, side * 20), 5.1, Color("#f0bb70"))
		draw_circle(Vector2(3, side * 20), 2.0, Color("#fff0c1"))
		draw_circle(Vector2(16, side * 25), 3.5, Color("#f5d9c1"))
		# Twin brass flare pistols in her hands: flared muzzles, filigree and a
		# tiny living spark at each barrel.
		draw_line(Vector2(16, side * 25), Vector2(30, side * 21), Color("#c18a4e"), 4.4, true)
		draw_line(Vector2(17, side * 25), Vector2(30, side * 21), Color("#f9d991"), 2.2, true)
		_poly([Vector2(26, side * 22), Vector2(35, side * 18), Vector2(42, side * 18), Vector2(42, side * 24), Vector2(34, side * 25)], Color("#e6b766"))
		draw_circle(Vector2(42, side * 21), 4.5, Color("#ffe3a0"))
		draw_circle(Vector2(42, side * 21), 2.4, Color("#6b2b37"))
		draw_arc(Vector2(42, side * 21), 5.1, 0.0, TAU, 12, Color("#fff2ca"), 1.0, true)
		for j in range(3):
			var fa: float = anim_time * 4.0 + float(j) * TAU / 3.0
			draw_line(Vector2(45, side * 21), Vector2(45, side * 21) + Vector2.from_angle(fa) * (3.2 + 2.2 * gleam), Color("#ffdb8a"), 1.2, true)
		draw_circle(Vector2(28, side * 22), 1.8, Color("#ffe6a4"))
	# A lock of copper-wine hair and a porcelain-painted chin under the hat.
	_oval(Vector2(17, 0), 9.3, 8.2, Color("#f2d2bc"))
	draw_circle(Vector2(14, -7), 5.3, Color("#a83a5f"))
	draw_circle(Vector2(14, 7), 5.3, Color("#a83a5f"))
	draw_circle(Vector2(22.8, -3.4), 1.8, Color("#3b1c2c"))
	draw_circle(Vector2(22.8, 3.4), 1.8, Color("#3b1c2c"))
	draw_circle(Vector2(23.3, -3.9), 0.65, Color("#fff2d4"))
	draw_circle(Vector2(23.3, 2.9), 0.65, Color("#fff2d4"))
	draw_line(Vector2(25, -1.0), Vector2(25, 1.0), Color("#d98572"), 1.0, true)
	draw_line(Vector2(22.8, -0.9), Vector2(24.3, -0.9), Color("#8c2f46"), 1.0, true)
	draw_line(Vector2(22.8, 0.9), Vector2(24.3, 0.9), Color("#8c2f46"), 1.0, true)
	# A little beauty mark beside the lip, as punctual as a full stop.
	draw_circle(Vector2(23.8, 3.9), 0.7, Color("#63283b"))
	# The grand cabaret hat: a wide, tilted brim with a scalloped gold edge,
	# burgundy crown, ruby band and a single flickering feather jewel.
	draw_circle(Vector2(1, 0), 24.0, Color("#1b1021"))
	draw_circle(Vector2(1, 0), 22.6, Color("#461b39"))
	draw_arc(Vector2(1, 0), 21.2, 0.0, TAU, 40, Color("#eabb73"), 2.4, true)
	for k in range(14):
		var ha: float = float(k) * TAU / 14.0 + 0.11
		var hp: Vector2 = Vector2(1, 0) + Vector2.from_angle(ha) * 22.9
		draw_circle(hp, 1.6, Color("#fbe2a4"))
	draw_circle(Vector2(1, 0), 18.3, Color("#59203e"))
	draw_arc(Vector2(1, 0), 16.9, 0.0, TAU, 34, Color("#a74161"), 3.0, true)
	_oval(Vector2(1, 0), 15.3, 14.0, Color("#30142e"))
	draw_arc(Vector2(1, 0), 14.2, 0.35, 2.78, 24, Color("#f3c578"), 2.5, true)
	draw_arc(Vector2(1, 0), 12.0, -2.8, -0.35, 20, Color("#dd6182"), 1.3, true)
	# Hat badge: a four-pointed star sewn with alternating rose and gold thread.
	for k in range(4):
		var ba: float = float(k) * PI * 0.5 + PI * 0.25
		draw_line(Vector2(1, 0), Vector2(1, 0) + Vector2.from_angle(ba) * (8.0 if k % 2 == 0 else 5.0), Color("#ffd98c"), 2.1, true)
	draw_circle(Vector2(1, 0), 3.0, Color("#fff0c0"))
	draw_circle(Vector2(1, 0), 1.4, Color("#c94368"))
	# The asymmetrical sweeping plumes sit behind the brim edge (drawn last so
	# their golden stems stay visible over the brim).
	for k in range(3):
		var pa: Vector2 = Vector2(-5.0 - float(k) * 3.0, -13.0 - float(k) * 5.3 + sway * 0.5)
		var pb: Vector2 = Vector2(-24.0 - float(k) * 4.0, -23.0 - float(k) * 4.0 + sway)
		var pc: Vector2 = Vector2(-41.0 - float(k) * 3.0, -15.0 - float(k) * 5.0 + sway * 1.3)
		draw_polyline(PackedVector2Array([pa, pb, pc]), Color("#e8b96e"), 1.8, true)
		draw_line(pb, pc + Vector2(4.0, 3.0), Color("#ffd8df"), 1.1, true)
		draw_circle(pc, 2.3, Color("#f7d38e") if k % 2 == 0 else Color("#ea6e90"))
	draw_circle(Vector2(-4, -13), 3.2, Color("#ffdca3"))
	draw_circle(Vector2(-4, -13), 1.4, Color("#ad3257"))


# ---------- the playable stage ----------
func _draw_world() -> void:
	var f = D.FLOORS[night_i]
	draw_rect(Rect2(0, 0, 1280, 720), f.bg)
	_draw_arena(f)
	_draw_zones()
	_draw_telegraphs()
	for e in enemies:
		if not e.dead and e.hp > 0.0:
			_draw_enemy(e)
	if not player.is_empty() and player.alive:
		var ci = player.char
		var c = D.CHARS[ci]
		if player.dash_t > 0.0 or player.iframe > 0.25:
			draw_circle(player.pos, 27.0 + sin(anim_time * 18.0) * 2.0, _alpha(c.accent, 0.1))
		_draw_character(player.pos, player.facing.angle(), ci, player.walk_t, player.flash, 1.18)
		# The skill's aiming target helps place snare / trapdoor before casting.
		if player.char == 1 and player.skill_cd <= 0.0:
			_draw_cast_preview(c.accent, 86.0)
		elif player.char == 2 and player.skill_cd <= 0.0:
			_draw_cast_preview(D.GOLD, 86.0)
	_draw_player_bullets()
	_draw_enemy_bullets()
	# effects that should sit above actors
	for r in rings:
		var k = 1.0 - clampf(r.life / r.max_life, 0.0, 1.0)
		var radius = lerpf(r.r0, r.r1, 1.0 - pow(1.0 - k, 2.0))
		var a = clampf(r.life / r.max_life, 0.0, 1.0)
		draw_arc(r.pos, radius, 0.0, TAU, 40, _alpha(r.color, a * 0.9), maxf(1.0, r.width * (0.4 + a * 0.6)), true)
	for s in slashes:
		var a2 = clampf(s.life / s.max_life, 0.0, 1.0)
		var a0 = s.ang - s.arc * 0.5
		var a1 = s.ang + s.arc * 0.5
		var wedge = [s.pos]
		for j in range(13):
			wedge.append(s.pos + Vector2.from_angle(lerpf(a0, a1, float(j) / 12.0)) * s.range)
		_poly(wedge, _alpha(s.color, a2 * 0.14))
		draw_arc(s.pos, s.range, a0, a1, 18, _alpha(s.color, a2 * 0.95), 3.0 + 3.0 * a2, true)
		draw_arc(s.pos, s.range * 0.72, a0 + 0.08, a1 - 0.08, 14, _alpha(s.color, a2 * 0.35), 1.5, true)
	for p in particles:
		var pa = clampf(p.life / p.max_life, 0.0, 1.0)
		draw_circle(p.pos, maxf(0.5, p.size * (0.4 + pa * 0.6)), _alpha(p.color, 0.9 * pa))
	for fl in floaters:
		var fa = clampf(fl.life / fl.max_life, 0.0, 1.0)
		var fsize = int(fl.size)
		var ff = f_display if fsize >= 18 else f_sans
		var w = _tw(ff, fl.text, fsize)
		var fp = Vector2(fl.pos.x - w * 0.5, fl.pos.y)
		draw_string(ff, fp + Vector2(1.6, 2.0), fl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.03, 0.02, 0.05, minf(0.8, fa * 1.3)))
		draw_string(ff, fp, fl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, _alpha(fl.color, minf(1.0, fa * 1.6)))
	if screen_flash > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), _alpha(flash_color, minf(0.16, screen_flash * 0.06)))


func _draw_arena(f: Dictionary) -> void:
	# Ambient halo just outside the boards.
	_fill_round(ARENA.grow(10.0), _alpha(f.accent, 0.035), 28)
	_fill_round(ARENA, f.floor_a, 20, _alpha(f.accent, 0.6), 1)
	var inner = ARENA.grow(-9.0)
	for i in range(12):
		var y = inner.position.y + float(i) * 48.0
		if i % 2 == 0:
			draw_rect(Rect2(inner.position.x, y, inner.size.x, 48.0), _alpha(f.floor_b, 0.34))
		draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), _alpha(f.line, 0.23), 1.0, true)
		if floor_i != 1:
			for k in range(1, 7):
				var sx = inner.position.x + fposmod(float(k) * 197.0 + float(i) * 131.0, inner.size.x)
				draw_line(Vector2(sx, y), Vector2(sx, minf(y + 48.0, inner.end.y)), _alpha(f.shadow, 0.25), 1.0, true)
	if floor_i == 0:
		# Painted backstage rose on the boards.
		draw_arc(Vector2(640, 390), 230.0, 0.0, TAU, 72, _alpha(f.accent, 0.055), 48.0, true)
		draw_arc(Vector2(640, 390), 170.0, 0.0, TAU, 60, _alpha(f.accent2, 0.06), 2.5, true)
		draw_arc(Vector2(640, 390), 286.0, 0.0, TAU, 84, _alpha(f.accent, 0.07), 1.5, true)
		# Vanity bulbs across the back rail.
		for i in range(10):
			var bx = 118.0 + i * 116.0
			var by = ARENA.position.y + 24.0
			var pulse = 0.7 + 0.3 * sin(anim_time * 1.4 + i * 0.8)
			draw_circle(Vector2(bx, by), 8.5, _alpha(f.accent2, 0.07 * pulse))
			draw_circle(Vector2(bx, by), 3.3, _alpha(f.accent2, 0.6 * pulse))
	elif floor_i == 1:
		# Rings of an upside-down auditorium painted on the floor.
		var centre = Vector2(640, 374)
		for i in range(5):
			var rx = 110.0 + i * 74.0
			draw_polyline(_oval_pts(centre, rx, rx * 0.46, 0.0, 52), _alpha(f.accent, 0.18 - i * 0.022), 2.0 + (i % 2) * 1.0, true)
		for k in range(22):
			var a = TAU * float(k) / 22.0 + 0.08
			var sp = centre + Vector2(cos(a) * 334.0, sin(a) * 334.0 * 0.46)
			draw_line(sp + Vector2(0, -7), sp + Vector2(0, 7), _alpha(f.accent2, 0.32), 3.0, true)
			draw_line(sp + Vector2(-7, 0), sp + Vector2(7, 0), _alpha(f.accent2, 0.32), 2.0, true)
		draw_circle(centre, 52.0, _alpha(f.floor_b, 0.55))
		draw_arc(centre, 52.0, 0.0, TAU, 32, _alpha(f.accent, 0.26), 2.0, true)
	else:
		# The clock stage: huge uncanny clock face with slowly turning hands.
		var cc = Vector2(640, 374)
		draw_circle(cc, 228.0, _alpha(f.floor_b, 0.26))
		draw_arc(cc, 228.0, 0.0, TAU, 84, _alpha(f.accent, 0.32), 3.0, true)
		draw_arc(cc, 208.0, 0.0, TAU, 80, _alpha(f.accent2, 0.16), 1.5, true)
		draw_arc(cc, 118.0, 0.0, TAU, 60, _alpha(f.accent, 0.14), 1.2, true)
		for k in range(60):
			var a2 = -PI * 0.5 + TAU * float(k) / 60.0
			var ro = 222.0
			var ri = 208.0 if k % 5 == 0 else 214.0
			draw_line(cc + Vector2.from_angle(a2) * ri, cc + Vector2.from_angle(a2) * ro, _alpha(f.accent, 0.28 if k % 5 == 0 else 0.14), 3.0 if k % 5 == 0 else 1.2, true)
		draw_line(cc, cc + Vector2.from_angle(-PI * 0.5 + anim_time * 0.07) * 112.0, _alpha(f.accent2, 0.18), 5.0, true)
		draw_line(cc, cc + Vector2.from_angle(-PI * 0.5 + anim_time * 0.42 + 0.7) * 173.0, _alpha(f.accent, 0.2), 3.0, true)
		draw_circle(cc, 9.0, _alpha(f.accent2, 0.28))
		# brass teeth in the corner shadows
		for g in [Vector2(146, 596), Vector2(1134, 596)]:
			draw_arc(g, 32.0, 0.0, TAU, 24, _alpha(f.accent2, 0.15), 7.0, true)
			draw_arc(g, 16.0, 0.0, TAU, 16, _alpha(f.accent2, 0.13), 3.0, true)
	# gold corner brackets
	for corner in [Vector2(inner.position.x + 16.0, inner.position.y + 16.0), Vector2(inner.end.x - 16.0, inner.position.y + 16.0), Vector2(inner.position.x + 16.0, inner.end.y - 16.0), Vector2(inner.end.x - 16.0, inner.end.y - 16.0)]:
		draw_circle(corner, 3.0, _alpha(f.accent2, 0.45))
		draw_arc(corner, 9.0, 0.0, TAU, 14, _alpha(f.accent2, 0.27), 1.3, true)
	# drifting dust in the light
	for d in dust:
		var yy = fposmod(float(d.y) + anim_time * float(d.sp) * 0.45, 720.0)
		var xx = float(d.x) + sin(anim_time * 0.3 + float(d.ph)) * float(d.amp)
		if ARENA.grow(-12.0).has_point(Vector2(xx, yy)):
			var a3 = 0.08 + 0.1 * sin(anim_time * 0.8 + float(d.ph))
			draw_circle(Vector2(xx, yy), float(d.r) * 0.8, _alpha(f.accent2, maxf(0.0, a3)))


func _draw_cast_preview(color: Color, radius: float) -> void:
	var target = _clamped_cursor(225.0 if player.char == 1 else 195.0, 60.0)
	var pulse = 0.5 + 0.22 * sin(anim_time * 4.0)
	draw_arc(target, radius, 0.0, TAU, 44, _alpha(color, 0.24 * pulse), 1.5, true)
	draw_arc(target, radius * 0.55, anim_time, anim_time + PI * 1.2, 22, _alpha(color, 0.35 * pulse), 1.5, true)
	draw_line(player.pos + Vector2(0.0, 0.0), target, _alpha(color, 0.09), 1.0, true)
	draw_circle(target, 3.0, _alpha(color, 0.45))


func _draw_zones() -> void:
	for z in zones:
		if z.kind == "thread":
			var a = clampf(z.life / 0.35, 0.0, 1.0)
			var cc = z.color
			draw_circle(z.pos, z.radius, _alpha(cc, 0.055 * a))
			draw_arc(z.pos, z.radius, 0.0, TAU, 48, _alpha(cc, 0.86 * a), 2.6, true)
			draw_arc(z.pos, z.radius - 8.0, z.spin * 0.9, z.spin * 0.9 + PI * 1.25, 30, _alpha(D.CREAM, 0.55 * a), 1.5, true)
			for k in range(12):
				var ang = TAU * float(k) / 12.0 + z.spin * 0.22
				var p1 = z.pos + Vector2.from_angle(ang) * 14.0
				var p2 = z.pos + Vector2.from_angle(ang) * (z.radius - 5.0)
				draw_line(p1, p2, _alpha(cc, 0.3 * a), 1.0, true)
				var p3 = z.pos + Vector2.from_angle(ang + TAU / 12.0) * (z.radius * 0.52)
				var p4 = z.pos + Vector2.from_angle(ang + TAU / 12.0 * 1.2) * (z.radius - 7.0)
				draw_line(p3, p4, _alpha(D.CREAM, 0.2 * a), 1.0, true)
			# little spinning bobbin at the centre
			draw_circle(z.pos, 15.0, Color("#231a24"))
			draw_arc(z.pos, 15.0, z.spin * 3.0, z.spin * 3.0 + PI * 1.4, 16, _alpha(cc, a), 2.4, true)
			draw_circle(z.pos, 5.0, cc)
			draw_line(z.pos + Vector2(0, -19), z.pos + Vector2(5, -31), _alpha(D.CREAM, 0.7 * a), 2.0, true)
		elif z.kind == "silk":
			var sl = clampf(z.life / 0.35, 0.0, 1.0)
			draw_circle(z.pos, z.radius, _alpha(z.color, 0.08 * sl))
			for k in range(5):
				var rr: float = z.radius * (0.24 + 0.19 * float(k))
				draw_arc(z.pos, rr, z.spin * 0.5, z.spin * 0.5 + TAU, 30, _alpha(z.color, 0.55 * sl), 1.4, true)
			for k in range(8):
				var aa: float = z.spin * 0.5 + TAU * float(k) / 8.0
				draw_line(z.pos, z.pos + Vector2.from_angle(aa) * z.radius, _alpha(z.color, 0.42 * sl), 1.2, true)
		elif z.kind == "jz_wake" or z.kind == "jz_cloud":
			var za = clampf(float(z.age) / 0.16, 0.0, 1.0) * clampf(float(z.life) / 0.22, 0.0, 1.0)
			var zc: Color = D.GUILE_COLOR.lightened(0.25)
			var zr: float = z.radius
			draw_circle(z.pos, zr, _alpha(zc, 0.07 * za))
			draw_circle(z.pos, zr * 0.68, _alpha(D.CREAM, 0.055 * za))
			if z.kind == "jz_wake":
				for k in range(3):
					var wk: float = z.spin * 1.1 + TAU * float(k) / 3.0
					var wp: Vector2 = z.pos + Vector2.from_angle(wk) * zr * 0.19
					draw_arc(wp, zr * (0.64 + 0.07 * float(k)), wk + z.spin, wk + z.spin + PI * 1.38,
						22, _alpha(zc, 0.42 * za), 2.1, true)
				draw_arc(z.pos, zr, 0.0, TAU, 44, _alpha(zc, 0.84 * za), 2.2, true)
				var wake_pts := PackedVector2Array()
				for k in range(7):
					var wt: float = float(k) / 6.0
					var wx: float = lerpf(-zr * 0.72, zr * 0.72, wt)
					wake_pts.append(z.pos + Vector2(wx, sin(z.spin * 3.2 + float(k) * 1.9) * zr * 0.115))
				draw_polyline(wake_pts, _alpha(D.CREAM.lightened(0.25), 0.7 * za), 1.8, true)
			else:
				# 一朵压低的雷云：向内的钩卷云弧 + 三缕分叉电纹。
				for k in range(11):
					var ca: float = TAU * float(k) / 11.0 + z.spin * 0.16
					var cp: Vector2 = z.pos + Vector2.from_angle(ca) * zr * 0.84
					draw_circle(cp, zr * 0.155, _alpha(D.CREAM, 0.085 * za))
					draw_arc(cp, zr * 0.155, ca - 2.2, ca + 0.5, 10, _alpha(zc, 0.48 * za), 1.6, true)
				draw_arc(z.pos, zr * 0.96, z.spin * 0.4, z.spin * 0.4 + TAU, 48, _alpha(zc, 0.84 * za), 2.5, true)
				draw_arc(z.pos, zr * 0.61, z.spin, z.spin + PI * 1.35, 28, _alpha(D.CREAM, 0.32 * za), 1.5, true)
				draw_arc(z.pos, zr * 0.5, z.spin + PI, z.spin + PI + PI * 1.1, 24, _alpha(zc, 0.5 * za), 1.5, true)
				for k in range(3):
					var la: float = z.spin * 0.42 + TAU * float(k) / 3.0
					var bolt := PackedVector2Array()
					for j in range(6):
						var br: float = zr * (0.2 + 0.12 * float(j))
						var bend: float = sin(z.spin * 5.0 + float(j) * 2.3 + float(k) * 1.7) * zr * 0.06
						bolt.append(z.pos + Vector2.from_angle(la) * br + Vector2.from_angle(la + PI * 0.5) * bend)
					draw_polyline(bolt, _alpha(D.CREAM.lightened(0.18), 0.78 * za), 2.0, true)
		elif z.kind == "petal_screen":
			var pa: float = clampf((float(z.max_life) - float(z.life)) / 0.16, 0.0, 1.0) * clampf(float(z.life) / 0.3, 0.0, 1.0)
			var pc: Color = z.color
			for k in range(4):
				draw_circle(z.pos, z.radius * (1.0 - 0.2 * float(k)), _alpha(pc, (0.035 + 0.012 * float(k)) * pa))
			draw_arc(z.pos, z.radius, 0.0, TAU, 48, _alpha(pc.lightened(0.15), 0.86 * pa), 2.4, true)
			draw_arc(z.pos, z.radius - 9.0, -z.spin * 0.45, -z.spin * 0.45 + PI * 1.45, 32, _alpha(D.CREAM, 0.52 * pa), 1.5, true)
			for k in range(16):
				var ea: float = TAU * float(k) / 16.0 + z.spin * 0.32
				var er: float = z.radius * (0.52 + 0.36 * absf(sin(z.spin * 1.7 + float(k) * 1.37)))
				var ep: Vector2 = z.pos + Vector2.from_angle(ea) * er
				var eu := Vector2.from_angle(ea + 0.8 + z.spin * 0.55)
				var ev := Vector2(-eu.y, eu.x)
				draw_colored_polygon(PackedVector2Array([ep + eu * 6.0, ep + ev * 2.6, ep - eu * 6.0, ep - ev * 2.6]),
					_alpha(pc.lightened(0.28 + 0.07 * float(k % 3)), 0.86 * pa))
			for k in range(8):
				var ra: float = -z.spin * 0.5 + TAU * float(k) / 8.0
				var r0: Vector2 = z.pos + Vector2.from_angle(ra) * z.radius * 0.25
				var r1: Vector2 = z.pos + Vector2.from_angle(ra + 0.32) * z.radius * 0.88
				draw_line(r0, r1, _alpha(pc, 0.17 * pa), 1.1, true)
		elif z.kind == "luck_payoff":
			var pk: float = 1.0 - clampf(float(z.life) / maxf(float(z.max_life), 0.001), 0.0, 1.0)
			var pl: float = clampf(float(z.life) / 0.12, 0.0, 1.0)
			for k in range(3):
				var pr: float = z.radius * (1.0 - 0.2 * float(k)) * (1.0 - pk * 0.66)
				draw_arc(z.pos, pr, z.spin * (1.4 + 0.3 * float(k)), z.spin * (1.4 + 0.3 * float(k)) + TAU,
					44, _alpha(D.GOLD.lightened(0.1), (0.82 - 0.14 * float(k)) * pl), 2.4, true)
			for k in range(16):
				var da: float = z.spin * 0.9 + TAU * float(k) / 16.0
				var d0: Vector2 = z.pos + Vector2.from_angle(da) * z.radius * (0.98 - pk * 0.58)
				var d1: Vector2 = z.pos + Vector2.from_angle(da) * z.radius * (0.8 - pk * 0.58)
				draw_line(d0, d1, _alpha(D.CREAM, 0.85 * pl), 2.3, true)
			draw_arc(z.pos, 18.0 * (1.0 - pk * 0.5), 0.0, TAU, 24, _alpha(D.CREAM, 0.92 * pl), 2.4, true)
		else:
			var rad = z.radius
			if not z.triggered:
				var k = 1.0 - clampf(z.life / z.max_life, 0.0, 1.0)
				var glow = 0.55 + 0.35 * sin(anim_time * 22.0)
				draw_circle(z.pos, rad, _alpha(Color("#f3c57d"), 0.07))
				draw_circle(z.pos, rad * 0.78, _alpha(Color("#1a1319"), 0.72))
				# diagonal hatch lines clipped by a circle
				var br = rad * 0.78
				for yy in range(-84, 85, 18):
					var half = sqrt(maxf(0.0, br * br - float(yy * yy)))
					draw_line(z.pos + Vector2(-half, float(yy)), z.pos + Vector2(half, float(yy)), _alpha(D.GOLD, 0.22), 2.0, true)
				for kk in range(6):
					var bx = -br + 22.0 + float(kk) * 24.0
					var half2 = sqrt(maxf(0.0, br * br - bx * bx))
					draw_line(z.pos + Vector2(bx, -half2), z.pos + Vector2(bx, half2), _alpha(D.GOLD, 0.22), 2.0, true)
				draw_arc(z.pos, rad, 0.0, TAU, 48, _alpha(D.GOLD, 0.9 * glow), 2.2, true)
				draw_arc(z.pos, maxf(8.0, rad * k), 0.0, TAU, 40, _alpha(D.CREAM, 0.8), 2.4, true)
				_center(f_display, "!", z.pos.x, z.pos.y + 13.0, 34, _alpha(D.GOLD, 0.95))
			else:
				var a2 = clampf(z.life / 0.34, 0.0, 1.0)
				draw_arc(z.pos, rad * (1.15 - a2 * 0.35), 0.0, TAU, 44, _alpha(D.GOLD, a2 * 0.7), 4.0, true)
				for k in range(14):
					var ang2 = TAU * float(k) / 14.0 + 0.2
					draw_line(z.pos + Vector2.from_angle(ang2) * (18.0 + (1.0 - a2) * 25.0), z.pos + Vector2.from_angle(ang2) * (62.0 + (1.0 - a2) * 70.0), _alpha(D.GOLD, a2 * 0.55), 3.5, true)


func _draw_telegraphs() -> void:
	for e in enemies:
		if e.dead or e.hp <= 0.0 or e.spawn_t > 0.0:
			continue
		var f = D.FLOORS[night_i]
		if e.is_boss and e.pattern == "lantern":
			var top = Vector2(e.pos.x + sin(sim_time * 1.1) * 9.0, ARENA.position.y + 1.0)
			draw_line(e.pos + Vector2(0, -e.radius), top, _alpha(f.accent2, 0.35), 2.0, true)
			for k in range(1, 8):
				var cp = e.pos + Vector2(0, -e.radius).lerp(top - e.pos, float(k) / 8.0)
				draw_arc(cp, 3.5, 0.0, TAU, 10, _alpha(f.accent2, 0.26), 1.2, true)
		if e.kind == "puppet" and e.ai == "windup":
			var pulse = 0.18 + 0.28 * (1.0 - clampf(e.ai_t / 0.5, 0.0, 1.0))
			draw_line(e.pos, e.pos + e.dir * 225.0, _alpha(D.ROSE, pulse), 3.0, true)
			draw_arc(e.pos + e.dir * 225.0, 10.0, 0.0, TAU, 14, _alpha(D.ROSE, pulse), 2.0, true)
		elif e.kind == "usher" and e.ai == "windup":
			draw_line(e.pos, e.pos + e.dir * 520.0, _alpha(e.color, 0.18), 2.0, true)
			draw_circle(e.pos, e.radius + 10.0, _alpha(e.color, 0.06))
		elif e.is_boss and e.pattern in ["curtain", "referee"] and e.mode == 1:
			var pulse2 = 0.23 + 0.26 * (1.0 - clampf(e.mode_t / 0.65, 0.0, 1.0))
			draw_line(e.pos, e.pos + e.dir * 330.0, _alpha(D.ROSE, pulse2), 6.0, true)
			draw_line(e.pos, e.pos + e.dir * 330.0, _alpha(D.CREAM, pulse2 * 0.7), 1.5, true)
			draw_arc(e.pos + e.dir * 330.0, 20.0, 0.0, TAU, 22, _alpha(D.ROSE, pulse2), 2.5, true)


func _draw_player_bullets() -> void:
	for b in p_bullets:
		var col = b.color
		if b.vis == "wand_laser":
			continue
		elif b.vis == "paper":
			draw_set_transform(b.pos, b.rot, Vector2.ONE)
			_poly([Vector2(10, 0), Vector2(-8, -6), Vector2(-4, 0), Vector2(-8, 6)], _alpha(col, 0.96))
			draw_line(Vector2(-4, 0), Vector2(10, 0), _alpha(Color("#6e4e44"), 0.55), 1.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(b.pos, b.radius + 2.5, Color("#2a1c1c"))
			draw_circle(b.pos, b.radius, col)
			draw_circle(b.pos, b.radius * 0.45, Color("#fff1cc"))


func _draw_enemy_bullets() -> void:
	for b in e_bullets:
		var col = b.color
		var r = b.radius
		draw_circle(b.pos, r + 5.0, _alpha(col, 0.12))
		if b.shape == "moon":
			draw_set_transform(b.pos, b.rot, Vector2.ONE)
			draw_circle(Vector2.ZERO, r + 1.2, Color("#1d1427"))
			draw_arc(Vector2.ZERO, r - 1.5, 0.55, TAU - 0.55, 14, col, r * 0.62, true)
			draw_circle(Vector2(-r * 0.2, -r * 0.15), r * 0.26, Color("#fff1d1"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif b.shape == "gear":
			draw_set_transform(b.pos, b.rot, Vector2.ONE)
			for k in range(6):
				draw_circle(Vector2.from_angle(TAU * float(k) / 6.0) * (r + 1.0), r * 0.4, Color("#191820"))
				draw_circle(Vector2.from_angle(TAU * float(k) / 6.0) * (r + 1.0), r * 0.27, col)
			draw_circle(Vector2.ZERO, r + 1.3, Color("#191820"))
			draw_circle(Vector2.ZERO, r, col)
			draw_circle(Vector2.ZERO, r * 0.36, Color("#1b1b25"))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(b.pos, r + 1.7, Color("#21141e"))
			draw_circle(b.pos, r, Color("#f5dfb8"))
			draw_circle(b.pos, r * 0.68, _alpha(col, 0.95))
			draw_circle(b.pos, r * 0.28, Color("#fff4dc"))


# ---------- the performers in the dark ----------
func _draw_enemy(e: Dictionary) -> void:
	var f = D.FLOORS[night_i]
	var t = sim_time
	if e.is_boss:
		match e.pattern:
			"bell", "finale":
				_draw_boss_bell(e, f, t)
			"curtain":
				_draw_boss_curtain(e, f, t)
			"lantern":
				_draw_boss_lantern(e, f, t)
			"choir":
				_draw_boss_choir(e, f, t)
			"referee":
				_draw_boss_referee(e, f, t)
	else:
		match e.kind:
			"heckler":
				_draw_heckler(e, t)
			"puppet":
				_draw_puppet(e, t)
			"usher":
				_draw_usher(e, t)
	if e.flash > 0.0:
		draw_circle(e.pos, e.radius + 1.0, Color(1.0, 0.94, 0.86, minf(0.62, e.flash * 5.0)))
	# stitched threads: one for every cut before the burst
	for k in range(int(e.stitch)):
		var bx = e.pos.x + e.radius * 0.5 + float(k) * 6.0
		var by = e.pos.y - e.radius - 12.0
		draw_line(Vector2(bx - 3.0, by + 4.0), Vector2(bx + 3.0, by - 4.0), D.GOLD, 1.8, true)
		draw_line(Vector2(bx - 4.0, by), Vector2(bx + 4.0, by), _alpha(D.CREAM, 0.7), 1.2, true)
	if e.stun_t > 0.0:
		for k in range(3):
			var sa = t * 4.0 + float(k) * TAU / 3.0
			var sp = Vector2(e.pos.x + cos(sa) * (e.radius + 10.0), e.pos.y - e.radius - 15.0 + sin(sa) * 4.0)
			draw_circle(sp, 2.8, D.GOLD)
			draw_line(sp + Vector2(-4.8, 0), sp + Vector2(4.8, 0), D.GOLD, 1.3, true)
			draw_line(sp + Vector2(0, -4.8), sp + Vector2(0, 4.8), D.GOLD, 1.3, true)
	if e.spawn_t > 0.0:
		draw_arc(e.pos, e.radius + 8.0 + sin(t * 8.0) * 2.0, 0.0, TAU, 28, _alpha(f.accent2, 0.55), 2.0, true)
	if e.kind == "mirrorservant" and not bool(e.get("is_clone", false)):
		if float(e.get("exposed_t", 0.0)) > 0.0:
			draw_arc(e.pos, e.radius + 8.0 + sin(t * 9.0) * 2.5, 0.0, TAU, 30, _alpha(D.GUILE_COLOR.lightened(0.18), 0.86), 2.4, true)
		else:
			draw_arc(e.pos, e.radius + 4.0, 0.0, TAU, 28, _alpha(D.GUILE_COLOR.lightened(0.22), 0.4), 1.6, true)


func _draw_heckler(e: Dictionary, t: float) -> void:
	var f = D.FLOORS[night_i]
	var r = e.radius
	var base = e.pos
	var bodies = [Color("#e06e6b"), Color("#8c7bd8"), Color("#5fbfa9")]
	var body = bodies[clampi(e.floor, 0, 2)]
	var rim = body.darkened(0.45)
	_draw_shadow(base, r * 1.04, 0.28)
	var wob = sin(t * 5.4 + e.phase) * 1.5
	var pc = base + Vector2(wob, 0.0)
	# tiny scurrying feet
	var step = sin(t * 10.0 + e.phase) * 2.0
	draw_circle(pc + Vector2(-r * 0.62, r * 0.62 + step), 4.4, rim)
	draw_circle(pc + Vector2(r * 0.62, r * 0.62 - step), 4.4, rim)
	draw_circle(pc, r + 1.8, rim)
	draw_circle(pc, r, body)
	draw_arc(pc, r - 2.2, -2.75, -1.10, 12, _alpha(D.CREAM, 0.24), 2.0, true)
	draw_arc(pc + Vector2(0.0, 3.5), r * 0.7, 0.42, 2.72, 12, _alpha(Color("#0f0b18"), 0.16), 2.2, true)
	if e.floor == 0:
		# a spray of red audience-crown feathers
		_poly([pc + Vector2(-r * 0.4, -r * 0.9), pc + Vector2(-r * 0.46, -r * 1.36), pc + Vector2(-r * 0.1, -r * 1.08)], Color("#f0b46e"))
		_poly([pc + Vector2(-r * 0.1, -r * 1.02), pc + Vector2(r * 0.08, -r * 1.52), pc + Vector2(r * 0.28, -r * 0.95)], Color("#e8c687"))
		_poly([pc + Vector2(r * 0.22, -r * 0.95), pc + Vector2(r * 0.54, -r * 1.26), pc + Vector2(r * 0.45, -r * 0.85)], Color("#d88b59"))
	elif e.floor == 1:
		# upside-down top hats for the upside-down audience
		_poly([pc + Vector2(-r * 0.34, r * 0.93), pc + Vector2(0.0, r * 1.5), pc + Vector2(r * 0.34, r * 0.93)], Color("#d8c5ff"))
		draw_line(pc + Vector2(-r * 0.45, r * 0.93), pc + Vector2(r * 0.45, r * 0.93), Color("#f2d792"), 3.0, true)
	else:
		# ticking crown teeth
		for k in range(5):
			var ta = -PI * 0.5 + (float(k) - 2.0) * 0.44
			var bp = pc + Vector2.from_angle(ta) * (r - 2.0)
			draw_circle(bp, 4.0, Color("#17363a"))
			draw_circle(bp, 2.6, Color("#f2c47e"))
	# saucer eyes: everyone stares at the player
	var look = e.dir.normalized() * 2.4
	var ey = -r * 0.1
	for side in [-1.0, 1.0]:
		var ep = pc + Vector2(side * r * 0.34, ey) + look
		draw_circle(ep, r * 0.29, Color("#f8ecda"))
		draw_circle(ep + look * 0.62, r * 0.14, Color("#1b1321"))
		draw_circle(ep + look * 0.62 + Vector2(-1.0, -1.0), r * 0.05, Color("#fff8ee"))
	# laughing, or biting when they wind up
	var open = 1.0 + (0.45 if e.floor >= 1 else 0.0)
	_oval(pc + Vector2(0.0, r * 0.3) + look * 0.55, r * 0.27, r * 0.17 * open, Color("#20121c"))
	draw_circle(pc + Vector2(0.0, r * 0.39) + look * 0.55, r * 0.095, D.ROSE)


func _draw_puppet(e: Dictionary, t: float) -> void:
	var f = D.FLOORS[night_i]
	var r = e.radius
	var pc = e.pos
	var hop = sin(t * 2.4 + e.phase) * 1.6
	_draw_shadow(pc, r * 1.0, 0.27)
	# the marionette bar and its taut strings
	var top = Vector2(pc.x + sin(t * 1.8 + e.phase) * 3.0, pc.y - r - 32.0)
	draw_line(Vector2(pc.x - 7.0, pc.y - r * 0.52 + hop), top + Vector2(-15.0, 0.0), _alpha(D.CREAM, 0.34), 1.2, true)
	draw_line(Vector2(pc.x + 7.0, pc.y - r * 0.52 + hop), top + Vector2(15.0, 0.0), _alpha(D.CREAM, 0.34), 1.2, true)
	draw_line(top + Vector2(-20.0, 0.0), top + Vector2(20.0, 0.0), Color("#b98250"), 3.0, true)
	draw_circle(top, 2.8, D.GOLD)
	# legs
	draw_line(Vector2(pc.x - 6.0, pc.y + r * 0.45 + hop), Vector2(pc.x - 9.0, pc.y + r * 0.96), Color("#4e2b26"), 3.2, true)
	draw_line(Vector2(pc.x + 6.0, pc.y + r * 0.45 + hop), Vector2(pc.x + 9.0, pc.y + r * 0.96), Color("#4e2b26"), 3.2, true)
	draw_circle(Vector2(pc.x - 9.0, pc.y + r * 0.98), 3.4, Color("#d6a066"))
	draw_circle(Vector2(pc.x + 9.0, pc.y + r * 0.98), 3.4, Color("#d6a066"))
	# little dangling mitten hands
	draw_line(Vector2(pc.x - r * 0.46, pc.y + 1.0 + hop), Vector2(pc.x - r * 0.9, pc.y + 11.0 + hop + sin(t * 8.0) * 1.5), Color("#693d32"), 3.2, true)
	draw_line(Vector2(pc.x + r * 0.46, pc.y + 1.0 + hop), Vector2(pc.x + r * 0.9, pc.y + 11.0 + hop - sin(t * 8.0) * 1.5), Color("#693d32"), 3.2, true)
	draw_circle(Vector2(pc.x - r * 0.9, pc.y + 11.5 + hop), 3.4, Color("#f0d0a3"))
	draw_circle(Vector2(pc.x + r * 0.9, pc.y + 11.5 + hop), 3.4, Color("#f0d0a3"))
	# painted waistcoat torso
	var by = pc.y + hop
	_fill_round(Rect2(pc.x - r * 0.56, by - r * 0.6, r * 1.12, r * 1.26), Color("#3a1c22"), 6)
	_fill_round(Rect2(pc.x - r * 0.52, by - r * 0.56, r * 1.04, r * 1.18), Color("#a2654b"), 5, _alpha(Color("#e5b779"), 0.8), 1)
	draw_line(Vector2(pc.x, by - r * 0.5), Vector2(pc.x, by + r * 0.52), _alpha(Color("#4e2630"), 0.75), 1.4, true)
	for k in range(3):
		draw_circle(Vector2(pc.x, by - r * 0.24 + float(k) * r * 0.27), 1.8, D.GOLD)
	# crown-shaped laughing mask
	var hy = by - r * 0.83
	draw_circle(Vector2(pc.x, hy), r * 0.64, Color("#2c1820"))
	draw_circle(Vector2(pc.x, hy), r * 0.54, Color("#dca977"))
	draw_arc(Vector2(pc.x, hy), r * 0.54, -2.75, -1.0, 12, _alpha(D.CREAM, 0.3), 2.0, true)
	draw_line(Vector2(pc.x - r * 0.18, hy - r * 0.44), Vector2(pc.x - r * 0.05, hy - r * 0.1), Color("#7d4a32"), 1.5, true)
	draw_line(Vector2(pc.x + r * 0.18, hy - r * 0.44), Vector2(pc.x + r * 0.08, hy - r * 0.26), Color("#7d4a32"), 1.5, true)
	var eye_col = D.ROSE if e.ai == "windup" or e.ai == "dash" else Color("#24141c")
	draw_circle(Vector2(pc.x - r * 0.2, hy - r * 0.02) + e.dir * 1.8, r * 0.11, eye_col)
	draw_circle(Vector2(pc.x + r * 0.2, hy - r * 0.02) + e.dir * 1.8, r * 0.11, eye_col)
	draw_arc(Vector2(pc.x, hy + r * 0.04), r * 0.22, 0.15, PI - 0.15, 12, Color("#412126"), 1.8, true)
	draw_circle(Vector2(pc.x - r * 0.32, hy + r * 0.13), 2.5, _alpha(D.ROSE, 0.55))
	draw_circle(Vector2(pc.x + r * 0.32, hy + r * 0.13), 2.5, _alpha(D.ROSE, 0.55))


func _draw_usher(e: Dictionary, t: float) -> void:
	var r = e.radius
	var pc = e.pos + Vector2(sin(t * 2.6 + e.phase) * 1.8, cos(t * 2.2 + e.phase) * 1.5)
	var glow = 0.5 + 0.5 * sin(t * 4.0 + e.phase)
	_draw_shadow(e.pos, r * 1.05, 0.27)
	draw_circle(pc, r * (1.72 + glow * 0.12), _alpha(e.color, 0.05 + 0.04 * glow))
	# trailing lantern ribbons
	for side in [-1.0, 1.0]:
		_poly([
			pc + Vector2(-r * 0.35, side * r * 0.36),
			pc + Vector2(-r * 1.36, side * (r * 0.74 + glow * 2.0)),
			pc + Vector2(-r * 0.86, side * r * 0.06),
		], _alpha(e.color, 0.5 + glow * 0.32))
	# tassel
	draw_line(pc + Vector2(0.0, r * 0.95), pc + Vector2(sin(t * 2.0 + e.phase) * 4.0, r + 14.0), Color("#e5b76b"), 2.2, true)
	draw_circle(pc + Vector2(sin(t * 2.0 + e.phase) * 4.0, r + 14.0), 2.7, Color("#d85c69"))
	# little ring on top of the cage
	draw_circle(pc + Vector2(0.0, -r - 4.0), 5.0, Color("#261728"))
	draw_circle(pc + Vector2(0.0, -r - 4.0), 3.2, D.GOLD)
	# little lamp cage
	draw_circle(pc, r + 1.8, Color("#231426"))
	draw_circle(pc, r, Color("#b67f4b"))
	draw_circle(pc, r * 0.85, Color("#24162a"))
	draw_circle(pc, r * 0.76, _alpha(e.color, 0.34))
	for k in range(6):
		var a = TAU * float(k) / 6.0 + 0.25
		draw_line(pc + Vector2.from_angle(a) * r * 0.61, pc + Vector2.from_angle(a) * (r + 0.5), _alpha(D.GOLD, 0.76), 1.6, true)
	draw_arc(pc, r * 0.86, 0.0, TAU, 24, _alpha(D.GOLD, 0.65), 1.6, true)
	# a single hot eye in a glass shade
	draw_circle(pc, r * 0.54, Color("#1c1223"))
	draw_circle(pc, r * 0.48, Color("#f6e6c7"))
	var look = pc + e.dir * r * 0.17
	draw_circle(look, r * 0.25, e.color.darkened(0.24))
	draw_circle(look + Vector2(-r * 0.07, -r * 0.07), r * 0.08, Color("#fff8e8"))
	draw_arc(pc, r * 0.48, PI * 1.06, PI * 1.94, 14, Color("#2a1a2b"), 2.2, true)
	if e.ai == "windup":
		draw_arc(pc, r + 5.0 + sin(t * 22.0) * 1.6, 0.0, TAU, 26, _alpha(D.GOLD, 0.8), 2.0, true)


func _draw_boss_bell(e: Dictionary, f: Dictionary, t: float) -> void:
	var big = (e.pattern == "finale")
	var r = e.radius
	var pc = e.pos + Vector2(sin(t * 1.3 + e.phase) * 1.4, sin(t * 2.0) * 1.2)
	var gold = f.accent2
	var dark = Color("#21131e")
	_draw_shadow(e.pos, r * 1.03, 0.32)
	draw_circle(pc, r * (1.56 if big else 1.36), _alpha(gold, 0.055 + 0.025 * sin(t * 2.0 + e.phase)))
	if big:
		# the terrible crown of the last bell
		for k in range(9):
			var a = -PI + float(k) * PI / 8.0
			var b1 = pc + Vector2.from_angle(a - 0.145) * r * 0.92
			var b2 = pc + Vector2.from_angle(a + 0.145) * r * 0.92
			var tip = pc + Vector2.from_angle(a) * r * (1.36 if k % 2 == 0 else 1.24)
			_poly([b1, b2, tip], Color("#edb565").darkened(0.08 if k % 2 == 0 else 0.0))
			draw_circle(tip, 2.7, D.CREAM)
		# and the baton that finishes every performance
		draw_line(pc + Vector2(r * 0.56, r * 0.42), pc + Vector2(r * 1.55, -r * 0.22), dark, 7.0, true)
		draw_line(pc + Vector2(r * 0.56, r * 0.42), pc + Vector2(r * 1.55, -r * 0.22), Color("#f8e6c5"), 3.3, true)
		draw_circle(pc + Vector2(r * 1.59, -r * 0.25), 4.2, D.CREAM)
		draw_circle(pc + Vector2(r * 0.57, r * 0.42), r * 0.16, Color("#f0d5aa"))
		draw_arc(pc + Vector2(r * 0.57, r * 0.42), r * 0.16, 0.3, PI + 0.3, 12, _alpha(dark, 0.55), 1.8, true)
	var ring_col = [Color("#c88c49"), Color("#c39a66"), Color("#ba8643")][e.floor % 3]
	draw_circle(pc, r + 2.6, dark)
	draw_circle(pc, r, ring_col)
	draw_circle(pc, r * 0.87, gold)
	draw_circle(pc, r * 0.73, gold.lightened(0.16))
	draw_arc(pc, r * 0.86, 0.0, TAU, 46, _alpha(Color("#613b23"), 0.5), 2.0, true)
	for k in range(12):
		var a2 = TAU * float(k) / 12.0 + t * 0.1
		draw_circle(pc + Vector2.from_angle(a2) * r * 0.915, 2.1, _alpha(dark, 0.55))
	draw_arc(pc, r * 0.78, 0.0, TAU, 40, _alpha(D.CREAM, 0.28), 1.4, true)
	# the mouth of the bell is an enormous unblinking eye
	draw_circle(pc, r * 0.56, Color("#1a101e"))
	draw_circle(pc, r * 0.48, Color("#fff1cc"))
	var look = pc + e.dir * r * 0.15
	draw_circle(look, r * 0.25, Color("#231521"))
	draw_circle(look - e.dir * r * 0.075, r * 0.075, D.CREAM)
	draw_arc(pc, r * 0.48, PI * 1.05, PI * 1.95, 16, Color("#3d2525"), 2.0, true)
	draw_arc(pc, r - 5.0, -2.86, -1.28, 14, _alpha(D.CREAM, 0.44), 2.4, true)
	if big and e.phase_i >= 2:
		var danger = 0.3 + 0.2 * sin(t * 5.0)
		draw_arc(pc, r + 12.0 + sin(t * 4.0) * 3.0, 0.0, TAU, 44, _alpha(D.ROSE, danger), 2.2, true)
		draw_circle(pc + Vector2(-r * 0.62, -r * 0.1), r * 0.1, _alpha(D.ROSE, 0.7))
		draw_circle(pc + Vector2(r * 0.62, -r * 0.1), r * 0.1, _alpha(D.ROSE, 0.7))


func _draw_boss_curtain(e: Dictionary, f: Dictionary, t: float) -> void:
	var r = e.radius
	var pc = e.pos + Vector2(sin(t * 1.4) * 1.2 + (sin(t * 39.0) * 1.8 if e.mode == 1 else 0.0), sin(t * 1.8) * 1.2)
	var gold = f.accent2
	var cloth_dark = Color("#240e1b")
	var cloth = Color("#9e2f51")
	_draw_shadow(e.pos, r * 1.04, 0.33)
	# breathing, ruffled silhouette of the grand drape
	var edge = []
	var inner_pts = []
	for k in range(40):
		var a = TAU * float(k) / 40.0
		var wob = sin(a * 7.0 - t * 1.5) * r * 0.06 + sin(a * 3.0 + t * 0.5) * r * 0.026
		edge.append(pc + Vector2.from_angle(a) * (r + wob))
		inner_pts.append(pc + Vector2.from_angle(a) * (r * 0.93 + wob * 0.86))
	_poly(edge, cloth_dark)
	_poly(inner_pts, cloth)
	draw_arc(pc, r * 0.81, PI * 1.03, PI * 1.72, 20, _alpha(Color("#f39bb2"), 0.27), 4.0, true)
	draw_arc(pc, r * 0.81, PI * 0.18, PI * 0.67, 16, _alpha(Color("#4c1127"), 0.35), 4.0, true)
	# sweeping velvet folds
	for k in range(-3, 4):
		var pts = []
		for j in range(12):
			var fy = -r * 0.76 + float(j) / 11.0 * r * 1.52
			var half = sqrt(maxf(0.0, 1.0 - pow(fy / (r * 0.94), 2.0)))
			var xoff = float(k) * r * 0.235 * (0.35 + half * 0.65) + sin(fy * 0.07 + t * 1.2 + float(k) * 0.8) * 1.1
			pts.append(pc + Vector2(xoff, fy))
		_polyline(pts, _alpha(Color("#4c132a"), 0.62 if k % 2 == 0 else 0.37), 4.0, false)
	# gold hem beads
	for k in range(20):
		var a2 = TAU * float(k) / 20.0 + 0.12
		var wob2 = sin(a2 * 7.0 - t * 1.5) * r * 0.06
		draw_circle(pc + Vector2.from_angle(a2) * (r * 0.86 + wob2), 2.1, _alpha(gold, 0.69))
	# pulled side cords
	for side in [-1.0, 1.0]:
		draw_line(pc + Vector2(side * r * 1.02, -r * 0.25), pc + Vector2(side * r * 1.2, r * 0.14), _alpha(gold, 0.63), 2.0, true)
		draw_circle(pc + Vector2(side * r * 1.2, r * 0.14), 3.2, gold)
	# porcelain face in the folds
	var face = pc + e.dir * r * 0.075 + Vector2(0.0, -r * 0.02)
	draw_circle(face, r * 0.42, Color("#26111e"))
	_oval(face, r * 0.37, r * 0.47, Color("#f2e0c3"))
	draw_arc(face + Vector2(r * 0.02, r * 0.0), r * 0.30, 0.18, 2.82, 16, _alpha(Color("#b69a86"), 0.55), 1.5, true)
	var el = face + Vector2(-r * 0.15, -r * 0.075)
	var er = face + Vector2(r * 0.15, -r * 0.075)
	draw_circle(el, r * 0.062, Color("#1b101b"))
	draw_circle(er, r * 0.062, Color("#1b101b"))
	draw_circle(el + Vector2(r * 0.018, -r * 0.016), r * 0.017, D.CREAM)
	draw_circle(er + Vector2(r * 0.018, -r * 0.016), r * 0.017, D.CREAM)
	draw_line(el + Vector2(-r * 0.075, -r * 0.005), el + Vector2(r * 0.055, -r * 0.055), Color("#35202a"), 2.0, true)
	draw_line(er + Vector2(-r * 0.055, -r * 0.055), er + Vector2(r * 0.075, -r * 0.005), Color("#35202a"), 2.0, true)
	draw_circle(face + Vector2(-r * 0.23, r * 0.13), r * 0.07, _alpha(D.ROSE, 0.36))
	draw_circle(face + Vector2(r * 0.23, r * 0.13), r * 0.07, _alpha(D.ROSE, 0.36))
	_poly([face + Vector2(0.0, r * 0.105), face + Vector2(r * 0.085, r * 0.215), face + Vector2(0.0, r * 0.32), face + Vector2(-r * 0.085, r * 0.215)], Color("#7c213a"))
	draw_line(face + Vector2(-r * 0.02, -r * 0.36), face + Vector2(r * 0.03, -r * 0.24), _alpha(Color("#8c7365"), 0.8), 1.5, true)
	draw_line(face + Vector2(r * 0.03, -r * 0.24), face + Vector2(-r * 0.015, -r * 0.19), _alpha(Color("#8c7365"), 0.8), 1.2, true)
	if e.mode == 1 or e.mode == 2:
		draw_circle(el, r * 0.085, _alpha(D.ROSE, 0.65))
		draw_circle(er, r * 0.085, _alpha(D.ROSE, 0.65))
		draw_circle(el, r * 0.036, D.CREAM)
		draw_circle(er, r * 0.036, D.CREAM)
	elif e.hp / e.max_hp < 0.45:
		draw_arc(el, r * 0.12, 0.0, TAU, 14, _alpha(D.ROSE, 0.5), 1.5, true)
		draw_arc(er, r * 0.12, 0.0, TAU, 14, _alpha(D.ROSE, 0.5), 1.5, true)


func _draw_boss_lantern(e: Dictionary, f: Dictionary, t: float) -> void:
	var r = e.radius
	var pc = e.pos + Vector2(sin(t * 1.8 + 1.0) * 2.5, sin(t * 1.3) * 1.8)
	var gold = f.accent2
	var glow = 0.5 + 0.5 * sin(t * 3.1 + e.phase)
	_draw_shadow(e.pos, r * 0.98, 0.32)
	draw_circle(pc, r * (1.78 + 0.06 * glow), _alpha(gold, 0.035 + 0.035 * glow))
	# upside-down bell-flower petals around the cage
	for k in range(12):
		var a = t * 0.16 + TAU * float(k) / 12.0
		var rr = r * (1.34 if k % 2 == 0 else 1.19)
		var tip = pc + Vector2.from_angle(a) * rr
		var b1 = pc + Vector2.from_angle(a - 0.16) * r * 0.8
		var b2 = pc + Vector2.from_angle(a + 0.16) * r * 0.8
		_poly([b1, tip, b2], _alpha(Color("#845532") if k % 2 == 0 else Color("#d4a25a"), 0.96))
		draw_circle(tip, 2.0, _alpha(D.CREAM, 0.58))
	# tassel
	draw_line(pc + Vector2(0.0, r * 0.87), pc + Vector2(sin(t * 2.2) * 4.0, r * 1.30), Color("#d7586a"), 5.0, true)
	draw_circle(pc + Vector2(sin(t * 2.2) * 4.0, r * 1.30), 3.3, Color("#f2ca82"))
	# hanging lamp
	draw_circle(pc, r + 2.6, Color("#20111f"))
	draw_circle(pc, r, Color("#b17a45"))
	draw_circle(pc, r * 0.87, gold)
	draw_circle(pc, r * 0.76, Color("#2a162a"))
	for k in range(8):
		var a2 = TAU * float(k) / 8.0 + t * 0.05
		draw_line(pc + Vector2.from_angle(a2) * r * 0.5, pc + Vector2.from_angle(a2) * r * 0.75, _alpha(gold, 0.85), 2.2, true)
		draw_circle(pc + Vector2.from_angle(a2 + 0.4) * r * 0.83, 1.9, _alpha(Color("#40242a"), 0.8))
	draw_arc(pc, r * 0.75, 0.0, TAU, 44, _alpha(D.CREAM, 0.35), 1.5, true)
	# a warm bulb-eye behind the ribs
	draw_circle(pc, r * 0.5, Color("#180e1b"))
	draw_circle(pc, r * 0.43, Color("#fff0c9"))
	var look = pc + e.dir * r * 0.16
	draw_circle(look, r * 0.225, Color("#2d1a25"))
	draw_circle(look - e.dir * r * 0.07, r * 0.07, D.CREAM)
	draw_arc(pc, r * 0.43, PI * 1.06, PI * 1.94, 14, Color("#362230"), 2.0, true)
	draw_arc(pc, r * 0.43, PI * 0.12, PI * 0.88, 14, _alpha(Color("#9c7045"), 0.5), 2.0, true)
	# tiny dangling little bells become little hands
	for side in [-1.0, 1.0]:
		var hp = pc + Vector2(side * r * 0.98, r * 0.15)
		draw_line(hp + Vector2(0.0, -r * 0.18), hp, _alpha(gold, 0.6), 2.0, true)
		draw_circle(hp, r * 0.15, Color("#2a1823"))
		draw_circle(hp, r * 0.11, Color("#e2ae67"))
		draw_circle(hp + Vector2(0.0, r * 0.16), r * 0.045, Color("#d55768"))
	if e.ai == "windup":
		draw_arc(pc, r + 10.0 + sin(t * 17.0) * 4.0, 0.0, TAU, 40, _alpha(gold, 0.5), 2.5, true)


func _draw_boss_choir(e: Dictionary, f: Dictionary, t: float) -> void:
	var r = e.radius
	var pc = e.pos + Vector2(sin(t * 0.9) * 2.0, sin(t * 1.4) * 2.0)
	var gold = f.accent2
	_draw_shadow(e.pos, r * 1.03, 0.33)
	draw_circle(pc, r * (1.43 + 0.035 * sin(t * 2.0)), _alpha(f.accent, 0.06))
	# a wreath of mirrored theatre boxes
	draw_circle(pc, r + 4.0, Color("#161328"))
	draw_arc(pc, r + 1.0, 0.0, TAU, 74, _alpha(f.accent, 0.92), 4.0, true)
	draw_arc(pc, r - 4.0, 0.0, TAU, 64, _alpha(gold, 0.45), 1.6, true)
	draw_circle(pc, r - 6.0, Color("#261f44"))
	for k in range(24):
		var a = TAU * float(k) / 24.0 + t * 0.07
		draw_line(pc + Vector2.from_angle(a) * r * 0.72, pc + Vector2.from_angle(a) * r * 0.95, _alpha(gold, 0.24), 1.5, true)
	for k in range(10):
		var a2 = -t * 0.3 + TAU * float(k) / 10.0
		draw_circle(pc + Vector2.from_angle(a2) * r * 0.83, 1.9, _alpha(D.CREAM, 0.6))
	# the three masks of the box choir
	var specs = [
		{"off": Vector2(-r * 0.28, -r * 0.06), "rx": r * 0.255, "ry": r * 0.35, "col": Color("#f0e1c4"), "tilt": -0.2, "mouth": 0.9},
		{"off": Vector2(r * 0.26, -r * 0.2), "rx": r * 0.215, "ry": r * 0.30, "col": Color("#e8b3c6"), "tilt": 0.22, "mouth": 0.6},
		{"off": Vector2(r * 0.16, r * 0.29), "rx": r * 0.24, "ry": r * 0.28, "col": Color("#a9dde0"), "tilt": 0.08, "mouth": 1.0},
	]
	for mi in range(specs.size()):
		var m = specs[mi]
		var mpc = pc + m.off
		var tilt = float(m.tilt) + sin(t * 1.5 + float(mi) * 1.7) * 0.055
		var rx = float(m.rx)
		var ry = float(m.ry)
		draw_colored_polygon(_oval_pts(mpc, rx + 2.4, ry + 2.4, tilt), Color("#171120"))
		draw_colored_polygon(_oval_pts(mpc, rx, ry, tilt), m.col)
		draw_arc(mpc + Vector2(rx * 0.12, ry * 0.06), rx * 0.64, 0.25, 2.85, 12, _alpha(Color("#756877"), 0.23), 1.4, true)
		var ex = rx * 0.38
		var ey = -ry * 0.11
		var e1 = mpc + Vector2(-ex, ey).rotated(tilt)
		var e2 = mpc + Vector2(ex, ey).rotated(tilt)
		draw_circle(e1, rx * 0.19, Color("#211426"))
		draw_circle(e2, rx * 0.19, Color("#211426"))
		draw_circle(e1 + Vector2(1.2, -1.3), rx * 0.055, D.CREAM)
		draw_circle(e2 + Vector2(1.2, -1.3), rx * 0.055, D.CREAM)
		var sing = 0.82 + 0.32 * sin(t * (4.6 + mi * 0.7) + float(mi) * 1.9 + e.phase)
		var mouth_center = mpc + Vector2(0.0, ry * 0.33).rotated(tilt)
		draw_colored_polygon(_oval_pts(mouth_center, rx * 0.30, ry * 0.2 * sing * float(m.mouth), tilt), Color("#2a1124"))
		draw_circle(mouth_center + Vector2(0.0, ry * 0.055), rx * 0.11, _alpha(Color("#c65970"), 0.8))
		# painted cheek and forehead diamond
		draw_circle(mpc + Vector2(-rx * 0.63, ry * 0.32).rotated(tilt), rx * 0.16, _alpha(D.ROSE, 0.3))
		draw_circle(mpc + Vector2(rx * 0.63, ry * 0.32).rotated(tilt), rx * 0.16, _alpha(D.ROSE, 0.3))
		_poly([
			mpc + Vector2(0.0, -ry * 0.76).rotated(tilt),
			mpc + Vector2(rx * 0.12, -ry * 0.6).rotated(tilt),
			mpc + Vector2(0.0, -ry * 0.44).rotated(tilt),
			mpc + Vector2(-rx * 0.12, -ry * 0.6).rotated(tilt),
		], _alpha(gold, 0.8))
	if e.spiral_left > 0.0:
		draw_arc(pc, r * 1.26 + sin(t * 8.0) * 4.0, t * 1.2, t * 1.2 + PI * 1.5, 34, _alpha(f.accent, 0.5), 2.0, true)
		draw_arc(pc, r * 1.36 + sin(t * 8.0) * 4.0, t * 1.2 + PI, t * 1.2 + PI * 2.5, 34, _alpha(gold, 0.35), 1.6, true)


func _draw_boss_referee(e: Dictionary, f: Dictionary, t: float) -> void:
	var r = e.radius
	var pc = e.pos + Vector2(sin(t * 1.7) * 1.6, sin(t * 2.3) * 1.2)
	var gold = f.accent2
	_draw_shadow(e.pos, r * 1.04, 0.32)
	draw_circle(pc, r * 1.4, _alpha(f.accent, 0.06 + 0.02 * sin(t * 2.5)))
	# winder crown
	draw_circle(pc + Vector2(0.0, -r - 3.0), 8.2, Color("#20141c"))
	draw_circle(pc + Vector2(0.0, -r - 3.0), 5.6, gold)
	draw_arc(pc + Vector2(0.0, -r - 3.0), 3.0, 0.0, TAU, 12, Color("#6a4529"), 1.6, true)
	# round brass pocket watch
	draw_circle(pc, r + 3.0, Color("#1a131b"))
	draw_circle(pc, r, Color("#c69b5f"))
	draw_circle(pc, r - 5.0, Color("#22333a"))
	draw_circle(pc, r - 8.0, Color("#f1e1b8"))
	draw_arc(pc, r - 2.0, -2.8, -1.2, 18, _alpha(D.CREAM, 0.45), 2.2, true)
	# 60 minute marks, heavier every five
	for k in range(60):
		var a = -PI * 0.5 + TAU * float(k) / 60.0
		var ro = r - 12.0
		var ri = r - (23.0 if k % 5 == 0 else 17.0)
		draw_line(pc + Vector2.from_angle(a) * ri, pc + Vector2.from_angle(a) * ro, Color("#3a2b32") if k % 5 == 0 else _alpha(Color("#6c5c55"), 0.62), 2.2 if k % 5 == 0 else 1.0, true)
	for mark in [["12", Vector2(0.0, -r * 0.62)], ["3", Vector2(r * 0.62, 0.0)], ["6", Vector2(0.0, r * 0.62)], ["9", Vector2(-r * 0.62, 0.0)]]:
		var mp = pc + mark[1]
		_center(f_mono, mark[0], mp.x, mp.y + 5.0, 13, Color("#4d3a3a"))
	# an hour hand that will not stop swinging; a minute hand that follows the player
	var ha = -PI * 0.5 + sin(t * 0.7) * 1.0 + 1.0
	draw_line(pc, pc + Vector2.from_angle(ha) * r * 0.42, Color("#3e2a31"), 4.5, true)
	draw_line(pc, pc + Vector2.from_angle(ha) * r * 0.42, Color("#f2d9a6"), 1.6, true)
	draw_line(pc, pc + Vector2.from_angle(t * 1.35) * r * 0.67, Color("#a93448"), 3.3, true)
	draw_circle(pc, 6.2, Color("#a93448"))
	draw_circle(pc, 2.3, D.GOLD)
	# the hand holding the baton
	draw_line(pc + Vector2(r * 0.52, r * 0.47), pc + Vector2(r * 1.27, r * 0.7), Color("#2b171e"), 6.0, true)
	draw_line(pc + Vector2(r * 0.52, r * 0.47), pc + Vector2(r * 1.27, r * 0.7), D.CREAM, 3.0, true)
	draw_circle(pc + Vector2(r * 0.52, r * 0.47), r * 0.155, Color("#23131a"))
	draw_circle(pc + Vector2(r * 0.52, r * 0.47), r * 0.125, Color("#ecd1a2"))
	draw_circle(pc + Vector2(-r * 0.95, r * 0.24), r * 0.135, Color("#e9cca3"))
	draw_arc(pc + Vector2(-r * 0.95, r * 0.24), r * 0.135, 0.3, PI + 0.2, 12, _alpha(Color("#3a2130"), 0.55), 1.8, true)
	if e.mode == 1:
		draw_arc(pc, r + 9.0 + sin(t * 19.0) * 2.5, 0.0, TAU, 38, _alpha(D.ROSE, 0.55), 2.3, true)


# ---------- the heads-up display ----------
func _draw_hud() -> void:
	var f = D.FLOORS[night_i]
	var c = D.CHARS[player.char]
	var w = D.WEAPONS[player.weapon]
	var bar = Rect2(18.0, 10.0, 1244.0, 64.0)
	# top strip: brand, act, room, vitals, weapon, three scrolls
	_fill_round(Rect2(bar.position.x + 3.0, bar.position.y + 4.0, bar.size.x, bar.size.y), Color(0.01, 0.01, 0.025, 0.5), 16)
	_fill_round(bar, Color(0.038, 0.036, 0.07, 0.94), 16, _alpha(D.GOLD, 0.22), 1)
	_txt(f_display, Vector2(37.0, 45.0), "终场铃", 25, D.CREAM)
	_txt(f_mono, Vector2(39.0, 61.0), "LAST ENCORE", 8, _alpha(D.MUTED, 0.9))
	draw_line(Vector2(145.0, 22.0), Vector2(145.0, 62.0), _alpha(D.GOLD, 0.22), 1.0, true)
	# three acts as tiny playbills
	for i in range(3):
		var ar = Rect2(158.0 + float(i) * 36.0, 20.0, 31.0, 21.0)
		if i == floor_i:
			_fill_round(ar, _alpha(f.accent, 0.92), 6)
			_center(f_mono, ["I", "II", "III"][i], ar.position.x + ar.size.x * 0.5, ar.position.y + 15.5, 11, Color("#12101b"))
		elif i < floor_i:
			_fill_round(ar, _alpha(D.GOLD, 0.12), 6, _alpha(D.GOLD, 0.35), 1)
			_center(f_mono, ["I", "II", "III"][i], ar.position.x + ar.size.x * 0.5, ar.position.y + 15.5, 11, D.GOLD)
		else:
			_fill_round(ar, _alpha(Color("#ffffff"), 0.025), 6, _alpha(D.MUTED, 0.2), 1)
			_center(f_mono, ["I", "II", "III"][i], ar.position.x + ar.size.x * 0.5, ar.position.y + 15.5, 11, _alpha(D.MUTED, 0.55))
	_txt(f_sans, Vector2(159.0, 57.0), "%s · %s" % [D.night_label(floor_i), f.title], 11, f.accent2)
	draw_line(Vector2(302.0, 22.0), Vector2(302.0, 62.0), _alpha(D.GOLD, 0.22), 1.0, true)
	# room title and five beats: the boss rooms glow gold
	_txt(f_sans, Vector2(316.0, 30.0), "第 %d / 5 场   ·   %s" % [room_i + 1, f.rooms[room_i]], 13, D.CREAM)
	for i in range(5):
		var pr = Rect2(316.0 + float(i) * 35.0, 42.0, 30.0, 5.0)
		var boss_room = (i == 2 or i == 4)
		if i < room_i:
			_fill_round(pr, _alpha(D.GOLD, 0.5), 2)
		elif i == room_i:
			_fill_round(pr, f.accent if not boss_room else f.accent2, 2)
			draw_circle(Vector2(pr.position.x + 15.0, 38.0), 2.0, f.accent2 if boss_room else f.accent)
		else:
			_fill_round(pr, _alpha(Color("#ffffff"), 0.13), 2, _alpha(f.accent2 if boss_room else D.MUTED, 0.3), 1)
	draw_line(Vector2(508.0, 22.0), Vector2(508.0, 62.0), _alpha(D.GOLD, 0.22), 1.0, true)
	# health
	var hpit = clampf(player.hp / maxf(player.max_hp, 1.0), 0.0, 1.0)
	var hp_col = D.ROSE if hpit < 0.3 else Color("#e9b56e")
	_txt(f_sans, Vector2(524.0, 28.0), "生命", 11, _alpha(D.CREAM, 0.65))
	var hp_txt = "%d / %d" % [int(ceil(player.hp)), int(player.max_hp)]
	_txt(f_mono, Vector2(700.0 - _tw(f_mono, hp_txt, 12), 28.0), hp_txt, 12, D.CREAM)
	_fill_round(Rect2(524.0, 35.0, 176.0, 14.0), Color(0.01, 0.01, 0.025, 0.75), 5, _alpha(hp_col, 0.25), 1)
	if hpit > 0.0:
		_fill_round(Rect2(525.0, 36.0, 174.0 * hpit, 12.0), hp_col, 4)
		draw_line(Vector2(528.0, 38.5), Vector2(528.0 + maxf(0.0, 168.0 * hpit), 38.5), _alpha(D.CREAM, 0.32), 1.4, true)
	if c.skill_id == "trapdoor" and player.second_wind:
		draw_circle(Vector2(715.0, 42.0), 3.2, D.GOLD)
	# weapon tag
	_fill_round(Rect2(724.0, 18.0, 176.0, 48.0), _alpha(c.color, 0.1), 10, _alpha(c.color, 0.26), 1)
	_fill_round(Rect2(731.0, 24.0, 35.0, 36.0), _alpha(w.color, 0.16), 8, _alpha(w.color, 0.36), 1)
	_center(f_display, WEAPON_GLYPH.get(player.weapon, "器"), 748.5, 51.0, 24, w.color)
	_txt(f_sans, Vector2(774.0, 39.0), w.name, 14, D.CREAM)
	_txt(f_sans, Vector2(774.0, 56.0), "左键  ·  " + w.tag, 10, _alpha(D.MUTED, 0.95))
	draw_line(Vector2(910.0, 22.0), Vector2(910.0, 62.0), _alpha(D.GOLD, 0.22), 1.0, true)
	# three scroll tallies, always visible
	for k in range(3):
		var key = D.SCROLL_ORDER[k]
		var sc = D.SCROLLS[key]
		var rx = 920.0 + float(k) * 111.0
		var cr = Rect2(rx, 18.0, 105.0, 48.0)
		_fill_round(cr, _alpha(sc.color, 0.085), 10, _alpha(sc.color, 0.28), 1)
		draw_circle(Vector2(rx + 21.0, 42.0), 14.0, _alpha(sc.color, 0.17))
		_center(f_display, sc.glyph, rx + 21.0, 48.5, 17, sc.color)
		_txt(f_sans, Vector2(rx + 40.0, 35.0), sc.title, 11, _alpha(D.CREAM, 0.9))
		_txt(f_mono, Vector2(rx + 41.0, 51.0), key.to_upper(), 8, _alpha(sc.color, 0.8))
		var cnt = str(stats[key])
		_txt(f_display, Vector2(rx + 105.0 - 10.0 - _tw(f_display, cnt, 23), 50.0), cnt, 23, D.CREAM)
	# bottom strip: skill, dash, hints
	var skill_ready = player.skill_cd <= 0.0
	var skill_col = c.accent if skill_ready else D.MUTED
	var sr = Rect2(22.0, 674.0, 214.0, 36.0)
	_fill_round(sr, Color(0.03, 0.03, 0.06, 0.9), 10, _alpha(skill_col, 0.42 if skill_ready else 0.2), 1)
	var kw = _keycap(28.0, 680.0, "Q", 11, skill_col)
	_txt(f_sans, Vector2(28.0 + kw + 9.0, 698.0), "技能  ·  " + c.skill_name, 13, D.CREAM if skill_ready else _alpha(D.CREAM, 0.6))
	var skill_txt = "就绪" if skill_ready else "%.1fs" % maxf(player.skill_cd, 0.0)
	_txt(f_mono, Vector2(sr.end.x - 12.0 - _tw(f_mono, skill_txt, 11), 698.0), skill_txt, 11, skill_col)
	draw_line(Vector2(30.0, 706.0), Vector2(228.0, 706.0), _alpha(skill_col, 0.15), 2.0, true)
	if not skill_ready:
		var ready_frac = 1.0 - clampf(player.skill_cd / maxf(player.skill_cd_max, 0.01), 0.0, 1.0)
		draw_line(Vector2(30.0, 706.0), Vector2(30.0 + 198.0 * ready_frac, 706.0), _alpha(c.accent, 0.85), 2.0, true)
	var dr = Rect2(244.0, 674.0, 154.0, 36.0)
	var dash_ready = player.dash_cd <= 0.0
	_fill_round(dr, Color(0.03, 0.03, 0.06, 0.9), 10, _alpha(D.GUILE_COLOR, 0.35 if dash_ready else 0.16), 1)
	var dw = _keycap(250.0, 680.0, "Space", 9, D.GUILE_COLOR if dash_ready else D.MUTED)
	_txt(f_sans, Vector2(250.0 + dw + 9.0, 698.0), "闪步", 13, D.CREAM if dash_ready else _alpha(D.CREAM, 0.6))
	var dash_txt = "就绪" if dash_ready else "%.1fs" % maxf(player.dash_cd, 0.0)
	_txt(f_mono, Vector2(dr.end.x - 10.0 - _tw(f_mono, dash_txt, 10), 698.0), dash_txt, 10, D.GUILE_COLOR if dash_ready else D.MUTED)
	var hint = "WASD / 方向键 移动   ·   鼠标瞄准   ·   左键挥击   ·   Esc 暂停   ·   F11 全屏"
	_txt(f_sans, Vector2(1258.0 - _tw(f_sans, hint, 11), 698.0), hint, 11, _alpha(D.MUTED, 0.86))
	# boss health banner
	var boss = {}
	for e in enemies:
		if e.is_boss and not e.dead and e.hp > 0.0:
			boss = e
			break
	if not boss.is_empty():
		var br = Rect2(380.0, 82.0, 520.0, 38.0)
		_fill_round(br, Color(0.03, 0.025, 0.055, 0.91), 10, _alpha(D.GOLD, 0.27), 1)
		_center(f_sans, "%s   ·   %s" % [boss.name, boss.title], 640.0, 97.0, 13, D.CREAM)
		var ratio = clampf(boss.hp / maxf(boss.max_hp, 1.0), 0.0, 1.0)
		_fill_round(Rect2(397.0, 103.0, 486.0, 10.0), Color(0.01, 0.01, 0.025, 0.85), 4, _alpha(f.accent2, 0.22), 1)
		if ratio > 0.0:
			_fill_round(Rect2(398.0, 104.0, 484.0 * ratio, 8.0), f.accent2 if ratio > 0.3 else D.ROSE, 3)
			draw_line(Vector2(401.0, 105.8), Vector2(401.0 + maxf(0.0, 478.0 * ratio), 105.8), _alpha(D.CREAM, 0.37), 1.2, true)
		for tick in range(1, 4):
			draw_line(Vector2(398.0 + 121.0 * float(tick), 104.0), Vector2(398.0 + 121.0 * float(tick), 112.0), Color(0.04, 0.03, 0.06, 0.75), 1.0, true)
	if state == STATE_PLAY and player.alive and hpit < 0.3:
		var wa = 0.08 + 0.04 * sin(sim_time * 5.0)
		draw_rect(Rect2(4, 4, 1272, 712), _alpha(D.ROSE, wa), false, 8.0)


# ---------- modal screens ----------
func _draw_button(rect: Rect2, label: String, bg: Color, fg: Color, hot: bool) -> void:
	if hot:
		_fill_round(rect.grow(5.0), _alpha(bg, 0.16), 27)
	_fill_round(rect, bg.lightened(0.08) if hot else bg, int(rect.size.y * 0.5), _alpha(Color("#fff1cf"), 0.48), 1)
	_center(f_sans, label, rect.position.x + rect.size.x * 0.5, rect.position.y + rect.size.y * 0.5 + 6.2, 17, fg)


func _draw_stat_tiles(items: Array, y: float, tile_w: float, tile_h: float, accent: Color) -> void:
	var gap = 12.0
	var total = float(items.size()) * tile_w + float(items.size() - 1) * gap
	var start = (1280.0 - total) * 0.5
	for i in range(items.size()):
		var rect = Rect2(start + float(i) * (tile_w + gap), y, tile_w, tile_h)
		_fill_round(rect, Color(0.075, 0.07, 0.125, 0.86), 12, _alpha(accent, 0.22), 1)
		_center(f_display, str(items[i][0]), rect.position.x + tile_w * 0.5, rect.position.y + 38.0, 29, D.CREAM)
		_center(f_sans, str(items[i][1]), rect.position.x + tile_w * 0.5, rect.position.y + 57.0, 11, _alpha(D.MUTED, 0.95))


func _draw_reward() -> void:
	if reward.is_empty():
		return
	var f = D.FLOORS[night_i]
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.018, 0.04, 0.87))
	draw_circle(Vector2(640.0, 368.0), 450.0, _alpha(f.accent, 0.035))
	draw_circle(Vector2(640.0, 368.0), 330.0, _alpha(f.accent2, 0.022))
	_center(f_sans, reward.eyebrow, 640.0, 49.0, 12, f.accent2)
	var ew = _tw(f_sans, reward.eyebrow, 12)
	draw_line(Vector2(640.0 - ew * 0.5 - 140.0, 45.0), Vector2(640.0 - ew * 0.5 - 20.0, 45.0), _alpha(D.GOLD, 0.34), 1.0, true)
	draw_line(Vector2(640.0 + ew * 0.5 + 20.0, 45.0), Vector2(640.0 + ew * 0.5 + 140.0, 45.0), _alpha(D.GOLD, 0.34), 1.0, true)
	_center_shadow(f_display, reward.title, 640.0, 122.0, 44, D.CREAM)
	_center(f_sans, reward.subtitle, 640.0, 153.0, 13, Color("#cbbdc6"))
	var ocount = reward.options.size()
	for i in range(ocount):
		_draw_reward_card(i)
	_center(f_sans, "点击一张卡片，或按 1 / 2 / 3 收下它", 640.0, 592.0, 15, Color("#eadfcd"))
	_center(f_sans, "只能带走一样   ·   选完自动继续登台", 640.0, 616.0, 11, _alpha(D.MUTED, 0.9))
	draw_line(Vector2(440.0, 648.0), Vector2(565.0, 648.0), _alpha(D.GOLD, 0.23), 1.0, true)
	draw_line(Vector2(715.0, 648.0), Vector2(840.0, 648.0), _alpha(D.GOLD, 0.23), 1.0, true)
	_center(f_mono, "CURTAIN  ·  CHOOSE ONE  ·  CURTAIN", 640.0, 652.0, 9, _alpha(D.MUTED, 0.6))


func _draw_reward_card(i: int) -> void:
	var options = reward.get("options", [])
	if i < 0 or i >= options.size():
		return
	var opt = options[i]
	var base = _reward_rect(i)
	var hot = base.has_point(_mouse())
	var rect = base.grow(3.0) if hot else base
	var accent = D.GOLD
	var glyph = "？"
	var title = ""
	var tag = ""
	var desc = ""
	var stat_line = ""
	var kind_line = ""
	match opt.kind:
		"weapon":
			var w = D.WEAPONS[opt.id]
			accent = w.color
			glyph = WEAPON_GLYPH.get(opt.id, "器")
			title = w.name
			tag = "新武器  ·  " + w.tag
			desc = w.desc
			stat_line = "伤害 %.1f  ·  间隔 %.2fs  ·  击退 %d" % [w.damage, w.cooldown, int(w.knock)]
			kind_line = "WEAPON"
		"scroll":
			var sc = D.SCROLLS[opt.stat]
			accent = sc.color
			glyph = sc.glyph
			title = sc.title
			tag = sc.name + "  ·  " + sc.tag
			desc = sc.desc
			stat_line = "当前 %d 张  ·  收下后 %d 张" % [int(stats[opt.stat]), int(stats[opt.stat]) + 1]
			kind_line = "SCROLL"
		_:
			accent = D.POISE_COLOR
			glyph = opt.glyph
			title = opt.title
			tag = opt.tag
			desc = opt.desc
			stat_line = opt.stats
			kind_line = "SUPPLY"
	var x = rect.position.x
	var y = rect.position.y
	var ww = rect.size.x
	var cx = x + ww * 0.5
	_fill_round(Rect2(x + 4.0, y + 9.0, ww, rect.size.y), Color(0.01, 0.01, 0.03, 0.45), 20)
	_fill_round(rect, Color("#262133") if hot else Color("#1d1929"), 20, _alpha(accent, 0.92 if hot else 0.36), 2 if hot else 1)
	_fill_round(Rect2(x + 23.0, y + 1.0, 70.0 if hot else 42.0, 3.0), _alpha(accent, 0.96), 2)
	_txt(f_mono, Vector2(x + 22.0, y + 30.0), "%02d" % (i + 1), 12, _alpha(accent, 0.85))
	_txt(f_mono, Vector2(x + ww - 22.0 - _tw(f_mono, kind_line, 9), y + 30.0), kind_line, 9, _alpha(D.MUTED, 0.75))
	var cc = Vector2(cx, y + 85.0)
	draw_circle(cc, 50.0, _alpha(accent, 0.045))
	draw_circle(cc, 41.0, _alpha(accent, 0.09))
	draw_arc(cc, 44.0, 0.0, TAU, 42, _alpha(accent, 0.48), 1.5, true)
	for k in range(4):
		var aa = float(k) * PI * 0.5 + 0.35
		draw_arc(cc, 52.0, aa, aa + 0.5, 7, _alpha(accent, 0.35), 2.2, true)
	_center(f_display, glyph, cx, cc.y + 17.0, 46, accent)
	_center_shadow(f_display, title, cx, y + 156.0, 28, D.CREAM)
	_center(f_sans, tag, cx, y + 177.0, 12, _alpha(accent, 0.95))
	draw_line(Vector2(x + 24.0, y + 188.0), Vector2(x + ww - 24.0, y + 188.0), _alpha(accent, 0.25), 1.0, true)
	_center_block(f_sans, desc, cx, y + 213.0, 13, Color("#e9ddcd"), 20.5)
	var pill = Rect2(x + 20.0, y + 264.0, ww - 40.0, 29.0)
	_fill_round(pill, _alpha(accent, 0.095), 8, _alpha(accent, 0.28), 1)
	_center(f_sans, stat_line, cx, pill.position.y + 19.5, 12, _alpha(D.CREAM, 0.93))
	if hot:
		_center(f_mono, "CLICK TO TAKE", cx, y + 310.0, 9, accent)


func _draw_curtain() -> void:
	var f = D.FLOORS[night_i]
	var nextf = D.FLOORS[_night_index_at(mini(floor_i + 1, D.RUN_ACTS - 1))]
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.02, 0.04, 0.91))
	draw_circle(Vector2(640.0, 350.0), 440.0, _alpha(nextf.accent, 0.045))
	_center(f_sans, "NIGHT CLEARED   ·   %s  落幕" % D.night_label(floor_i), 640.0, 72.0, 12, f.accent2)
	_center_shadow(f_display, "大幕暂落", 640.0, 154.0, 62, D.CREAM)
	_center(f_sans, "你把“%s”送回了幕布后面。" % D.BOSSES[night_i].big.name, 640.0, 187.0, 14, _alpha(D.CREAM, 0.8))
	# next-night playbill
	var pr = Rect2(360.0, 224.0, 560.0, 268.0)
	_fill_round(Rect2(pr.position.x + 4.0, pr.position.y + 7.0, pr.size.x, pr.size.y), Color(0.01, 0.01, 0.02, 0.45), 22)
	_fill_round(pr, Color("#161528"), 22, _alpha(nextf.accent, 0.5), 1)
	_fill_round(Rect2(390.0, pr.position.y + 1.0, 100.0, 3.0), nextf.accent, 2)
	_center(f_mono, "NEXT NIGHT", 640.0, 260.0, 10, _alpha(nextf.accent2, 0.9))
	_center_shadow(f_display, "%s  ·  %s" % [D.night_label(floor_i + 1), nextf.title], 640.0, 313.0, 35, D.CREAM)
	_center(f_sans, nextf.tagline, 640.0, 343.0, 14, _alpha(nextf.accent, 0.92))
	draw_line(Vector2(392.0, 363.0), Vector2(888.0, 363.0), _alpha(nextf.accent, 0.24), 1.0, true)
	var info = "击倒 %d     ·     用时 %s     ·     卷轴 %d     ·     受伤 %d 次" % [int(run_stats.kills), _fmt_time(run_stats.time), int(run_stats.scrolls), int(run_stats.hits_taken)]
	_center(f_sans, info, 640.0, 397.0, 13, Color("#e8dcca"))
	# build carries over
	var sel = D.CHARS[player.char]
	var ww = D.WEAPONS[player.weapon]
	_center(f_sans, "%s · %s        %s  /  %s       生命 %d / %d" % [sel.name, sel.role, WEAPON_GLYPH.get(player.weapon, "器"), ww.name, int(ceil(player.hp)), int(player.max_hp)], 640.0, 431.0, 13, _alpha(D.CREAM, 0.88))
	for k in range(3):
		var key = D.SCROLL_ORDER[k]
		var sc = D.SCROLLS[key]
		var sx = 512.0 + float(k) * 86.0
		draw_circle(Vector2(sx, 464.0), 14.0, _alpha(sc.color, 0.16))
		_center(f_display, sc.glyph, sx, 470.0, 16, sc.color)
		_txt(f_sans, Vector2(sx + 22.0, 470.0), "%s ×%d" % [sc.title, int(stats[key])], 13, D.CREAM)
	# the button
	var hot = CURTAIN_BUTTON_RECT.has_point(_mouse())
	if hot:
		_fill_round(CURTAIN_BUTTON_RECT.grow(5.0), _alpha(nextf.accent, 0.15), 27)
	_fill_round(CURTAIN_BUTTON_RECT, nextf.accent.lightened(0.08) if hot else nextf.accent, 26, _alpha(D.CREAM, 0.48), 1)
	_center(f_sans, "揭开下一夜   ·   ENTER", 640.0, 591.0, 17, Color("#11111c"))
	_center(f_sans, "生命、武器与卷轴都会带到下一夜。  点击按钮或按 Enter / 空格继续。", 640.0, 638.0, 12, _alpha(D.MUTED, 0.9))


func _draw_pause() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.025, 0.025, 0.05, 0.72))
	var p = Rect2(428.0, 232.0, 424.0, 292.0)
	_fill_round(Rect2(p.position.x + 4.0, p.position.y + 8.0, p.size.x, p.size.y), Color(0, 0, 0, 0.38), 22)
	_fill_round(p, Color("#1b172a"), 22, _alpha(D.GOLD, 0.45), 1)
	_center(f_mono, "PAUSED  ·  幕间休息", 640.0, 273.0, 10, _alpha(D.GOLD, 0.86))
	_center_shadow(f_display, "先歇一口气", 640.0, 320.0, 37, D.CREAM)
	_center(f_sans, "鼓点停在半空，观众都在等你回来。", 640.0, 349.0, 12, _alpha(D.MUTED, 0.95))
	var hot1 = PAUSE_RESUME_RECT.has_point(_mouse())
	_draw_button(PAUSE_RESUME_RECT, "继续演出   ·   Esc", Color("#edc47b"), Color("#1b111a"), hot1)
	var hot2 = PAUSE_QUIT_RECT.has_point(_mouse())
	_fill_round(PAUSE_QUIT_RECT, Color(0.08, 0.07, 0.12, 0.85) if not hot2 else Color(0.15, 0.12, 0.19, 0.95), 20, _alpha(D.ROSE, 0.5 if hot2 else 0.25), 1)
	_center(f_sans, "回主菜单   ·   M", 640.0, 483.0, 14, D.CREAM if hot2 else _alpha(D.CREAM, 0.7))
	_center(f_sans, "点击“继续演出 / 回主菜单”也可以", 640.0, 563.0, 11, _alpha(D.MUTED, 0.75))


func _draw_dead() -> void:
	var f = D.FLOORS[night_i]
	var c = D.CHARS[player.char]
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.03, 0.016, 0.035, 0.88))
	draw_circle(Vector2(640.0, 270.0), 410.0, _alpha(D.ROSE, 0.04))
	_center(f_mono, "CURTAIN CALL   ·   灯灭了", 640.0, 76.0, 11, _alpha(D.ROSE, 0.92))
	_center_shadow(f_display, "这一场，没演完。", 640.0, 150.0, 56, D.CREAM)
	_center(f_sans, "%s · %s   倒在了    %s · %s · %s" % [c.name, c.role, D.night_label(floor_i), f.title, f.rooms[room_i]], 640.0, 185.0, 14, _alpha(D.CREAM, 0.82))
	_center(f_sans, "%s   第 %d / 5 场" % [D.night_label(floor_i), room_i + 1], 640.0, 210.0, 12, _alpha(D.MUTED, 0.9))
	_draw_stat_tiles([
		[str(int(run_stats.kills)), "击倒"],
		[str(int(run_stats.rooms_cleared)), "通过场次"],
		[_fmt_time(run_stats.time), "演出时间"],
		[str(int(run_stats.scrolls)), "收下卷轴"],
	], 250.0, 172.0, 70.0, D.ROSE)
	# build recap
	var ww = D.WEAPONS[player.weapon]
	var panel = Rect2(318.0, 346.0, 644.0, 146.0)
	_fill_round(panel, Color(0.08, 0.07, 0.125, 0.86), 18, _alpha(D.GOLD, 0.2), 1)
	_center(f_mono, "THIS NIGHT'S BILL", 640.0, 374.0, 9, _alpha(D.GOLD, 0.8))
	_center_shadow(f_display, "%s   带着    %s" % [c.name, ww.name], 640.0, 412.0, 28, D.CREAM)
	for k in range(3):
		var key = D.SCROLL_ORDER[k]
		var sc = D.SCROLLS[key]
		var sx = 466.0 + float(k) * 150.0
		_fill_round(Rect2(sx, 432.0, 128.0, 40.0), _alpha(sc.color, 0.1), 9, _alpha(sc.color, 0.34), 1)
		_center(f_display, sc.glyph, sx + 22.0, 459.5, 18, sc.color)
		_txt(f_sans, Vector2(sx + 40.0, 447.0), sc.title, 11, _alpha(D.CREAM, 0.86))
		_txt(f_display, Vector2(sx + 40.0, 465.0), "×%d" % int(stats[key]), 18, D.CREAM)
	_center(f_sans, "差一点就谢幕了。换一种卷轴，或者换一个人再来。", 640.0, 520.0, 13, _alpha(D.CREAM, 0.78))
	var hot = DEAD_BUTTON_RECT.has_point(_mouse())
	_draw_button(DEAD_BUTTON_RECT, "再演一场   ·   ENTER", Color("#efc377"), Color("#1b111a"), hot)
	_center(f_sans, "按 Enter / 空格重演  ·  按 Esc 回到角色选择", 640.0, 645.0, 12, _alpha(D.MUTED, 0.9))


func _draw_victory() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.025, 0.03, 0.045, 0.9))
	# curtain-call footlights
	for k in range(18):
		var lx = 96.0 + float(k) * 64.0
		var ray = 0.07 + 0.04 * sin(anim_time * 1.4 + float(k) * 0.7)
		draw_circle(Vector2(lx, 36.0), 70.0, _alpha(D.GOLD, ray * 0.2))
		draw_circle(Vector2(lx, 36.0), 3.2, _alpha(D.GOLD, 0.75))
	draw_circle(Vector2(640.0, 330.0), 450.0, _alpha(D.GOLD, 0.045))
	var c = D.CHARS[player.char]
	var ww = D.WEAPONS[player.weapon]
	_center(f_mono, "STANDING OVATION   ·   三幕已谢", 640.0, 62.0, 11, D.GOLD)
	_center_shadow(f_display, "灯还亮着", 640.0, 137.0, 64, D.GOLD)
	_center(f_display, "你把自己演回来了", 640.0, 180.0, 23, D.CREAM)
	draw_line(Vector2(430.0, 199.0), Vector2(850.0, 199.0), _alpha(D.GOLD, 0.34), 1.0, true)
	var route_bits := PackedStringArray()
	for n in run_nights:
		route_bits.append(String(D.FLOORS[int(n)].title))
	_center(f_sans, "%s   ·   三夜谢幕" % "  →  ".join(route_bits), 640.0, 223.0, 13, _alpha(D.CREAM, 0.8))
	_draw_stat_tiles([
		[str(int(run_stats.kills)), "击倒"],
		[_fmt_time(run_stats.time), "演出时间"],
		[str(int(run_stats.scrolls)), "三色卷轴"],
		["%d" % int(run_stats.hits_taken), "受伤次数"],
	], 250.0, 172.0, 70.0, D.GOLD)
	# cast & build
	var pr = Rect2(326.0, 345.0, 628.0, 164.0)
	_fill_round(pr, Color(0.085, 0.08, 0.13, 0.9), 20, _alpha(D.GOLD, 0.3), 1)
	_txt(f_mono, Vector2(352.0, 376.0), "TONIGHT'S LEAD", 9, _alpha(D.GOLD, 0.8))
	_txt(f_mono, Vector2(928.0 - _tw(f_mono, "FINAL BILL", 9), 376.0), "FINAL BILL", 9, _alpha(D.GOLD, 0.8))
	_center_shadow(f_display, "%s  ·  %s" % [c.name, c.role], 640.0, 415.0, 30, D.CREAM)
	_center(f_sans, "搭档  " + ww.name + "   ·   叠满了这一夜的每一张批注", 640.0, 441.0, 12, _alpha(D.CREAM, 0.8))
	for k in range(3):
		var key = D.SCROLL_ORDER[k]
		var sc = D.SCROLLS[key]
		var sx = 470.0 + float(k) * 142.0
		_fill_round(Rect2(sx, 455.0, 118.0, 36.0), _alpha(sc.color, 0.11), 8, _alpha(sc.color, 0.34), 1)
		_center(f_display, sc.glyph, sx + 21.0, 480.5, 17, sc.color)
		_txt(f_sans, Vector2(sx + 40.0, 478.0), "%s ×%d" % [sc.title, int(stats[key])], 13, D.CREAM)
	_center(f_display, "「谢幕不是结束，是下一次登台的暗号。」", 640.0, 540.0, 17, _alpha(D.GOLD, 0.9))
	var hot = VICTORY_BUTTON_RECT.has_point(_mouse())
	_draw_button(VICTORY_BUTTON_RECT, "谢幕  ·  回到后台   ·   ENTER", Color("#efc67d"), Color("#1b111a"), hot)
	_center(f_sans, "点击按钮，或按 Enter / 空格 / Esc 回到主菜单", 640.0, 674.0, 12, _alpha(D.MUTED, 0.9))


func _draw_hit_chain() -> void:
	if hit_chain < 3:
		return
	var hot: bool = hit_chain >= 12
	var col: Color = D.GOLD if hot else D.CREAM
	var x: float = 40.0
	var y: float = 121.0
	_txt(f_sans, Vector2(x, y), "全场喝彩" if hot else "连击", 11, _alpha(D.GOLD if hot else D.CREAM, 0.9))
	_txt(f_mono, Vector2(x, y + 38.0), "×%d" % hit_chain, 34, col.lerp(Color.WHITE, hit_chain_flash * 0.35))
	_txt(f_sans, Vector2(x, y + 68.0), "每 12 连击 · 技能冷却 -0.75 秒", 10, _alpha(D.CREAM, 0.72))
	draw_rect(Rect2(x, y + 79.0, 128.0, 2.0), _alpha(D.CREAM, 0.16), true)
	draw_rect(Rect2(x, y + 79.0, 128.0 * clampf(hit_chain_t / 2.2, 0.0, 1.0), 2.0), _alpha(col, 0.9), true)


func _draw_reticle() -> void:
	var m = _mouse()
	var c = D.CHARS[player.char]
	var inside = ARENA.has_point(m)
	var col = c.accent if inside else _alpha(D.MUTED, 0.55)
	var pulse = 0.5 + 0.08 * sin(sim_time * 6.0)
	draw_arc(m, 10.0, 0.0, TAU, 20, _alpha(col, pulse), 1.3, true)
	draw_line(m + Vector2(-17.0, 0.0), m + Vector2(-13.0, 0.0), _alpha(col, 0.78), 1.5, true)
	draw_line(m + Vector2(13.0, 0.0), m + Vector2(17.0, 0.0), _alpha(col, 0.78), 1.5, true)
	draw_line(m + Vector2(0.0, -17.0), m + Vector2(0.0, -13.0), _alpha(col, 0.78), 1.5, true)
	draw_line(m + Vector2(0.0, 13.0), m + Vector2(0.0, 17.0), _alpha(col, 0.78), 1.5, true)
	draw_circle(m, 1.4, _alpha(D.CREAM, 0.9))


# ── 三夜 · 十三种异化演员 ────────────────────────────────────────────────
# 攻击节奏与站位随角色变化；预警和命中区由同一个 enemy_fx 数据驱动，
# diorama.gd 只负责把它画成真正的 3D 几何体。

func _themed_approach(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float, preferred: float) -> void:
	if d > preferred + 20.0:
		e.pos += dir * sp * dt
	elif d < preferred - 55.0:
		e.pos -= dir * sp * 0.62 * dt


func _ai_themed_actor(e: Dictionary, dt: float, sp: float) -> void:
	var to: Vector2 = player.pos - e.pos
	var d: float = maxf(to.length(), 0.001)
	var dir: Vector2 = to / d
	e.dir = dir
	match String(e.species):
		"heckler":
			_th_heckler(e, dir, d, sp, dt)
		"inverted_heckler":
			_th_inverted_heckler(e, dir, d, sp, dt)
		"bronze_heckler":
			_th_bronze_heckler(e, dir, d, sp, dt)
		"drowned_horn":
			_th_drowned_horn(e, dir, d, sp, dt)
		"falling_anchor":
			_th_falling_anchor(e, dir, d, sp, dt)
		"coral_lantern":
			_th_coral_lantern(e, dir, d, sp, dt)
		"mask_jester":
			_th_mask_jester(e, dir, d, sp, dt)
		"ribbon_dancer":
			_th_ribbon_dancer(e, dir, d, sp, dt)
		"mirror_waiter":
			_th_mirror_waiter(e, dir, d, sp, dt)
		"champagne_muse":
			_th_champagne_muse(e, dir, d, sp, dt)
		"briar_ravager":
			_th_briar_ravager(e, dir, d, sp, dt)
		"bellflower_watcher":
			_th_bellflower_watcher(e, dir, d, sp, dt)
		"wisteria_maid":
			_th_wisteria_maid(e, dir, d, sp, dt)
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_heckler(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 225.0)
			if float(e.attack_t) <= 0.0 and d <= 450.0:
				e.ai = "heck_wind1"
				e.ai_t = 0.52
				e.lock_ang = dir.angle()
				_enemy_fx_add("sector", e.pos, 0.52, 0.12, 0.18, float(e.bullet_dmg), e.color,
					{"ang": float(e.lock_ang), "half": 0.56, "r0": 28.0, "r1": 250.0})
				_play_sfx("warn", 0.95, -13.0)
		"heck_wind1":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "heck_gap"
				e.ai_t = 0.30
		"heck_gap":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "heck_wind2"
				# Stay planted through the twelve-frame active flash, just as
				# the first cone does while the short gap is counting down.
				e.ai_t = 0.48
				e.lock_ang = dir.angle()
				_enemy_fx_add("sector", e.pos, 0.36, 0.12, 0.18, float(e.bullet_dmg), e.color,
					{"ang": float(e.lock_ang), "half": 0.58, "r0": 28.0, "r1": 262.0})
				_play_sfx("warn", 1.04, -13.0)
		"heck_wind2":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 1.55
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_inverted_heckler(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 235.0)
			if float(e.attack_t) <= 0.0 and d <= 540.0:
				e.ai = "dangle_aim"
				e.ai_t = 0.62
				e.mark_pos = _arena_clamp(player.pos, e.radius)
				e.air_h = 0.0
				_enemy_fx_add("drop", e.mark_pos, 0.86, 0.14, 0.22, float(e.dash_dmg), e.color,
					{"radius": 70.0, "look": "drop"})
				_play_sfx("warn", 0.78, -12.0)
		"dangle_aim":
			e.ai_t -= dt
			e.air_h = 0.95 * clampf(1.0 - float(e.ai_t) / 0.62, 0.0, 1.0)
			if e.ai_t <= 0.0:
				e.ai = "dangle_dive"
				e.ai_t = 0.24
				e.slam_from = e.pos
		"dangle_dive":
			e.ai_t -= dt
			var tt: float = clampf(1.0 - float(e.ai_t) / 0.24, 0.0, 1.0)
			e.pos = Vector2(e.slam_from).lerp(Vector2(e.mark_pos), tt)
			e.air_h = lerpf(0.95, 0.0, tt)
			if e.ai_t <= 0.0:
				e.pos = e.mark_pos
				e.air_h = 0.0
				e.attack_t = 1.6
				var land_reach: float = 70.0 + float(player.radius) * 0.65
				if player.pos.distance_to(e.mark_pos) > land_reach:
					e.ai = "dangle_stagger"
					e.ai_t = 0.92
				else:
					e.ai = "dangle_land"
					e.ai_t = 0.34
		"dangle_stagger", "dangle_land":
			e.ai_t -= dt
			e.air_h = 0.0
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = maxf(float(e.attack_t), 1.25)
		_:
			e.ai = "chase"
			e.air_h = 0.0
			e.attack_t = 0.8


func _th_bronze_heckler(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 275.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "gear_wind"
				e.ai_t = 0.38
				e.lock_ang = dir.angle()
		"gear_wind":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				var a0: float = float(e.lock_ang)
				for k in range(2):
					var sgn: float = -1.0 if k == 0 else 1.0
					var shot: Dictionary = _enemy_bullet(e.pos + Vector2.from_angle(a0 + sgn * 0.22) * (e.radius + 10.0),
						Vector2.from_angle(a0 + sgn * 0.22) * 270.0, float(e.bullet_dmg), 10.0, e.color, true, "gear")
					shot["boomerang"] = true
					shot["out_time"] = 0.56
					shot["curve"] = sgn * 2.55
					shot["return_speed"] = 440.0
					shot["origin"] = e.pos
					shot["owner_uid"] = e.uid
					shot["max_age"] = 2.35
					shot["life"] = 5.5
					shot["hit_player"] = false
				_play_sfx("swing", 0.92, -11.0)
				e.ai = "chase"
				e.attack_t = 1.85
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_drowned_horn(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 280.0)
			if float(e.attack_t) <= 0.0 and d <= 560.0:
				e.ai = "horn_song"
				e.ai_t = 0.55
		"horn_song":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				var side: Vector2 = dir.rotated(PI * 0.5)
				var targets: Array = [
					_arena_clamp(player.pos, 18.0),
					_arena_clamp(player.pos + side * 62.0, 18.0),
					_arena_clamp(player.pos - side * 62.0, 18.0),
				]
				for k in range(3):
					var dest: Vector2 = targets[k]
					var fly: Vector2 = dest - e.pos
					var fly_d: float = maxf(fly.length(), 0.001)
					var speed_b: float = 285.0
					var shot: Dictionary = _enemy_bullet(e.pos + fly / fly_d * (e.radius + 8.0),
						fly / fly_d * speed_b, float(e.bullet_dmg), 10.5, e.color, false, "bubble")
					shot["bubble_fly"] = true
					var air_d: float = dest.distance_to(e.pos + fly / fly_d * (e.radius + 8.0))
					shot["fly_time"] = air_d / speed_b
					shot["arrive_at"] = fly_d / speed_b + 0.16 + float(k) * 0.28
					shot["pop_pos"] = dest
					shot["life"] = 4.0
				_play_sfx("firework", 0.72, -13.0)
				e.ai = "chase"
				e.attack_t = 2.05
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_falling_anchor(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 250.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "anchor_sink"
				e.ai_t = 1.02
				var base_gap: float = dir.angle() + 0.72
				for k in range(2):
					var wd: float = 1.02 + float(k) * 0.46
					var gg: float = base_gap + float(k) * 1.05
					var spn: float = 1.55 if k == 0 else -1.55
					var opts: Dictionary = {"r0": 54.0 + float(k) * 16.0, "r1": 196.0 + float(k) * 12.0,
						"thick": 20.0, "gap": 1.02, "gap0": gg, "spin": spn}
					_enemy_fx_add("ring_gap", e.pos, wd, 0.62, 0.10, float(e.bullet_dmg), e.color, opts)
					var edge: Dictionary = opts.duplicate(true)
					edge["r0"] = float(edge["r1"])
					edge["thick"] = 5.0
					_enemy_fx_add("ring_gap", e.pos, wd, 0.001, 0.0, 0.0, e.color, edge)
				_play_sfx("warn", 0.70, -11.0)
		"anchor_sink", "anchor_rest":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				if String(e.ai) == "anchor_sink":
					e.ai = "anchor_rest"
					e.ai_t = 0.72
				else:
					e.ai = "chase"
					e.attack_t = 1.65
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_coral_lantern(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 255.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "lamp_charge"
				e.ai_t = 0.70
				e.lock_ang = dir.angle()
				_enemy_fx_add("sector", e.pos, 0.70, 0.001, 0.0, 0.0, e.color,
					{"ang": float(e.lock_ang), "half": 0.92, "r0": 40.0, "r1": 292.0})
				_play_sfx("warn", 0.86, -11.0)
		"lamp_charge":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "lamp_sweep"
				e.ai_t = 0.50
				_enemy_fx_add("sector", e.pos, 0.001, 0.50, 0.14, float(e.bullet_dmg), e.color,
					{"ang": float(e.lock_ang), "half": 0.36, "r0": 40.0, "r1": 292.0, "sweep": 1.14})
				_play_sfx("skill", 0.92, -9.0)
		"lamp_sweep":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.25
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_mask_jester(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 260.0)
			if float(e.attack_t) <= 0.0 and d <= 500.0:
				e.ai = "jester_toss"
				e.ai_t = 0.42
				e.lock_ang = dir.angle()
		"jester_toss":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				var shot: Dictionary = _enemy_bullet(e.pos + dir * (e.radius + 14.0), dir * 330.0,
					float(e.bullet_dmg), 11.5, e.color, true, "mask")
				shot["bounce_left"] = 2
				shot["spin"] = 3.6
				_play_sfx("tick", 0.9, -12.0)
				e.ai = "chase"
				e.attack_t = 2.05
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_ribbon_dancer(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 250.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "ribbon_warn"
				e.ai_t = 0.72
				var ang0: float = dir.angle() + PI * 0.25
				_enemy_fx_add("cross", Vector2(e.pos), 0.72, 0.16, 0.18, float(e.bullet_dmg), e.color,
					{"ang": ang0, "arms": 4, "length": 238.0, "halfwidth": 19.0})
				_play_sfx("warn", 0.82, -12.0)
		"ribbon_warn":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "ribbon_lash"
				e.ai_t = 0.16
				_play_sfx("swing", 1.18, -10.0)
		"ribbon_lash":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.10
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_mirror_waiter(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 245.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "mirror_cast"
				e.ai_t = 0.52
				e.mirror_mark = e.pos
				# Swap with a reflection opposite the player. At a wall that
				# point may collapse onto the player, so compare both flanks and
				# keep the legal point with the most breathing room.
				var dest: Vector2 = Vector2(e.pos)
				var best_score: float = -1.0
				for turn_ang in [0.0, PI * 0.5, -PI * 0.5, PI]:
					var cand: Vector2 = _enemy_clamp(player.pos + dir.rotated(float(turn_ang)) * 182.0, e.radius)
					var score: float = minf(cand.distance_to(player.pos), 124.0) + minf(cand.distance_to(e.pos), 90.0) * 0.2
					if score > best_score:
						best_score = score
						dest = cand
				e.mirror_dest = dest
				_enemy_fx_add("circle", e.mirror_mark, 0.99, 0.16, 0.25, float(e.bullet_dmg), e.color,
					{"radius": 68.0, "look": "mirror"})
				_play_sfx("warn", 0.92, -12.0)
		"mirror_cast":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.pos = e.mirror_dest
				e.air_h = 0.0
				e.ai = "mirror_blink"
				e.ai_t = 0.47
				_enemy_fx_add("circle", e.pos, 0.001, 0.001, 0.28, 0.0, e.color,
					{"radius": 39.0, "look": "mirror_bloom"})
				_play_sfx("tick", 1.30, -12.0)
		"mirror_blink":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 1.75
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_champagne_muse(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 250.0)
			if float(e.attack_t) <= 0.0 and d <= 525.0:
				var center: Vector2 = Vector2(player.pos)
				var v0: Vector2 = _enemy_clamp(center, e.radius)
				var v1: Vector2 = _enemy_clamp(center + dir.rotated(-PI / 6.0) * 160.0, e.radius)
				var v2: Vector2 = _enemy_clamp(center + dir.rotated(PI / 6.0) * 160.0, e.radius)
				e.muse_points = [v0, v1, v2]
				e.muse_stage = 0
				e.ai = "muse_wind"
				e.ai_t = 0.42
		"muse_wind":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.dash_from = e.pos
				e.ai = "muse_dash"
				e.ai_t = 0.17
				e.muse_dash_hit = false
				_play_sfx("swing", 1.12, -11.0)
		"muse_dash":
			e.ai_t -= dt
			var mt: float = clampf(1.0 - float(e.ai_t) / 0.17, 0.0, 1.0)
			e.pos = Vector2(e.dash_from).lerp(Vector2(e.muse_points[int(e.muse_stage)]), mt)
			e.air_h = sin(mt * PI) * 0.24
			if not bool(e.get("muse_dash_hit", false)) and e.pos.distance_to(player.pos) <= e.radius + player.radius - 2.0:
				if _damage_player(e.dash_dmg, e.pos):
					e.muse_dash_hit = true
			if e.ai_t <= 0.0:
				e.pos = e.muse_points[int(e.muse_stage)]
				e.air_h = 0.0
				var cnt: int = 7
				var off: float = float(e.phase) + float(e.muse_stage) * 0.31
				for k in range(cnt):
					var a: float = off + TAU * float(k) / float(cnt)
					_enemy_bullet(e.pos + Vector2.from_angle(a) * (e.radius + 10.0), Vector2.from_angle(a) * 188.0,
						float(e.bullet_dmg) * 0.82, 8.0, e.color.lightened(0.12), false, "bubble")
				_play_sfx("firework", 1.05, -11.0)
				e.muse_stage = int(e.muse_stage) + 1
				if int(e.muse_stage) >= 3:
					e.ai = "muse_recover"
					e.ai_t = 0.52
				else:
					e.ai = "muse_turn"
					e.ai_t = 0.24
		"muse_turn":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.dash_from = e.pos
				e.ai = "muse_dash"
				e.ai_t = 0.17
				e.muse_dash_hit = false
		"muse_recover":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.20
		_:
			e.ai = "chase"
			e.air_h = 0.0
			e.attack_t = 0.8


func _th_briar_ravager(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 250.0)
			if float(e.attack_t) <= 0.0 and d <= 530.0:
				e.ai = "briar_sow"
				e.ai_t = 0.46
				e.lock_ang = dir.angle()
		"briar_sow":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				var center: Vector2 = Vector2(player.pos)
				var base_a: float = float(e.lock_ang) + 0.37
				for k in range(5):
					var pt: Vector2 = center if k == 0 else _arena_clamp(center + Vector2.from_angle(base_a + float(k - 1) * TAU / 4.0) * 84.0, 30.0)
					var wd: float = 0.58 + float(k) * 0.14
					_enemy_fx_add("spikes", pt, wd, 0.16, 0.24, float(e.bullet_dmg) * 0.9, e.color,
						{"points": PackedVector2Array([pt]), "radius": 31.0})
				_play_sfx("thread", 0.82, -12.0)
				e.ai = "briar_watch"
				e.ai_t = 1.42
		"briar_watch":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.00
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _bell_wave(e: Dictionary, k: int, windup: float) -> void:
	var gap0: float = float(e.phase) * TAU + float(k) * 0.78 + float(int(e.uid) % 7) * 0.11
	var spn: float = 1.6 if k % 2 == 0 else -1.6
	var edge: Dictionary = {"r0": 206.0, "r1": 206.0, "thick": 5.0, "gap": 1.10, "gap0": gap0, "spin": spn}
	_enemy_fx_add("ring_gap", e.pos, windup, 0.001, 0.0, 0.0, e.color, edge)
	var wave: Dictionary = {"r0": 44.0, "r1": 206.0, "thick": 20.0, "gap": 1.10, "gap0": gap0, "spin": spn}
	_enemy_fx_add("ring_gap", e.pos, windup, 0.58, 0.06, float(e.bullet_dmg) * 0.85, e.color, wave)


func _th_bellflower_watcher(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 235.0)
			if float(e.attack_t) <= 0.0 and d <= 480.0:
				e.ai = "bell_cast"
				e.ai_t = 2.88
				e.wave_i = 1
				e.wave_wait = 0.62
				_bell_wave(e, 0, 0.62)
				_play_sfx("bell", 0.85, -12.0)
		"bell_cast":
			e.ai_t -= dt
			e.wave_wait = float(e.wave_wait) - dt
			if float(e.wave_wait) <= 0.0 and int(e.wave_i) < 4:
				_bell_wave(e, int(e.wave_i), 0.52)
				e.wave_wait = float(e.wave_wait) + 0.52
				e.wave_i = int(e.wave_i) + 1
				_play_sfx("bell", 1.0 + 0.07 * float(e.wave_i), -13.0)
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.15
		_:
			e.ai = "chase"
			e.attack_t = 0.8


func _th_wisteria_maid(e: Dictionary, dir: Vector2, d: float, sp: float, dt: float) -> void:
	match String(e.ai):
		"chase":
			e.attack_t = maxf(0.0, float(e.attack_t) - dt)
			_themed_approach(e, dir, d, sp, dt, 255.0)
			if float(e.attack_t) <= 0.0 and d <= 520.0:
				e.ai = "vine_warn"
				e.ai_t = 0.75
				e.lock_ang = dir.angle()
				e.vine_origin = e.pos
				_enemy_fx_add("sector", e.vine_origin, 0.75, 0.001, 0.20, 0.0, e.color,
					{"ang": float(e.lock_ang), "half": 0.72, "r0": 40.0, "r1": 286.0})
				_play_sfx("warn", 0.78, -12.0)
		"vine_warn":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "vine_strike"
				e.ai_t = 0.20
				# The broad wedge above is the promise. The live hitbox sweeps
				# a narrow vine from its left edge to its right edge.
				_enemy_fx_add("sector", e.vine_origin, 0.001, 0.20, 0.24, float(e.bullet_dmg), e.color,
					{"ang": float(e.lock_ang), "half": 0.24, "r0": 40.0, "r1": 286.0, "sweep": 0.96})
				_play_sfx("swing", 0.90, -10.0)
		"vine_strike":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "vine_recover"
				e.ai_t = 1.05
				_add_float(e.pos + Vector2(0.0, -e.radius - 30.0), "落地 · 破绽", D.GOLD.lightened(0.2), 16, 0.8, 30.0)
		"vine_recover":
			e.ai_t -= dt
			if e.ai_t <= 0.0:
				e.ai = "chase"
				e.attack_t = 2.0
		_:
			e.ai = "chase"
			e.attack_t = 0.8
