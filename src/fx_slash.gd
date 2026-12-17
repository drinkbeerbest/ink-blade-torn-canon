extends Node2D
var radius := 60.0
var col := Color.WHITE
var arc := 1.5
var dur := 0.16
var age := 0.0

func setup(r: float, c: Color, a: float, d: float) -> void:
	radius = r; col = c; arc = a; dur = d
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m

func _process(delta: float) -> void:
	age += delta
	if age >= dur:
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var t := age / dur
	var a := (1.0 - t) * 0.95
	var r := radius * (0.75 + t * 0.35)
	var c := col
	c.a = a
	var pts := PackedVector2Array()
	var n := 12
	for i in n + 1:
		var ang := -arc * 0.5 + arc * float(i) / n
		pts.append(Vector2(cos(ang), sin(ang)) * r)
	for i in range(n, -1, -1):
		var ang := -arc * 0.5 + arc * float(i) / n
		var w := 8.0 * sin(float(i) / n * PI) + 2.0
		pts.append(Vector2(cos(ang), sin(ang)) * (r - w))
	draw_colored_polygon(pts, c)
	# 亮芯
	var c2 := Color(1, 1, 1, a * 0.5)
	var pts2 := PackedVector2Array()
	for i in n + 1:
		var ang := -arc * 0.4 + arc * 0.8 * float(i) / n
		pts2.append(Vector2(cos(ang), sin(ang)) * (r - 2))
	for i in range(n, -1, -1):
		var ang := -arc * 0.4 + arc * 0.8 * float(i) / n
		pts2.append(Vector2(cos(ang), sin(ang)) * (r - 4.5))
	draw_colored_polygon(pts2, c2)