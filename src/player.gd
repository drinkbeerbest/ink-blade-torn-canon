class_name Player
extends CharacterBody2D
## 燕迟：移动 / 连招 / 闪避取消 / 弹反 / 武学技

signal died
signal parried
signal attacked(kind: String)

const GRAV := 1800.0
const JUMP_V := -640.0
const RUN_SPEED := 340.0
const ACCEL := 2800.0
const FRICTION := 2600.0
const AIR_ACCEL := 1700.0
const DASH_SPEED := 780.0
const DASH_DUR := 0.16

var puppet: Puppet
var facing := 1
var state := "move"
var state_t := 0.0
var atk: Dictionary = {}
var chain_idx := 0
var hit_ids := {}
var dash_dir := 1
var dash_cd := 0.0
var air_dashes := 1
var coyote := 0.0
var jump_buffer := 0.0
var jump_cut := false
var iframes := 0.0
var parry_active := false
var riposte_window := 0.0
var _air_route := 0
var _parry_streak := 0
var skill_cd_left := 0.0
var skill2_cd_left := 0.0
var buffered: Array = []
var plunge_pending := false
var chain_reset := 0.0
var dead := false
var _land_was := false
var radius := 16.0
var world: Node = null

# ---- 招式表 ----
var ATK := {
	"l1": {"anim": "atk_l1", "dur": 0.30, "a0": 0.10, "a1": 0.18, "dmg": 8, "post": 6, "range": 82, "step": 150, "knock": 70, "hs": 0.045, "kind": "l1"},
	"l2": {"anim": "atk_l2", "dur": 0.30, "a0": 0.10, "a1": 0.18, "dmg": 9, "post": 7, "range": 86, "step": 160, "knock": 80, "hs": 0.05, "kind": "l2"},
	"l3": {"anim": "atk_l3", "dur": 0.38, "a0": 0.13, "a1": 0.22, "dmg": 12, "post": 10, "range": 96, "step": 210, "knock": 190, "hs": 0.06, "kind": "l3"},
	"l4": {"anim": "atk_l4", "dur": 0.36, "a0": 0.12, "a1": 0.26, "dmg": 11, "post": 9, "range": 92, "step": 150, "knock": 120, "hs": 0.055, "kind": "l4", "spin": true},
	"l5": {"anim": "atk_l5", "dur": 0.44, "a0": 0.14, "a1": 0.24, "dmg": 16, "post": 14, "range": 110, "step": 320, "knock": 280, "hs": 0.08, "kind": "l5"},
	"heavy": {"anim": "atk_heavy", "dur": 0.62, "a0": 0.26, "a1": 0.36, "dmg": 22, "post": 22, "range": 104, "step": 190, "knock": 330, "hs": 0.09, "kind": "heavy"},
	"launcher": {"anim": "atk_launcher", "dur": 0.50, "a0": 0.18, "a1": 0.28, "dmg": 10, "post": 12, "range": 88, "step": 80, "knock": 40, "hs": 0.06, "kind": "launcher", "launch": -560},
	"air1": {"anim": "atk_air1", "dur": 0.28, "a0": 0.08, "a1": 0.16, "dmg": 7, "post": 6, "range": 84, "step": 60, "knock": 60, "hs": 0.045, "kind": "air1", "air": true},
	"air2": {"anim": "atk_air2", "dur": 0.30, "a0": 0.09, "a1": 0.17, "dmg": 9, "post": 8, "range": 88, "step": 60, "knock": 70, "hs": 0.05, "kind": "air2", "air": true},
	"plunge": {"anim": "atk_plunge", "dur": 2.0, "a0": 9.0, "a1": 9.0, "dmg": 16, "post": 14, "range": 110, "step": 0, "knock": 200, "hs": 0.07, "kind": "plunge", "air": true},
	"dashslash": {"anim": "atk_l5", "dur": 0.32, "a0": 0.06, "a1": 0.18, "dmg": 12, "post": 10, "range": 100, "step": 340, "knock": 160, "hs": 0.06, "kind": "dashslash"},
	"riposte": {"anim": "atk_l5", "dur": 0.34, "a0": 0.06, "a1": 0.18, "dmg": 18, "post": 16, "range": 112, "step": 280, "knock": 240, "hs": 0.085, "kind": "riposte"},
}

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(26, 78)
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, -39)
	add_child(cs)
	puppet = Puppet.new()
	puppet.setup({"robe": Color("cfc8b4"), "trim": Color("3fa7a0"), "scarf": Color("3fa7a0"), "hair": Color("14161c"), "blade": Color("f2ecdc"), "weapon": "sword", "tex_mod": Color(1, 1, 1, 1)})
	add_child(puppet)
	z_index = 10

