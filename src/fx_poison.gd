extends Node2D
## 毒雾阵：持续范围中毒

var dmg := 4.0
var radius := 120.0
var age := 0.0
var dur := 4.0
var tick := 0.0
var world: Node

func setup(d: float, w: Node) -> void:
	dmg = d; world = w

func _process(delta: float) -> void:
	if Fx.hitstop_left > 0:
		return
	age += delta
	if age >= dur:
		queue_free()
		return
	tick -= delta
	if tick <= 0:
		tick = 0.5
		for e in world.get_enemies():
			if e.dead:
				continue
			if absf(e.global_position.x - global_position.x) < radius and absf(e.global_position.y - global_position.y) < 90:
				e.apply_bleed(1)
				var res: Dictionary = e.take_hit(dmg, 2, 0, 0, "poison")
				if res["result"] != "blocked":
					Fx.dmg_num(e.global_position + Vector2(0, -70), int(res["dmg"]), "posture")
					Game.add_hit(res["dmg"], "poison")
	queue_redraw()

func _draw() -> void:
	var fade := clampf(age / 0.3, 0, 1) * clampf((dur - age) / 0.5, 0, 1)
	for i in 5:
		var px := (i - 2) * 44.0 + sin(age * 2 + i) * 8
		var py := -20 - sin(age * 1.5 + i * 2) * 12
		var c := Theme2.PLUM
		c.a = 0.16 * fade
		draw_circle(Vector2(px, py), 34 + sin(age * 3 + i) * 5, c)
	var c2 := Theme2.PLUM
	c2.a = 0.3 * fade
	draw_arc(Vector2(0, -2), radius, PI, TAU, 24, c2, 2.0)