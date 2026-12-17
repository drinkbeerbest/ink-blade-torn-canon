extends CanvasLayer
## HUD：气血 / 内力 / 武学技 / 连击风格 / 残卷 / Boss条 / 章节横幅

var world: Node = null
var _banner_t := 0.0
var _banner_text := ""
var _banner_sub := ""
var _combo_pop := 0.0
var _rank_flash := 0.0
var _hint_t := 0.0
var _root: Control

func _ready() -> void:
	layer = 50
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.draw.connect(_draw_hud)
	Game.combo_changed.connect(func(_c): _combo_pop = 1.0)
	Game.style_rank_changed.connect(func(_r): _rank_flash = 1.0)

func bind(w: Node) -> void:
	world = w

func show_banner(text: String, sub: String) -> void:
	_banner_text = text
	_banner_sub = sub
	_banner_t = 1.9

func show_hint(_t: String) -> void:
	_hint_t = 14.0

func _process(delta: float) -> void:
	_root.visible = Game.state in ["playing", "paused"]
	_banner_t = maxf(0, _banner_t - delta)
	_combo_pop = maxf(0, _combo_pop - delta * 4)
	_rank_flash = maxf(0, _rank_flash - delta * 2)
	_hint_t = maxf(0, _hint_t - delta)
	_root.queue_redraw()

