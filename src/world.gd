class_name World
extends Node2D
## 房间：地形 / 敌人波次 / 镜头 / 背景

signal room_cleared

const FLOOR_Y := 600.0

var plan := {}
var bounds := Vector2(40, 1460)
var floor_y := FLOOR_Y
var player: Player
var enemies: Array[Enemy] = []
var cam: Camera2D
var bg: Node2D
var _pending: Array = []
var lanterns: Array = []
var _cleared := false
var _cam_x := 0.0

func _ready() -> void:
	plan = Game.ROOM_PLAN[Game.room_idx]
	bounds = Vector2(40, plan["width"] - 40)
	_build_terrain()
	bg = preload("res://src/bg.gd").new()
	bg.setup(plan["chapter"], plan["width"], self)
	add_child(bg)
	player = Player.new()
	player.world = self
	player.position = Vector2(140, FLOOR_Y)
	add_child(player)
	player.died.connect(_on_player_died)
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 7.0
	cam.limit_left = 0
	cam.limit_right = plan["width"]
	cam.limit_top = -300
	cam.limit_bottom = 760
	add_child(cam)
	cam.make_current()
	_pending = plan["enemies"].duplicate()
	_spawn_wave()
	if plan["kind"] == "fight":
		var rng := RandomNumberGenerator.new()
		rng.seed = plan["width"] + 7
		for i in 3:
			var lx := rng.randf_range(bounds.x + 200, bounds.y - 100)
			var ly := rng.randf_range(360, 470)
			var l := Node2D.new()
			l.set_script(preload("res://src/fx_lantern.gd"))
			l.position = Vector2(lx, ly)
			add_child(l)
			l.setup(self)
			lanterns.append(l)
	Fx.bind_world(self)

func _build_terrain() -> void:
	var w: int = plan["width"]
	var ground := StaticBody2D.new()
	ground.collision_layer = 1
	var gs := RectangleShape2D.new()
	gs.size = Vector2(w + 200, 80)
	var gc := CollisionShape2D.new()
	gc.shape = gs
	gc.position = Vector2(w * 0.5, FLOOR_Y + 40)
	ground.add_child(gc)
	add_child(ground)
	for wx in [-30.0, w + 30.0]:
		var wall := StaticBody2D.new()
		wall.collision_layer = 1
		var ws := RectangleShape2D.new()
		ws.size = Vector2(40, 1200)
		var wc := CollisionShape2D.new()
		wc.shape = ws
		wc.position = Vector2(wx, FLOOR_Y - 500)
		wall.add_child(wc)
		add_child(wall)
	for p in plan.get("plats", []):
		var pb := StaticBody2D.new()
		pb.collision_layer = 1
		var ps := RectangleShape2D.new()
		ps.size = Vector2(p[2], 14)
		var pc := CollisionShape2D.new()
		pc.shape = ps
		pc.one_way_collision = true
		pc.position = Vector2(p[0] + p[2] * 0.5, p[1])
		pb.add_child(pc)
		add_child(pb)

func _spawn_wave() -> void:
	var group: Array = _pending
	if _pending.size() > 3:
		group = _pending.slice(0, ceili(_pending.size() * 0.5))
		_pending = _pending.slice(ceili(_pending.size() * 0.5))
	else:
		_pending = []
	var n := group.size()
	for i in n:
		var t: float = (float(i) + 1) / (n + 1)
		var x := lerpf(bounds.x + 320, bounds.y - 80, t)
		spawn_enemy(group[i], Vector2(x, FLOOR_Y - 4))

func spawn_enemy(type: String, pos: Vector2) -> Enemy:
	var e := Enemy.new()
	e.setup(type, self, player)
	e.position = pos
	add_child(e)
	enemies.append(e)
	e.killed.connect(_on_enemy_killed)
	Fx.burst(pos + Vector2(0, -40), Color(0.08, 0.08, 0.1, 0.8), 12, 200, 3.5, 0.45, 300)
	return e

func _on_enemy_killed(_e: Enemy) -> void:
	_check_clear()

func _check_clear() -> void:
	if _cleared:
		return
	for e in get_enemies():
		if not e.dead:
			return
	if not _pending.is_empty():
		get_tree().create_timer(0.7).timeout.connect(_spawn_wave)
		return
	_cleared = true
	get_tree().create_timer(0.9).timeout.connect(func(): room_cleared.emit())

func _on_player_died() -> void:
	pass

