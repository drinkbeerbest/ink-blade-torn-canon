class_name Puppet
extends Node2D
## 程序化水墨人偶：双骨IK四肢 + 飘带物理 + 武器拖尾 + 关键帧姿态

var cfg := {
	"robe": Color("2a2f3a"), "trim": Color("c8321e"), "skin": Color("d8c9a8"),
	"hair": Color("101216"), "scarf": Color("3fa7a0"), "weapon": "sword",
	"scale": 1.0, "bulk": 1.0, "hat": "none", "scarf_len": 8, "blade": Color("e8e0cc"),
}
var facing := 1
var flash := 0.0            # 受击白闪
var alpha := 1.0
var sway := 0.0             # 衣摆/飘带风势（由速度驱动）
var vel_local := Vector2.ZERO
var trail_on := false
var anim := "idle"
var anim_t := 0.0
var anim_speed := 1.0
var anim_loop := true
var pose := {}
var _scarf: Array[Vector2] = []
var _trail: Array = []      # [pos, age]
var _time := 0.0

static var POSES := {}

func _init() -> void:
	pose = _base_pose()

func setup(c: Dictionary) -> void:
	cfg.merge(c, true)
	for i in cfg.get("scarf_len", 8):
		_scarf.append(Vector2(-4 - i * 6, -66 + i * 2))

func _base_pose() -> Dictionary:
	return {
		"hip": Vector2(0, 0), "lean": 0.06,
		"foot_f": Vector2(7, 46), "foot_b": Vector2(-7, 46),
		"hand_f": Vector2(10, 14), "hand_b": Vector2(-6, 16),
		"weapon": -0.35, "head": Vector2.ZERO, "sway": 0.0,
	}

func play(a: String, speed := 1.0, loop := true) -> void:
	if anim == a and loop and anim_loop:
		return
	anim = a
	anim_t = 0.0
	anim_speed = speed
	anim_loop = loop
	if not POSES.has(a):
		anim = "idle"

func _process(delta: float) -> void:
	if Fx.hitstop_left > 0.0:
		return
	_time += delta
	anim_t += delta * anim_speed
	_update_pose()
	_update_scarf(delta)
	if trail_on:
		_trail.append([weapon_tip_local(), 0.0])
	for t in _trail:
		t[1] += delta
	while _trail.size() > 0 and _trail[0][1] > 0.16:
		_trail.pop_front()
	if not trail_on and _trail.is_empty():
		pass
	flash = maxf(0.0, flash - delta * 4.5)
	queue_redraw()

func _update_pose() -> void:
	var keys: Array = POSES.get(anim, [])
	if keys.is_empty():
		pose = _base_pose()
		return
	var dur: float = keys[-1]["t"]
	var t := anim_t
	if anim_loop:
		t = fmod(t, dur) if dur > 0 else 0.0
	else:
		t = minf(t, dur)
	var k0: Dictionary = keys[0]
	var k1: Dictionary = keys[-1]
	for i in keys.size() - 1:
		if t >= keys[i]["t"] and t <= keys[i + 1]["t"]:
			k0 = keys[i]
			k1 = keys[i + 1]
			break
	var span: float = k1["t"] - k0["t"]
	var u := clampf((t - k0["t"]) / span, 0, 1) if span > 0.0001 else 1.0
	if k1.get("ease", "") == "out":
		u = 1.0 - pow(1.0 - u, 3.0)
	elif k1.get("ease", "") == "in":
		u = u * u
	else:
		u = u * u * (3.0 - 2.0 * u)
	pose = _lerp_pose(k0["p"], k1["p"], u)
	# 呼吸/飘动微扰
	if anim == "idle":
		pose["hip"].y += sin(_time * 2.2) * 1.2
		pose["wrist"] += sin(_time * 2.2) * 0.04
	pose["sway"] = pose.get("sway", 0.0) + sway