func _draw_hud() -> void:
	var ci := _root
	var W := 1280.0
	# ---- 左上：气血 / 内力 ----
	Theme2.ink_panel(ci, Rect2(20, 18, 300, 86), Color(0.06, 0.065, 0.09, 0.8), Color(0.5, 0.47, 0.4, 0.5), 5)
	Theme2.brush_text(ci, Vector2(34, 46), "燕迟", 24, Theme2.PAPER)
	Theme2.ink_bar(ci, Rect2(96, 32, 210, 14), Game.hp / Game.max_hp, Theme2.VERMILION.lerp(Theme2.EMBER, 0.3), Color(0, 0, 0, 0.5), 7)
	Theme2.body_text(ci, Vector2(96, 60), "气血 %d / %d" % [int(Game.hp), int(Game.max_hp)], 13, Theme2.PAPER_DIM)
	Theme2.ink_bar(ci, Rect2(96, 68, 210, 9), Game.qi / Game.stats["qi_max"], Theme2.GOLD, Color(0, 0, 0, 0.5), 9)
	Theme2.body_text(ci, Vector2(34, 88), "内力", 13, Theme2.GOLD)
	# 武学技（双槽 U / I）
	var sk: Dictionary = Game.SKILLS[Game.skill_id]
	var ready: bool = world and world.player and world.player.skill_cd_left <= 0 and Game.qi >= Game.skill_cost()
	var sk_col: Color = Theme2.GOLD if ready else Color(0.4, 0.4, 0.42)
	Theme2.ink_panel(ci, Rect2(20, 112, 146, 34), Color(0.06, 0.065, 0.09, 0.7), sk_col.darkened(0.3), 6)
	Theme2.body_text(ci, Vector2(30, 134), "[U]%s %d" % [sk["name"], int(Game.skill_cost())], 14, sk_col)
	if world and world.player and world.player.skill_cd_left > 0:
		var ratio: float = world.player.skill_cd_left / Game.skill_cd()
		ci.draw_rect(Rect2(20, 112, 146 * ratio, 34), Color(0, 0, 0, 0.45))
	if Game.skill2_id != "":
		var sk2: Dictionary = Game.SKILLS[Game.skill2_id]
		var ready2: bool = world and world.player and world.player.skill2_cd_left <= 0 and Game.qi >= Game.skill2_cost()
		var sk2_col: Color = Theme2.TEAL if ready2 else Color(0.4, 0.4, 0.42)
		Theme2.ink_panel(ci, Rect2(174, 112, 146, 34), Color(0.06, 0.065, 0.09, 0.7), sk2_col.darkened(0.3), 7)
		Theme2.body_text(ci, Vector2(184, 134), "[I]%s %d" % [sk2["name"], int(Game.skill2_cost())], 14, sk2_col)
		if world and world.player and world.player.skill2_cd_left > 0:
			var ratio2: float = world.player.skill2_cd_left / Game.skill2_cd()
			ci.draw_rect(Rect2(174, 112, 146 * ratio2, 34), Color(0, 0, 0, 0.45))
	# ---- 残卷栏 ----
	var sx := 20.0
	var sy := 156.0
	var counts := Game.school_counts()
	for sch in counts:
		var c: Color = Theme2.school_color(sch)
		Theme2.ink_panel(ci, Rect2(sx, sy, 58, 24), Color(0.07, 0.07, 0.09, 0.75), c.darkened(0.2), 21)
		Theme2.body_text(ci, Vector2(sx + 8, sy + 17), "%s×%d" % [sch, counts[sch]], 13, c)
		if counts[sch] >= 3:
			Theme2.body_text(ci, Vector2(sx + 44, sy + 17), "意", 13, Theme2.GOLD)
		sx += 64
	# ---- 右上：连击 / 风格 ----
	if Game.combo > 1:
		var pop := 1.0 + _combo_pop * 0.35
		var cx := W - 150
		var fs := int(60 * pop)
		var txt := str(Game.combo)
		var tw := Theme2.font_brush.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cpos := Vector2(cx - tw * 0.5, 92)
		Theme2.brush_text(ci, cpos + Vector2(2, 2), txt, fs, Color(0, 0, 0, 0.6))
		Theme2.brush_text(ci, cpos, txt, fs, Theme2.PAPER)
		Theme2.body_text(ci, Vector2(cx - 22, 120), "连击", 17, Theme2.GOLD)
	# 风格印章
	var rank_name: String = Game.STYLE_NAMES[Game.style_rank]
	var rank_col: Color = [Theme2.PAPER_DIM, Theme2.PAPER, Theme2.SKY, Theme2.JADE, Theme2.GOLD, Theme2.VERMILION][Game.style_rank]
	var rc := rank_col
	if _rank_flash > 0:
		rc = rc.lerp(Color.WHITE, _rank_flash)
	var stamp_x := W - 72
	Theme2.stamp(ci, Vector2(stamp_x, 168), rank_name.substr(0, 1), 42, rc, 0.92)
	var rn_w := Theme2.font_body.get_string_size(rank_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	Theme2.body_text(ci, Vector2(stamp_x - rn_w * 0.5, 212), rank_name, 17, rank_col)
	# 风格条
	var next_th: float = Game.STYLE_TH[min(Game.style_rank + 1, 5)]
	var cur_th: float = Game.STYLE_TH[Game.style_rank]
	var prog := clampf((Game.style - cur_th) / maxf(next_th - cur_th, 1), 0, 1)
	if Game.style_rank >= 5:
		prog = 1.0
	Theme2.ink_bar(ci, Rect2(stamp_x - 50, 222, 100, 5), prog, rank_col, Color(0.1, 0.1, 0.12, 0.6), 15)
	# ---- Boss 条 ----
	if world:
		for e in world.get_enemies():
			if e.cfg.get("boss", false) and not e.dead:
				var bw := 760.0
				var bx := (W - bw) * 0.5
				Theme2.ink_panel(ci, Rect2(bx - 14, 640, bw + 28, 56), Color(0.06, 0.06, 0.09, 0.82), Theme2.VERMILION.darkened(0.3), 31)
				Theme2.brush_text(ci, Vector2(bx, 668), "焚书人·墨无涯", 22, Theme2.PAPER)
				Theme2.ink_bar(ci, Rect2(bx + 180, 654, bw - 190, 16), e.hp / e.max_hp, Theme2.VERMILION, Color(0, 0, 0, 0.5), 33)
				Theme2.ink_bar(ci, Rect2(bx + 180, 676, bw - 190, 7), e.posture / e.posture_max, Theme2.SKY, Color(0, 0, 0, 0.5), 35)
				for ph in 3:
					var pc: Color = Theme2.VERMILION if e.phase > ph else Color(0.3, 0.3, 0.32)
					ci.draw_circle(Vector2(bx + 30 + ph * 20, 685), 5, pc)
				break
	# ---- 章节横幅（顶部居中，不遮挡战斗） ----
	if _banner_t > 0:
		var a := clampf(_banner_t / 0.4, 0, 1) * clampf((1.9 - _banner_t) / 0.3, 0, 1)
		var c := Theme2.PAPER
		c.a = a
		var tw := Theme2.font_brush.get_string_size(_banner_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		Theme2.brush_text(ci, Vector2((W - tw) * 0.5 + 2, 97), _banner_text, 40, Color(0, 0, 0, a * 0.6))
		Theme2.brush_text(ci, Vector2((W - tw) * 0.5, 95), _banner_text, 40, c)
		var c2 := Theme2.PAPER_DIM
		c2.a = a * 0.9
		var tw2 := Theme2.font_body.get_string_size(_banner_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		Theme2.body_text(ci, Vector2((W - tw2) * 0.5, 120), _banner_sub, 15, c2)
	# ---- 战斗引导（第一关轮播提示） ----
	if _hint_t > 0 and world and Game.room_idx == 0:
		var tips := [
			"J 轻击连段 · K 重击破架势 · Shift 闪避可取消招式",
			"W+K 挑斩把敌人打上天 → 空中 J 连斩 → K 下劈",
			"敌人金光闪烁时按 E 弹反 → 触发慢动作反击",
			"打满敌人蓝条(架势)→破绽 → 重击处决",
			"U / I 释放双武学技 · 命中弹反积攒内力",
		]
		var elapsed := 14.0 - _hint_t
		var idx := int(elapsed / 2.8) % tips.size()
		var phase := fmod(elapsed, 2.8)
		var a := clampf(phase / 0.3, 0, 1) * clampf((2.8 - phase) / 0.3, 0, 1)
		var c := Theme2.GOLD
		c.a = a * 0.9
		Theme2.body_text(ci, Vector2(340, 700), tips[idx], 16, c, HORIZONTAL_ALIGNMENT_CENTER, 600)