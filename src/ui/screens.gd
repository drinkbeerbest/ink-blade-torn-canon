extends CanvasLayer
## 全屏界面：标题 / 残卷三选一 / 暂停 / 败北 / 胜利结算

signal choice_made(id: String)
signal start_requested
signal restart_requested
signal resume_requested
signal title_requested

var mode := "none"
var choices: Array[String] = []
var sel := 0
var _root: Control
var _t := 0.0
var _card_rects: Array[Rect2] = []
var _victory_data := {}

func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.draw.connect(_draw_ui)
	_root.gui_input.connect(_on_gui)

func open(m: String, data := {}) -> void:
	mode = m
	sel = 0
	_t = 0.0
	if m == "choice":
		choices = data.get("choices", [])
	if m == "victory":
		_victory_data = Game.final_score()
	_root.visible = m != "none"
	_root.queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	if mode != "none":
		_root.queue_redraw()

func _unhandled_input(e: InputEvent) -> void:
	if mode == "none":
		return
	if e is InputEventKey and e.pressed and not e.echo:
		match mode:
			"title":
				if e.keycode in [KEY_ENTER, KEY_SPACE, KEY_J]:
					start_requested.emit()
			"choice":
				if e.keycode in [KEY_A, KEY_LEFT]:
					sel = (sel + choices.size() - 1) % maxi(choices.size(), 1)
				elif e.keycode in [KEY_D, KEY_RIGHT]:
					sel = (sel + 1) % maxi(choices.size(), 1)
				elif e.keycode in [KEY_J, KEY_ENTER, KEY_SPACE]:
					if choices.size() > 0:
						choice_made.emit(choices[sel])
				elif e.keycode in [KEY_1, KEY_2, KEY_3]:
					var i: int = e.keycode - KEY_1
					if i < choices.size():
						choice_made.emit(choices[i])
			"pause":
				if e.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_J]:
					resume_requested.emit()
				elif e.keycode == KEY_R:
					restart_requested.emit()
				elif e.keycode == KEY_T:
					title_requested.emit()
			"death", "victory":
				if e.keycode in [KEY_ENTER, KEY_SPACE, KEY_R, KEY_J]:
					restart_requested.emit()
				elif e.keycode == KEY_T:
					title_requested.emit()
		_root.queue_redraw()

func _on_gui(e: InputEvent) -> void:
	if e is InputEventMouseMotion and mode == "choice":
		for i in _card_rects.size():
			if _card_rects[i].has_point(e.position):
				sel = i
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if mode == "title":
			start_requested.emit()
		elif mode == "choice":
			for i in _card_rects.size():
				if _card_rects[i].has_point(e.position):
					choice_made.emit(choices[i])
		elif mode in ["death", "victory"]:
			restart_requested.emit()

func _draw_ui() -> void:
	var ci := _root
	var W := 1280.0
	var H := 720.0
	match mode:
		"title": _draw_title(ci, W, H)
		"choice": _draw_choice(ci, W, H)
		"pause": _draw_pause(ci, W, H)
		"death": _draw_death(ci, W, H)
		"victory": _draw_victory(ci, W, H)

func _draw_title(ci: Control, W: float, H: float) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.055, 0.08, 0.97))
	# 墨圈
	var c := Color(0.12, 0.13, 0.16, 0.8)
	for i in 3:
		ci.draw_arc(Vector2(W * 0.5, H * 0.42), 190 + i * 26, _t * 0.2 + i, _t * 0.2 + i + 4.6, 48, c, 2.0)
	ci.draw_circle(Vector2(W * 0.5 + 250, H * 0.3), 60, Color(0.78, 0.2, 0.12, 0.16))
	var title := "墨刃·残卷"
	var tw := Theme2.font_brush.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 108).x
	Theme2.brush_text(ci, Vector2((W - tw) * 0.5 + 3, H * 0.42 + 3), title, 108, Color(0, 0, 0, 0.6))
	Theme2.brush_text(ci, Vector2((W - tw) * 0.5, H * 0.42), title, 108, Theme2.PAPER)
	var sub := "武典崩碎，残卷蚀心。执刀入局，自成一派。"
	var sw := Theme2.font_body.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	Theme2.body_text(ci, Vector2((W - sw) * 0.5, H * 0.42 + 52), sub, 20, Theme2.PAPER_DIM)
	var pulse := 0.55 + sin(_t * 3) * 0.35
	var pc := Theme2.GOLD
	pc.a = pulse
	var st := "按 回车 或 点击 开始修行"
	var stw := Theme2.font_body.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	Theme2.body_text(ci, Vector2((W - stw) * 0.5, H * 0.66), st, 24, pc)
	var lines := [
		"A / D 移动    空格 跳跃    W+K 挑斩（可接空中连斩）",
		"J 轻击连段    K 重击 / 空中下劈    Shift 闪避（可取消招式）",
		"E 弹反（白闪可弹·红闪必躲）    U 武学技    Esc 暂停",
		"打破敌人架势条 → 重击处决。每战后三选一残卷，集齐同派三件触发真意。",
	]
	for i in lines.size():
		var lw := Theme2.font_body.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		Theme2.body_text(ci, Vector2((W - lw) * 0.5, H * 0.76 + i * 24), lines[i], 15, Theme2.PAPER_DIM)
	Theme2.body_text(ci, Vector2(20, H - 16), "Godot 4.7.2 · GDScript · 程序化水墨", 13, Color(0.45, 0.44, 0.4))

