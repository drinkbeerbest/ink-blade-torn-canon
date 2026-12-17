extends Node
## 主流程：标题 → 房间循环（战斗→残卷）→ 精英 → Boss → 结算

var world: World = null
var hud: CanvasLayer
var screens: CanvasLayer
var fade: ColorRect
var _world_holder: Node2D

func _ready() -> void:
	Theme2.load_fonts()
	_world_holder = Node2D.new()
	add_child(_world_holder)
	hud = preload("res://src/ui/hud.gd").new()
	add_child(hud)
	screens = preload("res://src/ui/screens.gd").new()
	add_child(screens)
	var fl := CanvasLayer.new()
	fl.layer = 80
	add_child(fl)
	fade = ColorRect.new()
	fade.color = Color(0.02, 0.02, 0.03, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fl.add_child(fade)
	screens.start_requested.connect(_start_run)
	screens.restart_requested.connect(_start_run)
	screens.resume_requested.connect(_resume)
	screens.title_requested.connect(_to_title)
	screens.choice_made.connect(_on_choice)
	screens.open("title")
	Snd.play_music("title")

func _start_run() -> void:
	get_tree().paused = false
	Game.new_run()
	_load_room(0)

func _load_room(idx: int) -> void:
	Game.room_idx = idx
	Game.state = "playing"
	screens.open("none")
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.22)
	tw.tween_callback(func():
		if world:
			world.queue_free()
			world = null
		Fx.hitstop_left = 0
		Fx.trauma = 0
		Engine.time_scale = 1.0
		world = World.new()
		_world_holder.add_child(world)
		hud.bind(world)
		world.room_cleared.connect(_on_room_cleared)
		world.player.died.connect(_on_player_died)
		var plan: Dictionary = Game.ROOM_PLAN[idx]
		var ch_name: String = Game.CHAPTER_NAMES[plan["chapter"]]
		hud.show_banner(plan["title"], ch_name + " · 第 %d 战" % (idx + 1))
		if idx == 0:
			hud.show_hint("")
		if plan["kind"] == "boss":
			Game.hp = Game.max_hp
			Game.qi = Game.stats["qi_max"]
			hud.show_banner(plan["title"], "调息完毕 · 气血内力充盈 · 决一死战")
			Snd.play_music("boss")
		else:
			Snd.play_music("ch%d" % plan["chapter"])
	)
	tw.tween_property(fade, "color:a", 0.0, 0.3)

func _on_room_cleared() -> void:
	var plan: Dictionary = Game.ROOM_PLAN[Game.room_idx]
	if plan["kind"] == "boss":
		Game.state = "victory"
		Snd.play("victory")
		Snd.stop_music()
		get_tree().create_timer(1.2).timeout.connect(func():
			get_tree().paused = true
			screens.open("victory")
		)
		return
	if plan["kind"] == "elite":
		Game.hp = minf(Game.max_hp, Game.hp + 35)
		Fx.dmg_num(world.player.global_position + Vector2(0, -100), 35, "heal")
	elif plan["kind"] == "fight":
		Game.hp = minf(Game.max_hp, Game.hp + 16)
		Fx.dmg_num(world.player.global_position + Vector2(0, -100), 16, "heal")
	Game.state = "choice"
	get_tree().paused = true
	screens.open("choice", {"choices": Game.roll_choices()})
	Snd.play("scroll")

func _on_choice(id: String) -> void:
	Game.add_scroll(id)
	Snd.play("confirm")
	get_tree().paused = false
	_load_room(Game.room_idx + 1)

func _on_player_died() -> void:
	Game.state = "dead"
	get_tree().create_timer(1.4).timeout.connect(func():
		get_tree().paused = true
		screens.open("death")
	)

func _resume() -> void:
	get_tree().paused = false
	screens.open("none")
	Game.state = "playing"

func _to_title() -> void:
	get_tree().paused = false
	if world:
		world.queue_free()
		world = null
	Game.state = "title"
	screens.open("title")
	Snd.play_music("title")

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		if Game.state == "playing":
			get_tree().paused = true
			Game.state = "paused"
			screens.open("pause")
		elif Game.state == "paused":
			_resume()