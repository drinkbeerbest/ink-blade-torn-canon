extends Node
## 局内状态 / 残卷武学 / 连击风格 / 关卡规划

signal stats_changed
signal scroll_gained(id: String)
signal style_rank_changed(rank: int)
signal combo_changed(count: int)

const STYLE_NAMES := ["初窥", "登堂", "入室", "绝伦", "出神", "入化"]
const STYLE_TH := [0, 60, 140, 260, 400, 560]

var state := "title"
var hp := 110.0
var max_hp := 110.0
var qi := 40.0
var skill_id := "jianqi"
var skill2_id := "xuanfeng"
var scrolls: Array[String] = []
var stats := {}
var room_idx := 0
var run_time := 0.0
var kills := 0
var parries := 0
var executes := 0
var max_combo := 0
var damage_dealt := 0.0
var combo := 0
var combo_timer := 0.0
var style := 0.0
var style_rank := 0
var _last_move := ""
var _style_idle := 0.0
var run_seed := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	recalc_stats()

func _process(delta: float) -> void:
	if state != "playing":
		return
	run_time += delta
	if combo > 0:
		combo_timer -= delta
		if combo_timer <= 0:
			combo = 0
			combo_changed.emit(0)
	_style_idle += delta
	if _style_idle > 1.4 and style > 0:
		style = maxf(0, style - delta * 14.0)
		_check_rank()
	if stats.get("qi_regen", 0) > 0:
		qi = minf(stats["qi_max"], qi + stats["qi_regen"] * delta)

func new_run() -> void:
	run_seed = randi()
	hp = 110.0
	max_hp = 110.0
	qi = 40.0
	skill_id = "jianqi"
	skill2_id = "xuanfeng"
	scrolls.clear()
	room_idx = 0
	run_time = 0.0
	kills = 0
	parries = 0
	executes = 0
	max_combo = 0
	damage_dealt = 0.0
	combo = 0
	style = 0.0
	style_rank = 0
	_last_move = ""
	recalc_stats()
	state = "playing"

func recalc_stats() -> void:
	var s := {
		"dmg": 1.0, "atk_speed": 1.0, "posture": 1.0, "crit": 0.0, "crit_mult": 1.8,
		"move": 1.0, "dash_cd": 1.0, "chain": 3, "dash_attack": false,
		"parry_window": 0.18, "parry_wave": false, "parry_heal": 0.0, "riposte_dmg": 1.0,
		"dodge_slowmo": false, "damage_taken": 1.0,
		"qi_gain": 1.0, "qi_max": 100.0, "qi_regen": 0.0, "skill_cd": 1.0,
		"skill_pierce": false, "skill_dmg": 1.0, "skill_cost": 1.0, "skill_bleed": false,
		"bleed": 0, "bleed_spread": false, "bleed_power": 1.0, "bleed_explode": false,
		"posture_decay_slow": false,
		"heavy_wave": false, "heavy_armor": false, "exec_heal": 0.0, "exec_burst": false,
		"posture_break_wave": false, "broken_dur": 3.0, "air_dash": 1,
	}
	for id in scrolls:
		var d: Dictionary = SCROLLS[id]
		for k in d.get("fx", {}):
			var v = d["fx"][k]
			if v is bool:
				s[k] = v
			elif k in ["chain", "air_dash", "bleed"]:
				s[k] += int(v)
			elif k in ["dash_cd", "skill_cd", "damage_taken", "skill_cost", "atk_speed"] and d.get("mult", false):
				s[k] *= v
			else:
				s[k] += v
	# 流派真意（三件套）
	var counts := school_counts()
	if counts.get("快剑", 0) >= 3:
		s["chain"] += 1
		s["atk_speed"] += 0.10
	if counts.get("重刀", 0) >= 3:
		s["posture_break_wave"] = true
		s["broken_dur"] += 1.5
	if counts.get("内劲", 0) >= 3:
		s["qi_max"] = 150.0
		s["skill_cost"] *= 0.8
	if counts.get("游身", 0) >= 3:
		s["parry_heal"] += 3.0
		s["riposte_dmg"] = 1.5
	if counts.get("淬毒", 0) >= 3:
		s["bleed"] *= 2
	stats = s
	stats_changed.emit()

func school_counts() -> Dictionary:
	var c := {}
	for id in scrolls:
		var sch: String = SCROLLS[id]["school"]
		if sch != "无":
			c[sch] = c.get(sch, 0) + 1
	return c

