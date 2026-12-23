extends RefCounted
## 终场铃 · LAST ENCORE — content tables.
## A run spans three nights. Each new run draws three distinct nights from seven
## and shuffles their order; each night has its own roster, bosses and set.
## Numbers here are easy to tune.

const CREAM := Color("#f4e8ce")
const GOLD := Color("#f1bd70")
const ROSE := Color("#ee6876")
const MUTED := Color("#a99da9")
const EDGE_COLOR := Color("#ff7777")
const GUILE_COLOR := Color("#7fc3f0")
const POISE_COLOR := Color("#7dd7a0")

const FLOORS := [
	{
		"id": "backstage",
		"title": "后台回廊",
		"english": "BACKSTAGE",
		"tagline": "道具还没归位，追光已经亮起。",
		"estimated_time": "4–6 分钟",
		"difficulty": "★☆☆☆☆",
		"bg": Color("#100e18"),
		"floor_a": Color("#241b28"),
		"floor_b": Color("#302231"),
		"line": Color("#633548"),
		"accent": Color("#f07882"),
		"accent2": Color("#f3c284"),
		"shadow": Color("#160d1b"),
		"rooms": ["道具间", "化妆镜廊", "催场铃", "吊杆走廊", "戏服仓库", "侧幕暗门", "红绒大幕", "追光台", "折景梯", "旧琴房", "落穗阁", "幕布缝", "提词阁", "回音衣架"],
	},
	{
		"id": "inverted_house",
		"title": "倒悬观众席",
		"english": "INVERTED HOUSE",
		"tagline": "椅子倒了过来，掌声还在往下落。",
		"estimated_time": "5–7 分钟",
		"difficulty": "★★☆☆☆",
		"bg": Color("#0d1020"),
		"floor_a": Color("#1e2240"),
		"floor_b": Color("#2b2e58"),
		"line": Color("#4b4f8e"),
		"accent": Color("#b7a0ff"),
		"accent2": Color("#ffca8d"),
		"shadow": Color("#0c0d1e"),
		"rooms": ["空座椅", "回声包厢", "倒吊引座灯", "镜面楼座", "悬链天桥", "空中环道", "包厢合唱团", "失落回声廊", "镜厅暗门", "月牙座", "倒挂梯台", "云端看台", "幕间悬桥", "倒影回廊"],
	},
	{
		"id": "last_bell",
		"title": "终场钟楼",
		"english": "THE LAST BELL",
		"tagline": "钟声敲了十二下，第十三个演员上场。",
		"estimated_time": "6–8 分钟",
		"difficulty": "★★★☆☆",
		"bg": Color("#0a1419"),
		"floor_a": Color("#13252b"),
		"floor_b": Color("#1b3437"),
		"line": Color("#35645f"),
		"accent": Color("#76dac9"),
		"accent2": Color("#f2c47e"),
		"shadow": Color("#071218"),
		"rooms": ["停摆的钟面", "走针长廊", "走针裁判", "发条化妆间", "齿轮回廊", "游丝回环", "终场铃", "十二点室", "摆锤台", "游丝阁", "擒纵轮廊", "发条井", "午夜回廊", "整点钟室"],
	},
	{
		"id": "sunk_parlor",
		"title": "沉没乐池",
		"english": "THE DROWNED ORCHESTRA",
		"tagline": "最后一个音符沉入水底，乐池深处仍有谁在调弦。",
		"estimated_time": "6–8 分钟",
		"difficulty": "★★★☆☆",
		"bg": Color("#06141c"),
		"floor_a": Color("#0b2530"),
		"floor_b": Color("#123642"),
		"line": Color("#2c6473"),
		"accent": Color("#55dddc"),
		"accent2": Color("#ff9c7a"),
		"shadow": Color("#031017"),
		"rooms": ["积水的谱架", "漏音的圆号", "潮声池", "断弦首席", "珊瑚包厢", "沉钟走廊", "盲眼井", "倒灌乐池", "浮谱长廊", "水母灯厅", "浸墨化妆间", "回声涵洞", "溺音暗门", "海雾总谱台"],
	},
	{
		"id": "masquerade",
		"title": "千面舞会",
		"english": "THE THOUSAND FACES",
		"tagline": "每一张笑脸后面，都藏着一把还没入鞘的刀。",
		"estimated_time": "7–9 分钟",
		"difficulty": "★★★★☆",
		"bg": Color("#170e19"),
		"floor_a": Color("#281726"),
		"floor_b": Color("#382134"),
		"line": Color("#6c3f53"),
		"accent": Color("#ff9a57"),
		"accent2": Color("#8bc9ff"),
		"shadow": Color("#0c0710"),
		"rooms": ["金箔面具廊", "旋转舞池", "半拍舞步", "香槟镜台", "羽饰阶梯", "暗红垂幔", "无名邀请函", "双面包厢", "假面更衣间", "谜语酒廊", "高脚杯回廊", "百花前厅", "水晶吊灯下", "最后一支舞"],
	},
	{
		"id": "moonlit_garden",
		"title": "月下花台",
		"english": "THE MOONLIT GARDEN",
		"tagline": "今夜没有屋顶，只有一轮纸月亮替所有人谢幕。",
		"estimated_time": "8–10 分钟",
		"difficulty": "★★★★★",
		"bg": Color("#0b1515"),
		"floor_a": Color("#142b25"),
		"floor_b": Color("#1d3b30"),
		"line": Color("#3c6d55"),
		"accent": Color("#c7e884"),
		"accent2": Color("#ff91b4"),
		"shadow": Color("#050d0b"),
		"rooms": ["月门花架", "落瓣回廊", "纸月戏台", "藤蔓秋千", "露水镜池", "白蔷薇阶", "夜莺花圃", "风铃廊", "萤灯台", "弯月拱桥", "空花盆", "纸鹤的巢", "静水后台", "最后一轮月"],
	},
	{
		"id": "molten_opera", "title": "熔金歌剧院", "english": "THE MOLTEN OPERA",
		"tagline": "熔炉还在呼吸，铸好的金面正等待第一声咏叹。",
		"estimated_time": "6–8 分钟", "difficulty": "★★★☆☆",
		"bg": Color("#1b1015"), "floor_a": Color("#302027"), "floor_b": Color("#402a2d"),
		"line": Color("#854539"), "accent": Color("#ff8045"), "accent2": Color("#f9cb76"), "shadow": Color("#180b10"),
		"rooms": ["炉火门厅", "铆钉廊", "赤铜铸台", "凝金渠", "风箱间", "黑铁阶", "余烬歌台", "熔砂仓", "锻槌走道", "铸钟室", "红铜桥", "冷却池", "炽芯回廊", "熔炉王座"],
	},
]

# 一次演出走三夜；开局从主题中不重复地抽三个，顺序也随机。
# 夜次只由它在本局抽取序列里的位置决定，不属于主题本身。
const RUN_NIGHTS := 3
const RUN_ACTS := RUN_NIGHTS
const NIGHT_LABELS := ["第一夜", "第二夜", "第三夜"]


static func night_label(position: int) -> String:
	return NIGHT_LABELS[clampi(position, 0, NIGHT_LABELS.size() - 1)]


const BULLET_SHAPES := ["note", "moon", "gear", "bubble", "mask", "petal", "gear"]