func _process(_delta: float) -> void:
	# 输入缓冲（顿帧期间也不丢输入）
	for a in ["light", "heavy", "dash", "parry", "jump", "skill", "skill2"]:
		if Input.is_action_just_pressed(a):
			buffered.append({"a": a, "t": Time.get_ticks_msec()})
	if buffered.size() > 8:
		buffered = buffered.slice(buffered.size() - 8)

func _take_buffered(a: String, max_age := 260) -> bool:
	var now := Time.get_ticks_msec()
	for i in buffered.size():
		if buffered[i]["a"] == a and now - buffered[i]["t"] <= max_age:
			buffered.remove_at(i)
			return true
	return false

func _physics_process(delta: float) -> void:
	if Fx.hitstop_left > 0.0:
		return
	if dead:
		velocity.x = move_toward(velocity.x, 0, 800 * delta)
		velocity.y += GRAV * delta
		move_and_slide()
		return
	state_t += delta
	dash_cd = maxf(0, dash_cd - delta)
	skill_cd_left = maxf(0, skill_cd_left - delta)
	skill2_cd_left = maxf(0, skill2_cd_left - delta)
	iframes = maxf(0, iframes - delta)
	riposte_window = maxf(0, riposte_window - delta)
	coyote = maxf(0, coyote - delta)
	jump_buffer = maxf(0, jump_buffer - delta)
	var axis := Input.get_axis("move_left", "move_right")
	match state:
		"move": _st_move(delta, axis)
		"attack": _st_attack(delta, axis)
		"dash": _st_dash(delta)
		"parry": _st_parry(delta)
		"skill": _st_skill(delta)
		"hurt": _st_hurt(delta)
	_apply_gravity(delta)
	move_and_slide()
	if is_on_floor():
		coyote = 0.1
		air_dashes = int(Game.stats["air_dash"])
		if not _land_was:
			_on_land()
		_land_was = true
	else:
		_land_was = false
	# 朝向与飘带
	if state == "move" and axis != 0:
		facing = signi(axis)
	puppet.facing = facing
	puppet.vel_local = Vector2(velocity.x * facing, velocity.y)
	puppet.sway = clampf(-velocity.x * facing * 0.02, -6, 10)
	_update_anim(axis)
	queue_redraw()

func _draw() -> void:
	if riposte_window > 0:
		var pulse := 0.5 + sin(Time.get_ticks_msec() * 0.02) * 0.3
		draw_arc(Vector2(0, -2), 24, 0, TAU, 22, Color(0.85, 0.65, 0.25, pulse * 0.8), 2.5)
		draw_arc(Vector2(0, -46), 30, -PI * 0.8, -PI * 0.2, 12, Color(0.9, 0.75, 0.3, pulse * 0.6), 2.0)

func _apply_gravity(delta: float) -> void:
	if state == "dash":
		return
	if state == "attack" and atk.get("air", false) and state_t >= atk["a0"] and state_t <= atk["a1"] and atk["kind"] != "plunge":
		velocity.y = minf(velocity.y, 30.0)  # 空中连斩悬停感
		return
	if not is_on_floor():
		var g := GRAV * (1.4 if velocity.y > 0 else 1.0)
		if state == "attack" and atk["kind"] == "plunge":
			g = 0
		velocity.y += g * delta
		if velocity.y > 1100:
			velocity.y = 1100

