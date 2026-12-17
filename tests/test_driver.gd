extends Node
## 试玩机器人：驱动输入、自动选残卷、截图、记录战斗指标
## 用法：godot --path . res://tests/test_run.tscn -- <mode> <shots_dir>
## mode: feel(第一轮手感) | full(完整流程) | idle(站桩挨打)

var mode := "feel"
var shots_dir := "/tmp/shots"
var main: Node
var t := 0.0
var frame := 0
var shot_times: Array = []
var _shot_idx := 0
var log_lines: Array = []
var _act_until := {}
var _next_decision := 0.0
var _combo_seen := 0
var _max_combo := 0
var _hits_landed := 0
var _parries := 0
var _dmg_taken := 0.0
var _hp_last := 100.0
var _rooms_cleared := 0
var _last_room := -1
var _finished := false
var _feel_script: Array = []
var _feel_i := 0
var _hit_shot_pending := -1.0
var _hit_shots := 0
var _menu_cd := 0.0
var _boss_jumped := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: mode = args[0]
	if args.size() > 1: shots_dir = args[1]
	DirAccess.make_dir_recursive_absolute(shots_dir)
	main = load("res://src/main.tscn").instantiate()
	add_child(main)
	_hp_last = Game.hp
	# 截图时间点（秒）
	if mode == "feel":
		shot_times = [1.2, 2.6, 3.4, 4.2, 5.0, 6.0, 7.2, 8.5]
		_build_feel_script()
	elif mode == "diag":
		shot_times = [1.5, 2.2, 3.0, 3.8, 4.8, 5.5, 6.2]
	elif mode == "showcase":
		shot_times = [2, 4, 6, 8, 10, 12, 14]
	elif mode in ["full", "fullgod", "boss"]:
		shot_times = [2, 6, 12, 20, 30, 45, 60, 80, 100, 130, 160, 200, 240, 280]
	elif mode == "idle":
		shot_times = [2, 5, 8, 12]
	Game.combo_changed.connect(func(c):
		_max_combo = maxi(_max_combo, c)
		if c > 0 and _hit_shots < 6:
			_hit_shot_pending = t + 0.05
	)

func _build_feel_script() -> void:
	# (时间, 动作, 持续) —— 展示移动/连招/重击/闪避/弹反/挑斩/空中连斩
	_feel_script = [
		[0.3, "confirm", 0.1],
		[1.0, "right", 0.7],
		[1.8, "light", 0.05], [2.0, "light", 0.05], [2.2, "light", 0.05],
		[2.6, "right", 0.4],
		[3.1, "heavy", 0.05],
		[3.8, "dash", 0.05],
		[4.1, "light", 0.05], [4.3, "light", 0.05],
		[4.7, "jump", 0.15],
		[4.95, "light", 0.05], [5.15, "light", 0.05], [5.35, "heavy", 0.05],
		[6.0, "right", 0.5],
		[6.6, "parry", 0.05],
		[7.0, "light", 0.05], [7.2, "light", 0.05], [7.4, "light", 0.05], [7.6, "light", 0.05],
		[8.2, "skill", 0.05],
	]

func _process(delta: float) -> void:
	t += delta
	frame += 1
	# 截图
	while _shot_idx < shot_times.size() and t >= shot_times[_shot_idx]:
		_capture("shot_%02d" % _shot_idx)
		_shot_idx += 1
	if _hit_shot_pending > 0 and t >= _hit_shot_pending:
		_capture("hit_%02d" % _hit_shots)
		_hit_shots += 1
		_hit_shot_pending = -1.0
	# 输入驱动
	if mode == "feel":
		_drive_feel()
	elif mode == "diag":
		_drive_diag()
	elif mode == "showcase":
		_drive_showcase()
	elif mode in ["full", "fullgod", "boss"]:
		_drive_full(delta)
	# 指标
	if Game.hp < _hp_last:
		_dmg_taken += _hp_last - Game.hp
	_hp_last = Game.hp
	if Game.room_idx != _last_room:
		_last_room = Game.room_idx
		_rooms_cleared += 1
		_log("ROOM %d -> %s (hp=%d combo_max=%d)" % [Game.room_idx, Game.ROOM_PLAN[Game.room_idx]["title"], int(Game.hp), _max_combo])
	# 结束条件
	if _finished:
		return
	if mode == "feel" and t > 9.5:
		_finish()
	elif mode in ["full", "fullgod", "boss"]:
		if Game.state == "victory" and main.screens.mode == "victory":
			_capture("victory")
			_log("VICTORY score=%s" % str(Game.final_score()))
			_finish()
		elif Game.state == "dead" and main.screens.mode == "death":
			_capture("death")
			_log("DEATH at room %d" % Game.room_idx)
			_finish()
		elif t > 400:
			_log("TIMEOUT at room %d state=%s" % [Game.room_idx, Game.state])
			_finish()
	elif mode == "idle" and t > 14:
		_finish()
	# god 模式保命
	if mode in ["fullgod", "boss"] and main.world and main.world.player:
		Game.hp = Game.max_hp
		Game.qi = Game.stats["qi_max"]