const CHARS := [
	{
		"id": "ati",
		"name": "阿拍",
		"role": "失眠鼓手",
		"english": "THE SLEEPLESS DRUMMER",
		"color": Color("#e95f6c"),
		"accent": Color("#f3c16c"),
		"dark": Color("#3b1724"),
		"hp": 120.0,
		"speed": 248.0,
		"weapon": "drumsticks",
		"skill_id": "forte",
		"skill_cd": 5.2,
		"skill_name": "强拍",
		"skill_line": "朝指针敲出一道扇形音浪，\n震退并眩晕正面敌人。",
		"skill_detail": "前方扇形 190 · 冷却 5.2 秒 · 受【机变】加成",
		"passive_name": "余拍",
		"passive_text": "每第 3 次挥击，身周自动\n敲出一圈回响，额外伤害并击退。",
		"tagline": "白天躲在琴箱里补觉，晚上把地板当鼓面。",
		"traits": "近战 · 范围控制",
		"hint": "挥三下就有一圈回响，别停拍。",
	},
	{
		"id": "white",
		"name": "白线",
		"role": "缝场裁缝",
		"english": "THE UNDERSTUDY SEAMSTRESS",
		"color": Color("#54bdae"),
		"accent": Color("#f2bd77"),
		"dark": Color("#12383c"),
		"hp": 102.0,
		"speed": 262.0,
		"weapon": "scissors",
		"skill_id": "snare",
		"skill_cd": 6.8,
		"skill_name": "牵丝",
		"skill_line": "在指针处织一张线网，\n缠住并慢慢割伤里面的敌人。",
		"skill_detail": "半径 86 · 持续 3.2 秒 · 冷却 6.8 秒 · 受【机变】加成",
		"passive_name": "锁边",
		"passive_text": "每次命中为敌人添一线；\n叠到 3 线时，炸开一段针脚。",
		"tagline": "替所有脱线的角色，把结局重新缝好。",
		"traits": "近战 · 持续控场",
		"hint": "先铺线网，再对着网里剪。",
	},
	{
		"id": "xiang",
		"name": "老箱",
		"role": "搬景师",
		"english": "THE OLD STAGEHAND",
		"color": Color("#d59a55"),
		"accent": Color("#f4d28f"),
		"dark": Color("#40291a"),
		"hp": 150.0,
		"speed": 226.0,
		"weapon": "stool",
		"skill_id": "trapdoor",
		"skill_cd": 6.2,
		"skill_name": "抽板",
		"skill_line": "在指针处标一块活板，\n片刻后弹起、击飞并眩晕上面的敌人。",
		"skill_detail": "延迟 0.62 秒 · 半径 86 · 冷却 6.2 秒 · 受【机变】加成",
		"passive_name": "压箱底",
		"passive_text": "每一夜第一次倒下时，\n留 1 点生命，并震开身周敌人。",
		"tagline": "台上所有暗门都归他管，包括自己的箱底。",
		"traits": "重击 · 容错高",
		"hint": "把活板丢在敌人脚下，提前量比准头重要。",
	},
	{
		"id": "jingzhe",
		"name": "惊蛰",
		"role": "鸣雷报幕",
		"english": "THE THUNDER CALLER",
		"color": Color("#55d7ee"),
		"accent": Color("#ffd36b"),
		"dark": Color("#111b38"),
		"hp": 100.0,
		"speed": 272.0,
		"weapon": "hat",
		"skill_id": "shuriken",
		"skill_cd": 2.6,
		"skill_name": "惊雷请柬",
		"skill_line": "掷出一封带电的鎏金请柬，\n穿透并电击路上的敌人。",
		"skill_detail": "穿透 3 名 · 带签目标增伤 25% · 冷却 2.6 秒 · 受【机变】加成",
		"passive_name": "鸣雷批注",
		"passive_text": "普通攻击或「满堂雷动」的雷击会留下一枚雷签，\n叠到第 4 枚立即引爆，震伤并眩晕周围敌人。",
		"tagline": "幕还没拉开，雷已经替他把开场白念完。",
		"traits": "普攻与雷击叠签 · 技能引爆",
		"hint": "普攻与满堂雷动都能叠签，再用技能趁签增伤。",
	},
	{
		"id": "feiling",
		"name": "绯翎",
		"role": "压轴枪伶",
		"english": "THE FINALE GUNSLINGER",
		"color": Color("#ff6f9f"),
		"accent": Color("#ffd47e"),
		"dark": Color("#351c35"),
		"hp": 112.0,
		"speed": 258.0,
		"weapon": "salute",
		"skill_id": "duet",
		"skill_cd": 3.2,
		"skill_name": "一箭双簧",
		"skill_line": "朝指针射出一发头彩礼花；命中后弹向附近的下一位观众，第二响伤害提高 55%。",
		"skill_detail": "两段弹射 · 第二响 ×1.55 · 弹射距离 340 · 冷却 3.2 秒",
		"passive_name": "接彩",
		"passive_text": "普通攻击每轮首次命中新目标时，\n追加 30% 的彩头伤害。",
		"tagline": "她从不抢先开口，只让枪声替自己报幕。",
		"traits": "双枪 · 换靶接彩 · 连珠",
		"hint": "用一箭双簧收拾残血，再用谢幕连珠封住退场路。",
	},
	{
		"id": "huike",
		"name": "回刻",
		"role": "倒带司钟",
		"english": "THE REWIND TIMEKEEPER",
		"color": Color("#57dfc5"),
		"accent": Color("#ffd36b"),
		"dark": Color("#102c34"),
		"hp": 124.0,
		"speed": 262.0,
		"weapon": "staff",
		"skill_id": "rewind",
		"skill_cd": 5.0,
		"skill_name": "回环刻轮",
		"skill_line": "掷出一枚放大至 1.8 倍的旋转黄铜刻轮，去程割过敌人并减速。\n刻轮在尽头倒转出更广的时滞涟漪，再沿原路折返；回程伤害更高。",
		"skill_detail": "1.8 倍巨型刻轮（碰撞与时滞同心放大） · 去程穿透 · 尽头时滞减速 · 回程 ×1.4 · 去回各叠一枚刻印",
		"passive_name": "三刻回响",
		"passive_text": "普攻与技能会给敌人刻下拍点，同一名敌人叠到 3 刻立即回溯爆响：\n追加伤害，并让自己获得 2 秒疾拍加速。",
		"tagline": "别人演完这一幕就谢场，他从上一拍里把灯重新点亮。",
		"traits": "时刃横扫 · 三刻回响 · 时间三式",
		"hint": "时刃起拍，三刻触发回响；W 的石台只定身，不伤血。",
	},
]