func _st_move(delta: float, axis: float) -> void:
	var target: float = axis * RUN_SPEED * float(Game.stats["move"])
	var acc := ACCEL if is_on_floor() else AIR_ACCEL
	if axis == 0 and is_on_floor():
		velocity.x = move_toward(velocity.x, 0, FRICTION * delta)
	else:
		velocity.x = move_toward(velocity.x, target, acc * delta)
	if is_on_floor():
		chain_reset -= delta
		if chain_reset <= 0:
			chain_idx = 0
	if _take_buffered("jump"):
		jump_buffer = 0.12
	if jump_buffer > 0 and (is_on_floor() or coyote > 0):
		velocity.y = JUMP_V
		jump_buffer = 0
		coyote = 0
		jump_cut = false
		Snd.play("jump")
		Fx.burst(global_position + Vector2(0, -2), Color(0.8, 0.78, 0.7, 0.5), 5, 90, 2.0, 0.3, 200)
	if not Input.is_action_pressed("jump") and velocity.y < -200 and not jump_cut:
		velocity.y *= 0.5
		jump_cut = true
	if _take_buffered("dash") and dash_cd <= 0 and (is_on_floor() or air_dashes > 0):
		_start_dash(axis)
		return
	if _take_buffered("parry"):
		_start_parry()
		return
	if _take_buffered("skill") and skill_cd_left <= 0 and Game.qi >= Game.skill_cost():
		_start_skill(Game.skill_id)
		return
	if Game.skill2_id != "" and _take_buffered("skill2") and skill2_cd_left <= 0 and Game.qi >= Game.skill2_cost():
		_start_skill(Game.skill2_id)
		return
	if _take_buffered("light"):
		if riposte_window > 0:
			riposte_window = 0
			iframes = 0.15
			_start_attack("riposte")
		elif is_on_floor():
			_start_attack("l" + str(mini(chain_idx + 1, int(Game.stats["chain"]))))
		else:
			_start_attack("air1")
		return
	if _take_buffered("heavy"):
		if is_on_floor():
			if Input.is_action_pressed("aim_up"):
				_start_attack("launcher")
			else:
				_start_attack("heavy")
		else:
			_start_attack("plunge")
		return

func _start_dash(axis: float) -> void:
	state = "dash"
	state_t = 0
	dash_dir = signi(axis) if axis != 0 else facing
	facing = dash_dir
	velocity = Vector2(dash_dir * DASH_SPEED, 0)
	dash_cd = 0.45 * Game.stats["dash_cd"]
	if not is_on_floor():
		air_dashes -= 1
	iframes = DASH_DUR + 0.05
	puppet.play("dash", 1.0 / DASH_DUR, false)
	Snd.play("dash")
	Fx.ghost(puppet, Theme2.TEAL)
	_dash_ghost_t = 0.0

var _dash_ghost_t := 0.0

func _st_dash(delta: float) -> void:
	velocity = Vector2(dash_dir * DASH_SPEED * (1.0 - state_t / DASH_DUR * 0.35), 0)
	_dash_ghost_t += delta
	if _dash_ghost_t > 0.05:
		_dash_ghost_t = 0
		Fx.ghost(puppet, Theme2.TEAL)
	if Game.stats["dash_attack"] and _take_buffered("light"):
		_start_attack("dashslash")
		return
	if state_t >= DASH_DUR:
		state = "move"
		state_t = 0
		velocity.x = dash_dir * RUN_SPEED * 0.7

func _start_parry() -> void:
	state = "parry"
	state_t = 0
	parry_active = true
	velocity.x *= 0.3
	puppet.play("parry", 1.0 / 0.2, false)
	Snd.play("guard")

func _st_parry(_delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 1500 * _delta)
	parry_active = state_t <= Game.stats["parry_window"]
	if state_t > 0.34:
		state = "move"
		state_t = 0

