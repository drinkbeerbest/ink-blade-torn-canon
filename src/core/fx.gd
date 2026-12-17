extends Node
## 全局打击反馈：顿帧 / 震屏 / 慢动作 / 粒子 / 刀光 / 伤害数字 / 残影

var hitstop_left := 0.0
var trauma := 0.0
var zoom_punch := 0.0
var _slow_scale := 1.0
var _slow_left := 0.0
var _flash_rect: ColorRect
var _layer: CanvasLayer
var _fx_root: Node2D
var dot_tex: ImageTexture
var streak_tex: ImageTexture

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# 软圆点粒子贴图（无贴图时 CPUParticles2D 不渲染）
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length() / 8.0
			var a := clampf(1.0 - d, 0, 1)
			a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	dot_tex = ImageTexture.create_from_image(img)
	var s := Image.create(4, 20, false, Image.FORMAT_RGBA8)
	for y in 20:
		for x in 4:
			var a := clampf(1.0 - absf(x - 1.5) / 2.0, 0, 1) * clampf(1.0 - absf(y - 10) / 11.0, 0, 1)
			s.set_pixel(x, y, Color(1, 1, 1, a))
	streak_tex = ImageTexture.create_from_image(s)
	_layer = CanvasLayer.new()
	_layer.layer = 90
	add_child(_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_flash_rect)

func bind_world(root: Node2D) -> void:
	_fx_root = root

func hitstop(dur: float) -> void:
	hitstop_left = maxf(hitstop_left, dur)

func shake(amount: float) -> void:
	trauma = minf(1.0, trauma + amount)

func punch(amount: float) -> void:
	zoom_punch = minf(0.10, zoom_punch + amount)

func slowmo(scale: float, dur: float) -> void:
	_slow_scale = scale
	_slow_left = dur
	Engine.time_scale = scale

func flash(color: Color, dur := 0.18) -> void:
	_flash_rect.color = color
	var tw := create_tween()
	tw.tween_property(_flash_rect, "color:a", 0.0, dur)

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	hitstop_left = maxf(0.0, hitstop_left - real)
	trauma = maxf(0.0, trauma - real * 2.2)
	zoom_punch = maxf(0.0, zoom_punch - real * 0.45)
	if _slow_left > 0.0:
		_slow_left -= real
		if _slow_left <= 0.0:
			Engine.time_scale = 1.0

func shake_offset() -> Vector2:
	if trauma <= 0.001:
		return Vector2.ZERO
	var t := Time.get_ticks_msec() * 0.001
	var amp := trauma * trauma * 14.0
	return Vector2(sin(t * 91.0) + sin(t * 47.0) * 0.6, cos(t * 83.0) + cos(t * 59.0) * 0.6) * amp * 0.5

func _parent() -> Node:
	return _fx_root if is_instance_valid(_fx_root) else get_tree().current_scene

# ---- 墨点爆发 ----
func burst(pos: Vector2, col: Color, count := 10, speed := 220.0, size := 3.0, life := 0.4, gravity := 500.0, spread := TAU) -> void:
	var p := CPUParticles2D.new()
	p.texture = dot_tex
	p.position = pos
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector2.RIGHT
	p.spread = spread / TAU * 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, gravity)
	p.scale_amount_min = size * 0.5
	p.scale_amount_max = size
	p.color = col
	p.emitting = true
	_parent().add_child(p)
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

# ---- 刀光（新月弧） ----
func slash(pos: Vector2, angle: float, radius: float, col: Color, arc := 1.5, dur := 0.16) -> void:
	var n := Node2D.new()
	n.position = pos
	n.rotation = angle
	n.set_script(preload("res://src/fx_slash.gd"))
	n.setup(radius, col, arc, dur)
	_parent().add_child(n)

# ---- 冲击环 ----
func ring(pos: Vector2, col: Color, r0: float, r1: float, dur := 0.3, width := 3.0) -> void:
	var n := Node2D.new()
	n.position = pos
	n.set_script(preload("res://src/fx_ring.gd"))
	n.setup(col, r0, r1, dur, width)
	_parent().add_child(n)

# ---- 伤害数字 ----
func dmg_num(pos: Vector2, amount: int, kind := "normal") -> void:
	var n := Node2D.new()
	n.position = pos + Vector2(randf_range(-8, 8), -10)
	n.set_script(preload("res://src/fx_text.gd"))
	var col := Theme2.PAPER
	var size := 22
	match kind:
		"crit": col = Theme2.GOLD; size = 30
		"posture": col = Theme2.SKY; size = 18
		"heal": col = Theme2.JADE; size = 22
		"player_hurt": col = Theme2.VERMILION; size = 26
		"execute": col = Theme2.VERMILION; size = 34
	n.setup(str(amount), col, size, kind)
	_parent().add_child(n)

# ---- 世界印章字（斩/弹/破） ----
func world_stamp(pos: Vector2, text: String, size := 46.0, col := Theme2.VERMILION) -> void:
	var n := Node2D.new()
	n.position = pos
	n.set_script(preload("res://src/fx_stamp.gd"))
	n.setup(text, size, col)
	_parent().add_child(n)

# ---- 残影 ----
func ghost(src: Puppet, tint := Color(0, 0, 0, 0)) -> void:
	var g := Puppet.new()
	var c := src.cfg.duplicate()
	if tint.a > 0:
		c["robe"] = Color(c["robe"]).lerp(tint, 0.6)
		c["scarf"] = tint
		c["blade"] = Color(c["blade"]).lerp(tint, 0.4)
	g.setup(c)
	g.facing = src.facing
	g.pose = src.pose.duplicate()
	g.anim = src.anim
	g.anim_t = src.anim_t
	g.anim_speed = 0.0
	g.alpha = 0.30
	g.position = src.global_position
	g.z_index = -1
	_parent().add_child(g)
	var tw := g.create_tween()
	tw.tween_property(g, "alpha", 0.0, 0.22)
	tw.tween_callback(g.queue_free)