class_name Enemy
extends CharacterBody2D
## 敌人基类：AI状态机 / 架势条 / 霸体格挡 / 预警 / 流血

signal killed(e: Enemy)

const GRAV := 1800.0

var type := "bandit"
var cfg := {}
var hp := 30.0
var max_hp := 30.0
var posture := 0.0
var posture_max := 30.0
var posture_idle := 0.0
var radius := 16.0
var facing := -1
var state := "spawn"
var state_t := 0.0
var dead := false
var puppet: Puppet
var world: Node = null
var player: Node = null
var move: Dictionary = {}
var move_hit := 0
var bleed_stacks := 0
var bleed_t := 0.0
var bleed_tick := 0.0
var flash_red := 0.0
var attack_cd := 1.0
var phase := 1
var _charge_dir := 1
var _ghost_t := 0.0
var _tp_target := Vector2.ZERO
var _summon_done := false
var juggled := false

const TYPES := {
	"bandit": {"hp": 30, "post": 30, "speed": 150, "radius": 16, "weapon": "sword", "robe": "3a3f4a", "trim": "8e2f22", "scarf": "d96a3a", "scale": 1.0,
		"moves": [{"id": "slash2", "kind": "melee", "windup": 0.45, "active": 0.14, "recover": 0.7, "dmg": 9, "range": 78, "parryable": true, "anim": "atk_l1", "hits": 2}]},
	"dart": {"hp": 24, "post": 20, "speed": 130, "radius": 15, "weapon": "fist", "robe": "4a4436", "trim": "9a8a55", "scarf": "d9c441", "scale": 0.95, "hat": "bamboo",
		"moves": [{"id": "throw", "kind": "shoot", "windup": 0.5, "active": 0.1, "recover": 0.9, "dmg": 7, "range": 999, "parryable": true, "anim": "atk_throw", "proj": "dart"}], "ranged": true},
	"spear": {"hp": 45, "post": 45, "speed": 120, "radius": 17, "weapon": "spear", "robe": "33404a", "trim": "5a7a8a", "scarf": "5a9ad9", "scale": 1.05,
		"moves": [
			{"id": "thrust", "kind": "melee", "windup": 0.6, "active": 0.16, "recover": 0.8, "dmg": 14, "range": 150, "parryable": true, "anim": "atk_thrust"},
			{"id": "sweep", "kind": "melee", "windup": 0.7, "active": 0.18, "recover": 1.0, "dmg": 12, "range": 115, "parryable": false, "anim": "atk_sweep"}],
		"guard": true},
	"brute": {"hp": 90, "post": 80, "speed": 90, "radius": 22, "weapon": "fist", "robe": "4a3a30", "trim": "b06a2a", "scarf": "e07b39", "scale": 1.35, "bulk": 1.5,
		"moves": [
			{"id": "slam", "kind": "slam", "windup": 0.85, "active": 0.2, "recover": 1.2, "dmg": 20, "range": 125, "parryable": false, "anim": "atk_sweep"},
			{"id": "charge", "kind": "charge", "windup": 0.7, "active": 0.55, "recover": 1.1, "dmg": 16, "range": 60, "parryable": false, "anim": "atk_thrust"}],
		"armor": true},
	"puppet": {"hp": 16, "post": 12, "speed": 210, "radius": 13, "weapon": "fist", "robe": "16181f", "trim": "3a3f4c", "scarf": "9b59b6", "scale": 0.85,
		"moves": [{"id": "claw", "kind": "melee", "windup": 0.32, "active": 0.12, "recover": 0.5, "dmg": 6, "range": 62, "parryable": true, "anim": "atk_claw"}]},
	"archer": {"hp": 26, "post": 22, "speed": 145, "radius": 15, "weapon": "bow", "robe": "3a4a30", "trim": "8ab04a", "scarf": "a8d94a", "scale": 0.98,
		"moves": [
			{"id": "arrow", "kind": "shoot", "windup": 0.55, "active": 0.1, "recover": 0.8, "dmg": 9, "range": 999, "parryable": true, "anim": "atk_throw", "proj": "arrow"},
			{"id": "volley", "kind": "fan", "windup": 0.7, "active": 0.1, "recover": 1.1, "dmg": 7, "range": 999, "parryable": true, "anim": "atk_throw", "proj": "arrow", "count": 3}], "ranged": true},
	"assassin": {"hp": 32, "post": 28, "speed": 270, "radius": 15, "weapon": "dual", "robe": "2a2438", "trim": "b04ad9", "scarf": "d94ab0", "scale": 0.96,
		"moves": [
			{"id": "tp", "kind": "teleport", "windup": 0.4, "active": 0.16, "recover": 0.7, "dmg": 15, "range": 80, "parryable": false, "anim": "atk_l3"},
			{"id": "cross", "kind": "melee", "windup": 0.34, "active": 0.26, "recover": 0.6, "dmg": 9, "range": 82, "parryable": true, "anim": "atk_l2", "hits": 2, "advance": 160}]},
	"shield": {"hp": 75, "post": 75, "speed": 95, "radius": 20, "weapon": "sword", "robe": "3a4550", "trim": "7a9ab0", "scarf": "9ac0d9", "scale": 1.12, "bulk": 1.2, "shield": true,
		"moves": [
			{"id": "bash", "kind": "melee", "windup": 0.6, "active": 0.16, "recover": 0.9, "dmg": 13, "range": 95, "parryable": true, "anim": "atk_thrust"},
			{"id": "rush", "kind": "charge", "windup": 0.7, "active": 0.5, "recover": 1.1, "dmg": 16, "range": 60, "parryable": false, "anim": "atk_thrust", "speed": 380}],
		"guard": true},
	"sorcerer": {"hp": 38, "post": 32, "speed": 100, "radius": 16, "weapon": "brush", "robe": "3a2a40", "trim": "9b59b6", "scarf": "c84ad9", "scale": 1.0,
		"moves": [
			{"id": "bolt", "kind": "shoot", "windup": 0.6, "active": 0.1, "recover": 0.9, "dmg": 11, "range": 999, "parryable": true, "anim": "boss_cast", "proj": "inkbolt"},
			{"id": "eruption", "kind": "eruption", "windup": 0.6, "active": 0.1, "recover": 1.2, "dmg": 16, "range": 0, "parryable": false, "anim": "boss_cast"}], "ranged": true},
	"shenshuang": {"hp": 220, "post": 90, "speed": 240, "radius": 17, "weapon": "sword", "robe": "ddd8ca", "trim": "8a9aaa", "scarf": "aebac4", "scale": 1.08, "elite": true,
		"moves": [
			{"id": "combo3", "kind": "melee", "windup": 0.4, "active": 0.5, "recover": 0.8, "dmg": 10, "range": 92, "parryable": true, "anim": "atk_l3", "hits": 3, "advance": 260},
			{"id": "iai", "kind": "charge", "windup": 0.55, "active": 0.4, "recover": 0.9, "dmg": 18, "range": 70, "parryable": false, "anim": "atk_l5", "speed": 900},
			{"id": "wave", "kind": "shoot", "windup": 0.5, "active": 0.1, "recover": 0.7, "dmg": 12, "range": 999, "parryable": true, "anim": "atk_l1", "proj": "swordwave"}]},
	"lvqi": {"hp": 260, "post": 100, "speed": 230, "radius": 16, "weapon": "dual", "robe": "26333f", "trim": "5fbf7f", "scarf": "7fe0a0", "scale": 1.0, "elite": true,
		"moves": [
			{"id": "cross", "kind": "melee", "windup": 0.38, "active": 0.3, "recover": 0.7, "dmg": 11, "range": 86, "parryable": true, "anim": "atk_l2", "hits": 2, "advance": 180},
			{"id": "tp", "kind": "teleport", "windup": 0.45, "active": 0.16, "recover": 0.8, "dmg": 16, "range": 80, "parryable": false, "anim": "atk_l3"},
			{"id": "fan", "kind": "fan", "windup": 0.5, "active": 0.1, "recover": 0.8, "dmg": 8, "range": 999, "parryable": true, "anim": "atk_throw", "proj": "kunai"}]},
	"judge": {"hp": 240, "post": 95, "speed": 115, "radius": 24, "weapon": "brush", "robe": "2a2a30", "trim": "d9a441", "scarf": "d9a441", "scale": 1.5, "bulk": 1.4, "hat": "crown", "elite": true, "armor": true,
		"moves": [
			{"id": "sweep", "kind": "melee", "windup": 0.7, "active": 0.22, "recover": 0.9, "dmg": 18, "range": 150, "parryable": true, "anim": "atk_sweep"},
			{"id": "slam", "kind": "slam", "windup": 0.85, "active": 0.2, "recover": 1.1, "dmg": 20, "range": 135, "parryable": false, "anim": "atk_sweep"},
			{"id": "rush", "kind": "charge", "windup": 0.6, "active": 0.5, "recover": 1.0, "dmg": 16, "range": 70, "parryable": false, "anim": "atk_thrust", "speed": 420}]},
	"mowuya": {"hp": 560, "post": 150, "speed": 130, "radius": 26, "weapon": "brush", "robe": "1c1e28", "trim": "c8321e", "scarf": "c8321e", "scale": 1.8, "bulk": 1.3, "hat": "crown", "boss": true,
		"moves": [
			{"id": "sweep", "kind": "melee", "windup": 0.75, "active": 0.24, "recover": 1.0, "dmg": 22, "range": 175, "parryable": false, "anim": "atk_sweep"},
			{"id": "blobs", "kind": "fan", "windup": 0.6, "active": 0.1, "recover": 0.9, "dmg": 12, "range": 999, "parryable": true, "anim": "boss_cast", "proj": "inkblob", "count": 3},
			{"id": "summon", "kind": "summon", "windup": 0.8, "active": 0.1, "recover": 1.2, "dmg": 0, "range": 0, "parryable": false, "anim": "boss_cast"},
			{"id": "slam", "kind": "slam", "windup": 0.9, "active": 0.22, "recover": 1.3, "dmg": 24, "range": 150, "parryable": false, "anim": "atk_sweep"},
			{"id": "charge", "kind": "charge", "windup": 0.7, "active": 0.7, "recover": 1.2, "dmg": 20, "range": 80, "parryable": false, "anim": "atk_thrust", "speed": 760},
			{"id": "eruption", "kind": "eruption", "windup": 0.5, "active": 0.1, "recover": 1.0, "dmg": 18, "range": 0, "parryable": false, "anim": "boss_cast"},
			{"id": "rain", "kind": "rain", "windup": 0.7, "active": 0.1, "recover": 1.2, "dmg": 10, "range": 0, "parryable": false, "anim": "boss_cast"}]},
}