func try_parry(attacker: Node, dmg: float) -> bool:
	if state != "parry" or not parry_active:
		return false
	parry_active = false
	Game.parries += 1
	_parry_streak += 1
	Game.add_qi(20 + _parry_streak * 3)
	if _parry_streak >= 3:
		Fx.world_stamp(global_position + Vector2(0, -150), "连弹", 44, Theme2.GOLD)
	if Game.stats["parry_heal"] > 0:
		Game.hp = minf(Game.max_hp, Game.hp + Game.stats["parry_heal"])
	riposte_window = 0.7
	Fx.hitstop(0.1)
	Fx.slowmo(0.3, 0.22)
	Fx.flash(Color(0.85, 0.65, 0.25, 0.22), 0.2)
	Fx.ring(global_position + Vector2(facing * 30, -46), Theme2.GOLD, 8, 90, 0.3, 4)
	Fx.world_stamp(global_position + Vector2(0, -110), "弹", 40, Theme2.GOLD)
	Fx.burst(global_position + Vector2(facing * 34, -46), Theme2.GOLD, 14, 320, 3.0, 0.4, 300)
	Snd.play("parry")
	if attacker and attacker.has_method("on_parried"):
		attacker.on_parried()
	if Game.stats["parry_wave"]:
		world.spawn_projectile({"pos": global_position + Vector2(facing * 40, -46), "dir": Vector2(facing, 0), "speed": 640, "dmg": 12, "kind": "swordwave", "from_player": true, "pierce": true})
	parried.emit()
	return true

func _start_attack(id: String) -> void:
	atk = ATK[id]
	state = "attack"
	state_t = 0
	hit_ids.clear()
	chain_idx = int(id.substr(1)) if id.begins_with("l") and id.length() == 2 else chain_idx
	var spd: float = Game.stats["atk_speed"]
	puppet.play(atk["anim"], spd / atk["dur"], false)
	puppet.trail_on = true
	velocity.x = facing * atk["step"]
	if atk["kind"] == "plunge":
		velocity = Vector2(velocity.x * 0.3, 900)
	if atk["kind"] == "launcher":
		velocity.x = facing * 60
	Snd.play("swing" + str(randi() % 3 + 1))
	attacked.emit(atk["kind"])
	_slash_done = false

var _slash_done := false

func _st_attack(delta: float, axis: float) -> void:
	var dur: float = atk["dur"] / Game.stats["atk_speed"]
	var a0: float = atk["a0"] / Game.stats["atk_speed"]
	var a1: float = atk["a1"] / Game.stats["atk_speed"]
	velocity.x = move_toward(velocity.x, 0, 1400 * delta)
	if atk["kind"] == "plunge":
		velocity.y = 900
		if is_on_floor():
			_plunge_impact()
			return
	if state_t >= a0 and state_t <= a1:
		_do_hit_check()
		if not _slash_done:
			_slash_done = true
			var ang := 0.0
			match atk["kind"]:
				"l2", "air2": ang = -0.9
				"heavy", "plunge": ang = 0.8
				"launcher": ang = -1.4
				_: ang = 0.25
			Fx.slash(global_position + Vector2(facing * 46, -48), ang if facing > 0 else PI - ang, atk["range"] * 0.9, Color(0.95, 0.93, 0.85, 0.9), 1.7 if atk["kind"] in ["l3", "heavy", "l5"] else 1.3)
	# 取消窗口
	if state_t >= a0:
		if _take_buffered("dash") and dash_cd <= 0 and (is_on_floor() or air_dashes > 0):
			puppet.trail_on = false
			_start_dash(axis)
			return
		if atk["kind"] == "launcher" and _take_buffered("jump"):
			velocity.y = -580
			state = "move"
			state_t = 0
			puppet.trail_on = false
			return
	if state_t >= a1:
		if _take_buffered("light"):
			if atk["kind"].begins_with("l") and atk["kind"] != "launcher":
				var nxt := chain_idx + 1
				if nxt <= int(Game.stats["chain"]):
					puppet.trail_on = false
					_start_attack("l" + str(nxt))
					return
			elif atk["kind"] == "air1":
				puppet.trail_on = false
				_start_attack("air2")
				return
			elif atk["kind"] == "air2":
				puppet.trail_on = false
				_start_attack("plunge")
				return
		if _take_buffered("heavy") and atk["kind"] != "plunge":
			puppet.trail_on = false
			_start_attack("heavy" if is_on_floor() else "plunge")
			return
	if state_t >= dur:
		puppet.trail_on = false
		state = "move"
		state_t = 0
		chain_reset = 0.6