func add_scroll(id: String) -> void:
	var d: Dictionary = SCROLLS[id]
	if d.get("instant", false):
		if id == "jinchuang":
			hp = minf(max_hp, hp + 35)
		elif id == "duanti":
			max_hp += 25
			hp = minf(max_hp, hp + 25)
	else:
		scrolls.append(id)
	if d.has("skill"):
		if skill_id == "":
			skill_id = d["skill"]
		elif skill2_id == "" and d["skill"] != skill_id:
			skill2_id = d["skill"]
		elif d["skill"] != skill_id and d["skill"] != skill2_id:
			skill2_id = d["skill"]
	recalc_stats()
	scroll_gained.emit(id)

func roll_choices(n := 3) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed + room_idx * 7919
	var counts := school_counts()
	var pool: Array[String] = []
	var weights: Array[float] = []
	for id in SCROLLS:
		if id in scrolls:
			continue
		var d: Dictionary = SCROLLS[id]
		if d.get("instant", false) and hp >= max_hp * 0.95 and id == "jinchuang":
			continue
		var w: float = 1.0 + float(counts.get(d["school"], 0)) * 0.9
		if d.has("skill"):
			if d["skill"] == skill_id or d["skill"] == skill2_id:
				continue
			w += 1.6  # 技能残卷更易出现，丰富打法
			if room_idx < 3:
				w += 1.0
		pool.append(id)
		weights.append(w)
	var out: Array[String] = []
	for i in n:
		if pool.is_empty():
			break
		var total := 0.0
		for w in weights:
			total += w
		var r := rng.randf() * total
		var acc := 0.0
		for j in pool.size():
			acc += weights[j]
			if r <= acc:
				out.append(pool[j])
				pool.remove_at(j)
				weights.remove_at(j)
				break
	return out

# ---- 连击 / 风格 ----
func add_hit(dmg: float, move_kind: String) -> void:
	combo += 1
	combo_timer = 2.4
	max_combo = maxi(max_combo, combo)
	damage_dealt += dmg
	var gain := 8.0
	if move_kind != _last_move:
		gain += 5.0
	_last_move = move_kind
	gain *= 1.0 + style_rank * 0.08
	style = minf(640, style + gain)
	_style_idle = 0.0
	combo_changed.emit(combo)
	_check_rank()

func on_player_hurt() -> void:
	combo = 0
	combo_changed.emit(0)
	style *= 0.45
	_check_rank()

func _check_rank() -> void:
	var r := 0
	for i in STYLE_TH.size():
		if style >= STYLE_TH[i]:
			r = i
	if r != style_rank:
		style_rank = r
		style_rank_changed.emit(r)

func add_qi(v: float) -> void:
	qi = clampf(qi + v * stats["qi_gain"], 0, stats["qi_max"])

func skill_cost() -> float:
	return SKILLS[skill_id]["cost"] * stats["skill_cost"]

func skill_cd() -> float:
	return SKILLS[skill_id]["cd"] * stats["skill_cd"]

func skill2_cost() -> float:
	if skill2_id == "":
		return 0.0
	return SKILLS[skill2_id]["cost"] * stats["skill_cost"]

func skill2_cd() -> float:
	if skill2_id == "":
		return 0.0
	return SKILLS[skill2_id]["cd"] * stats["skill_cd"]

func enemy_killed() -> void:
	kills += 1

func final_score() -> Dictionary:
	var time_bonus := maxi(0, int((900 - run_time) * 2))
	var score := kills * 12 + max_combo * 6 + parries * 30 + executes * 45 + int(style) + time_bonus + int(hp) * 3
	var rank := "江湖新秀"
	if score > 2600: rank = "一代宗师"
	elif score > 2000: rank = "名动江湖"
	elif score > 1400: rank = "侠影留香"
	elif score > 800: rank = "崭露头角"
	return {"score": score, "rank": rank, "time_bonus": time_bonus}

func chapter_of(room: int) -> int:
	return ROOM_PLAN[room]["chapter"]

