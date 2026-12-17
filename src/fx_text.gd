extends Node2D
var text := ""
var col := Color.WHITE
var size := 22
var kind := "normal"
var age := 0.0
var dur := 0.7
var vy := -46.0

func setup(t: String, c: Color, s: int, k: String) -> void:
	text = t; col = c; size = s; kind = k
	if k == "execute":
		dur = 0.9

func _process(delta: float) -> void:
	age += delta
	if age >= dur:
		queue_free()
		return
	position.y += vy * delta
	vy *= 0.90
	queue_redraw()

func _draw() -> void:
	var t := age / dur
	var c := col
	c.a = 1.0 - t * t * t
	var s := size
	if t < 0.12:
		s = int(size * (1.35 - t * 2.9))
	var w := Theme2.font_brush.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var pos := Vector2(-w * 0.5, 0)
	# 深色描边提升可读性
	var outline := Color(0.04, 0.04, 0.06, c.a * 0.9)
	for off in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
		Theme2.brush_text(self, pos + off, text, s, outline)
	Theme2.brush_text(self, pos, text, s, c)