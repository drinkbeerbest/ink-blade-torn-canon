extends Node2D
var text := "斩"
var size := 46.0
var col := Theme2.VERMILION
var age := 0.0
var dur := 0.8

func setup(t: String, s: float, c: Color) -> void:
	text = t; size = s; col = c

func _process(delta: float) -> void:
	age += delta
	if age >= dur:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t := age / dur
	var a := 1.0 - t * t
	var s := size * (1.0 + (1.0 - minf(t * 4.0, 1.0)) * 0.5)
	Theme2.stamp(self, Vector2.ZERO, text, s, col, a)