# Weapon kinds: arc (instant wedge), bullet (straight projectile), wand (lightning laser),
# fan (several small papers). Every weapon belongs to one of three schools:
# red / light melee, blue / ranged, green / heavy melee. Only matching scrolls
# improve it.
const WEAPONS := {
	"drumsticks": {
		"name": "回响鼓波", "kind": "drumwave", "damage": 16.0, "cooldown": 0.46,
		"range": 440.0, "arc": 0.0, "knock": 330.0, "color": Color("#f4be6e"),
		"affinity": "edge", "school": "红 · 轻击", "tag": "轻击 · 扇形声浪", "desc": "敲出一圈扇形声浪，\n沿直线推开沿途的观众。",
		"speed": 620.0, "pierce": 99, "radius": 28.0, "count": 1, "spread": 0.0,
	},
	"scissors": {
		"name": "牵丝长针", "kind": "silkline", "damage": 10.0, "cooldown": 0.24,
		"range": 520.0, "arc": 0.0, "knock": 70.0, "color": Color("#f3f0df"),
		"affinity": "guile", "school": "蓝 · 远程", "tag": "远程 · 牵丝", "desc": "把一根裁衣白线弹成细针，\n轻巧、笔直、能穿过一个目标。",
		"speed": 980.0, "pierce": 1, "radius": 5.0, "count": 1, "spread": 0.0,
	},
	"stool": {
		"name": "叠凳方砖", "kind": "cubebolt", "damage": 27.0, "cooldown": 0.62,
		"range": 520.0, "arc": 0.0, "knock": 460.0, "color": Color("#f3d08f"),
		"affinity": "poise", "school": "绿 · 重击", "tag": "重击 · 方块飞掷", "desc": "把压箱底的铁凳拍成一枚方砖，\n飞得不快，但撞得极重。",
		"speed": 560.0, "pierce": 0, "radius": 13.0, "count": 1, "spread": 0.0,
	},
	"horn": {
		"name": "晚宴长号", "kind": "bullet", "damage": 12.0, "cooldown": 0.58,
		"range": 640.0, "arc": 0.0, "knock": 150.0, "color": Color("#f7c366"),
		"affinity": "guile", "school": "蓝 · 远程", "tag": "远程 · 穿透", "desc": "把没说完的台词，\n吹成一支金色的长音。",
		"speed": 760.0, "pierce": 2, "radius": 8.0, "count": 1, "spread": 0.0,
	},
	"hat": {
		"name": "引雷魔杖", "kind": "wand", "damage": 16.0, "cooldown": 0.72,
		"range": 340.0, "arc": 0.0, "knock": 0.0, "color": Color("#55d7ee"),
		"affinity": "guile", "school": "蓝 · 远程", "tag": "远程 · 闪电激光", "desc": "从杖尖射出一道惊雷；不穿透，也不击退。\n命中的敌人连同身旁小范围敌人都被减速，并各添一枚雷签。",
		"speed": 660.0, "pierce": 0, "radius": 8.0, "count": 1, "spread": 0.0,
		"slow": 0.85, "slow_radius": 64.0,
	},
	"salute": {
		"name": "双响礼花枪", "kind": "twin", "damage": 8.5, "cooldown": 0.38,
		"range": 560.0, "arc": 0.0, "knock": 70.0, "color": Color("#ffd47e"),
		"affinity": "guile", "school": "蓝 · 远程", "tag": "远程 · 双响",
		"desc": "左右两支礼花枪轮流出膛，\n每一发都数着舞步。",
		"speed": 780.0, "pierce": 0, "radius": 6.0, "count": 2, "spread": 0.085,
	},
	"staff": {
		"name": "回拨时刃", "kind": "staff", "damage": 14.5, "cooldown": 0.43,
		"range": 148.0, "arc": 1.48, "knock": 270.0, "color": Color("#78e9d3"),
		"affinity": "edge", "school": "红 · 轻近战", "tag": "近战 · 扇形挥刃", 
		"desc": "一柄能倒拨节拍的黄铜时刃。\n横扫近身扇形，刃尾划过会留下余刻弧光。",
		"speed": 0.0, "pierce": 0, "radius": 0.0, "count": 1, "spread": 0.0,
	},
	"program": {
		"name": "晚宴节目单", "kind": "fan", "damage": 6.2, "cooldown": 0.58,
		"range": 570.0, "arc": 0.0, "knock": 65.0, "color": Color("#f6e7ca"),
		"affinity": "guile", "school": "蓝 · 远程", "tag": "远程 · 扇射", "desc": "三张纸飞机一样的节目单，\n一左一右散开。",
		"speed": 760.0, "pierce": 0, "radius": 6.0, "count": 3, "spread": 0.17,
	},
	"umbrella": {
		"name": "谢幕长伞", "kind": "arc", "damage": 25.0, "cooldown": 0.38,
		"range": 158.0, "arc": 0.52, "knock": 340.0, "color": Color("#b8dbe0"),
		"affinity": "edge", "school": "红 · 轻近战", "tag": "轻近战 · 突刺", "desc": "合起伞尖，往前一送——\n够长，够窄，够疼。",
		"speed": 0.0, "pierce": 0, "radius": 0.0, "count": 1, "spread": 0.0,
	},
	"ladle": {
		"name": "主厨汤勺", "kind": "arc", "damage": 25.0, "cooldown": 0.46,
		"range": 132.0, "arc": 2.25, "knock": 310.0, "color": Color("#f0af70"),
		"affinity": "poise", "school": "绿 · 重近战", "tag": "重近战 · 横扫", "desc": "今晚例汤是南瓜浓汤，\n勺子顺便借你防身。",
		"speed": 0.0, "pierce": 0, "radius": 0.0, "count": 1, "spread": 0.0,
	},
}

const SCROLLS := {
	"edge": {
		"name": "朱砂卷轴", "title": "锐气", "stat": "edge", "glyph": "锋",
		"color": EDGE_COLOR, "tag": "红 · 只强化轻近战武器",
		"desc": "轻近战伤害 +18%\n轻近战冷却 -3%\n最大生命 +6",
		"flavour": "「再响一点。」",
	},
	"guile": {
		"name": "靛蓝卷轴", "title": "机变", "stat": "guile", "glyph": "巧",
		"color": GUILE_COLOR, "tag": "蓝 · 只强化远程武器",
		"desc": "远程伤害 +18%\n远程冷却 -4%\n弹道速度 +4%\n最大生命 +4",
		"flavour": "「换个节拍再来。」",
	},
	"poise": {
		"name": "松绿卷轴", "title": "定场", "stat": "poise", "glyph": "稳",
		"color": POISE_COLOR, "tag": "绿 · 只强化重近战武器",
		"desc": "重近战伤害 +18%\n重近战冷却 -2%\n击退 +10%\n最大生命 +14",
		"flavour": "「别急着谢幕。」",
	},
}

