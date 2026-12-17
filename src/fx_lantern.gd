extends Node2D
## 可破坏灯笼：打碎掉落内力与少量气血

var broken := false
var world: Node
var sway := 0.0

func setup(w: Node) -> void:
	world = w

func _process(delta: float) -> void:
	if broken:
		return
	sway = sin(Time.get_ticks_msec() * 0.0015 + position.x) * 3.0
	queue_redraw()

func break_lantern() -> void:
	if broken:
		return
	broken = true
	Fx.burst(global_position, Color(0.9, 0.55, 0.2, 0.9), 16, 240, 3.5, 0.5, 400)
	Fx.burst(global_position, Theme2.GOLD, 8, 180, 2.5, 0.4, 200)
	Fx.ring(global_position, Color(0.9, 0.6, 0.25, 0.8), 6, 40, 0.3, 2.5)
	Game.add_qi(12)
	Game.hp = minf(Game.max_hp, Game.hp + 3)
	Fx.dmg_num(global_position + Vector2(0, -20), 3, "heal")
	Snd.play("block")
	queue_redraw()

func _draw() -> void:
	if broken:
		draw_line(Vector2(0, -60), Vector2(0, -30), Color(0.2, 0.2, 0.22, 0.6), 1.5)
		return
	var sx := sway
	draw_line(Vector2(0, -60), Vector2(sx, -16), Color(0.25, 0.22, 0.2), 1.5)
	var c := Vector2(sx, 0)
	draw_circle(c, 24, Color(0.9, 0.5, 0.2, 0.10))
	draw_circle(c, 15, Color(0.9, 0.5, 0.2, 0.12))
	var pts := PackedVector2Array()
	for i in 14:
		var a := float(i) / 14 * TAU
		pts.append(c + Vector2(cos(a) * 11, sin(a) * 14))
	draw_colored_polygon(pts, Color(0.82, 0.28, 0.14))
	draw_line(c + Vector2(-9, -6), c + Vector2(9, -6), Color(0.5, 0.18, 0.1), 1.5)
	draw_line(c + Vector2(-9, 6), c + Vector2(9, 6), Color(0.5, 0.18, 0.1), 1.5)
	draw_circle(c, 4, Color(0.98, 0.8, 0.4, 0.9))
	draw_line(c + Vector2(0, 14), c + Vector2(sx * 0.5, 22), Color(0.85, 0.6, 0.25), 1.5)