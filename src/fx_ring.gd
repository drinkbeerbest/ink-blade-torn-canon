extends Node2D
var col := Color.WHITE
var r0 := 10.0
var r1 := 80.0
var dur := 0.3
var width := 3.0
var age := 0.0

func setup(c: Color, a: float, b: float, d: float, w: float) -> void:
	col = c; r0 = a; r1 = b; dur = d; width = w

func _process(delta: float) -> void:
	age += delta
	if age >= dur:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t := age / dur
	var c := col
	c.a = (1.0 - t) * 0.9
	draw_arc(Vector2.ZERO, lerpf(r0, r1, t), 0, TAU, 32, c, width * (1.0 - t * 0.5))