func _drive_feel() -> void:
	while _feel_i < _feel_script.size() and t >= _feel_script[_feel_i][0]:
		var ev: Array = _feel_script[_feel_i]
		_press(ev[1], ev[2])
		_feel_i += 1

var _showcase_done := false
func _drive_showcase() -> void:
	if Game.state == "title":
		_press("confirm", 0.05)
		return
	var w = main.world
	if w == null or w.player == null:
		return
	Game.hp = Game.max_hp
	if not _showcase_done and Game.state == "playing":
		_showcase_done = true
		for e in w.get_enemies():
			e.queue_free()
		var types := ["bandit", "archer", "spear", "assassin", "shield", "sorcerer", "brute", "puppet", "shenshuang", "lvqi", "judge", "mowuya"]
		for i in types.size():
			w.spawn_enemy(types[i], Vector2(250 + i * 115, w.floor_y - 4))
		w.player.global_position = Vector2(180, w.floor_y)
	if t > 1.0:
		_press("right", 0.3)
	if t > 16:
		_finish()

var _diag_i := 0
var _diag_log_t := 0.0
var _diag_script := [
	[0.3, "confirm", 0.1],
	[1.0, "right", 0.8],
	[2.0, "light", 0.05],
	[2.5, "left", 0.8],
	[3.5, "light", 0.05],
	[4.0, "right", 0.5],
	[4.6, "heavy", 0.05],
	[5.2, "left", 0.5],
	[5.8, "heavy", 0.05],
	[6.4, "dash", 0.05],
]
func _drive_diag() -> void:
	while _diag_i < _diag_script.size() and t >= _diag_script[_diag_i][0]:
		var ev: Array = _diag_script[_diag_i]
		_press(ev[1], ev[2])
		_diag_i += 1
	_diag_log_t += get_process_delta_time()
	if _diag_log_t > 0.25:
		_diag_log_t = 0
		var w = main.world
		if w and w.player:
			var p = w.player
			var en := ""
			for e in w.get_enemies():
				if not e.dead:
					en = "enemy_facing=%d state=%s" % [e.facing, e.state]
					break
			_log("p.facing=%d puppet.facing=%d vx=%.0f state=%s | %s" % [p.facing, p.puppet.facing, p.velocity.x, p.state, en])
	if t > 7.5:
		_finish()

