class_name Theme2
extends RefCounted
## 水墨视觉语言：配色 / 字体 / 笔触绘制工具

# ---- 配色 ----
const INK      := Color("14161c")   # 墨底
const INK_SOFT := Color("1e222c")
const PAPER    := Color("e8e0cc")   # 宣纸
const PAPER_DIM:= Color("b8ae94")
const VERMILION:= Color("c8321e")   # 朱砂（危险/不可弹反）
const GOLD     := Color("d9a441")   # 金（内力/可弹反）
const TEAL     := Color("3fa7a0")   # 青（玩家）
const JADE     := Color("5fbf7f")   # 翠（游身）
const PLUM     := Color("9b59b6")   # 紫（淬毒）
const EMBER    := Color("e07b39")   # 橙（重刀）
const SKY      := Color("6fb7d9")   # 蓝（快剑）
const BLOOD    := Color("8e2f22")

static var font_brush: FontFile
static var font_body: FontFile

static func load_fonts() -> void:
	if font_brush == null:
		font_brush = load("res://assets/fonts/MaShanZheng.ttf")
	if font_body == null:
		font_body = load("res://assets/fonts/NotoSansSC.ttf")

static func school_color(school: String) -> Color:
	match school:
		"快剑": return SKY
		"重刀": return EMBER
		"内劲": return GOLD
		"游身": return JADE
		"淬毒": return PLUM
		_: return PAPER_DIM

# ---- 笔触工具 ----
## 不规则墨条（血条/架势条底），edges 抖动模拟毛笔
static func ink_bar(ci: CanvasItem, rect: Rect2, fill_ratio: float, col: Color, bg: Color = Color(0, 0, 0, 0.55), seed_v: int = 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	# 底
	var pts := PackedVector2Array()
	var n := 10
	for i in n + 1:
		var t := float(i) / n
		pts.append(Vector2(rect.position.x + rect.size.x * t, rect.position.y + rng.randf_range(-1.5, 1.5)))
	for i in n + 1:
		var t := 1.0 - float(i) / n
		pts.append(Vector2(rect.position.x + rect.size.x * t, rect.position.y + rect.size.y + rng.randf_range(-1.5, 1.5)))
	ci.draw_colored_polygon(pts, bg)
	# 填充
	if fill_ratio > 0.003:
		var w := rect.size.x * clampf(fill_ratio, 0, 1)
		var fp := PackedVector2Array()
		for i in n + 1:
			var t := float(i) / n
			fp.append(Vector2(rect.position.x + w * t, rect.position.y + 1 + rng.randf_range(-1.0, 1.0)))
		for i in n + 1:
			var t := 1.0 - float(i) / n
			fp.append(Vector2(rect.position.x + w * t, rect.position.y + rect.size.y - 1 + rng.randf_range(-1.0, 1.0)))
		ci.draw_colored_polygon(fp, col)

## 墨框面板
static func ink_panel(ci: CanvasItem, rect: Rect2, col: Color = Color(0.07, 0.075, 0.1, 0.92), border: Color = PAPER_DIM, seed_v: int = 3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var pts := PackedVector2Array()
	var corners := [rect.position, rect.position + Vector2(rect.size.x, 0), rect.end, rect.position + Vector2(0, rect.size.y)]
	for c in 4:
		var a: Vector2 = corners[c]
		var b: Vector2 = corners[(c + 1) % 4]
		for i in 5:
			var t := float(i) / 5
			pts.append(a.lerp(b, t) + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2)))
	ci.draw_colored_polygon(pts, col)
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), border, 1.5)

## 书法字
static func brush_text(ci: CanvasItem, pos: Vector2, text: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1) -> void:
	ci.draw_string(font_brush, pos, text, align, width, size, col)

static func body_text(ci: CanvasItem, pos: Vector2, text: String, size: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1) -> void:
	ci.draw_string(font_body, pos, text, align, width, size, col)

## 印章（风格评价/处决字）
static func stamp(ci: CanvasItem, center: Vector2, text: String, size: float, col: Color, alpha: float = 1.0) -> void:
	var c := col
	c.a = alpha
	var half := size * 0.62
	var rect := Rect2(center - Vector2(half, half), Vector2(half * 2, half * 2))
	var bg := Color(0.78, 0.2, 0.12, alpha * 0.92)
	ink_panel(ci, rect, bg, Color(0.9, 0.85, 0.7, alpha * 0.8), 11)
	var fs := int(size * 0.9)
	var tw := font_brush.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	brush_text(ci, center + Vector2(-tw * 0.5, fs * 0.36), text, fs, Color(0.95, 0.92, 0.82, alpha))