func get_enemies() -> Array[Enemy]:
	var out: Array[Enemy] = []
	for e in enemies:
		if is_instance_valid(e):
			out.append(e)
	return out

func count_type(t: String) -> int:
	var n := 0
	for e in get_enemies():
		if e.type == t and not e.dead:
			n += 1
	return n

func spawn_projectile(d: Dictionary) -> void:
	var p := Projectile.new()
	add_child(p)
	p.setup(d, self)

func spawn_zone(pos: Vector2, delay: float, dmg: float, radius: float) -> void:
	var z := Node2D.new()
	z.set_script(preload("res://src/fx_zone.gd"))
	z.position = pos
	add_child(z)
	z.setup(delay, dmg, radius, self)

func player_burst(pos: Vector2, radius: float, dmg: float, post := 8.0) -> void:
	for e in get_enemies():
		if e.dead:
			continue
		if e.global_position.distance_to(pos) < radius + e.radius:
			var res: Dictionary = e.take_hit(dmg, post, signf(e.global_position.x - pos.x), 0, "burst")
			if res["result"] != "blocked":
				Fx.dmg_num(e.global_position + Vector2(0, -70), int(res["dmg"]), "normal")
				Game.add_hit(res["dmg"], "burst")
				if Game.stats["bleed"] > 0:
					e.apply_bleed(Game.stats["bleed"])

func enemy_burst(pos: Vector2, radius: float, dmg: float) -> void:
	player_burst(pos, radius, dmg, 4)

func yanfan_strike(p: Player, dir: int) -> void:
	for i in 3:
		get_tree().create_timer(0.05 + i * 0.09).timeout.connect(func():
			if not is_instance_valid(p) or p.dead:
				return
			Fx.slash(p.global_position + Vector2(dir * 40, -48), 0 if dir > 0 else PI, 80, Theme2.JADE, 1.5)
			Snd.play("swing1")
			for e in get_enemies():
				if e.dead:
					continue
				if absf(e.global_position.x - p.global_position.x) < 105 and absf(e.global_position.y - p.global_position.y) < 90:
					var res: Dictionary = e.take_hit(8 * Game.stats["dmg"] * Game.stats["skill_dmg"], 8, dir, 0, "yanfan")
					if res["result"] != "blocked":
						Fx.dmg_num(e.global_position + Vector2(0, -70), int(res["dmg"]), "normal")
						Game.add_hit(res["dmg"], "yanfan")
						Game.add_qi(1.5)
						if Game.stats["skill_bleed"]:
							e.apply_bleed(2)
		)

func nearest_enemy(pos: Vector2) -> Node:
	var best: Node = null
	var bd := 1e9
	for e in get_enemies():
		if e.dead:
			continue
		var d: float = e.global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = e
	return best

func xuanfeng_strike(p: Player, dmg: float) -> void:
	for i in 4:
		get_tree().create_timer(0.04 + i * 0.08).timeout.connect(func():
			if not is_instance_valid(p) or p.dead:
				return
			var ang := i * 1.57
			Fx.slash(p.global_position + Vector2(0, -46), ang, 95, Theme2.EMBER, 2.6, 0.2)
			Snd.play("swing2")
			for e in get_enemies():
				if e.dead:
					continue
				if e.global_position.distance_to(p.global_position + Vector2(0, -40)) < 110:
					var res: Dictionary = e.take_hit(dmg * 0.7, 7, signf(e.global_position.x - p.global_position.x), 0, "xuanfeng")
					if res["result"] != "blocked":
						Fx.dmg_num(e.global_position + Vector2(0, -70), int(res["dmg"]), "normal")
						Game.add_hit(res["dmg"], "xuanfeng")
						Game.add_qi(1.0)
						if Game.stats["bleed"] > 0:
							e.apply_bleed(Game.stats["bleed"])
		)

func spawn_poison(pos: Vector2, dmg: float) -> void:
	var z := Node2D.new()
	z.set_script(preload("res://src/fx_poison.gd"))
	z.position = pos
	add_child(z)
	z.setup(dmg, self)