func setup(t: String, w: Node, p: Node) -> void:
	type = t
	cfg = TYPES[t]
	world = w
	player = p
	hp = cfg["hp"]
	max_hp = hp
	posture_max = cfg["post"]
	radius = cfg["radius"]
	collision_layer = 4
	collision_mask = 1
	var shape := RectangleShape2D.new()
	shape.size = Vector2(radius * 1.6, 76 * cfg.get("scale", 1.0))
	var cs := CollisionShape2D.new()
	cs.shape = shape
	cs.position = Vector2(0, -38 * cfg.get("scale", 1.0))
	add_child(cs)
	puppet = Puppet.new()
	var rc := Color(cfg["robe"])
	var tmod := Color(rc.r / 0.92, rc.g / 0.90, rc.b / 0.82, 1.0).lightened(0.32)
	puppet.setup({"robe": Color(cfg["robe"]), "trim": Color(cfg["trim"]), "scarf": Color(cfg["scarf"]), "weapon": cfg["weapon"], "scale": cfg.get("scale", 1.0), "bulk": cfg.get("bulk", 1.0), "hat": cfg.get("hat", "none"), "blade": Color("efe9d8"), "tex_mod": tmod})
	add_child(puppet)
	puppet.play("stagger", 1.0)
	z_index = 5