func _draw_choice(ci: Control, W: float, H: float) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.045, 0.07, 0.82))
	var title := "残卷 · 三择其一"
	var tw := Theme2.font_brush.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	Theme2.brush_text(ci, Vector2((W - tw) * 0.5, 120), title, 44, Theme2.PAPER)
	var counts := Game.school_counts()
	_card_rects.clear()
	var n := choices.size()
	for i in n:
		var id: String = choices[i]
		var d: Dictionary = Game.SCROLLS[id]
		var cw := 280.0
		var ch := 330.0
		var cx := W * 0.5 + (i - (n - 1) * 0.5) * 320 - cw * 0.5
		var cy := 190.0
		var rect := Rect2(cx, cy, cw, ch)
		_card_rects.append(rect)
		var sc: Color = Theme2.school_color(d["school"])
		var selected := i == sel
		var lift := -10.0 if selected else 0.0
		var r2 := Rect2(cx, cy + lift, cw, ch)
		Theme2.ink_panel(ci, r2, Color(0.08, 0.085, 0.11, 0.96), sc if selected else sc.darkened(0.5), 41 + i)
		if selected:
			ci.draw_rect(Rect2(r2.position.x - 3, r2.position.y - 3, cw + 6, ch + 6), Color(sc.r, sc.g, sc.b, 0.12))
		Theme2.body_text(ci, Vector2(cx + 20, cy + lift + 34), d["school"] + "派", 16, sc)
		Theme2.brush_text(ci, Vector2(cx + 20, cy + lift + 84), d["name"], 36, Theme2.PAPER)
		ci.draw_line(Vector2(cx + 20, cy + lift + 100), Vector2(cx + cw - 20, cy + lift + 100), sc.darkened(0.3), 1.5)
		_wrap_text(ci, d["desc"], Vector2(cx + 20, cy + lift + 130), cw - 40, 17, Theme2.PAPER_DIM, 26)
		if d.has("skill"):
			Theme2.body_text(ci, Vector2(cx + 20, cy + lift + 200), "替换武学技", 14, Theme2.GOLD)
		var cnt: int = counts.get(d["school"], 0)
		if d["school"] != "无" and cnt == 2:
			Theme2.body_text(ci, Vector2(cx + 20, cy + lift + ch - 52), "再集 1 件触发流派真意！", 14, Theme2.GOLD)
		elif d["school"] != "无":
			Theme2.body_text(ci, Vector2(cx + 20, cy + lift + ch - 52), "%s派 %d / 3" % [d["school"], cnt], 14, sc.darkened(0.1))
		Theme2.body_text(ci, Vector2(cx + cw - 44, cy + lift + ch - 24), "[%d]" % (i + 1), 15, Theme2.PAPER_DIM)
	var hint := "A / D 选择 · J / 回车 确认 · 或直接点击"
	var hw := Theme2.font_body.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	Theme2.body_text(ci, Vector2((W - hw) * 0.5, 580), hint, 16, Theme2.PAPER_DIM)

func _wrap_text(ci: Control, text: String, pos: Vector2, width: float, size: int, col: Color, line_h: float) -> void:
	var line := ""
	var y := pos.y
	for ch in text:
		var test := line + ch
		if Theme2.font_body.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
			Theme2.body_text(ci, Vector2(pos.x, y), line, size, col)
			line = ch
			y += line_h
		else:
			line = test
	if line != "":
		Theme2.body_text(ci, Vector2(pos.x, y), line, size, col)