func luolei_strike(p: Player, dmg: float) -> void:
	var targets: Array = []
	for e in get_enemies():
		if not e.dead and e.global_position.distance_to(p.global_position) < 420:
			targets.append(e)
	if targets.is_empty():
		targets.append(null)
	for i in targets.size():
		var e = targets[i]
		get_tree().create_timer(0.1 + i * 0.12).timeout.connect(func():
			var tx: float = p.global_position.x
			if is_instance_valid(e) and not e.dead:
				tx = e.global_position.x
			var strike_pos := Vector2(tx, FLOOR_Y)
			Fx.burst(strike_pos + Vector2(0, -60), Theme2.GOLD, 18, 320, 3.5, 0.4, 300)
			Fx.ring(strike_pos, Theme2.GOLD, 8, 70, 0.3, 4)
			Fx.shake(0.3)
			Snd.play("hit_heavy")
			for e2 in get_enemies():
				if e2.dead:
					continue
				if absf(e2.global_position.x - tx) < 70:
					var res: Dictionary = e2.take_hit(dmg * 1.2, 14, signf(e2.global_position.x - tx), -150, "luolei")
					if res["result"] != "blocked":
						Fx.dmg_num(e2.global_position + Vector2(0, -80), int(res["dmg"]), "crit")
						Game.add_hit(res["dmg"], "luolei")
						Game.add_qi(1.5)
		)

func _process(delta: float) -> void:
	# 清理已释放敌人引用
	for i in range(enemies.size() - 1, -1, -1):
		if not is_instance_valid(enemies[i]):
			enemies.remove_at(i)
	if player:
		var target_x := player.global_position.x + player.facing * 70
		_cam_x = lerpf(_cam_x, target_x, minf(1.0, delta * 6.0))
		_cam_x = clampf(_cam_x, 640, plan["width"] - 640)
		cam.position = Vector2(_cam_x, 380) + Fx.shake_offset()
		var z := 1.0 + Fx.zoom_punch
		cam.zoom = Vector2(z, z)
		if bg:
			bg.set_cam(_cam_x)
	queue_redraw()

func _draw() -> void:
	# 地面墨带
	var w: int = plan["width"]
	draw_rect(Rect2(-100, FLOOR_Y, w + 200, 200), Color(0.05, 0.055, 0.075))
	draw_line(Vector2(-100, FLOOR_Y), Vector2(w + 100, FLOOR_Y), Color(0.72, 0.68, 0.58, 0.35), 2.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = plan["width"]
	for i in 40:
		var x := rng.randf_range(0, w)
		var len := rng.randf_range(14, 60)
		draw_line(Vector2(x, FLOOR_Y + rng.randf_range(6, 40)), Vector2(x + len, FLOOR_Y + rng.randf_range(6, 40)), Color(0.12, 0.13, 0.16, 0.5), 1.5)
	# 平台（木石台座：顶面高光 + 厚度 + 支撑）
	for p in plan.get("plats", []):
		var px: float = p[0]; var py: float = p[1]; var pw: float = p[2]
		var rr := RandomNumberGenerator.new()
		rr.seed = int(px)
		# 支撑斜撑
		draw_line(Vector2(px + 12, py + 6), Vector2(px + 26, py + 40), Color(0.16, 0.14, 0.12, 0.8), 4.0)
		draw_line(Vector2(px + pw - 12, py + 6), Vector2(px + pw - 26, py + 40), Color(0.16, 0.14, 0.12, 0.8), 4.0)
		# 台身（不规则墨块）
		var pts := PackedVector2Array()
		for i in 9:
			pts.append(Vector2(px + pw * float(i) / 8, py - 6 + rr.randf_range(-1.5, 1.5)))
		for i in 9:
			pts.append(Vector2(px + pw - pw * float(i) / 8, py + 14 + rr.randf_range(-2, 2)))
		draw_colored_polygon(pts, Color(0.30, 0.24, 0.18))
		# 顶面高光
		draw_line(Vector2(px, py - 6), Vector2(px + pw, py - 6), Color(0.82, 0.74, 0.6, 0.8), 3.0)
		draw_line(Vector2(px, py - 2), Vector2(px + pw, py - 2), Color(0.5, 0.42, 0.32, 0.6), 2.0)
		# 木纹
		for i in 5:
			var lx := px + rr.randf_range(8, pw - 34)
			draw_line(Vector2(lx, py + 3 + rr.randf_range(0, 6)), Vector2(lx + rr.randf_range(18, 40), py + 3 + rr.randf_range(0, 6)), Color(0.2, 0.16, 0.12, 0.7), 1.4)
		# 底缘阴影
		draw_line(Vector2(px + 4, py + 14), Vector2(px + pw - 4, py + 14), Color(0.12, 0.1, 0.08, 0.8), 2.0)