func _physics_process(delta: float) -> void:
	if Fx.hitstop_left > 0.0:
		return
	state_t += delta
	flash_red = maxf(0, flash_red - delta * 3)
	if dead:
		velocity.x = move_toward(velocity.x, 0, 600 * delta)
		velocity.y += GRAV * delta
		move_and_slide()
		return
	_bleed_process(delta)
	if state != "broken" and posture > 0:
		posture_idle += delta
		if posture_idle > 2.5:
			var decay := 8.0 * (0.5 if Game.stats.get("posture_decay_slow", false) else 1.0)
			posture = maxf(0, posture - decay * delta)
	attack_cd = maxf(0, attack_cd - delta)
	match state:
		"spawn":
			if state_t > 0.45:
				state = "idle"
				state_t = 0
				puppet.alpha = 1.0
		"idle", "chase": _ai_chase(delta)
		"windup": _st_windup(delta)
		"attack": _st_attack(delta)
		"recover":
			velocity.x = move_toward(velocity.x, 0, 800 * delta)
			if state_t > move.get("recover", 0.6):
				state = "idle"
				state_t = 0
				attack_cd = randf_range(0.3, 0.9) * (0.6 if phase >= 3 else 1.0)
		"hurt":
			velocity.x = move_toward(velocity.x, 0, 700 * delta)
			if juggled:
				if is_on_floor() and state_t > 0.15:
					juggled = false
					state = "idle"
					state_t = 0
			elif state_t > 0.22:
				state = "idle"
				state_t = 0
		"stagger":
			velocity.x = move_toward(velocity.x, 0, 600 * delta)
			if state_t > 1.2:
				state = "idle"
				state_t = 0
		"broken":
			velocity.x = move_toward(velocity.x, 0, 600 * delta)
			if state_t > Game.stats["broken_dur"]:
				state = "idle"
				state_t = 0
				posture = 0
		"vanish":
			if state_t > 0.3:
				global_position = _tp_target
				state = "windup"
				state_t = 0.25
				puppet.alpha = 1.0
				Fx.burst(global_position + Vector2(0, -40), Color(cfg["scarf"]), 10, 200, 3, 0.35, 200)
	if state != "attack" or move.get("kind", "") != "charge":
		velocity.y += GRAV * delta
	move_and_slide()
	_separate()
	if player and not dead and state in ["idle", "chase", "windup"]:
		facing = signf(player.global_position.x - global_position.x) if absf(player.global_position.x - global_position.x) > 6 else facing
	puppet.facing = facing
	puppet.vel_local = Vector2(velocity.x * facing, velocity.y)
	puppet.sway = clampf(-velocity.x * facing * 0.02, -6, 10)
	_update_anim()