## 每一夜的五种常规敌人。`kind` 沿用九种旧行为模板，`model` 才是
## 3D 外观；`id` 即 ENEMY_BASE 的键。属性偏高风险夜会在难度曲线中成长。
const FLOOR_ENEMY_ROSTER := [
	["heckler", "puppet", "usher", "sandbag", "prompter"],
	["inverted_heckler", "hollow_puppet", "box_usher", "mirrorservant", "silkpull"],
	["bronze_heckler", "clockwork_puppet", "chorus_singer", "alarm", "dancer"],
	["drowned_horn", "sunken_cello", "jelly_harp", "falling_anchor", "coral_lantern"],
	["mask_jester", "ribbon_dancer", "fan_duchess", "mirror_waiter", "champagne_muse"],
	["briar_ravager", "moth_puppet", "dew_archer", "bellflower_watcher", "wisteria_maid"],
	["slag_runner", "rivet_sentry", "crucible_crab", "bellows_warden", "anvil_duelist"],
]
const ENEMY_BASE := {
	# ① 后台回廊
	"heckler": {"name": "倒彩客", "kind": "heckler", "hp": 34.0, "speed": 108.0, "radius": 16.0, "contact": 9.0, "dash": 0.0, "bullet": 5.0},
	"puppet": {"name": "断线木偶", "kind": "puppet", "hp": 54.0, "speed": 80.0, "radius": 17.0, "contact": 0.0, "dash": 12.0, "bullet": 0.0},
	"usher": {"name": "引座提灯", "kind": "usher", "hp": 42.0, "speed": 82.0, "radius": 17.0, "contact": 0.0, "dash": 0.0, "bullet": 10.0},
	"sandbag": {"name": "坠景沙袋", "kind": "sandbag", "hp": 48.0, "speed": 54.0, "radius": 23.0, "contact": 0.0, "dash": 11.0, "bullet": 0.0},
	"prompter": {"name": "提词鬼", "kind": "prompter", "hp": 46.0, "speed": 72.0, "radius": 18.0, "contact": 0.0, "dash": 0.0, "bullet": 6.0},
	# ② 倒悬观众席：三种新演员，加上本夜常驻的镜面侍从与垂丝吊伶
	"inverted_heckler": {"name": "倒吊看客", "kind": "heckler", "hp": 36.0, "speed": 110.0, "radius": 16.0, "contact": 9.0, "dash": 10.0, "bullet": 0.0},
	"hollow_puppet": {"name": "失魂木偶", "kind": "puppet", "hp": 55.0, "speed": 82.0, "radius": 17.0, "contact": 0.0, "dash": 12.0, "bullet": 0.0},
	"box_usher": {"name": "包厢提灯", "kind": "usher", "hp": 45.0, "speed": 84.0, "radius": 18.0, "contact": 0.0, "dash": 0.0, "bullet": 10.0},
	"mirrorservant": {"name": "镜面侍从", "kind": "mirrorservant", "hp": 70.0, "speed": 48.0, "radius": 23.0, "contact": 0.0, "dash": 0.0, "bullet": 8.0},
	"silkpull": {"name": "垂丝吊伶", "kind": "silkpull", "hp": 58.0, "speed": 74.0, "radius": 19.0, "contact": 0.0, "dash": 6.0, "bullet": 0.0},
	# ③ 终场钟楼
	"bronze_heckler": {"name": "铜齿看客", "kind": "heckler", "hp": 38.0, "speed": 112.0, "radius": 16.0, "contact": 9.0, "dash": 0.0, "bullet": 5.5},
	"clockwork_puppet": {"name": "走针木偶", "kind": "puppet", "hp": 58.0, "speed": 82.0, "radius": 18.0, "contact": 0.0, "dash": 12.0, "bullet": 0.0},
	"chorus_singer": {"name": "合唱歌者", "kind": "usher", "hp": 44.0, "speed": 80.0, "radius": 18.0, "contact": 0.0, "dash": 0.0, "bullet": 10.0},
	"alarm": {"name": "催场闹铃", "kind": "alarm", "hp": 32.0, "speed": 96.0, "radius": 16.0, "contact": 0.0, "dash": 17.0, "bullet": 0.0},
	"dancer": {"name": "发条舞姬", "kind": "dancer", "hp": 74.0, "speed": 64.0, "radius": 19.0, "contact": 0.0, "dash": 14.0, "bullet": 0.0},
	# ④ 沉没乐池
	"drowned_horn": {"name": "溺音小号", "kind": "heckler", "hp": 46.0, "speed": 108.0, "radius": 17.0, "contact": 10.0, "dash": 0.0, "bullet": 5.0},
	"sunken_cello": {"name": "倒灌大提琴", "kind": "puppet", "hp": 56.0, "speed": 82.0, "radius": 19.0, "contact": 0.0, "dash": 12.0, "bullet": 0.0},
	"jelly_harp": {"name": "水母竖琴", "kind": "usher", "hp": 44.0, "speed": 80.0, "radius": 17.0, "contact": 0.0, "dash": 0.0, "bullet": 10.0},
	"falling_anchor": {"name": "坠锚鼓", "kind": "sandbag", "hp": 50.0, "speed": 55.0, "radius": 23.0, "contact": 0.0, "dash": 11.0, "bullet": 6.0},
	"coral_lantern": {"name": "珊瑚提灯", "kind": "prompter", "hp": 46.0, "speed": 73.0, "radius": 18.0, "contact": 0.0, "dash": 0.0, "bullet": 6.0},
	# ⑤ 千面舞会
	"mask_jester": {"name": "哄笑小丑", "kind": "heckler", "hp": 44.0, "speed": 110.0, "radius": 17.0, "contact": 10.0, "dash": 0.0, "bullet": 6.0},
	"ribbon_dancer": {"name": "缎带舞伶", "kind": "silkpull", "hp": 58.0, "speed": 75.0, "radius": 19.0, "contact": 0.0, "dash": 6.0, "bullet": 6.0},
	"fan_duchess": {"name": "羽扇贵妇", "kind": "usher", "hp": 45.0, "speed": 84.0, "radius": 18.0, "contact": 0.0, "dash": 0.0, "bullet": 11.0},
	"mirror_waiter": {"name": "镜面侍者", "kind": "mirrorservant", "hp": 70.0, "speed": 50.0, "radius": 23.0, "contact": 0.0, "dash": 0.0, "bullet": 8.0},
	"champagne_muse": {"name": "香槟缪斯", "kind": "dancer", "hp": 70.0, "speed": 66.0, "radius": 19.0, "contact": 0.0, "dash": 14.0, "bullet": 0.0},
	# ⑥ 月下花台
	"briar_ravager": {"name": "荆棘花童", "kind": "heckler", "hp": 46.0, "speed": 110.0, "radius": 18.0, "contact": 10.0, "dash": 0.0, "bullet": 5.0},
	"moth_puppet": {"name": "逐月木偶", "kind": "puppet", "hp": 56.0, "speed": 84.0, "radius": 18.0, "contact": 0.0, "dash": 12.0, "bullet": 0.0},
	"dew_archer": {"name": "露珠弓手", "kind": "usher", "hp": 44.0, "speed": 88.0, "radius": 17.0, "contact": 0.0, "dash": 0.0, "bullet": 11.0},
	"bellflower_watcher": {"name": "风铃花卫", "kind": "alarm", "hp": 34.0, "speed": 98.0, "radius": 16.0, "contact": 0.0, "dash": 17.0, "bullet": 5.0},
	"wisteria_maid": {"name": "垂藤侍女", "kind": "prompter", "hp": 48.0, "speed": 74.0, "radius": 18.0, "contact": 0.0, "dash": 0.0, "bullet": 6.0},
	# 熔金歌剧院
	"slag_runner": {"name": "炉渣跑场", "kind": "heckler", "hp": 42.0, "speed": 114.0, "radius": 17.0, "contact": 9.0, "dash": 0.0, "bullet": 9.0},
	"rivet_sentry": {"name": "铆钉卫", "kind": "usher", "hp": 44.0, "speed": 81.0, "radius": 18.0, "contact": 0.0, "dash": 0.0, "bullet": 9.0},
	"crucible_crab": {"name": "坩埚蟹", "kind": "sandbag", "hp": 61.0, "speed": 60.0, "radius": 23.0, "contact": 0.0, "dash": 0.0, "bullet": 10.0},
	"bellows_warden": {"name": "风箱司炉", "kind": "prompter", "hp": 48.0, "speed": 74.0, "radius": 19.0, "contact": 0.0, "dash": 0.0, "bullet": 9.0},
	"anvil_duelist": {"name": "铁砧剑伶", "kind": "dancer", "hp": 69.0, "speed": 69.0, "radius": 20.0, "contact": 0.0, "dash": 13.0, "bullet": 11.0},
}

