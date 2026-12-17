extends Node2D
## 延迟墨柱：红圈预警 → 爆发

var delay := 0.85
var dmg := 18.0
var radius := 60.0
var age := 0.0
var fired := false
var world: Node = null

func setup(d: float, dm: float, r: float, w: Node) -> void:
	delay = d; dmg = dm; radius = r; world = w

func _process(delta: float) -> void:
	if Fx.hitstop_left > 0:
		return
	age += delta
	if not fired and age >= delay:
		fired = true
		Fx.burst(global_position, Color(0.07, 0.07, 0.1, 0.95), 20, 320, 4.5, 0.5, 400)
		Fx.ring(global_position, Theme2.VERMILION, 10, radius, 0.3, 4)
		Fx.shake(0.3)
		Snd.play("hit_heavy")
		var p: Node = world.player
		if p and not p.dead and p.iframes <= 0:
			if absf(p.global_position.x - global_position.x) < radius and p.is_on_floor():
				p.take_damage(dmg, signf(p.global_position.x - global_position.x), true)
		get_tree().create_timer(0.4).timeout.connect(queue_free)
	queue_redraw()

func _draw() -> void:
	if fired:
		var t := clampf((age - delay) / 0.4, 0, 1)
		var c := Color(0.08, 0.08, 0.12, 1.0 - t)
		draw_colored_polygon(PackedVector2Array([Vector2(-radius * 0.5, 0), Vector2(-radius * 0.2, -180 * (1.0 - t * 0.3)), Vector2(radius * 0.2, -190 * (1.0 - t * 0.3)), Vector2(radius * 0.5, 0)]), c)
	else:
		var t := age / delay
		var pulse := 0.4 + sin(age * 20) * 0.25
		var c := Theme2.VERMILION
		c.a = pulse
		draw_arc(Vector2.ZERO, radius, 0, TAU, 24, c, 2.5)
		var c2 := Theme2.VERMILION
		c2.a = 0.15 + t * 0.2
		draw_circle(Vector2.ZERO, radius * t, c2)