func _separate() -> void:
	if world == null:
		return
	for e in world.get_enemies():
		if e == self or e.dead:
			continue
		var d: float = global_position.x - e.global_position.x
		var min_d: float = radius + e.radius + 6
		if absf(d) < min_d and absf(global_position.y - e.global_position.y) < 60:
			var push: float = (min_d - absf(d)) * 0.5
			position.x += signf(d) * maxf(push, 1.5)

func _bleed_process(delta: float) -> void:
	if bleed_stacks <= 0:
		return
	bleed_t -= delta
	bleed_tick -= delta
	if bleed_tick <= 0:
		bleed_tick = 1.0
		var dmg: float = 3.0 * bleed_stacks * float(Game.stats["bleed_power"])
		hp -= dmg
		Fx.dmg_num(global_position + Vector2(randf_range(-10, 10), -80), int(dmg), "posture")
		Fx.burst(global_position + Vector2(0, -40), Theme2.PLUM, 3, 80, 2.0, 0.3, 300)
		if hp <= 0:
			die()
	if bleed_t <= 0:
		bleed_stacks = 0

func apply_bleed(stacks: int) -> void:
	bleed_stacks = mini(bleed_stacks + stacks, 5)
	bleed_t = 3.0

func take_hit(dmg: float, post: float, dir: float, launch: float, kind: String) -> Dictionary:
	if dead:
		return {"result": "dead", "dmg": 0}
	posture_idle = 0
	var blocking: bool = cfg.get("guard", false) and state in ["idle", "chase", "guard"] and kind in ["l1", "l2", "l3", "l4", "air1", "air2", "dashslash"] and dir != facing and state != "broken"
	if blocking:
		posture += post * 0.35
		_check_break()
		return {"result": "blocked", "dmg": 0}
	var mult := 1.0
	if state == "broken":
		mult = 1.5
	var executed := false
	if state == "broken" and kind in ["heavy", "l5", "riposte"]:
		dmg += 30
		executed = true
	var final := dmg * mult
	hp -= final
	posture += post
	puppet.flash = 1.0
	if not cfg.get("armor", false) or state == "broken":
		velocity.x = dir * 185
		if launch < 0:
			velocity.y = launch
			juggled = true
		elif kind in ["heavy", "l5", "l3", "riposte", "plunge"]:
			velocity.y = -120
		if state != "broken":
			state = "hurt"
			state_t = 0
			puppet.play("hurt", 1.0 / 0.22, false)
	_check_break()
	if hp <= 0:
		die()
		if executed:
			return {"result": "executed", "dmg": final}
	return {"result": "executed" if executed else ("armor" if cfg.get("armor", false) else "hit"), "dmg": final}