# 敌人行动时钟的统一步调倍率；与抽到的夜晚无关。
const ENEMY_TEMPO := 1.12

# 小怪数量只由本场演出的幕次（第一/二/三夜）决定，与抽到哪一夜无关。
const ROOM_ENEMY_COUNTS := [[4, 6], [6, 8], [6, 10]]
const BOSS_SUPPORT := [
	[],
	["mirrorservant", "inverted_heckler"],
	["dancer", "bronze_heckler", "alarm"],
	["jelly_harp", "drowned_horn"],
	["mask_jester", "fan_duchess"],
	["dew_archer", "moth_puppet"],
	["rivet_sentry", "slag_runner"],
]
const BOSS_REINFORCE := [
	["heckler", "usher"],
	["mirrorservant", "inverted_heckler"],
	["bronze_heckler", "clockwork_puppet"],
	["sunken_cello", "coral_lantern"],
	["ribbon_dancer", "mirror_waiter"],
	["wisteria_maid", "bellflower_watcher"],
	["crucible_crab", "bellows_warden"],
]
# 头目血量按本场幕次结算：随机到哪一夜都使用同一套递增阶梯。
const BOSS_HP_BY_ACT := [
	{"mini": 620.0, "big": 1320.0},
	{"mini": 880.0, "big": 1900.0},
	{"mini": 1140.0, "big": 2480.0},
]

const BOSSES := [
	{
		"mini": {
			"name": "催场铃", "title": "暖场小头目", "pattern": "bell", "model": "bell",
			"hp": 345.0, "radius": 31.0, "speed": 118.0, "contact": 10.0, "bullet": 12.0, "dash": 0.0,
		},
		"big": {
			"name": "红绒大幕", "title": "大幕场主", "pattern": "curtain", "model": "curtain",
			"hp": 720.0, "radius": 48.0, "speed": 84.0, "contact": 10.0, "bullet": 13.0, "dash": 19.0,
		},
	},
	{
		"mini": {
			"name": "倒吊引座灯", "title": "悬席小头目", "pattern": "lantern", "model": "lantern",
			"hp": 500.0, "radius": 33.0, "speed": 126.0, "contact": 11.0, "bullet": 14.0, "dash": 0.0,
		},
		"big": {
			"name": "包厢合唱团", "title": "悬席场主", "pattern": "choir", "model": "choir",
			"hp": 1020.0, "radius": 50.0, "speed": 70.0, "contact": 11.0, "bullet": 14.0, "dash": 0.0,
		},
	},
	{
		"mini": {
			"name": "走针裁判", "title": "钟楼小头目", "pattern": "referee", "model": "referee",
			"hp": 650.0, "radius": 35.0, "speed": 132.0, "contact": 12.0, "bullet": 16.0, "dash": 21.0,
		},
		"big": {
			"name": "终场铃", "title": "钟楼司仪", "pattern": "finale", "model": "finale",
			"hp": 1500.0, "radius": 52.0, "speed": 86.0, "contact": 12.0, "bullet": 16.0, "dash": 22.0,
		},
	},
	{
		"mini": {
			"name": "盲眼笛手", "title": "潮下小头目", "pattern": "referee", "model": "blind_piper",
			"hp": 780.0, "radius": 36.0, "speed": 132.0, "contact": 12.0, "bullet": 16.0, "dash": 20.0,
		},
		"big": {
			"name": "深海女伶", "title": "乐池场主", "pattern": "choir", "model": "drowned_diva",
			"hp": 1780.0, "radius": 53.0, "speed": 72.0, "contact": 12.0, "bullet": 16.0, "dash": 0.0,
		},
	},
	{
		"mini": {
			"name": "双面司仪", "title": "假面小头目", "pattern": "lantern", "model": "twin_mask_host",
			"hp": 900.0, "radius": 36.0, "speed": 134.0, "contact": 12.0, "bullet": 17.0, "dash": 0.0,
		},
		"big": {
			"name": "千面舞后", "title": "假面场主", "pattern": "finale", "model": "thousand_face_queen",
			"hp": 2040.0, "radius": 54.0, "speed": 86.0, "contact": 13.0, "bullet": 17.0, "dash": 22.0,
		},
	},
	{
		"mini": {
			"name": "夜莺花匠", "title": "月下小头目", "pattern": "bell", "model": "nightingale_gardener",
			"hp": 1020.0, "radius": 37.0, "speed": 134.0, "contact": 13.0, "bullet": 18.0, "dash": 0.0,
		},
		"big": {
			"name": "纸月女王", "title": "月台女王", "pattern": "curtain", "model": "paper_moon_sovereign",
			"hp": 2320.0, "radius": 55.0, "speed": 86.0, "contact": 13.0, "bullet": 18.0, "dash": 22.0,
		},
	},
	{
		"mini": {
			"name": "铸纹监工", "title": "铸台小头目", "pattern": "forge_mini", "model": "forge_foreman",
			"hp": 820.0, "radius": 36.0, "speed": 118.0, "contact": 12.0, "bullet": 16.0, "dash": 0.0,
		},
		"big": {
			"name": "熔炉歌皇", "title": "熔金场主", "pattern": "forge_boss", "model": "furnace_sovereign",
			"hp": 1850.0, "radius": 55.0, "speed": 79.0, "contact": 13.0, "bullet": 17.0, "dash": 0.0,
		},
	},
]

const ARENA := Rect2(34.0, 84.0, 1212.0, 1212.0)

const REWARD_CARD_W := 322.0
const REWARD_CARD_H := 304.0
const REWARD_CARD_GAP := 26.0
const REWARD_CARD_Y := 244.0

