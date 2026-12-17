extends Node2D
## 三章手绘水墨长卷背景（视差）+ 天气粒子

var chapter := 1
var width := 1500
var painting: Sprite2D
var weather: CPUParticles2D
var world: Node
var _tex: Texture2D

func setup(ch: int, w: int, wd: Node) -> void:
	chapter = ch
	width = w
	world = wd
	_tex = load("res://assets/art/bg_ch%d.jpg" % ch)
	painting = Sprite2D.new()
	painting.texture = _tex
	painting.centered = false
	painting.z_index = -20
	# 拉伸覆盖整个房间 + 余量， ground 对齐 y≈620
	var th := _tex.get_height()
	var tw := _tex.get_width()
	var target_h := 840.0
	var sc := target_h / th
	painting.scale = Vector2((width + 1600.0) / tw, sc)
	painting.position = Vector2(-300, 620 - target_h)
	add_child(painting)
	_setup_weather(ch)

func _setup_weather(ch: int) -> void:
	weather = CPUParticles2D.new()
	weather.z_index = 15
	weather.amount = 90
	weather.lifetime = 1.4
	weather.preprocess = 1.0
	weather.texture = Fx.dot_tex
	weather.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	weather.emission_rect_extents = Vector2(760, 10)
	weather.direction = Vector2(0.12, 1)
	weather.spread = 8
	weather.gravity = Vector2(0, 0)
	if ch == 1:
		weather.texture = Fx.streak_tex
		weather.initial_velocity_min = 620
		weather.initial_velocity_max = 760
		weather.scale_amount_min = 0.6
		weather.scale_amount_max = 1.0
		weather.color = Color(0.72, 0.8, 0.92, 0.30)
		weather.lifetime = 1.1
	elif ch == 2:
		weather.amount = 26
		weather.initial_velocity_min = 40
		weather.initial_velocity_max = 90
		weather.direction = Vector2(0.3, 1)
		weather.spread = 30
		weather.angular_velocity_min = -90
		weather.angular_velocity_max = 90
		weather.scale_amount_min = 1.5
		weather.scale_amount_max = 3.0
		weather.color = Color(0.5, 0.85, 0.6, 0.45)
		weather.lifetime = 4.0
	else:
		weather.amount = 40
		weather.direction = Vector2(0, -1)
		weather.initial_velocity_min = 16
		weather.initial_velocity_max = 50
		weather.spread = 60
		weather.scale_amount_min = 1.0
		weather.scale_amount_max = 2.4
		weather.color = Color(0.65, 0.4, 0.75, 0.4)
		weather.lifetime = 5.0
	add_child(weather)

func set_cam(x: float) -> void:
	# 视差：背景慢移
	painting.position.x = -300 - x * 0.3
	weather.position = Vector2(x, -40)