func _do_hit_check() -> void:
	if world == null:
		return
	var spin: bool = atk.get("spin", false)
	for e in world.get_enemies():
		if e.dead or hit_ids.has(e):
			continue
		var dx: float = e.global_position.x - global_position.x
		var dy: float = (e.global_position.y - 40) - (global_position.y - 44)
		var in_front: bool = (dx * facing > -14) if not spin else true
		if in_front and absf(dx) < atk["range"] + e.radius and absf(dy) < 92:
			hit_ids[e] = true
			_land_hit(e)
	# 可破坏灯笼
	for l in world.lanterns:
		if not is_instance_valid(l) or l.broken or hit_ids.has(l):
			continue
		var dx: float = l.global_position.x - global_position.x
		var dy: float = l.global_position.y - (global_position.y - 44)
		if absf(dx) < atk["range"] + 18 and absf(dy) < 110 and (dx * facing > -14 or spin):
			hit_ids[l] = true
			l.break_lantern()

func _land_hit(e: Node) -> void:
	var dmg: float = atk["dmg"] * Game.stats["dmg"]
	var post: float = atk["post"] * Game.stats["posture"]
	var crit: bool = randf() < float(Game.stats["crit"])
	if crit:
		dmg *= Game.stats["crit_mult"]
	if atk["kind"] == "riposte":
		dmg *= Game.stats["riposte_dmg"]
	var res: Dictionary = e.take_hit(dmg, post, facing, atk.get("launch", 0), atk["kind"])
	# 空中连招路线追踪：挑斩→空中连斩→下劈 = 坠龙斩
	if res["result"] != "blocked":
		if atk["kind"] == "launcher":
			_air_route = 1
		elif atk["kind"] in ["air1", "air2"] and _air_route > 0:
			_air_route += 1
	if res["result"] == "blocked":
		Fx.hitstop(0.03)
		Fx.burst(e.global_position + Vector2(-facing * 20, -50), Theme2.PAPER_DIM, 6, 160, 2.0, 0.25, 300)
		Snd.play("block")
		return
	if res["result"] == "armor":
		Fx.burst(e.global_position + Vector2(-facing * 20, -50), Theme2.EMBER, 5, 120, 2.0, 0.25, 300)
	var contact: Vector2 = e.global_position + Vector2(-facing * e.radius * 0.6, -46)
	Fx.hitstop(atk["hs"] * (1.3 if crit else 1.0))
	Fx.shake(0.16 + atk["dmg"] * 0.008)
	if atk["dmg"] >= 14 or crit:
		Fx.punch(0.035)
	Fx.burst(contact, Theme2.PAPER, 7, 330, 3.0, 0.3, 400)
	Fx.burst(contact, Theme2.VERMILION, 5, 270, 2.6, 0.35, 500)
	Fx.burst(contact, Color(0.28, 0.24, 0.27, 0.9), 6, 210, 3.6, 0.42, 600)
	Fx.ring(contact, Color(1, 0.95, 0.85, 0.85), 4, 34, 0.16, 2.5)
	Fx.dmg_num(contact + Vector2(0, -16), int(res["dmg"]), "crit" if crit else "normal")
	Snd.play("hit_heavy" if atk["dmg"] >= 14 else "hit_light")
	Game.add_hit(res["dmg"], atk["kind"])
	Game.add_qi(2.5)
	if Game.stats["bleed"] > 0 and e.has_method("apply_bleed"):
		e.apply_bleed(Game.stats["bleed"])
	if atk["kind"] == "heavy" and Game.stats["heavy_wave"] and is_on_floor():
		world.spawn_projectile({"pos": global_position + Vector2(facing * 50, -10), "dir": Vector2(facing, 0), "speed": 460, "dmg": 10 * Game.stats["dmg"], "kind": "shockwave", "from_player": true, "pierce": true, "life": 0.6})
	if res["result"] == "executed":
		_on_execute(e)

