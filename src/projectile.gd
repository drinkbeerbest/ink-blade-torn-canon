class_name Projectile
extends Node2D
## 飞镖 / 剑气 / 墨团 / 冲击波：可弹反反射

var dir := Vector2.RIGHT
var speed := 500.0
var dmg := 8.0
var kind := "dart"
var from_player := false
var parryable := true
var pierce := false
var life := 2.0
var bleed := 0
var world: Node = null
var hit_set := {}
var age := 0.0
var ground_y := 600.0

func setup(d: Dictionary, w: Node) -> void:
	world = w
	position = d["pos"]
	dir = d["dir"]
	speed = d.get("speed", 500)
	dmg = d.get("dmg", 8)
	kind = d.get("kind", "dart")
	from_player = d.get("from_player", false)
	parryable = d.get("parryable", true)
	pierce = d.get("pierce", false)
	life = d.get("life", 2.0)
	bleed = d.get("bleed", 0)
	ground_y = w.floor_y
	z_index = 8

func _process(delta: float) -> void:
	if Fx.hitstop_left > 0:
		return
	age += delta
	life -= delta
	if life <= 0:
		queue_free()
		return
	position += dir * speed * delta
	if kind == "shockwave":
		position.y = ground_y - 8
	if position.x < world.bounds.x - 60 or position.x > world.bounds.y + 60 or position.y > ground_y + 40:
		queue_free()
		return
	_check_hits()
	queue_redraw()

func _check_hits() -> void:
	if from_player:
		for e in world.get_enemies():
			if e.dead or hit_set.has(e):
				continue
			var ep: Vector2 = e.global_position + Vector2(0, -40)
			if ep.distance_to(global_position) < e.radius + 14:
				hit_set[e] = true
				var res: Dictionary = e.take_hit(dmg, 8, signf(dir.x), 0, "skill")
				if res["result"] != "blocked":
					Fx.dmg_num(ep + Vector2(0, -30), int(res["dmg"]), "normal")
					Fx.burst(global_position, Theme2.GOLD if kind == "swordwave" else Theme2.PAPER, 6, 180, 2.5, 0.3, 300)
					Game.add_hit(res["dmg"], "skill")
					Game.add_qi(1.5)
					if bleed > 0:
						e.apply_bleed(bleed)
					Snd.play("hit_light")
				if not pierce:
					queue_free()
					return
	else:
		var p: Node = world.player
		if p and not p.dead and p.iframes <= 0:
			var pp: Vector2 = p.global_position + Vector2(0, -44)
			var rr := 30.0 if kind != "shockwave" else 26.0
			if pp.distance_to(global_position) < rr and (kind != "shockwave" or p.is_on_floor()):
				if parryable and p.try_parry(null, dmg):
					# 弹反反射
					from_player = true
					dmg *= 2.0
					speed *= 1.35
					dir = Vector2(-dir.x, dir.y)
					if kind == "inkfall":
						dir = Vector2(0, -1)
					hit_set.clear()
					Fx.burst(global_position, Theme2.GOLD, 8, 240, 2.5, 0.3, 200)
					return
				p.take_damage(dmg, signf(dir.x), not parryable)
				queue_free()

func _draw() -> void:
	var ang := dir.angle()
	match kind:
		"dart", "kunai":
			var c := Theme2.PAPER_DIM if kind == "dart" else Theme2.JADE
			draw_set_transform(Vector2.ZERO, ang, Vector2.ONE)
			draw_colored_polygon(PackedVector2Array([Vector2(10, 0), Vector2(-6, 3), Vector2(-3, 0), Vector2(-6, -3)]), c)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"arrow":
			draw_set_transform(Vector2.ZERO, ang, Vector2.ONE)
			draw_line(Vector2(-12, 0), Vector2(8, 0), Color("8a7a55"), 2.0)
			draw_colored_polygon(PackedVector2Array([Vector2(12, 0), Vector2(5, 3), Vector2(5, -3)]), Theme2.PAPER)
			draw_line(Vector2(-12, 0), Vector2(-15, 3), Color("c85a3a"), 1.5)
			draw_line(Vector2(-12, 0), Vector2(-15, -3), Color("c85a3a"), 1.5)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"inkbolt":
			draw_circle(Vector2.ZERO, 8, Color(0.2, 0.1, 0.3, 0.9))
			draw_circle(Vector2.ZERO, 4, Theme2.PLUM)
			draw_circle(Vector2.ZERO, 2, Color(0.9, 0.7, 1.0, 0.9))
		"needle":
			draw_set_transform(Vector2.ZERO, ang, Vector2.ONE)
			draw_line(Vector2(-7, 0), Vector2(7, 0), Theme2.PAPER, 2.0)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"swordwave":
			var c := Theme2.GOLD if from_player else Theme2.SKY
			c.a = 0.9
			draw_set_transform(Vector2.ZERO, ang, Vector2.ONE)
			var pts := PackedVector2Array()
			for i in 9:
				var a := -0.9 + 1.8 * float(i) / 8
				pts.append(Vector2(cos(a), sin(a)) * 26)
			for i in range(8, -1, -1):
				var a := -0.9 + 1.8 * float(i) / 8
				pts.append(Vector2(cos(a), sin(a)) * 18)
			draw_colored_polygon(pts, c)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"inkblob", "inkfall":
			var wob := sin(age * 18) * 2
			draw_circle(Vector2.ZERO, 10 + wob * 0.5, Color(0.06, 0.06, 0.09, 0.95))
			draw_circle(Vector2.ZERO, 4.0, Theme2.VERMILION.darkened(0.2))
			if kind == "inkfall":
				var gy := ground_y - global_position.y
				var sc := clampf(1.0 - gy / 560.0, 0.2, 1.0)
				draw_set_transform(Vector2(0, gy), 0, Vector2(sc * 1.6, sc * 0.5))
				draw_circle(Vector2.ZERO, 14, Color(0.75, 0.2, 0.12, 0.35))
				draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		"shockwave":
			var c := Color(0.75, 0.65, 0.5, 0.7) if from_player else Color(0.7, 0.25, 0.15, 0.7)
			var pts := PackedVector2Array()
			for i in 7:
				var t := float(i) / 6
				pts.append(Vector2((t - 0.5) * 44, -sin(t * PI) * 22))
			draw_colored_polygon(pts, c)