func _check_break() -> void:
	if posture >= posture_max and state != "broken" and not dead:
		posture = posture_max
		state = "broken"
		state_t = 0
		juggled = false
		puppet.play("stagger", 1.0)
		Fx.world_stamp(global_position + Vector2(0, -110), "破", 42, Theme2.SKY)
		Fx.ring(global_position + Vector2(0, -40), Theme2.SKY, 10, 80, 0.3, 3)
		Snd.play("break")
		if Game.stats["posture_break_wave"] and world:
			world.player_burst(global_position + Vector2(0, -40), 120, 12 * Game.stats["dmg"], 10)

func on_parried() -> void:
	state = "stagger"
	state_t = 0
	posture += 25
	puppet.play("stagger", 1.0)
	velocity.x = -facing * 160
	_check_break()

func die() -> void:
	if dead:
		return
	dead = true
	state = "dead"
	Game.enemy_killed()
	Game.add_qi(4)
	puppet.play("dead", 1.0 / 0.5, false)
	Fx.burst(global_position + Vector2(0, -40), Color(0.07, 0.07, 0.1, 0.95), 18, 260, 4.0, 0.55, 500)
	Fx.burst(global_position + Vector2(0, -40), Color(cfg["trim"]), 8, 200, 2.5, 0.4, 400)
	Snd.play("die")
	if cfg.get("boss", false):
		Fx.slowmo(0.25, 1.4)
		Fx.shake(0.9)
		Fx.flash(Color(0.9, 0.85, 0.7, 0.4), 0.6)
		Fx.burst(global_position + Vector2(0, -80), Color(0.07, 0.07, 0.1, 0.95), 60, 420, 6.0, 1.0, 300)
		Fx.ring(global_position + Vector2(0, -60), Theme2.PAPER, 20, 320, 0.9, 6)
		Fx.world_stamp(global_position + Vector2(0, -180), "诛", 80, Theme2.VERMILION)
		Snd.play("bossdie")
	elif cfg.get("elite", false):
		Fx.slowmo(0.35, 0.7)
		Fx.shake(0.6)
		Fx.world_stamp(global_position + Vector2(0, -130), "胜", 54, Theme2.GOLD)
		Snd.play("break")
	if bleed_stacks > 0:
		if Game.stats["bleed_explode"]:
			Fx.ring(global_position + Vector2(0, -40), Theme2.PLUM, 10, 100, 0.3, 4)
			if world:
				world.enemy_burst(global_position + Vector2(0, -40), 100, 10)
		if Game.stats["bleed_spread"] and world:
			for e in world.get_enemies():
				if e != self and not e.dead and e.global_position.distance_to(global_position) < 160:
					e.apply_bleed(bleed_stacks)
	killed.emit(self)
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(puppet, "alpha", 0.0, 0.4)
	tw.tween_callback(queue_free)