func _lerp_pose(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
	var out := {}
	for k in a:
		var va = a[k]
		var vb = b.get(k, va)
		if va is Vector2:
			out[k] = va.lerp(vb, u)
		else:
			out[k] = lerpf(va, vb, u)
	return out

func _update_scarf(delta: float) -> void:
	if _scarf.is_empty():
		return
	var neck := Vector2(pose.get("head", Vector2.ZERO).x - 2, -64 + pose["hip"].y)
	_scarf[0] = neck
	var wind := Vector2(-vel_local.x * 0.012 - 1.2, -0.6 + sin(_time * 7.0) * 0.5)
	for i in range(1, _scarf.size()):
		var p: Vector2 = _scarf[i]
		p += (wind * 6.0 + Vector2(0, 26)) * delta * 6.0
		var prev: Vector2 = _scarf[i - 1]
		var d := p - prev
		var seg := 6.5
		if d.length() > seg:
			p = prev + d.normalized() * seg
		_scarf[i] = p

func _front_elbow() -> Vector2:
	var sh := _shoulder()
	var hf: Vector2 = sh + pose["hand_f"]
	return _ik(sh, hf, 15, 15, -1.0)

func _blade_angle() -> float:
	# 臂与剑成一直线：剑沿整条手臂的伸展方向（肩→手），腕部微调
	var sh := _shoulder()
	var hf: Vector2 = sh + pose["hand_f"]
	var d := hf - sh
	var base := d.angle() if d.length() > 0.5 else 0.0
	return base + pose.get("wrist", 0.0)

func weapon_tip_local() -> Vector2:
	var sh := _shoulder()
	var hand: Vector2 = sh + pose["hand_f"]
	var wl := _weapon_len()
	var a := _blade_angle()
	return hand + Vector2(cos(a), sin(a)) * wl

func _weapon_len() -> float:
	match cfg["weapon"]:
		"spear": return 88.0
		"brush": return 104.0
		"dual": return 34.0
		"fist": return 0.0
		_: return 56.0

func _hip() -> Vector2:
	return Vector2(0, -46) + pose["hip"]

func _shoulder() -> Vector2:
	var h := _hip()
	return h + Vector2(0, -25).rotated(pose["lean"])

func _ik(root: Vector2, target: Vector2, l1: float, l2: float, bend: float) -> Vector2:
	var d := target - root
	var dist := clampf(d.length(), 0.01, l1 + l2 - 0.01)
	var a := atan2(d.y, d.x)
	var cos_k := clampf((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
	var k := acos(cos_k)
	return root + Vector2(cos(a + k * bend), sin(a + k * bend)) * l1

func _c(base: Color) -> Color:
	var c := base.lerp(Color.WHITE, flash)
	c.a *= alpha
	return c

static var TEX := {}

static func load_tex() -> void:
	if not TEX.is_empty():
		return
	for p in ["head", "torso", "skirt", "upperarm", "forearm", "thigh", "shin", "sword", "spear", "brush", "dagger"]:
		TEX[p] = load("res://assets/art/parts/" + p + ".png")

func _flip() -> Transform2D:
	return Transform2D(0.0, Vector2(facing * cfg["scale"], cfg["scale"]), 0.0, Vector2.ZERO)

func _xform(pos: Vector2, rot: float, scl: Vector2) -> void:
	draw_set_transform_matrix(_flip() * Transform2D(rot, scl, 0.0, pos))

func _draw() -> void:
	load_tex()
	draw_set_transform_matrix(_flip())
	var bulk: float = cfg.get("bulk", 1.0)
	var hip := _hip()
	var sh := _shoulder()
	var lean: float = pose["lean"]
	var head_c: Vector2 = sh + Vector2(1, -1).rotated(lean) + pose.get("head", Vector2.ZERO)
	var mod: Color = cfg.get("tex_mod", Color(1, 1, 1, 1))
	mod = mod * (1.0 + flash * 2.6)
	mod.a = alpha
	var mod_d := mod.darkened(0.28)
	# 影子
	draw_circle(Vector2(0, 2), 15 * bulk, Color(0, 0, 0, 0.32 * alpha))
	# 飘带（身后，polyline 避免自相交三角化报错）
	if _scarf.size() > 2:
		var sc := _c(cfg["scarf"])
		var spine := PackedVector2Array()
		for i in _scarf.size():
			spine.append(_scarf[i])
		draw_polyline(spine, sc, 5.0)
		var tip := PackedVector2Array()
		for i in range(2, _scarf.size()):
			tip.append(_scarf[i])
		if tip.size() > 1:
			var sc2 := sc
			sc2.a *= 0.6
			draw_polyline(tip, sc2, 2.5)
	# 后腿 / 后臂
	var fb: Vector2 = hip + pose["foot_b"]
	var kb := _ik(hip, fb, 24, 24, 1.0)
	_draw_limb(hip, kb, fb, TEX["thigh"], TEX["shin"], mod_d)
	var hb: Vector2 = sh + pose["hand_b"]
	var eb := _ik(sh, hb, 15, 15, -1.0)
	_draw_limb(sh, eb, hb, TEX["upperarm"], TEX["forearm"], mod_d)
	# 衣摆
	var sw: float = pose.get("sway", 0.0)
	_draw_part(TEX["skirt"], hip + Vector2(0, -3), lean + sw * 0.012, 37.0, false, mod, Vector2(bulk, 1))
	# 躯干
	_draw_part(TEX["torso"], sh + Vector2(0, -4).rotated(lean), lean, 30.0, false, mod, Vector2(bulk, 1))
	# 头
	_draw_part(TEX["head"], head_c, lean * 0.7, 21.0, true, mod, Vector2.ONE)
	# 帽
	draw_set_transform_matrix(_flip())
	var hat: String = cfg.get("hat", "none")
	if hat == "bamboo":
		draw_colored_polygon(PackedVector2Array([head_c + Vector2(-16, -10), head_c + Vector2(16, -10), head_c + Vector2(0, -22)]), _c(Color("9a8a55")))
	elif hat == "crown":
		draw_colored_polygon(PackedVector2Array([head_c + Vector2(-8, -14), head_c + Vector2(8, -14), head_c + Vector2(5, -27), head_c + Vector2(-5, -27)]), _c(Color("2a2f3c")))
		draw_line(head_c + Vector2(0, -27), head_c + Vector2(0, -34), _c(cfg["trim"]), 2.5)
	# 盾
	if cfg.get("shield", false):
		var hb2: Vector2 = sh + pose["hand_b"]
		draw_circle(hb2 + Vector2(-2, 4), 13.0, _c(Color("4a5a6a")))
		draw_circle(hb2 + Vector2(-2, 4), 13.0, _c(Color("7a9ab0")).darkened(0.0))
		draw_arc(hb2 + Vector2(-2, 4), 13.0, 0, TAU, 20, _c(Color("2a3540")), 2.0)
		draw_circle(hb2 + Vector2(-2, 4), 4.0, _c(cfg["trim"]))
	# 前腿
	var ff: Vector2 = hip + pose["foot_f"]
	var kf := _ik(hip, ff, 24, 24, 1.0)
	_draw_limb(hip, kf, ff, TEX["thigh"], TEX["shin"], mod, true)
	# 前臂 + 武器
	var hf: Vector2 = sh + pose["hand_f"]
	var ef := _ik(sh, hf, 15, 15, -1.0)
	_draw_limb(sh, ef, hf, TEX["upperarm"], TEX["forearm"], mod, true)
	_draw_weapon(hf, mod)
	# 武器拖尾（极淡 motion blur，polyline 避免三角化报错）
	draw_set_transform_matrix(_flip())
	if _trail.size() > 2:
		var tp := PackedVector2Array()
		for t in _trail:
			tp.append(t[0])
		var tc := _c(cfg["blade"])
		tc.a *= 0.14
		draw_polyline(tp, tc, 2.5)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_part(tex: Texture2D, pos: Vector2, rot: float, target_len: float, pivot_bottom: bool, mod: Color, stretch := Vector2.ONE) -> void:
	var tw := tex.get_width()
	var th := tex.get_height()
	var s := target_len / float(th)
	_xform(pos, rot, Vector2(s * stretch.x, s * stretch.y))
	var rect := Rect2(-tw * 0.5, -th if pivot_bottom else 0.0, tw, th)
	draw_texture_rect(tex, rect, false, mod)

func _draw_limb(a: Vector2, k: Vector2, b: Vector2, t1: Texture2D, t2: Texture2D, mod: Color, outline := false) -> void:
	_seg(a, k, t1, mod, outline)
	_seg(k, b, t2, mod, outline)

func _seg(a: Vector2, b: Vector2, tex: Texture2D, mod: Color, outline := false) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.5:
		return
	var tw := tex.get_width()
	var th := tex.get_height()
	var s := len / float(th)
	var rot := d.angle() - PI * 0.5
	var rect := Rect2(-tw * 0.5, -th * 0.06, tw, th)
	if outline:
		var oc := Color(0.06, 0.06, 0.09, 0.85 * alpha)
		for off in [Vector2(-1.6, 0), Vector2(1.6, 0), Vector2(0, -1.6), Vector2(0, 1.6)]:
			_xform(a + off, rot, Vector2(s * 1.35, s))
			draw_texture_rect(tex, rect, false, oc)
	_xform(a, rot, Vector2(s * 1.35, s))
	draw_texture_rect(tex, rect, false, mod)

func _draw_weapon(hand: Vector2, mod: Color) -> void:
	var wname: String = cfg["weapon"]
	if wname == "fist":
		return
	var ang: float = _blade_angle()
	if wname == "bow":
		ang = (_front_elbow() - (_shoulder() + pose["hand_f"])).angle()  # 弓垂直于前臂
		var dir := Vector2(cos(ang), sin(ang))
		var perp := dir.orthogonal()
		var bc := _c(Color("6b5a3e"))
		var pts := PackedVector2Array()
		for i in 9:
			var t := (float(i) / 8 - 0.5) * 2.0
			pts.append(hand + perp * t * 20 + dir * (8 - absf(t) * 8))
		draw_polyline(pts, bc, 3.0)
		draw_line(hand + perp * 20, hand + perp * -20, _c(Color("d8d2c0")), 1.2)
		draw_line(hand - dir * 4, hand + dir * 22, _c(Color("c8c2b0")), 2.0)
		return
	var tex: Texture2D = TEX["sword"]
	var wlen := 56.0
	match wname:
		"spear": tex = TEX["spear"]; wlen = 96.0
		"brush": tex = TEX["brush"]; wlen = 116.0
		"dual": tex = TEX["dagger"]; wlen = 46.0
	var tw := tex.get_width()
	var th := tex.get_height()
	var s := wlen / float(tw)
	var rect := Rect2(-tw * 0.12, -th * 0.5, tw, th)
	var oc := Color(0.06, 0.06, 0.09, 0.8 * alpha)
	for off in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
		_xform(hand + off, ang, Vector2(s, s))
		draw_texture_rect(tex, rect, false, oc)
	_xform(hand, ang, Vector2(s, s))
	draw_texture_rect(tex, rect, false, mod)
	if wname == "dual":
		var hb: Vector2 = _shoulder() + pose["hand_b"]
		_xform(hb, ang + 0.7, Vector2(s, s))
		draw_texture_rect(tex, rect, false, mod)
	# 握拳：手包剑柄，前臂从拳中伸出
	draw_set_transform_matrix(_flip())
	var skin := _c(cfg.get("skin", Color("d8c9a8")))
	draw_circle(hand, 3.8 * cfg.get("bulk", 1.0), skin)
	draw_circle(hand + Vector2(1.0, -1.0), 2.0, skin.darkened(0.1))

# ================= 姿态库 =================
static func _p(over: Dictionary) -> Dictionary:
	var b := {
		"hip": Vector2(0, 0), "lean": 0.06,
		"foot_f": Vector2(7, 46), "foot_b": Vector2(-7, 46),
		"hand_f": Vector2(13, 5), "hand_b": Vector2(-7, 15),
		"wrist": -0.3, "head": Vector2.ZERO, "sway": 0.0,
	}
	b.merge(over, true)
	return b

static func _k(t: float, over: Dictionary, ease := "") -> Dictionary:
	return {"t": t, "p": _p(over), "ease": ease}

static func _static_init() -> void:
	# 预备势：剑置身侧斜前方，剑尖微抬（腕角微调使剑尖上扬）
	POSES["idle"] = [_k(0, {}), _k(2.4, {})]
	POSES["run"] = [
		_k(0, {"foot_f": Vector2(16, 46), "foot_b": Vector2(-12, 38), "hip": Vector2(0, -2), "lean": 0.2, "hand_f": Vector2(10, 8), "wrist": -0.25}),
		_k(0.09, {"foot_f": Vector2(4, 46), "foot_b": Vector2(-4, 46), "hip": Vector2(0, 0), "lean": 0.2, "hand_f": Vector2(13, 6), "wrist": -0.25}),
		_k(0.18, {"foot_f": Vector2(-12, 38), "foot_b": Vector2(16, 46), "hip": Vector2(0, -2), "lean": 0.2, "hand_f": Vector2(15, 8), "wrist": -0.25}),
		_k(0.27, {"foot_f": Vector2(-4, 46), "foot_b": Vector2(4, 46), "hip": Vector2(0, 0), "lean": 0.2, "hand_f": Vector2(13, 6), "wrist": -0.25}),
		_k(0.36, {"foot_f": Vector2(16, 46), "foot_b": Vector2(-12, 38), "hip": Vector2(0, -2), "lean": 0.2, "hand_f": Vector2(10, 8), "wrist": -0.25}),
	]
	POSES["jump"] = [_k(0, {}), _k(0.15, {"foot_f": Vector2(12, 32), "foot_b": Vector2(-10, 36), "lean": 0.08, "hand_f": Vector2(13, 0), "hand_b": Vector2(-10, 4), "wrist": -0.4})]
	POSES["fall"] = [_k(0, {}), _k(0.15, {"foot_f": Vector2(10, 42), "foot_b": Vector2(-12, 40), "lean": -0.04, "hand_f": Vector2(14, 4), "hand_b": Vector2(-12, 6), "wrist": -0.3})]
	POSES["dash"] = [_k(0, {}), _k(0.08, {"lean": 0.55, "hip": Vector2(2, -4), "foot_f": Vector2(-16, 38), "foot_b": Vector2(-24, 42), "hand_f": Vector2(-10, 6), "hand_b": Vector2(-14, 8), "wrist": 0.3, "head": Vector2(2, 1), "sway": 8.0}, "out"), _k(0.2, {"lean": 0.55, "hip": Vector2(2, -4), "foot_f": Vector2(-16, 38), "foot_b": Vector2(-24, 42), "hand_f": Vector2(-10, 6), "hand_b": Vector2(-14, 8), "wrist": 0.3, "head": Vector2(2, 1), "sway": 8.0})]
	POSES["land"] = [_k(0, {"hip": Vector2(0, 8), "lean": 0.14, "foot_f": Vector2(13, 38), "foot_b": Vector2(-13, 38), "hand_f": Vector2(12, 14), "wrist": -0.1}), _k(0.16, {})]
	POSES["hurt"] = [_k(0, {}), _k(0.08, {"lean": -0.35, "hip": Vector2(-5, 3), "foot_f": Vector2(14, 43), "foot_b": Vector2(-4, 43), "hand_f": Vector2(-2, 14), "hand_b": Vector2(-12, 12), "wrist": 0.5, "head": Vector2(-4, 1)}, "out"), _k(0.3, {"lean": -0.2, "hip": Vector2(-3, 2), "hand_f": Vector2(0, 12), "wrist": 0.4})]
	POSES["stagger"] = [_k(0, {"hip": Vector2(0, 9), "lean": -0.12, "foot_f": Vector2(14, 37), "foot_b": Vector2(-14, 37), "hand_f": Vector2(6, 26), "hand_b": Vector2(-8, 26), "wrist": 0.4, "head": Vector2(2, 4)}), _k(0.6, {"hip": Vector2(0, 11), "lean": -0.16, "foot_f": Vector2(14, 35), "foot_b": Vector2(-14, 35), "hand_f": Vector2(6, 28), "hand_b": Vector2(-8, 28), "wrist": 0.45, "head": Vector2(2, 5)}), _k(1.2, {"hip": Vector2(0, 9), "lean": -0.12, "foot_f": Vector2(14, 37), "foot_b": Vector2(-14, 37), "hand_f": Vector2(6, 26), "hand_b": Vector2(-8, 26), "wrist": 0.4, "head": Vector2(2, 4)})]
	POSES["dead"] = [_k(0, {}), _k(0.5, {"hip": Vector2(0, 30), "lean": -0.9, "foot_f": Vector2(22, 16), "foot_b": Vector2(10, 16), "hand_f": Vector2(14, 30), "hand_b": Vector2(-2, 32), "wrist": 0.6, "head": Vector2(6, 8)}, "out")]
	# 格挡：剑竖于体前（腕角使剑身竖起）
	POSES["parry"] = [_k(0, {}), _k(0.06, {"hip": Vector2(0, 4), "lean": -0.06, "foot_f": Vector2(10, 42), "foot_b": Vector2(-12, 42), "hand_f": Vector2(13, -2), "hand_b": Vector2(2, 6), "wrist": -1.3}, "out"), _k(0.2, {"hip": Vector2(0, 4), "lean": -0.06, "foot_f": Vector2(10, 42), "foot_b": Vector2(-12, 42), "hand_f": Vector2(13, -2), "hand_b": Vector2(2, 6), "wrist": -1.3})]
	POSES["cast"] = [_k(0, {}), _k(0.1, {"hand_f": Vector2(20, -6), "hand_b": Vector2(-8, 10), "wrist": 0.9, "lean": 0.12}, "out"), _k(0.3, {"hand_f": Vector2(20, -6), "hand_b": Vector2(-8, 10), "wrist": 0.9, "lean": 0.12})]
	POSES["guard"] = [_k(0, {}), _k(0.12, {"hip": Vector2(0, 3), "lean": -0.05, "hand_f": Vector2(12, 0), "wrist": -1.1, "foot_f": Vector2(11, 44), "foot_b": Vector2(-12, 44)})]
	# ---- 玩家连招（臂与剑成一直线，手走自然弧） ----
	# 横扫：手收胸前蓄势 → 直臂向前扫出
	POSES["atk_l1"] = [_k(0, {"hand_f": Vector2(-4, 0), "wrist": 0.4, "lean": -0.1, "hip": Vector2(-2, 0)}), _k(0.3, {"hand_f": Vector2(24, 4), "wrist": 0.0, "lean": 0.24, "hip": Vector2(4, 0), "foot_f": Vector2(16, 44), "foot_b": Vector2(-8, 46)}, "out"), _k(0.6, {"hand_f": Vector2(18, 8), "wrist": -0.1, "lean": 0.2, "hip": Vector2(3, 0)}), _k(1, {})]
	# 上撩：手前下 → 前上弧形撩起
	POSES["atk_l2"] = [_k(0, {"hand_f": Vector2(14, 14), "wrist": -0.3, "lean": 0.1}), _k(0.3, {"hand_f": Vector2(16, -12), "wrist": 0.3, "lean": -0.06, "hip": Vector2(3, -2)}, "out"), _k(0.6, {"hand_f": Vector2(15, -8), "wrist": 0.2, "lean": -0.04}), _k(1, {})]
	# 大横扫：手后上蓄势 → 充分伸展向前扫
	POSES["atk_l3"] = [_k(0, {"hand_f": Vector2(-8, -6), "hand_b": Vector2(-14, 6), "wrist": 0.5, "lean": -0.22, "hip": Vector2(-4, 2)}), _k(0.32, {"hand_f": Vector2(28, 6), "wrist": 0.0, "lean": 0.38, "hip": Vector2(7, 0), "foot_f": Vector2(20, 44)}, "out"), _k(0.62, {"hand_f": Vector2(24, 8), "wrist": -0.05, "lean": 0.32, "hip": Vector2(6, 0)}), _k(1, {})]
	# 旋斩：手绕环，剑随臂走立圆
	POSES["atk_l4"] = [_k(0, {"hand_f": Vector2(-10, -6), "wrist": 0.4, "lean": -0.1, "hip": Vector2(-2, 0)}), _k(0.45, {"hand_f": Vector2(10, -18), "wrist": 0.2, "lean": 0.1, "hip": Vector2(2, -3), "sway": 10.0}, "out"), _k(0.75, {"hand_f": Vector2(22, 8), "wrist": 0.0, "lean": 0.05, "sway": 6.0}), _k(1, {"hand_f": Vector2(13, 6), "wrist": -0.2})]
	# 刺剑：屈肘提剑至腰间 → 直臂前刺，臂与剑成一直线
	POSES["atk_l5"] = [_k(0, {"hand_f": Vector2(2, 8), "wrist": 0.0, "lean": -0.15, "hip": Vector2(-5, 2)}), _k(0.3, {"hand_f": Vector2(32, 0), "wrist": 0.0, "lean": 0.45, "hip": Vector2(10, -1), "foot_f": Vector2(24, 42), "foot_b": Vector2(-16, 46)}, "out"), _k(0.65, {"hand_f": Vector2(30, 0), "wrist": 0.0, "lean": 0.4, "hip": Vector2(9, -1)}), _k(1, {})]
	# 劈剑：举剑过顶（剑尖斜指后方）→ 直臂劈至体前与肩同高
	POSES["atk_heavy"] = [_k(0, {"hand_f": Vector2(-4, -24), "hand_b": Vector2(-8, -6), "wrist": 0.5, "lean": -0.18, "hip": Vector2(-3, 3)}), _k(0.25, {"hand_f": Vector2(-5, -26), "wrist": 0.55, "lean": -0.2, "hip": Vector2(-4, 4)}), _k(0.42, {"hand_f": Vector2(24, 4), "wrist": 0.0, "lean": 0.34, "hip": Vector2(6, 4), "foot_f": Vector2(18, 44)}, "out"), _k(0.7, {"hand_f": Vector2(22, 6), "wrist": 0.0, "lean": 0.3, "hip": Vector2(5, 4)}), _k(1, {})]
	# 撩剑（挑斩）：剑由下向前上方弧形撩起
	POSES["atk_launcher"] = [_k(0, {"hand_f": Vector2(8, 20), "wrist": -0.2, "lean": 0.1, "hip": Vector2(0, 5)}), _k(0.35, {"hand_f": Vector2(14, -22), "wrist": 0.4, "lean": -0.25, "hip": Vector2(2, -8), "foot_f": Vector2(8, 40), "foot_b": Vector2(-10, 44)}, "out"), _k(0.65, {"hand_f": Vector2(13, -18), "wrist": 0.35, "lean": -0.2, "hip": Vector2(2, -6)}), _k(1, {})]
	POSES["atk_air1"] = [_k(0, {"hand_f": Vector2(-4, -8), "wrist": 0.4, "lean": -0.05, "foot_f": Vector2(10, 32), "foot_b": Vector2(-12, 36)}), _k(0.3, {"hand_f": Vector2(22, 4), "wrist": 0.0, "lean": 0.2, "foot_f": Vector2(10, 32), "foot_b": Vector2(-12, 36)}, "out"), _k(1, {"hand_f": Vector2(14, 6), "wrist": -0.1, "foot_f": Vector2(10, 34), "foot_b": Vector2(-12, 38)})]
	POSES["atk_air2"] = [_k(0, {"hand_f": Vector2(14, 12), "wrist": -0.3, "foot_f": Vector2(10, 32), "foot_b": Vector2(-12, 36)}), _k(0.3, {"hand_f": Vector2(16, -12), "wrist": 0.3, "lean": -0.1, "foot_f": Vector2(12, 30), "foot_b": Vector2(-10, 38)}, "out"), _k(1, {"hand_f": Vector2(14, 4), "wrist": -0.1, "foot_f": Vector2(10, 34), "foot_b": Vector2(-12, 38)})]
	# 下劈：剑尖朝下俯冲
	POSES["atk_plunge"] = [_k(0, {"hand_f": Vector2(10, -6), "wrist": 0.3, "lean": 0.2, "foot_f": Vector2(8, 34), "foot_b": Vector2(-10, 38)}), _k(0.2, {"hand_f": Vector2(8, 16), "wrist": 0.3, "lean": 0.45, "hip": Vector2(0, -4), "foot_f": Vector2(-6, 30), "foot_b": Vector2(-14, 34)}, "out"), _k(1, {"hand_f": Vector2(8, 16), "wrist": 0.3, "lean": 0.45, "hip": Vector2(0, -4), "foot_f": Vector2(-6, 30), "foot_b": Vector2(-14, 34)})]
	# ---- 敌方招式 ----
	POSES["atk_thrust"] = [_k(0, {"hand_f": Vector2(-6, 6), "wrist": 0.0, "lean": -0.12}), _k(0.35, {"hand_f": Vector2(28, 2), "wrist": 0.0, "lean": 0.4, "hip": Vector2(8, 0), "foot_f": Vector2(22, 44)}, "out"), _k(0.65, {"hand_f": Vector2(26, 2), "wrist": 0.0, "lean": 0.35, "hip": Vector2(7, 0)}), _k(1, {})]
	POSES["atk_sweep"] = [_k(0, {"hand_f": Vector2(-8, -12), "wrist": 0.5, "lean": -0.25, "hip": Vector2(-4, 4)}), _k(0.4, {"hand_f": Vector2(24, 10), "wrist": 0.0, "lean": 0.4, "hip": Vector2(8, 5)}, "out"), _k(0.7, {"hand_f": Vector2(22, 12), "wrist": 0.0, "lean": 0.35, "hip": Vector2(7, 5)}), _k(1, {})]
	POSES["atk_throw"] = [_k(0, {"hand_f": Vector2(-8, -12), "wrist": 0.5, "lean": -0.1}), _k(0.35, {"hand_f": Vector2(22, -6), "wrist": 0.2, "lean": 0.25}, "out"), _k(1, {})]
	POSES["atk_claw"] = [_k(0, {"hand_f": Vector2(-6, -8), "lean": -0.15}), _k(0.3, {"hand_f": Vector2(20, 4), "lean": 0.4, "hip": Vector2(5, 0)}, "out"), _k(1, {})]
	POSES["boss_cast"] = [_k(0, {}), _k(0.15, {"hand_f": Vector2(16, -18), "hand_b": Vector2(-10, -8), "wrist": 0.6, "lean": -0.1}, "out"), _k(0.5, {"hand_f": Vector2(16, -18), "hand_b": Vector2(-10, -8), "wrist": 0.6, "lean": -0.1})]