func _on_execute(e: Node) -> void:
	Game.executes += 1
	Game.add_qi(25)
	Fx.world_stamp(e.global_position + Vector2(0, -120), "斩", 56, Theme2.VERMILION)
	Fx.flash(Color(0.75, 0.15, 0.1, 0.18), 0.15)
	Fx.shake(0.5)
	Fx.punch(0.07)
	Snd.play("execute")
	if Game.stats["exec_heal"] > 0:
		Game.hp = minf(Game.max_hp, Game.hp + Game.stats["exec_heal"])
		Fx.dmg_num(global_position + Vector2(0, -90), int(Game.stats["exec_heal"]), "heal")
	if Game.stats["exec_burst"]:
		world.player_burst(e.global_position + Vector2(0, -40), 130, 18 * Game.stats["dmg"])

func _plunge_impact() -> void:
	puppet.trail_on = false
	Fx.shake(0.35)
	Fx.hitstop(0.07)
	Fx.ring(global_position, Theme2.PAPER, 10, 110, 0.28, 4)
	Fx.burst(global_position, Color(0.1, 0.1, 0.12, 0.8), 16, 300, 3.5, 0.45, 500)
	Snd.play("hit_heavy")
	# 坠龙斩：完整空中路线（挑斩→空连→下劈）奖励
	if _air_route >= 3:
		Game.add_qi(15)
		Game.style = minf(640, Game.style + 40)
		Fx.world_stamp(global_position + Vector2(0, -140), "坠龙", 50, Theme2.SKY)
		Fx.punch(0.06)
		Fx.shake(0.45)
		Fx.ring(global_position, Theme2.SKY, 14, 150, 0.35, 4)
		Snd.play("break")
	_air_route = 0
	if world:
		for e in world.get_enemies():
			if e.dead:
				continue
			if absf(e.global_position.x - global_position.x) < 118 and absf(e.global_position.y - global_position.y) < 90:
				var res: Dictionary = e.take_hit(16 * Game.stats["dmg"], 14 * Game.stats["posture"], signf(e.global_position.x - global_position.x), 0, "plunge")
				if res["result"] != "blocked":
					Fx.dmg_num(e.global_position + Vector2(0, -70), int(res["dmg"]), "normal")
					Game.add_hit(res["dmg"], "plunge")
					Game.add_qi(2.5)
					if Game.stats["bleed"] > 0:
						e.apply_bleed(Game.stats["bleed"])
	state = "move"
	state_t = 0
	velocity = Vector2(0, 0)

var _active_skill := "jianqi"

func _start_skill(sid: String) -> void:
	_active_skill = sid
	if sid == Game.skill_id:
		Game.qi -= Game.skill_cost()
		skill_cd_left = Game.skill_cd()
	else:
		Game.qi -= Game.skill2_cost()
		skill2_cd_left = Game.skill2_cd()
	state = "skill"
	state_t = 0
	velocity.x *= 0.2
	puppet.play("cast", 1.0 / 0.3, false)
	_skill_fired = false
	Snd.play("skill")

var _skill_fired := false

func _st_skill(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 1200 * delta)
	if state_t >= 0.12 and not _skill_fired:
		_skill_fired = true
		_fire_skill(_active_skill)
	if state_t >= 0.32:
		state = "move"
		state_t = 0