# ---------- 演员成长：每位演员三条路，等级 1 / 3 / 5 各解锁一条 ----------
const MAX_CHAR_LEVEL := 5
const SKILL_SETS := {
	"ati": [
		{"id": "forte", "name": "强拍", "unlock": 1, "cd": 5.2,
			"line": "朝指针敲出一道扇形音浪，震退并眩晕正面的敌人，也能震散挡路的弹幕。",
			"detail": "前方扇形 190 · 0.8 秒眩晕 · 短冷却先手"},
		{"id": "sync", "name": "切分音", "unlock": 3, "cd": 6.4,
			"line": "掷出一枚直线音符；撞墙后裂成三枚小音符，每个小音符能在墙上反弹两次，分裂后单枚伤害降低。",
			"detail": "直行音符 44 伤害 · 撞墙裂成 3 枚 · 小音符各反弹 2 次（每枚 42% 伤害）"},
		{"id": "encore", "name": "安可风暴", "unlock": 5, "cd": 10.0,
			"line": "进入 4 秒安可：四道音浪随身逐拍扩张，最后一拍重击并眩晕周围所有敌人。",
			"detail": "持续领域 · 四拍递进 · 施放时可移动攻击"},
	],
	"white": [
		{"id": "snare", "name": "牵丝", "unlock": 1, "cd": 6.8,
			"line": "在指针处织一张线网，缠住并慢慢割伤里面的敌人。",
			"detail": "延迟区域控场 · 持续 3.2 秒 · 每跳叠加锁边"},
		{"id": "needles", "name": "骤雨针", "unlock": 3, "cd": 6.0,
			"line": "朝指针方向泼出一阵飞针；每根针都能穿透三个敌人，近身九针全吃伤害最高。",
			"detail": "扇形九针 · 单针最多命中 3 次 · 中距离爆发"},
		{"id": "curtaincall", "name": "落幕一剪", "unlock": 5, "cd": 9.0,
			"line": "拉出一道贯穿戏台的收场线；对生命低于 35% 的敌人剪出额外 60% 的斩杀伤害。",
			"detail": "贯穿 620 · 低生命处决 · 配合针雨压血线"},
	],
	"xiang": [
		{"id": "trapdoor", "name": "抽板", "unlock": 1, "cd": 5.4,
			"line": "在指针处标一块活板，0.62 秒后弹起，击飞并眩晕上面的敌人。",
			"detail": "预判延迟陷阱 · 半径 100 · 0.75 秒眩晕 · 先手与封路"},
		{"id": "ram", "name": "扛台冲撞", "unlock": 3, "cd": 5.2,
			"line": "扛起长凳朝指针短距离猛冲；撞飞沿途敌人、撞碎弹幕，冲撞中免疫伤害。它是保命走位技，伤害不高。",
			"detail": "位移 0.28 秒 · 无敌清弹幕 · 击退 520 · 短冷却 5.2 秒"},
		{"id": "curtaindrop", "name": "压轴落闸", "unlock": 5, "cd": 12.0,
			"line": "在身前放下一道压轴铁闸，顺指针推进一小段；撞中的敌人受重创并眩晕，沿途弹幕被碾碎。范围只罩身前，要看准时机。",
			"detail": "推进约 350 · 闸宽 72 · 伤害 34 + 武器 80% · 长冷却 12 秒"},
	],
	"jingzhe": [
		{"id": "shuriken", "name": "惊雷请柬", "unlock": 1, "cd": 2.6,
			"line": "掷出一封带电的鎏金请柬，穿透并电击至多三名敌人；对带有雷签的目标伤害提高 25%。",
			"detail": "高速穿透 · 带签目标增伤 25% · 单次冷却 2.6 秒"},
		{"id": "thunderstep", "name": "雷光换场", "unlock": 3, "cd": 5.6,
			"line": "化作雷光朝指针疾掠换场，穿过沿途敌群；对带有雷签的目标伤害提高 25%。",
			"detail": "0.28 秒雷遁 · 无敌清弹 · 带签目标增伤 25%"},
		{"id": "tempest", "name": "满堂雷动", "unlock": 5, "cd": 10.0,
			"line": "召来随身雷云，4.2 秒内不断落雷；每次雷击命中范围内的所有敌人并各留下一枚雷签，对带签目标伤害提高 25%。",
			"detail": "持续雷暴领域 · 每次雷击命中范围内所有敌人并叠 1 枚雷签 · 带签目标增伤 25%"},
	],
	"feiling": [
		{"id": "duet", "name": "一箭双簧", "unlock": 1, "cd": 3.2,
			"line": "射出一发头彩礼花，命中后弹向附近的下一位观众；第二响伤害提高 55%。",
			"detail": "两段弹射 · 每段至多命中 1 人 · 弹射距离 340"},
		{"id": "rain", "name": "满台彩雨", "unlock": 3, "cd": 8.5,
			"line": "在指针处撒下一场持续 2.6 秒的彩屑雨；雨点造成伤害并拖慢敌人，同时打落范围内的弹幕。",
			"detail": "持续区域 · 每跳 8 点伤害并减速 · 每跳清落 1 枚弹幕"},
		{"id": "fusillade", "name": "谢幕连珠", "unlock": 5, "cd": 9.5,
			"line": "接下来 2 秒朝指针方向连续倾泻礼花弹；越往后越密，最后半秒接上一轮收束齐射。",
			"detail": "持续 2 秒 · 移动中施放 · 逐拍加速的锥形弹幕"},
	],
	"huike": [
		{"id": "rewind", "name": "回环刻轮", "unlock": 1, "cd": 5.0,
			"line": "掷出放大至 1.8 倍的旋转刻轮穿透并减速；在尽头展开更广的时滞涟漪，回旋折返时再割一次，回程增伤。",
			"detail": "1.8 倍巨型刻轮 · 去回两段 · 去程穿透并减速 · 回程 +40% 伤害 · 两段都能叠刻印"},
		{"id": "stillfield", "name": "停格石台", "unlock": 3, "cd": 8.2,
			"line": "在指针处立起一座只定格的石台：约 1 秒后眩晕场内敌人，并立起一面只挡一次攻击的护盾；2.5 秒内未受击则消散，同时让时刃普攻附带额外回响伤害。",
			"detail": "0 伤害力场 · 延迟眩晕 1.3 秒 · 一击护盾 2.5 秒 · 4 秒普攻余韵"},
		{"id": "stealstep", "name": "抢拍换位", "unlock": 5, "cd": 4.8,
			"line": "抢前半拍滑步穿过敌群，短暂无敌；下一次时刃横扫强化伤害，并获得一段疾拍移速。",
			"detail": "短距位移 · 下一次普攻 +50% · 自身移速 +35% · 冷却 4.8 秒"},
	],
}

# Three big, connected backstage floor plans. Adjacency is automatic: any two
# rooms sharing an edge are joined by a real corridor. Branches and loops mean
# a player can choose a route and skip whole side rooms. 'S' is the entrance;
# the game derives the miniboss, the farthest exit and optional rooms from the
# graph, so every shape stays valid under a seed.
const FLOOR_LAYOUTS := [
	{"name": "回字灯廊", "rows": ["S####", "#.#.#", "#####"]},
	{"name": "错层幕间", "rows": ["S####", ".#.#.", "#####", "...#."]},
	{"name": "岛式绕台", "rows": ["S####", "#..#.", "#####", "...#."]},
	{"name": "折梯双道", "rows": ["S.#..", "####.", ".#.#.", ".####"]},
	{"name": "游丝迷径", "rows": ["S###.", "#.#..", "###..", "..#..", "####."]},
	{"name": "十字幕间", "rows": ["S.#..", "####.", ".#.#.", ".####", "...#."]},
]

# The foundry has a continuous casting line and a return loop around its
# furnace. Every cell is connected by an orthogonal passage.
const FOUNDRY_LAYOUTS := [
	{"name": "双炉回路", "rows": ["S####", "#...#", "#####", "..#.."]},
	{"name": "铸线回廊", "rows": ["S####", "..#.#", "###.#", "#...#"]},
]