# ================= AI =================
var _last_move_id := ""
var _phase_prev := 1

func _ai_chase(delta: float) -> void:
	if player == null or player.dead:
		velocity.x = move_toward(velocity.x, 0, 600 * delta)
		return
	# 阶段切换
	if cfg.get("boss", false):
		var np := 1
		if hp < max_hp * 0.33: np = 3
		elif hp < max_hp * 0.66: np = 2
		if np > phase:
			phase = np
			state = "stagger"
			state_t = 0.3
			Fx.shake(0.6)
			Fx.burst(global_position + Vector2(0, -80), Theme2.VERMILION, 24, 340, 4.5, 0.6, 300)
			Fx.world_stamp(global_position + Vector2(0, -170), "怒", 50, Theme2.VERMILION)
			Snd.play("roar")
			return
	elif cfg.get("elite", false) and hp < max_hp * 0.5:
		phase = 2
	var dx: float = player.global_position.x - global_position.x
	var dist := absf(dx)
	var spd: float = cfg["speed"] * (1.15 if phase >= 2 else 1.0)
	if cfg.get("ranged", false):
		if dist < 230:
			velocity.x = -signf(dx) * spd
		elif dist > 430:
			velocity.x = signf(dx) * spd
		else:
			velocity.x = move_toward(velocity.x, 0, 800 * delta)
		if attack_cd <= 0 and dist < 560 and state_t > 0.25:
			_begin_move(cfg["moves"][0])
			return
	else:
		var trig := 90.0
		if attack_cd <= 0:
			var m := _choose_move(dist)
			if not m.is_empty():
				_begin_move(m)
				return
		if dist > trig:
			velocity.x = signf(dx) * spd
		else:
			velocity.x = move_toward(velocity.x, 0, 900 * delta)
	state = "chase" if absf(velocity.x) > 20 else "idle"

func _choose_move(dist: float) -> Dictionary:
	var opts: Array = []
	for m in cfg["moves"]:
		var k: String = m["kind"]
		if k == "melee" and dist > m["range"] + 60:
			continue
		if k in ["shoot", "fan"] and dist < 100:
			continue
		if k == "summon":
			if phase < 1 or world.count_type("puppet") >= 2:
				continue
		if k == "eruption" and phase < 2:
			continue
		if k == "rain" and phase < 3:
			continue
		if k == "charge" and cfg.get("boss", false) and phase < 2:
			continue
		if m["id"] == _last_move_id:
			continue
		opts.append(m)
	if opts.is_empty():
		for m in cfg["moves"]:
			if m["kind"] == "melee" and dist < m["range"] + 60:
				return m
		return {}
	return opts[randi() % opts.size()]

func _begin_move(m: Dictionary) -> void:
	move = m.duplicate()
	_last_move_id = m["id"]
	state = "windup"
	state_t = 0
	move_hit = false
	_summon_done = false
	velocity.x = 0
	var ws := 1.0
	if cfg.get("elite", false) and phase >= 2:
		ws = 0.72
	if cfg.get("boss", false) and phase >= 3:
		ws = 0.65
	move["_ws"] = ws
	puppet.play(m["anim"], 1.0 / (m["windup"] * ws + m["active"]), false)
	if m["kind"] == "charge":
		_charge_dir = facing

func _st_windup(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0, 1200 * delta)
	var ws: float = move.get("_ws", 1.0)
	if move["kind"] != "charge" and move["kind"] != "teleport":
		facing = signf(player.global_position.x - global_position.x) if player else facing
	if state_t >= move["windup"] * ws:
		state = "attack"
		state_t = 0
		_move_start()