func _fire_skill(sid: String) -> void:
	var sd: float = Game.stats["skill_dmg"]
	var dm: float = Game.stats["dmg"]
	match sid:
		"jianqi":
			world.spawn_projectile({"pos": global_position + Vector2(facing * 44, -48), "dir": Vector2(facing, 0), "speed": 720, "dmg": 16 * sd * dm, "kind": "swordwave", "from_player": true, "pierce": Game.stats["skill_pierce"], "bleed": 2 if Game.stats["skill_bleed"] else 0})
			Fx.slash(global_position + Vector2(facing * 40, -48), 0 if facing > 0 else PI, 60, Theme2.GOLD, 1.2)
		"baoyu":
			for i in 5:
				var ang := (i - 2) * 0.16
				var dir := Vector2(facing, 0).rotated(ang)
				world.spawn_projectile({"pos": global_position + Vector2(facing * 36, -50), "dir": dir, "speed": 640, "dmg": 6 * sd * dm, "kind": "needle", "from_player": true, "pierce": false, "bleed": 2 if Game.stats["skill_bleed"] else 0})
		"yanfan":
			iframes = 0.4
			velocity.x = facing * 900
			world.yanfan_strike(self, facing)
		"bengshan":
			Fx.shake(0.55)
			Fx.ring(global_position, Theme2.EMBER, 12, 160, 0.35, 6)
			Fx.burst(global_position, Theme2.EMBER, 20, 340, 4.0, 0.5, 500)
			Snd.play("hit_heavy")
			world.player_burst(global_position + Vector2(0, -20), 155, 26 * sd * dm, 30 * Game.stats["posture"])
		"xuanfeng":
			iframes = 0.35
			world.xuanfeng_strike(self, sd * dm)
		"shunbu":
			var target: Node = world.nearest_enemy(global_position)
			if target:
				Fx.ghost(puppet, Theme2.JADE)
				global_position = target.global_position + Vector2(-target.facing * 60, 0)
				facing = signf(target.global_position.x - global_position.x)
				iframes = 0.3
				Fx.burst(global_position + Vector2(0, -40), Theme2.JADE, 12, 240, 3, 0.4, 200)
				var res: Dictionary = target.take_hit(24 * sd * dm, 18 * Game.stats["posture"], facing, 0, "shunbu")
				if res["result"] != "blocked":
					Fx.dmg_num(target.global_position + Vector2(0, -70), int(res["dmg"]), "crit")
					Fx.hitstop(0.07)
					Game.add_hit(res["dmg"], "shunbu")
					Game.add_qi(3)
					if Game.stats["bleed"] > 0:
						target.apply_bleed(Game.stats["bleed"])
				Snd.play("hit_heavy")
		"duwu":
			world.spawn_poison(global_position + Vector2(facing * 80, 0), sd * dm)
			Fx.burst(global_position + Vector2(facing * 80, -20), Theme2.PLUM, 16, 160, 4, 0.6, -50)
		"luolei":
			world.luolei_strike(self, sd * dm)

func _st_hurt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 900 * delta)
	if state_t >= 0.3:
		state = "move"
		state_t = 0

func take_damage(dmg: float, from_dir: float, unparryable := false) -> void:
	if dead or iframes > 0:
		return
	if state == "attack" and atk["kind"] == "heavy" and Game.stats["heavy_armor"] and state_t < atk["a0"]:
		Fx.burst(global_position + Vector2(0, -50), Theme2.EMBER, 6, 140, 2.0, 0.3, 300)
		Snd.play("block")
		return
	var final: float = dmg * float(Game.stats["damage_taken"])
	Game.hp -= final
	Game.on_player_hurt()
	_parry_streak = 0
	_air_route = 0
	iframes = 0.55
	state = "hurt"
	state_t = 0
	puppet.trail_on = false
	puppet.play("hurt", 1.0 / 0.3, false)
	puppet.flash = 1.0
	velocity = Vector2(from_dir * 240, -180)
	Fx.hitstop(0.06)
	Fx.shake(0.4)
	Fx.flash(Color(0.7, 0.1, 0.05, 0.25), 0.25)
	Fx.dmg_num(global_position + Vector2(0, -96), int(final), "player_hurt")
	Fx.burst(global_position + Vector2(0, -50), Theme2.BLOOD, 10, 220, 3.0, 0.4, 500)
	Snd.play("hurt")
	if Game.hp <= 0:
		Game.hp = 0
		_die()

func _die() -> void:
	dead = true
	state = "dead"
	puppet.play("dead", 1.0 / 0.5, false)
	Snd.play("defeat")
	Fx.slowmo(0.35, 0.8)
	died.emit()

func _on_land() -> void:
	if velocity.y > 500:
		Fx.burst(global_position, Color(0.7, 0.68, 0.6, 0.4), 6, 110, 2.0, 0.3, 300)
		Snd.play("land")
	if state == "move":
		puppet.play("land", 1.0 / 0.16, false)

func _update_anim(axis: float) -> void:
	if state != "move":
		return
	if not is_on_floor():
		puppet.play("jump" if velocity.y < 0 else "fall", 1.0, false)
	elif absf(velocity.x) > 40:
		puppet.play("run", maxf(0.8, absf(velocity.x) / RUN_SPEED))
	else:
		puppet.play("idle")