# ================= 残卷数据库 =================
const SCROLLS := {
	"jifeng":  {"name": "疾风连斩", "school": "快剑", "desc": "出招速度 +18%", "fx": {"atk_speed": 0.18}},
	"wulian":  {"name": "五连斩", "school": "快剑", "desc": "轻击连段 +2 段", "fx": {"chain": 2}},
	"yanlue":  {"name": "燕掠", "school": "快剑", "desc": "闪避中按轻击使出突进斩", "fx": {"dash_attack": true}},
	"huixin":  {"name": "会心", "school": "快剑", "desc": "15% 概率会心，伤害 ×1.8", "fx": {"crit": 0.15}},
	"qingshen":{"name": "轻身术", "school": "快剑", "desc": "移速 +12%，闪避冷却 -20%", "fx": {"move": 0.12, "dash_cd": 0.8}, "mult": true},
	"bengjin": {"name": "崩劲", "school": "重刀", "desc": "架势伤害 +40%", "fx": {"posture": 0.4}},
	"zhenyue": {"name": "震岳", "school": "重刀", "desc": "重击落地掀起冲击波", "fx": {"heavy_wave": true}},
	"tiegu":   {"name": "铁骨", "school": "重刀", "desc": "重击蓄力时霸体", "fx": {"heavy_armor": true}},
	"xisui":   {"name": "吸髓", "school": "重刀", "desc": "处决回复 8 点气血", "fx": {"exec_heal": 8.0}},
	"chenzhou":{"name": "沉舟", "school": "重刀", "desc": "伤害 +25%，出招 -8%", "fx": {"dmg": 0.25, "atk_speed": -0.08}},
	"qiying":  {"name": "气盈", "school": "内劲", "desc": "内力获取 +50%", "fx": {"qi_gain": 0.5}},
	"tongmai": {"name": "通脉", "school": "内劲", "desc": "武学技冷却 -35%", "fx": {"skill_cd": 0.65}, "mult": true},
	"guanri":  {"name": "贯日", "school": "内劲", "desc": "剑气穿透，伤害 +30%", "fx": {"skill_pierce": true, "skill_dmg": 0.3}},
	"baoyuan": {"name": "爆元", "school": "内劲", "desc": "处决引发内力爆炸", "fx": {"exec_burst": true}},
	"yangqi":  {"name": "养气诀", "school": "内劲", "desc": "每秒回复 2.5 内力", "fx": {"qi_regen": 2.5}},
	"mingjing":{"name": "明镜", "school": "游身", "desc": "弹反判定窗口 +0.08 秒", "fx": {"parry_window": 0.08}},
	"canying": {"name": "残影", "school": "游身", "desc": "闪避冷却 -30%，空中闪避 +1", "fx": {"dash_cd": 0.7, "air_dash": 1}, "mult": true},
	"jingfan": {"name": "镜返", "school": "游身", "desc": "弹反成功释出一道剑气", "fx": {"parry_wave": true}},
	"xianting":{"name": "闲庭信步", "school": "游身", "desc": "极限闪避触发短暂慢身", "fx": {"dodge_slowmo": true}},
	"xieli":   {"name": "卸力", "school": "游身", "desc": "受到伤害 -20%", "fx": {"damage_taken": 0.8}, "mult": true},
	"jianxue": {"name": "见血封喉", "school": "淬毒", "desc": "攻击附加流血", "fx": {"bleed": 1}},
	"manyan":  {"name": "蔓延", "school": "淬毒", "desc": "流血敌人死亡时传染周围", "fx": {"bleed_spread": true}},
	"zhenyu":  {"name": "鸩羽", "school": "淬毒", "desc": "武学技附加 2 层流血", "fx": {"skill_bleed": true}},
	"shigu":   {"name": "蚀骨", "school": "淬毒", "desc": "流血 +50%，敌人架势回复减半", "fx": {"bleed_power": 0.5, "posture_decay_slow": true}},
	"dubao":   {"name": "毒爆", "school": "淬毒", "desc": "流血敌人死亡时爆炸", "fx": {"bleed_explode": true}},
	"yanfan":  {"name": "燕返", "school": "游身", "desc": "武学技：无敌突进三连斩", "fx": {}, "skill": "yanfan"},
	"bengshan":{"name": "崩山掌", "school": "重刀", "desc": "武学技：震碎周身地面", "fx": {}, "skill": "bengshan"},
	"baoyu":   {"name": "暴雨梨花", "school": "快剑", "desc": "武学技：扇形五连针", "fx": {}, "skill": "baoyu"},
	"xuanfeng":{"name": "旋风斩", "school": "重刀", "desc": "武学技：旋身四周多段斩", "fx": {}, "skill": "xuanfeng"},
	"shunbu":  {"name": "瞬步杀", "school": "游身", "desc": "武学技：瞬移敌后背刺", "fx": {}, "skill": "shunbu"},
	"duwu":    {"name": "毒雾阵", "school": "淬毒", "desc": "武学技：布下持续毒雾", "fx": {}, "skill": "duwu"},
	"luolei":  {"name": "落雷引", "school": "内劲", "desc": "武学技：引雷轰击群敌", "fx": {}, "skill": "luolei"},
	"jinchuang":{"name": "金创药", "school": "无", "desc": "立即回复 35 气血", "fx": {}, "instant": true},
	"duanti":  {"name": "锻体篇", "school": "无", "desc": "气血上限 +25 并回复 25", "fx": {}, "instant": true},
	"modao":   {"name": "磨刀石", "school": "无", "desc": "所有伤害 +10%", "fx": {"dmg": 0.10}},
}