func _move_start() -> void:
	var k: String = move["kind"]
	var pos := global_position
	match k:
		"shoot":
			_shoot(move.get("proj", "dart"), 1)
		"fan":
			_shoot(move.get("proj", "kunai"), move.get("count", 3))
		"charge":
			velocity.x = _charge_dir * move.get("speed", 420)
			Snd.play("dash")
			Fx.ghost(puppet)
		"teleport":
			_tp_target = player.global_position + Vector2(-player.facing * 74, 0)
			_tp_target.x = clampf(_tp_target.x, world.bounds.x + 40, world.bounds.y - 40)
			state = "vanish"
			state_t = 0
			puppet.alpha = 0.0
			Fx.burst(pos + Vector2(0, -40), Color(cfg["scarf"]), 12, 220, 3, 0.4, 100)
			Snd.play("dash")
		"slam":
			Fx.shake(0.45)
			Fx.ring(pos, Theme2.VERMILION, 10, move["range"], 0.3, 4)
			Fx.burst(pos, Color(0.1, 0.1, 0.12, 0.9), 14, 280, 3.5, 0.45, 500)
			Snd.play("hit_heavy")
			world.spawn_projectile({"pos": pos + Vector2(40, -10), "dir": Vector2(1, 0), "speed": 380, "dmg": move["dmg"] * 0.6, "kind": "shockwave", "from_player": false, "life": 0.5})
			world.spawn_projectile({"pos": pos + Vector2(-40, -10), "dir": Vector2(-1, 0), "speed": 380, "dmg": move["dmg"] * 0.6, "kind": "shockwave", "from_player": false, "life": 0.5})
		"summon":
			for off in [-180.0, 180.0]:
				var sx := clampf(pos.x + off, world.bounds.x + 50, world.bounds.y - 50)
				world.spawn_enemy("puppet", Vector2(sx, pos.y))
			Fx.burst(pos + Vector2(0, -60), Color(0.1, 0.1, 0.14, 0.9), 16, 240, 4, 0.5, 200)
		"eruption":
			var px: float = player.global_position.x
			for off in [0.0, -150.0, 150.0]:
				world.spawn_zone(Vector2(clampf(px + off, world.bounds.x + 40, world.bounds.y - 40), pos.y), 0.85, move["dmg"], 60.0)
		"rain":
			for i in 8:
				var rx := randf_range(world.bounds.x + 60, world.bounds.y - 60)
				world.spawn_projectile({"pos": Vector2(rx, pos.y - 560), "dir": Vector2(0, 1), "speed": 430, "dmg": move["dmg"], "kind": "inkfall", "from_player": false, "life": 2.2})

func _shoot(proj_kind: String, count: int) -> void:
	var origin := global_position + Vector2(facing * 30, -52 * cfg.get("scale", 1.0))
	var base_dir := Vector2(facing, 0)
	if player:
		base_dir = (player.global_position + Vector2(0, -44) - origin).normalized()
	for i in count:
		var ang := (i - (count - 1) * 0.5) * 0.22
		var spd := 480.0
		if proj_kind == "arrow": spd = 620.0
		elif proj_kind == "inkbolt": spd = 400.0
		elif proj_kind != "dart": spd = 420.0
		world.spawn_projectile({"pos": origin, "dir": base_dir.rotated(ang), "speed": spd, "dmg": move["dmg"], "kind": proj_kind, "from_player": false, "parryable": move.get("parryable", true)})
	Snd.play("throw")

func _st_attack(delta: float) -> void:
	var k: String = move["kind"]
	var active: float = move["active"]
	if k == "charge":
		velocity.x = _charge_dir * move.get("speed", 420)
		_ghost_t += delta
		if _ghost_t > 0.07:
			_ghost_t = 0
			Fx.ghost(puppet)
	if k == "melee" or k == "charge" or k == "slam":
		var hits: int = move.get("hits", 1)
		var interval := active / hits
		var hit_idx := int(state_t / interval)
		if hit_idx >= move_hit and player and not player.dead:
			var dx: float = player.global_position.x - global_position.x
			var dy: float = absf(player.global_position.y - global_position.y)
			if absf(dx) < move["range"] + 16 and dy < 95 and (dx * facing > -20 or k == "slam"):
				move_hit = hit_idx + 1
				if k == "melee" and move.get("advance", 0) > 0:
					velocity.x = facing * move["advance"]
				_try_hit_player()
		if k == "melee" and move.get("advance", 0) > 0:
			velocity.x = move_toward(velocity.x, 0, 600 * delta)
	if state_t >= active:
		state = "recover"
		state_t = 0
		velocity.x *= 0.3