# C 方案「戏路」：每一位演员独享三条三幕式成长路线。每取得一次戏路，
# 就沿同一条路线读下一幕；初幕即改变战斗节奏，不是只堆数值。新增演员时
# 只需在 CHARS 与这里按同一角色下标补一组，不需要改奖励或菜单结构。
const ACTOR_PATHS := {
	0: [
		{"id": "ati_tempo", "name": "连台急板", "glyph": "板", "color": Color("#f07882"),
			"line": "把每一记命中变成下一拍的底气。",
			"levels": [
				{"name": "催拍", "desc": "鼓波命中叠 1 层「跟拍」：每层攻速 +4%，最多 6 层；2.5 秒没有命中就清空。"},
				{"name": "紧板", "desc": "每第 2 次普攻就带出一记余拍，余拍命中也会叠跟拍。"},
				{"name": "满堂响", "desc": "跟拍叠满时，下一发鼓波裂成三道（两道侧波各 65% 伤害），并清空层数。"},
			]},
		{"id": "ati_accent", "name": "重槌落板", "glyph": "重", "color": Color("#f3c16c"),
			"line": "不是每一拍都响，要有一拍让人站不住。",
			"levels": [
				{"name": "落槌", "desc": "每第 4 次鼓波成为「重音」：击退 +35%，并眩晕 0.35 秒。"},
				{"name": "震台", "desc": "重音命中后炸开余波，对周围敌人造成 40% 鼓波伤害。"},
				{"name": "三重响", "desc": "重音炸响时向左右各追出一枚 55% 伤害的鼓波。"},
			]},
		{"id": "ati_refrain", "name": "不散余音", "glyph": "韵", "color": Color("#7fc3f0"),
			"line": "最好的返场，是让观众还没缓过来。",
			"levels": [
				{"name": "余拍返场", "desc": "余拍每命中 1 名敌人，主动技能冷却缩短 0.3 秒。"},
				{"name": "连演", "desc": "施放主动技能后 4 秒内普攻间隔 -18%。"},
				{"name": "安可", "desc": "施放技能时额外触发一次大余拍：范围 +35%，不占普攻计数。"},
			]},
	],
	1: [
		{"id": "white_needle", "name": "穿花引线", "glyph": "针", "color": Color("#7dd7a0"),
			"line": "一根线要会拐弯，才算真的听话。",
			"levels": [
				{"name": "过针", "desc": "丝线穿透 +1；命中使敌人减速 0.6 秒。"},
				{"name": "游丝", "desc": "丝线每次命中后速度 +16%（最多 3 次），并使目标减速延长到 1.1 秒。"},
				{"name": "回绕", "desc": "丝线命中后自动折向最近的未命中敌人，再造成 60% 伤害。"},
			]},
		{"id": "white_knot", "name": "缠丝成结", "glyph": "结", "color": Color("#7fc3f0"),
			"line": "急着走的人，才会发现自己已经被缠住了。",
			"levels": [
				{"name": "牵缠", "desc": "丝线命中被减速的敌人时，缩短 0.35 秒闪步冷却。"},
				{"name": "缠结", "desc": "丝线命中减速目标时会在其脚下绽开缠结，每秒造成 55% 丝线伤害并减速周围敌人 0.7 秒，持续 2 秒。"},
				{"name": "缚场", "desc": "缠结存在时，白线对其中敌人的丝线伤害 +30%，且锁边爆炸范围 +30%。"},
			]},
		{"id": "white_cut", "name": "落幕裁切", "glyph": "剪", "color": Color("#ee6876"),
			"line": "线是温柔的，收线不是。",
			"levels": [
				{"name": "裁边", "desc": "丝线对生命低于 30% 的敌人伤害 +30%。"},
				{"name": "密针", "desc": "锁边只需 2 层缝线即可触发；锁边不再清空层数，而是保留 1 层。"},
				{"name": "落幕剪", "desc": "锁边触发后，从锁边中心朝最近的敌人追加一根 180% 伤害的裁切线。"},
			]},
	],
	2: [
		{"id": "xiang_fan", "name": "机关连响", "glyph": "方", "color": Color("#f3c16c"),
			"line": "木匠造东西，从来不止一颗钉子。",
			"levels": [
				{"name": "侧棱", "desc": "每第 3 次普攻额外向两侧各射出一枚 60% 伤害的小方块。"},
				{"name": "回角", "desc": "小方块命中后向最近的未命中敌人弹射一次，再造成 50% 伤害。"},
				{"name": "连环", "desc": "每第 2 次普攻就触发侧棱，小方块也会叠重压。"},
			]},
		{"id": "xiang_weight", "name": "重台压轴", "glyph": "压", "color": Color("#7dd7a0"),
			"line": "台板会响的。急什么，再压一压。",
			"levels": [
				{"name": "压场", "desc": "方块命中给敌人叠 1 层「重压」；3 层时立刻炸开，造成 60% 武器伤害并眩晕 0.35 秒。"},
				{"name": "沉台", "desc": "重压爆发范围 +30%，并震退、减速周围敌人 0.8 秒。"},
				{"name": "压顶", "desc": "重压爆发后回复 4% 已损失生命（单次最多 6 点），并立刻装填好闪步。"},
			]},
		{"id": "xiang_guard", "name": "守台底", "glyph": "守", "color": Color("#7fc3f0"),
			"line": "压轴演员还没上场之前，台子不能塌。",
			"levels": [
				{"name": "垫箱", "desc": "每 12 秒获得一层「护台」，抵挡下一次受到的伤害。"},
				{"name": "反震", "desc": "护台被打碎时立即震开周围敌人，造成 60% 武器伤害并眩晕 0.35 秒。"},
				{"name": "压不垮", "desc": "护台被打碎时回复 8% 最大生命、获得 0.9 秒免伤，并甩出一枚 150% 伤害的大方块。"},
			]},
	],
	3: [
		{"id": "jz_ink", "name": "鸣雷批注", "glyph": "签", "color": Color("#7fc3f0"),
			"line": "电光写完还不够，要把批注送到每个人手里。",
			"levels": [
				{"name": "重墨", "desc": "雷签爆炸的范围与伤害 +30%。"},
				{"name": "双签", "desc": "雷签叠到 2 层就立刻引爆，不必等到 3 层。"},
				{"name": "连坐", "desc": "雷签爆炸后，范围内其他敌人立刻被追加 1 枚雷签。"},
			]},
		{"id": "jz_step", "name": "疾电换场", "glyph": "电", "color": Color("#f3c16c"),
			"line": "换场不是逃跑，是把下一幕提前搬到你脸上。",
			"levels": [
				{"name": "收步电环", "desc": "每次闪步的落脚处炸开一圈电环，造成 70% 技能伤害并眩晕周围敌人 0.25 秒。"},
				{"name": "带电闪步", "desc": "闪步穿过的每名敌人会被贴上 1 枚雷签，每次闪步每人只触发一次。"},
				{"name": "追雷", "desc": "每次闪步用雷签命中一名敌人，主动技能冷却缩短 0.25 秒。"},
			]},
		{"id": "jz_cloud", "name": "满堂惊雷", "glyph": "雷", "color": Color("#ee6876"),
			"line": "不等云聚起来，雷已经从天落到面前。",
			"levels": [
				{"name": "沿光三落", "desc": "雷杖开火后，沿光束从近到远追加 3 道小范围天雷，每道命中都会给敌人补 1 枚雷签。"},
				{"name": "引雷护身", "desc": "雷杖命中时在落点炸开一圈护身雷环并清掉落进护圈的弹幕；被电到的每名敌人补 1 枚雷签。"},
				{"name": "余雷三落", "desc": "雷签引爆后，沿你指向引爆点的方向从近到远再落 3 道小范围天雷并补 1 枚雷签；由天雷补上的雷签引爆时不会继续追加落雷。"},
			]},
	],
	4: [
		{"id": "fl_luck", "name": "头彩连门", "glyph": "彩", "color": Color("#f3c16c"),
			"line": "左右双响各中一人，彩头才算真正开了。",
			"levels": [
				{"name": "开彩", "desc": "同一轮双枪的两发礼花分别命中两名不同敌人时，在两人脚下各炸开一小簇礼花，造成 50% 武器伤害。"},
				{"name": "连门", "desc": "「开彩」炸响后，礼花各向 340 范围内本轮还没打过的一名新敌人追弹一次，造成 55% 武器伤害；追弹的新目标也算一次接彩。"},
				{"name": "满堂", "desc": "同一次射击链连续命中第三名新敌人时，在落点延迟 0.5 秒炸开「头彩」大礼花，范围击退并补一次伤害。"},
			]},
		{"id": "fl_rain", "name": "彩雨成幕", "glyph": "雨", "color": Color("#7dd7a0"),
			"line": "两发都中，才有一层幕。幕碎了，就下一场雨。",
			"levels": [
				{"name": "彩衣", "desc": "一轮双枪的两发都命中时叠 1 层「彩幕」（最多 2 层，5 秒未续上会散）。每层彩幕可挡下一次伤害。"},
				{"name": "碎彩", "desc": "彩幕挡伤时在身周碎成一片持续 2 秒、半径 110 的彩屑雨：每 0.4 秒伤害并减速，同时打落飞入的弹幕。"},
				{"name": "满幕", "desc": "站在自己的彩屑雨里时，一轮双枪全中会额外补回 1 层彩幕（1 秒限一次）。"},
			]},
		{"id": "fl_finale", "name": "压轴连珠", "glyph": "珠", "color": Color("#ee6876"),
			"line": "一拍一瓣，连中才配压轴。",
			"levels": [
				{"name": "踩拍", "desc": "一轮双枪两发全中，下一轮会在两发之间自动多射一枚「连珠」小礼花，造成 55% 武器伤害；落空就断拍。"},
				{"name": "渐强", "desc": "连续两轮全中（包括连珠也命中），下一轮升级为四连齐射，左右枪各多一枚花瓣弹；之后重新计数。"},
				{"name": "压轴", "desc": "每次四连齐射后追加一枚贯穿的「压轴」大礼花，命中后炸开并击退；随后清空连珠层数，重新踩拍。"},
			]},
	],
	5: [
		{"id": "hk_tempo", "name": "叠拍连奏", "glyph": "拍", "color": Color("#f3c16c"),
			"line": "一拍没停，下一拍已经跟上来。",
			"levels": [
				{"name": "续拍", "desc": "时刃横扫命中至少一名敌人时叠 1 层「连拍」（最多 3 层，2.4 秒未续上就清空）；每层令攻速提高 7%。"},
				{"name": "回风", "desc": "连拍 3 层时，每次时刃横扫后 0.14 秒追出一记半透明的回风扫，造成 55% 武器伤害并同样叠刻印。"},
				{"name": "终拍", "desc": "回风扫命中时使主动技能冷却缩短 0.45 秒，并额外留下一枚拍点。"},
			]},
		{"id": "hk_guard", "name": "护拍守身", "glyph": "护", "color": Color("#7fc3f0"),
			"line": "先护住这一拍，才有下一幕。",
			"levels": [
				{"name": "蓄势", "desc": "每 8 秒获得一面 26 点护身回响盾；盾未破时不会重复装填。"},
				{"name": "借力", "desc": "护盾挡下伤害后，下一次时刃横扫伤害提高 50%、范围扩大 18%，并让被扫到的敌人多留一枚刻印。"},
				{"name": "卸力", "desc": "护身盾破碎时震开周围 142 范围内的敌人，造成 60% 武器伤害并使其减速 0.8 秒。"},
			]},
		{"id": "hk_flow", "name": "抢拍走场", "glyph": "走", "color": Color("#ee6876"),
			"line": "舞台就这么大，抢到下一拍的人才走得开。",
			"levels": [
				{"name": "踩点", "desc": "时刃横扫命中敌人时，闪步冷却立刻缩短 0.28 秒。"},
				{"name": "回身", "desc": "闪步后 2 秒内的下一次时刃横扫改为 360° 回身扫，范围扩大 20%，并获得 20% 移速 1.5 秒。"},
				{"name": "绕场", "desc": "360° 回身扫每命中一名敌人，再使闪步冷却缩短 0.25 秒；命中至少 2 人时额外回复 3% 最大生命。"},
			]},
	],
}