func _drive_full(delta: float) -> void:
	_menu_cd = maxf(0, _menu_cd - delta)
	if Game.state == "title":
		if _menu_cd <= 0:
			_press("confirm", 0.05)
			_menu_cd = 0.5
		return
	if Game.state == "choice":
		if _menu_cd <= 0:
			_pick_scroll()
			_menu_cd = 0.6
		return
	if Game.state in ["dead", "victory"]:
		return
	if Game.state != "playing":
		return
	# boss 模式：直接跳到 Boss 房并配装
	if mode == "boss" and not _boss_jumped and Game.room_idx < 8:
		_boss_jumped = true
		for id in ["wulian", "jifeng", "huixin", "bengjin", "zhenyue", "xisui", "qiying", "tongmai"]:
			Game.add_scroll(id)
		main._load_room(8)
		return
	var w = main.world
	if w == null or w.player == null:
		return
	var p = w.player
	if p.dead:
		return
	var target: Node = null
	var best := 1e9
	for e in w.get_enemies():
		if e.dead: continue
		var d: float = absf(e.global_position.x - p.global_position.x)
		if d < best:
			best = d
			target = e
	if target == null:
		return
	var dx: float = target.global_position.x - p.global_position.x
	var dist := absf(dx)
	var dir := signf(dx)
	if t < _next_decision:
		return
	_next_decision = t + randf_range(0.08, 0.16)
	var r := randf()
	# 敌人预警：可弹则弹，红闪则躲
	if target.state == "windup" and dist < 175:
		if target.move.get("parryable", false):
			if r < 0.85:
				_press("parry", 0.05)
			else:
				_press("dash", 0.05)
		else:
			if r < 0.6:
				_press_dir(-dir, 0.18)
				_press("dash", 0.05)
			else:
				_press("jump", 0.12)
		return
	# 破绽 → 处决
	if target.state == "broken":
		if dist > 80:
			_press_dir(dir, 0.15)
		else:
			_press("heavy", 0.05)
		return
	if dist > 95:
		_press_dir(dir, randf_range(0.12, 0.22))
		if r < 0.08 and p.is_on_floor():
			_press("jump", 0.1)
		return
	# 格挡/霸体怪 → 重击破架势
	var tough: bool = target.cfg.get("guard", false) or target.cfg.get("armor", false) or target.cfg.get("shield", false)
	if tough and r < 0.7:
		_press("heavy", 0.04)
		return
	if r < 0.55:
		_press("light", 0.04)
	elif r < 0.72:
		_press("heavy", 0.04)
	elif r < 0.85 and Game.qi >= Game.skill_cost() and p.skill_cd_left <= 0:
		_press("skill", 0.04)
	elif r < 0.90 and Game.skill2_id != "" and Game.qi >= Game.skill2_cost() and p.skill2_cd_left <= 0:
		_press("skill2", 0.04)
	elif r < 0.92:
		_press("dash", 0.04)
	else:
		_press_dir(-dir, 0.1)

func _pick_scroll() -> void:
	var counts := Game.school_counts()
	var best_i := 0
	var best_score := -1.0
	for i in main.screens.choices.size():
		var id: String = main.screens.choices[i]
		var d: Dictionary = Game.SCROLLS[id]
		var sch: String = d["school"]
		var score := float(counts.get(sch, 0)) * 2.0
		if d.has("skill"): score += 1.5
		if id == "jinchuang" and Game.hp < Game.max_hp * 0.5: score += 3.0
		if score > best_score:
			best_score = score
			best_i = i
	var keys := [KEY_1, KEY_2, KEY_3]
	var ev := InputEventKey.new()
	ev.physical_keycode = keys[best_i]
	ev.keycode = keys[best_i]
	ev.pressed = true
	Input.parse_input_event(ev)
	var rel := InputEventKey.new()
	rel.physical_keycode = keys[best_i]
	rel.keycode = keys[best_i]
	rel.pressed = false
	Input.parse_input_event(rel)

func _press_dir(dir: float, dur: float) -> void:
	_press("right" if dir > 0 else "left", dur)

func _press(a: String, dur: float) -> void:
	var keymap := {"left": KEY_A, "right": KEY_D, "confirm": KEY_ENTER, "jump": KEY_SPACE,
		"light": KEY_J, "heavy": KEY_K, "dash": KEY_SHIFT, "parry": KEY_E, "skill": KEY_U, "skill2": KEY_I,
		"aim_up": KEY_W, "pause": KEY_ESCAPE}
	var code: int = keymap.get(a, KEY_J)
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	_act_until[code] = t + dur

func _physics_process(_delta: float) -> void:
	for code in _act_until.keys():
		if t >= _act_until[code]:
			var ev := InputEventKey.new()
			ev.physical_keycode = code
			ev.keycode = code
			ev.pressed = false
			Input.parse_input_event(ev)
			_act_until.erase(code)

func _capture(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(shots_dir + "/" + name + ".png")

func _log(s: String) -> void:
	log_lines.append("[%.1f] %s" % [t, s])
	print("BOT: " + s)

func _finish() -> void:
	if _finished:
		return
	_finished = true
	_log("=== SUMMARY mode=%s rooms=%d max_combo=%d parries=%d dmg_taken=%d hp=%d kills=%d ===" % [mode, _rooms_cleared, _max_combo, Game.parries, int(_dmg_taken), int(Game.hp), Game.kills])
	var f := FileAccess.open(shots_dir + "/report.txt", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(log_lines))
		f.close()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()