func _try_hit_player() -> void:
	if move.get("parryable", false):
		if player.try_parry(self, move["dmg"]):
			return
	player.take_damage(move["dmg"], facing, not move.get("parryable", false))

func _update_anim() -> void:
	match state:
		"idle": puppet.play("idle")
		"chase": puppet.play("run", maxf(0.7, absf(velocity.x) / maxf(cfg["speed"], 1)))
		"recover": puppet.play("idle")
		"broken": puppet.play("stagger")
		"stagger": puppet.play("stagger")
		"spawn":
			puppet.alpha = minf(1.0, state_t / 0.4)

func _draw() -> void:
	var sc: float = cfg.get("scale", 1.0)
	# 影子 + 类型色光环（提升辨识度）
	draw_circle(Vector2(0, 2), radius * 1.1, Color(0, 0, 0, 0.35))
	var tc := Color(cfg["trim"])
	draw_circle(Vector2(0, 2), radius * 1.4, Color(tc.r, tc.g, tc.b, 0.16))
	# 精英/Boss 气场
	if cfg.get("elite", false) or cfg.get("boss", false):
		var ac := Color(cfg["trim"])
		ac.a = 0.22 + sin(state_t * 3) * 0.06
		draw_arc(Vector2(0, -40 * sc), radius * 2.2, 0, TAU, 28, ac, 2.0)
	if dead:
		return
	var head_y := -96 * sc
	# 预警
	if state == "windup":
		var ws: float = move.get("_ws", 1.0)
		var t := clampf(state_t / (move["windup"] * ws), 0, 1)
		var col: Color = Theme2.GOLD if move.get("parryable", false) else Theme2.VERMILION
		var pulse := 0.6 + sin(state_t * 26) * 0.4
		var c := col
		c.a = pulse
		draw_arc(Vector2(0, head_y - 12), 12, -PI * 0.5, -PI * 0.5 + TAU * t, 16, c, 3.0)
		if move["kind"] in ["charge", "teleport", "slam"]:
			var rc := Theme2.VERMILION
			rc.a = 0.25 + pulse * 0.2
			draw_line(Vector2(0, -4), Vector2(facing * move.get("range", 300) * 1.6, -4), rc, 3.0)
	# 架势条
	if posture > 0.5 or cfg.get("elite", false) or cfg.get("boss", false):
		var w := 52 * sc
		Theme2.ink_bar(self, Rect2(-w * 0.5, head_y, w, 5), posture / posture_max, Theme2.SKY, Color(0, 0, 0, 0.5), 13)
	# 精英血条
	if cfg.get("elite", false):
		var w := 60 * sc
		Theme2.ink_bar(self, Rect2(-w * 0.5, head_y - 9, w, 5), hp / max_hp, Theme2.VERMILION, Color(0, 0, 0, 0.5), 17)
	# 破绽提示
	if state == "broken":
		var pulse := 0.5 + sin(state_t * 8) * 0.5
		var c := Theme2.GOLD
		c.a = 0.4 + pulse * 0.4
		draw_arc(Vector2(0, -4), radius * 1.6, 0, TAU, 20, c, 2.0)
		Theme2.body_text(self, Vector2(-32, head_y - 18), "重击处决", 13, Theme2.GOLD)
	# 流血
	if bleed_stacks > 0:
		for i in bleed_stacks:
			draw_circle(Vector2(-14 + i * 7, head_y + 12), 2.5, Theme2.PLUM)