func _draw_pause(ci: Control, W: float, H: float) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.045, 0.07, 0.8))
	Theme2.ink_panel(ci, Rect2(W * 0.5 - 240, 180, 480, 330), Color(0.07, 0.075, 0.1, 0.96), Theme2.PAPER_DIM, 51)
	var t := "暂 停"
	var tw := Theme2.font_brush.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
	Theme2.brush_text(ci, Vector2((W - tw) * 0.5, 250), t, 52, Theme2.PAPER)
	var items := [["回车 / Esc", "继续"], ["R", "重新开始"], ["T", "返回标题"]]
	for i in items.size():
		Theme2.body_text(ci, Vector2(W * 0.5 - 150, 310 + i * 40), items[i][0], 18, Theme2.GOLD)
		Theme2.body_text(ci, Vector2(W * 0.5 - 20, 310 + i * 40), items[i][1], 18, Theme2.PAPER)
	Theme2.body_text(ci, Vector2(W * 0.5 - 150, 450), "W+K 挑斩 · 闪避可取消招式 · 白闪可弹反", 14, Theme2.PAPER_DIM)

func _draw_death(ci: Control, W: float, H: float) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0.05, 0.03, 0.03, 0.88))
	Theme2.stamp(ci, Vector2(W * 0.5, 200), "败", 110, Theme2.VERMILION, 0.95)
	var t := "侠影散于墨色"
	var tw := Theme2.font_brush.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	Theme2.brush_text(ci, Vector2((W - tw) * 0.5, 320), t, 40, Theme2.PAPER)
	var stats := "止步于 %s    斩敌 %d    最高连击 %d    弹反 %d" % [Game.ROOM_PLAN[Game.room_idx]["title"], Game.kills, Game.max_combo, Game.parries]
	var sw := Theme2.font_body.get_string_size(stats, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	Theme2.body_text(ci, Vector2((W - sw) * 0.5, 370), stats, 18, Theme2.PAPER_DIM)
	var pulse := 0.55 + sin(_t * 3) * 0.35
	var pc := Theme2.GOLD
	pc.a = pulse
	var r := "回车 · 再来一局    T · 返回标题"
	var rw := Theme2.font_body.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	Theme2.body_text(ci, Vector2((W - rw) * 0.5, 450), r, 22, pc)

func _draw_victory(ci: Control, W: float, H: float) -> void:
	ci.draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.045, 0.07, 0.92))
	Theme2.stamp(ci, Vector2(W * 0.5 - 330, 170), "斩", 96, Theme2.VERMILION, 0.95)
	var t := "墨无涯已伏诛"
	Theme2.brush_text(ci, Vector2(W * 0.5 - 230, 160), t, 56, Theme2.PAPER)
	Theme2.body_text(ci, Vector2(W * 0.5 - 228, 196), "残卷归一，江湖暂安。而你的武学，才刚刚成形。", 17, Theme2.PAPER_DIM)
	var d := _victory_data
	var rows := [
		["斩敌", str(Game.kills)], ["最高连击", str(Game.max_combo)],
		["弹反", str(Game.parries)], ["处决", str(Game.executes)],
		["用时", "%d 秒" % int(Game.run_time)], ["剩余气血", str(int(Game.hp))],
	]
	for i in rows.size():
		var col := i % 2
		var row := i / 2
		var x := W * 0.5 - 230 + col * 240
		var y := 260 + row * 36
		Theme2.body_text(ci, Vector2(x, y), rows[i][0], 17, Theme2.PAPER_DIM)
		Theme2.body_text(ci, Vector2(x + 110, y), rows[i][1], 17, Theme2.PAPER)
	Theme2.ink_panel(ci, Rect2(W * 0.5 - 250, 390, 500, 90), Color(0.08, 0.08, 0.1, 0.9), Theme2.GOLD.darkened(0.3), 61)
	Theme2.body_text(ci, Vector2(W * 0.5 - 220, 425), "总评", 20, Theme2.PAPER_DIM)
	Theme2.brush_text(ci, Vector2(W * 0.5 - 140, 448), str(d["score"]), 52, Theme2.GOLD)
	Theme2.stamp(ci, Vector2(W * 0.5 + 150, 435), d["rank"].substr(0, 2), 52, Theme2.VERMILION, 0.95)
	Theme2.body_text(ci, Vector2(W * 0.5 + 100, 470), d["rank"], 15, Theme2.PAPER_DIM)
	# 流派总结
	var counts := Game.school_counts()
	var build := "此局武学："
	for sch in counts:
		build += "%s×%d  " % [sch, counts[sch]]
	if counts.is_empty():
		build += "无招胜有招"
	Theme2.body_text(ci, Vector2(W * 0.5 - 230, 520), build, 16, Theme2.SKY)
	var pulse := 0.55 + sin(_t * 3) * 0.35
	var pc := Theme2.GOLD
	pc.a = pulse
	var r := "回车 · 再战一局    T · 返回标题"
	var rw := Theme2.font_body.get_string_size(r, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	Theme2.body_text(ci, Vector2((W - rw) * 0.5, 580), r, 22, pc)