const SKILLS := {
	"jianqi":  {"name": "剑气斩", "cost": 30.0, "cd": 2.5, "desc": "挥出一道穿透剑气"},
	"yanfan":  {"name": "燕返", "cost": 35.0, "cd": 4.0, "desc": "无敌突进，沿途三连斩"},
	"bengshan":{"name": "崩山掌", "cost": 40.0, "cd": 5.0, "desc": "掌震地面，范围重击"},
	"baoyu":   {"name": "暴雨梨花", "cost": 30.0, "cd": 3.5, "desc": "扇形射出五枚银针"},
	"xuanfeng":{"name": "旋风斩", "cost": 35.0, "cd": 4.0, "desc": "旋身四周多段斩击"},
	"shunbu":  {"name": "瞬步杀", "cost": 30.0, "cd": 3.5, "desc": "瞬移至敌身后背刺"},
	"duwu":    {"name": "毒雾阵", "cost": 30.0, "cd": 5.0, "desc": "布下持续毒雾"},
	"luolei":  {"name": "落雷引", "cost": 40.0, "cd": 5.0, "desc": "引雷轰击周身敌人"},
}

# ================= 关卡规划 =================
const ROOM_PLAN := [
	{"chapter": 1, "kind": "fight", "title": "雨巷·入口", "enemies": ["bandit", "bandit"], "width": 1500, "plats": [[620, 440, 200]]},
	{"chapter": 1, "kind": "fight", "title": "雨巷·酒肆", "enemies": ["bandit", "archer", "bandit"], "width": 1700, "plats": [[420, 430, 220], [900, 400, 240]]},
	{"chapter": 1, "kind": "elite", "title": "白衣剑客·沈霜", "enemies": ["shenshuang"], "width": 1600, "plats": [[400, 430, 180], [1050, 430, 180]]},
	{"chapter": 2, "kind": "fight", "title": "竹海·小径", "enemies": ["spear", "assassin", "archer"], "width": 1800, "plats": [[500, 420, 200], [1050, 380, 220]]},
	{"chapter": 2, "kind": "fight", "title": "竹海·断崖", "enemies": ["shield", "dart"], "width": 1700, "plats": [[380, 430, 200], [860, 380, 220], [1240, 430, 180]]},
	{"chapter": 2, "kind": "elite", "title": "竹影双刺·绿绮", "enemies": ["lvqi"], "width": 1700, "plats": [[400, 410, 200], [1100, 410, 200]]},
	{"chapter": 3, "kind": "fight", "title": "藏经阁·一层", "enemies": ["shield", "sorcerer", "assassin", "bandit"], "width": 1900, "plats": [[450, 420, 220], [950, 360, 200], [1350, 420, 220]]},
	{"chapter": 3, "kind": "elite", "title": "铁面判官", "enemies": ["judge"], "width": 1700, "plats": [[420, 430, 190], [1120, 430, 190]]},
	{"chapter": 3, "kind": "fight", "title": "藏经阁·墨池", "enemies": ["brute", "puppet", "puppet", "sorcerer", "archer", "puppet"], "width": 1800, "plats": [[520, 400, 240], [1100, 400, 240]]},
	{"chapter": 3, "kind": "boss", "title": "焚书人·墨无涯", "enemies": ["mowuya"], "width": 2000, "plats": [[350, 430, 190], [1460, 430, 190]]},
]

const CHAPTER_NAMES := {1: "第一章·雨巷", 2: "第二章·竹海", 3: "第三章·藏经阁"}