# ---------- 后台杂物：道具间与茶寮里带走的被动遗物 ----------
# 只在本轮演出里生效，不跨局继承；同一件杂物不会重复出现。效果写在
# game.gd 的 `_has_trinket(id)` 钩子上：数值改动、闪步落地、清房、修整等。
const TRINKETS := [
	{"id": "stub", "name": "加演票根", "glyph": "票", "color": Color("#f3c16c"),
		"tag": "杂物 · 彩筹", "desc": "每清空一间戏台，\n额外得到 1 枚彩筹。"},
	{"id": "teapot", "name": "恒温茶壶", "glyph": "壶", "color": Color("#7dd7a0"),
		"tag": "杂物 · 修整", "desc": "每一夜第一次修整\n不再花费彩筹。"},
	{"id": "boots", "name": "厚底台靴", "glyph": "靴", "color": Color("#7fc3f0"),
		"tag": "杂物 · 闪步", "desc": "闪步的冷却缩短 15%。"},
	{"id": "rope", "name": "吊杆拉绳", "glyph": "绳", "color": Color("#f3c16c"),
		"tag": "杂物 · 击退", "desc": "所有击退效果提高 25%。"},
	{"id": "buzzer", "name": "倒彩哨子", "glyph": "哨", "color": Color("#ee6876"),
		"tag": "杂物 · 反击", "desc": "受伤后的 3 秒内，\n下一次普通攻击伤害 +80%。"},
	{"id": "spotlight", "name": "失灵的追光", "glyph": "追", "color": Color("#7fc3f0"),
		"tag": "杂物 · 闪步", "desc": "闪步落地时炸开一圈追光：\n灼伤并眩晕周围的敌人。"},
	{"id": "playbill", "name": "排错的节目单", "glyph": "目", "color": Color("#7fc3f0"),
		"tag": "杂物 · 技能", "desc": "每场战斗第一次施放技能，\n返还 40% 冷却。"},
	{"id": "mask", "name": "无面面具", "glyph": "面", "color": Color("#7dd7a0"),
		"tag": "杂物 · 保命", "desc": "每进一间新戏台，\n第一次受到的伤害改为 1 秒无敌。"},
	{"id": "stopwatch", "name": "催场秒表", "glyph": "表", "color": Color("#f3c16c"),
		"tag": "杂物 · 技能", "desc": "主动技能冷却缩短 12%。"},
	{"id": "candy", "name": "谢幕糖", "glyph": "糖", "color": Color("#7dd7a0"),
		"tag": "杂物 · 回复", "desc": "每进入一间新戏台，\n回复 8 点生命。"},
	{"id": "ledger", "name": "副券存根", "glyph": "根", "color": Color("#f3c16c"),
		"tag": "杂物 · 伤害", "desc": "每持有 8 枚彩筹，\n普通攻击伤害 +4%（最多 +20%）。"},
	{"id": "gloves", "name": "白手套", "glyph": "套", "color": Color("#ee6876"),
		"tag": "杂物 · 处决", "desc": "对生命低于 30% 的敌人\n伤害提高 25%。"},
	{"id": "bell", "name": "加演的场铃", "glyph": "铃", "color": Color("#f3c16c"),
		"tag": "杂物 · 连击", "desc": "连击达到 12 时额外回复 3 点生命，\n并立刻刷新闪步。"},
]


static func trinket(id: String) -> Dictionary:
	for t in TRINKETS:
		if String(t.id) == id:
			return t
	return {}
