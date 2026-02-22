extends Node2D

var player: Fighter
var enemy: Fighter
var cam: Camera2D
var effects: EffectsManager
var hud_layer: CanvasLayer
var hp_bar_player: ProgressBar
var hp_bar_enemy: ProgressBar
var st_bar_player: ProgressBar
var st_bar_enemy: ProgressBar
var _st_bg_p: ColorRect
var _st_bg_e: ColorRect
var game_over: bool = false
var game_over_label: Label

const ARENA_W = 3000.0
const FLOOR_Y = 340.0
const SPAWN_X = 120.0
var ground_node: Node2D

# Joysticks
var joy_move: VirtualJoystick
var joy_attack: VirtualJoystick
var _joy_layer: CanvasLayer

var powerup_spawner: PowerUpSpawner

# ── Round System ──
var p1_round_wins: int = 0
var p2_round_wins: int = 0
const MAX_ROUND_WINS: int = 2
var current_round: int = 1
var round_active: bool = false
var sudden_death_active: bool = false

# Round timer
var round_time: int = 60
var _round_timer: Timer
var _timer_label: Label

# Round UI
var _round_dots_p1: Array[ColorRect] = []
var _round_dots_p2: Array[ColorRect] = []
var _round_label: Label   # "ROUND 1", "FIGHT!", etc.
var _sudden_death_label: Label
var _sudden_death_overlay: ColorRect

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.10, 0.10, 0.16))
	_build_arena()
	_spawn_fighters()
	_setup_camera()
	_setup_effects()
	_build_hud()
	_build_joysticks()
	_setup_powerup_spawner()
	_start_round()

# ══════════  ARENA  ══════════
func _build_arena() -> void:
	ground_node = Node2D.new()
	ground_node.name = "Ground"
	add_child(ground_node)
	var g := StaticBody2D.new()
	g.name = "GroundBody"
	g.position = Vector2(640, FLOOR_Y + 25)
	g.collision_layer = 1; g.collision_mask = 0
	var gs := CollisionShape2D.new()
	var gr := RectangleShape2D.new()
	gr.size = Vector2(ARENA_W, 50); gs.shape = gr
	g.add_child(gs); ground_node.add_child(g)
	var earth := Polygon2D.new()
	earth.polygon = PackedVector2Array([
		Vector2(-ARENA_W/2, FLOOR_Y), Vector2(ARENA_W/2, FLOOR_Y),
		Vector2(ARENA_W/2, FLOOR_Y+300), Vector2(-ARENA_W/2, FLOOR_Y+300)])
	earth.position = Vector2(640, 0)
	earth.color = Color(0.22, 0.16, 0.10)
	ground_node.add_child(earth)
	var grass := Polygon2D.new()
	grass.polygon = PackedVector2Array([
		Vector2(-ARENA_W/2, FLOOR_Y-3), Vector2(ARENA_W/2, FLOOR_Y-3),
		Vector2(ARENA_W/2, FLOOR_Y+4), Vector2(-ARENA_W/2, FLOOR_Y+4)])
	grass.position = Vector2(640, 0)
	grass.color = Color(0.3, 0.6, 0.2)
	ground_node.add_child(grass)
	for i in range(-20, 21):
		var mk := Polygon2D.new()
		var mx = 640 + i * 80.0
		mk.polygon = PackedVector2Array([
			Vector2(mx-1, FLOOR_Y+4), Vector2(mx+1, FLOOR_Y+4),
			Vector2(mx+1, FLOOR_Y+12), Vector2(mx-1, FLOOR_Y+12)])
		mk.color = Color(0.18, 0.13, 0.08)
		ground_node.add_child(mk)
	_wall(Vector2(640 - ARENA_W/2 - 25, 100))
	_wall(Vector2(640 + ARENA_W/2 + 25, 100))

func _wall(pos: Vector2) -> void:
	var w := StaticBody2D.new()
	w.position = pos; w.collision_layer = 1; w.collision_mask = 0
	var s := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(50, 700); s.shape = r
	w.add_child(s); add_child(w)

# ══════════  FIGHTERS  ══════════
func _spawn_fighters() -> void:
	var spawn_y = FLOOR_Y - 91
	player = Fighter.new()
	player.name = "Player"
	player.position = Vector2(640 - SPAWN_X, spawn_y)
	player.fighter_color = Color(0.22, 0.52, 0.92)
	player.facing = 1; player.is_player = true
	player.body_layer = 2; player.body_mask = 1 | 4 | 16
	player.weapon_layer = 8; player.weapon_mask = 1 | 4
	add_child(player)

	enemy = Fighter.new()
	enemy.name = "Enemy"
	enemy.position = Vector2(640 + SPAWN_X, spawn_y)
	enemy.fighter_color = Color(0.88, 0.22, 0.18)
	enemy.facing = -1; enemy.is_player = false
	enemy.body_layer = 4; enemy.body_mask = 1 | 2 | 8
	enemy.weapon_layer = 16; enemy.weapon_mask = 1 | 2
	add_child(enemy)

	player.health_changed.connect(_on_player_hp)
	enemy.health_changed.connect(_on_enemy_hp)
	player.stamina_changed.connect(_on_player_stamina)
	enemy.stamina_changed.connect(_on_enemy_stamina)
	player.died.connect(_on_fighter_died.bind("player"))
	enemy.died.connect(_on_fighter_died.bind("enemy"))

# ══════════  CAMERA  ══════════
func _setup_camera() -> void:
	cam = Camera2D.new()
	cam.name = "Cam"
	cam.position = Vector2(640, 260)
	cam.zoom = Vector2(1.5, 1.5)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 5.0
	add_child(cam)

# ══════════  EFFECTS  ══════════
func _setup_effects() -> void:
	effects = EffectsManager.new()
	effects.name = "Effects"
	effects.setup(cam); add_child(effects)
	player.hit_landed.connect(_on_hit)
	enemy.hit_landed.connect(_on_hit)

func _on_hit(hit_pos: Vector2, hit_dir: Vector2, damage: float, hit_body: RigidBody2D) -> void:
	effects.spawn_blood(hit_pos, int(clampf(damage * 1.5, 5, 25)), hit_dir)
	effects.shake(clampf(damage * 0.6, 3.0, 20.0))
	effects.flash_body_part(hit_body)
	effects.spawn_damage_number(hit_pos, damage)
	if randf() < 0.5:
		effects.spawn_ground_splat(hit_pos, FLOOR_Y)

# ══════════  HUD  ══════════
var _hud_root: Control
var _bg_p: ColorRect
var _bg_e: ColorRect

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.name = "HUD"
	add_child(hud_layer)

	# Full-screen Control as anchor reference
	_hud_root = Control.new()
	_hud_root.name = "HUDRoot"
	_hud_root.anchor_left = 0.0; _hud_root.anchor_top = 0.0
	_hud_root.anchor_right = 1.0; _hud_root.anchor_bottom = 1.0
	_hud_root.offset_left = 0; _hud_root.offset_top = 0
	_hud_root.offset_right = 0; _hud_root.offset_bottom = 0
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(_hud_root)

	# ── Player HP (top-left) ──
	_bg_p = ColorRect.new()
	_bg_p.color = Color(0.1, 0.1, 0.12)
	_bg_p.anchor_left = 0.0; _bg_p.anchor_top = 0.0
	_bg_p.anchor_right = 0.0; _bg_p.anchor_bottom = 0.0
	_bg_p.offset_left = 28; _bg_p.offset_top = 22
	_bg_p.offset_right = 332; _bg_p.offset_bottom = 54
	_hud_root.add_child(_bg_p)

	hp_bar_player = ProgressBar.new()
	hp_bar_player.anchor_left = 0.0; hp_bar_player.anchor_top = 0.0
	hp_bar_player.anchor_right = 0.0; hp_bar_player.anchor_bottom = 0.0
	hp_bar_player.offset_left = 30; hp_bar_player.offset_top = 24
	hp_bar_player.offset_right = 330; hp_bar_player.offset_bottom = 52
	hp_bar_player.min_value = 0; hp_bar_player.max_value = 500; hp_bar_player.value = 500
	hp_bar_player.show_percentage = false
	hp_bar_player.add_theme_stylebox_override("fill", _bar_style(Color(0.22, 0.52, 0.92)))
	hp_bar_player.add_theme_stylebox_override("background", _bar_style(Color(0.15, 0.15, 0.18)))
	_hud_root.add_child(hp_bar_player)

	# ── Enemy HP (top-right) ──
	_bg_e = ColorRect.new()
	_bg_e.color = Color(0.1, 0.1, 0.12)
	_bg_e.anchor_left = 1.0; _bg_e.anchor_top = 0.0
	_bg_e.anchor_right = 1.0; _bg_e.anchor_bottom = 0.0
	_bg_e.offset_left = -332; _bg_e.offset_top = 22
	_bg_e.offset_right = -28; _bg_e.offset_bottom = 54
	_hud_root.add_child(_bg_e)

	hp_bar_enemy = ProgressBar.new()
	hp_bar_enemy.anchor_left = 1.0; hp_bar_enemy.anchor_top = 0.0
	hp_bar_enemy.anchor_right = 1.0; hp_bar_enemy.anchor_bottom = 0.0
	hp_bar_enemy.offset_left = -330; hp_bar_enemy.offset_top = 24
	hp_bar_enemy.offset_right = -30; hp_bar_enemy.offset_bottom = 52
	hp_bar_enemy.min_value = 0; hp_bar_enemy.max_value = 500; hp_bar_enemy.value = 500
	hp_bar_enemy.show_percentage = false
	hp_bar_enemy.add_theme_stylebox_override("fill", _bar_style(Color(0.88, 0.22, 0.18)))
	hp_bar_enemy.add_theme_stylebox_override("background", _bar_style(Color(0.15, 0.15, 0.18)))
	_hud_root.add_child(hp_bar_enemy)

	# ── Player Stamina (below player HP) ──
	_st_bg_p = ColorRect.new()
	_st_bg_p.color = Color(0.1, 0.1, 0.12)
	_st_bg_p.anchor_left = 0.0; _st_bg_p.anchor_top = 0.0
	_st_bg_p.anchor_right = 0.0; _st_bg_p.anchor_bottom = 0.0
	_st_bg_p.offset_left = 28; _st_bg_p.offset_top = 56
	_st_bg_p.offset_right = 332; _st_bg_p.offset_bottom = 76
	_hud_root.add_child(_st_bg_p)

	st_bar_player = ProgressBar.new()
	st_bar_player.anchor_left = 0.0; st_bar_player.anchor_top = 0.0
	st_bar_player.anchor_right = 0.0; st_bar_player.anchor_bottom = 0.0
	st_bar_player.offset_left = 30; st_bar_player.offset_top = 58
	st_bar_player.offset_right = 330; st_bar_player.offset_bottom = 74
	st_bar_player.min_value = 0; st_bar_player.max_value = 1000; st_bar_player.value = 1000
	st_bar_player.show_percentage = false
	st_bar_player.add_theme_stylebox_override("fill", _bar_style(Color(0.95, 0.75, 0.15)))
	st_bar_player.add_theme_stylebox_override("background", _bar_style(Color(0.15, 0.15, 0.18)))
	_hud_root.add_child(st_bar_player)

	# ── Enemy Stamina (below enemy HP) ──
	_st_bg_e = ColorRect.new()
	_st_bg_e.color = Color(0.1, 0.1, 0.12)
	_st_bg_e.anchor_left = 1.0; _st_bg_e.anchor_top = 0.0
	_st_bg_e.anchor_right = 1.0; _st_bg_e.anchor_bottom = 0.0
	_st_bg_e.offset_left = -332; _st_bg_e.offset_top = 56
	_st_bg_e.offset_right = -28; _st_bg_e.offset_bottom = 76
	_hud_root.add_child(_st_bg_e)

	st_bar_enemy = ProgressBar.new()
	st_bar_enemy.anchor_left = 1.0; st_bar_enemy.anchor_top = 0.0
	st_bar_enemy.anchor_right = 1.0; st_bar_enemy.anchor_bottom = 0.0
	st_bar_enemy.offset_left = -330; st_bar_enemy.offset_top = 58
	st_bar_enemy.offset_right = -30; st_bar_enemy.offset_bottom = 74
	st_bar_enemy.min_value = 0; st_bar_enemy.max_value = 1000; st_bar_enemy.value = 1000
	st_bar_enemy.show_percentage = false
	st_bar_enemy.add_theme_stylebox_override("fill", _bar_style(Color(0.95, 0.65, 0.1)))
	st_bar_enemy.add_theme_stylebox_override("background", _bar_style(Color(0.15, 0.15, 0.18)))
	_hud_root.add_child(st_bar_enemy)

	# ── Timer (top-center) ──
	_timer_label = Label.new()
	_timer_label.text = "60"
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.anchor_left = 0.5; _timer_label.anchor_top = 0.0
	_timer_label.anchor_right = 0.5; _timer_label.anchor_bottom = 0.0
	_timer_label.offset_left = -30; _timer_label.offset_top = 6
	_timer_label.offset_right = 30; _timer_label.offset_bottom = 42
	_timer_label.add_theme_font_size_override("font_size", 32)
	_timer_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_hud_root.add_child(_timer_label)

	# ── Round indicator dots — P1 (left, below timer area) ──
	for i in MAX_ROUND_WINS:
		var dot := ColorRect.new()
		dot.anchor_left = 0.5; dot.anchor_top = 0.0
		dot.anchor_right = 0.5; dot.anchor_bottom = 0.0
		dot.offset_left = -50 + i * 18; dot.offset_top = 44
		dot.offset_right = -50 + i * 18 + 12; dot.offset_bottom = 56
		dot.color = Color(0.25, 0.25, 0.3)  # dim = not won
		_hud_root.add_child(dot)
		_round_dots_p1.append(dot)

	# ── Round indicator dots — P2 (right, below timer area) ──
	for i in MAX_ROUND_WINS:
		var dot := ColorRect.new()
		dot.anchor_left = 0.5; dot.anchor_top = 0.0
		dot.anchor_right = 0.5; dot.anchor_bottom = 0.0
		dot.offset_left = 38 + i * 18; dot.offset_top = 44
		dot.offset_right = 38 + i * 18 + 12; dot.offset_bottom = 56
		dot.color = Color(0.25, 0.25, 0.3)
		_hud_root.add_child(dot)
		_round_dots_p2.append(dot)

	# ── Round announce label (center) ──
	_round_label = Label.new()
	_round_label.text = ""
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_round_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_round_label.anchor_left = 0.5; _round_label.anchor_top = 0.4
	_round_label.anchor_right = 0.5; _round_label.anchor_bottom = 0.4
	_round_label.offset_left = -300; _round_label.offset_top = -40
	_round_label.offset_right = 300; _round_label.offset_bottom = 40
	_round_label.add_theme_font_size_override("font_size", 52)
	_round_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.5))
	_round_label.visible = false
	_hud_root.add_child(_round_label)

	# ── Sudden Death label ──
	_sudden_death_label = Label.new()
	_sudden_death_label.text = "⚠ SUDDEN DEATH ⚠"
	_sudden_death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sudden_death_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sudden_death_label.anchor_left = 0.5; _sudden_death_label.anchor_top = 0.35
	_sudden_death_label.anchor_right = 0.5; _sudden_death_label.anchor_bottom = 0.35
	_sudden_death_label.offset_left = -300; _sudden_death_label.offset_top = -30
	_sudden_death_label.offset_right = 300; _sudden_death_label.offset_bottom = 30
	_sudden_death_label.add_theme_font_size_override("font_size", 44)
	_sudden_death_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.15))
	_sudden_death_label.visible = false
	_hud_root.add_child(_sudden_death_label)

	# ── Sudden Death red overlay ──
	_sudden_death_overlay = ColorRect.new()
	_sudden_death_overlay.anchor_left = 0.0; _sudden_death_overlay.anchor_top = 0.0
	_sudden_death_overlay.anchor_right = 1.0; _sudden_death_overlay.anchor_bottom = 1.0
	_sudden_death_overlay.offset_left = 0; _sudden_death_overlay.offset_top = 0
	_sudden_death_overlay.offset_right = 0; _sudden_death_overlay.offset_bottom = 0
	_sudden_death_overlay.color = Color(0.8, 0.0, 0.0, 0.08)
	_sudden_death_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sudden_death_overlay.visible = false
	_hud_root.add_child(_sudden_death_overlay)

	# ── Game over label (dead center) ──
	game_over_label = Label.new()
	game_over_label.text = ""
	game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_over_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	game_over_label.anchor_left = 0.5; game_over_label.anchor_top = 0.5
	game_over_label.anchor_right = 0.5; game_over_label.anchor_bottom = 0.5
	game_over_label.offset_left = -350; game_over_label.offset_top = -60
	game_over_label.offset_right = 350; game_over_label.offset_bottom = 60
	game_over_label.add_theme_font_size_override("font_size", 56)
	game_over_label.add_theme_color_override("font_color", Color(1, 0.9, 0.2))
	game_over_label.visible = false
	_hud_root.add_child(game_over_label)

	# Round timer (1 second ticks)
	_round_timer = Timer.new()
	_round_timer.wait_time = 1.0
	_round_timer.one_shot = false
	_round_timer.timeout.connect(_on_round_timer_tick)
	add_child(_round_timer)

	# Connect viewport resize for responsive scaling
	get_viewport().size_changed.connect(_on_viewport_resized)

func _bar_style(color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = 4; sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4; sb.corner_radius_bottom_right = 4
	return sb

func _on_viewport_resized() -> void:
	var vp = get_viewport().get_visible_rect().size
	var is_landscape = vp.x > vp.y

	# ── Scale health bars for landscape ──
	var bar_w = 420.0 if is_landscape else 300.0
	var bar_h = 32.0 if is_landscape else 28.0
	var bar_bg_extra = 4.0  # bg is 2px larger on each side

	# Player HP (top-left)
	_bg_p.offset_left = 28; _bg_p.offset_top = 22
	_bg_p.offset_right = 28 + bar_w + bar_bg_extra; _bg_p.offset_bottom = 22 + bar_h + bar_bg_extra
	hp_bar_player.offset_left = 30; hp_bar_player.offset_top = 24
	hp_bar_player.offset_right = 30 + bar_w; hp_bar_player.offset_bottom = 24 + bar_h

	# Enemy HP (top-right) — negative offsets from right edge
	_bg_e.offset_left = -(28 + bar_w + bar_bg_extra); _bg_e.offset_top = 22
	_bg_e.offset_right = -28; _bg_e.offset_bottom = 22 + bar_h + bar_bg_extra
	hp_bar_enemy.offset_left = -(30 + bar_w); hp_bar_enemy.offset_top = 24
	hp_bar_enemy.offset_right = -30; hp_bar_enemy.offset_bottom = 24 + bar_h

	# ── Scale stamina bars (below HP bars) ──
	var st_h = 18.0 if is_landscape else 16.0
	var st_top = 22 + bar_h + bar_bg_extra + 4.0  # 4px gap below HP bg

	# Player stamina (top-left, below HP)
	_st_bg_p.offset_left = 28; _st_bg_p.offset_top = st_top
	_st_bg_p.offset_right = 28 + bar_w + bar_bg_extra; _st_bg_p.offset_bottom = st_top + st_h + bar_bg_extra
	st_bar_player.offset_left = 30; st_bar_player.offset_top = st_top + 2
	st_bar_player.offset_right = 30 + bar_w; st_bar_player.offset_bottom = st_top + 2 + st_h

	# Enemy stamina (top-right, below HP)
	_st_bg_e.offset_left = -(28 + bar_w + bar_bg_extra); _st_bg_e.offset_top = st_top
	_st_bg_e.offset_right = -28; _st_bg_e.offset_bottom = st_top + st_h + bar_bg_extra
	st_bar_enemy.offset_left = -(30 + bar_w); st_bar_enemy.offset_top = st_top + 2
	st_bar_enemy.offset_right = -30; st_bar_enemy.offset_bottom = st_top + 2 + st_h

	# ── Scale joysticks for landscape ──
	var joy_scale = 1.30 if is_landscape else 1.0
	var new_radius = 88.0 * joy_scale
	var new_knob = 30.0 * joy_scale
	var new_max = 68.0 * joy_scale

	if joy_move:
		joy_move.base_radius = new_radius
		joy_move.knob_radius = new_knob
		joy_move.max_distance = new_max
		joy_move.queue_redraw()
	if joy_attack:
		joy_attack.base_radius = new_radius
		joy_attack.knob_radius = new_knob
		joy_attack.max_distance = new_max
		joy_attack.queue_redraw()

func _on_player_hp(cur: float, mx: float) -> void:
	if hp_bar_player: hp_bar_player.value = cur
func _on_enemy_hp(cur: float, mx: float) -> void:
	if hp_bar_enemy: hp_bar_enemy.value = cur

func _on_player_stamina(cur: float, mx: float) -> void:
	if st_bar_player:
		st_bar_player.value = cur
		_flash_stamina_bar(st_bar_player, cur, mx)
func _on_enemy_stamina(cur: float, mx: float) -> void:
	if st_bar_enemy:
		st_bar_enemy.value = cur
		_flash_stamina_bar(st_bar_enemy, cur, mx)

## Flash the stamina bar red when below 200
func _flash_stamina_bar(bar: ProgressBar, cur: float, _mx: float) -> void:
	if cur < 200.0:
		var flash_style = _bar_style(Color(0.9, 0.2, 0.15))
		bar.add_theme_stylebox_override("fill", flash_style)
	else:
		# Restore normal color
		var normal_color = Color(0.95, 0.75, 0.15) if bar == st_bar_player else Color(0.95, 0.65, 0.1)
		bar.add_theme_stylebox_override("fill", _bar_style(normal_color))

# ══════════  JOYSTICKS  ══════════
func _build_joysticks() -> void:
	_joy_layer = CanvasLayer.new()
	_joy_layer.name = "JoystickLayer"
	_joy_layer.layer = 10
	add_child(_joy_layer)

	# Full-screen Control as anchor reference
	var root_ctrl = Control.new()
	root_ctrl.name = "JoystickRoot"
	root_ctrl.anchor_left = 0.0
	root_ctrl.anchor_top = 0.0
	root_ctrl.anchor_right = 1.0
	root_ctrl.anchor_bottom = 1.0
	root_ctrl.offset_left = 0
	root_ctrl.offset_top = 0
	root_ctrl.offset_right = 0
	root_ctrl.offset_bottom = 0
	root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_layer.add_child(root_ctrl)

	var joy_w = 200.0
	var joy_h = 200.0
	var margin = 25.0

	# ── Left joystick — MOVEMENT (anchored bottom-left) ──
	joy_move = VirtualJoystick.new()
	joy_move.name = "JoyMove"
	# Anchor to bottom-left corner
	joy_move.anchor_left = 0.0
	joy_move.anchor_top = 1.0
	joy_move.anchor_right = 0.0
	joy_move.anchor_bottom = 1.0
	# Offsets: right & down from anchor point
	joy_move.offset_left = margin
	joy_move.offset_top = -(joy_h + margin)
	joy_move.offset_right = margin + joy_w
	joy_move.offset_bottom = -margin
	joy_move.base_radius = 88.0
	joy_move.knob_radius = 30.0
	joy_move.max_distance = 68.0
	joy_move.base_color = Color(0.3, 0.7, 1.0, 0.2)
	joy_move.knob_color = Color(0.3, 0.7, 1.0, 0.5)
	joy_move.active_color = Color(0.3, 0.8, 1.0, 0.8)
	joy_move.label_text = "MOVE"
	joy_move.joystick_input.connect(_on_move_joy)
	joy_move.joystick_released.connect(_on_move_released)
	root_ctrl.add_child(joy_move)

	# ── Right joystick — ATTACK (anchored bottom-right) ──
	joy_attack = VirtualJoystick.new()
	joy_attack.name = "JoyAttack"
	# Anchor to bottom-right corner
	joy_attack.anchor_left = 1.0
	joy_attack.anchor_top = 1.0
	joy_attack.anchor_right = 1.0
	joy_attack.anchor_bottom = 1.0
	# Offsets: left & up from anchor point (negative)
	joy_attack.offset_left = -(joy_w + margin)
	joy_attack.offset_top = -(joy_h + margin)
	joy_attack.offset_right = -margin
	joy_attack.offset_bottom = -margin
	joy_attack.base_radius = 88.0
	joy_attack.knob_radius = 30.0
	joy_attack.max_distance = 68.0
	joy_attack.base_color = Color(1.0, 0.4, 0.2, 0.2)
	joy_attack.knob_color = Color(1.0, 0.4, 0.2, 0.5)
	joy_attack.active_color = Color(1.0, 0.5, 0.2, 0.8)
	joy_attack.label_text = "ATTACK"
	joy_attack.joystick_flick.connect(_on_attack_flick)
	joy_attack.joystick_input.connect(_on_attack_joy)
	joy_attack.joystick_released.connect(_on_attack_released)
	root_ctrl.add_child(joy_attack)

func _on_move_joy(dir: Vector2) -> void:
	if game_over or not round_active: return
	player.move_direction = dir.x * player.facing

func _on_move_released() -> void:
	player.move_direction = 0.0

var _attack_accumulator: float = 0.0

func _on_attack_joy(dir: Vector2) -> void:
	if game_over or not round_active: return
	player.is_attacking = true
	_attack_accumulator += dir.length() * 0.016
	if _attack_accumulator > 0.15:
		var strength = clampf(dir.length() * 1.5, 0.5, 2.0)
		player.swing_arm("r", dir, strength)
		if dir.length() > 0.7:
			player.swing_arm("l", Vector2(-dir.x, dir.y) * 0.5, strength * 0.4)
		_attack_accumulator = 0.0

func _on_attack_released() -> void:
	player.is_attacking = false

func _on_attack_flick(dir: Vector2, strength: float) -> void:
	if game_over or not round_active: return
	player.swing_arm("r", dir, strength * 2.5)
	player.is_attacking = false

# ══════════  PHYSICS  ══════════
var _knockout_active: bool = false

func _physics_process(delta: float) -> void:
	if not game_over:
		if not _knockout_active:
			_update_camera()
		_run_ai(delta)

func _input(event: InputEvent) -> void:
	if game_over:
		if event is InputEventMouseButton and event.pressed:
			_restart_match()

func _update_camera() -> void:
	if not player or not enemy: return
	if not player.parts.has("torso") or not enemy.parts.has("torso"): return
	var pt = player.parts["torso"].global_position
	var et = enemy.parts["torso"].global_position
	var mid = (pt + et) / 2.0
	cam.position = lerp(cam.position, Vector2(mid.x, mid.y - 40), 0.08)
	var dist = pt.distance_to(et)
	var z = clampf(800.0 / max(dist, 1.0), 0.6, 1.5)
	cam.zoom = lerp(cam.zoom, Vector2(z, z), 0.04)

# ══════════  AI (PAUSED)  ══════════
var _ai_timer: float = 0.0
var _ai_move_timer: float = 0.0

func _run_ai(delta: float) -> void:
	return  # PAUSED — testing player movement

# ══════════  ROUND SYSTEM  ══════════

func _start_round() -> void:
	round_active = false
	sudden_death_active = false
	_sudden_death_label.visible = false
	_sudden_death_overlay.visible = false
	game_over_label.visible = false

	# Reset fighters
	var spawn_y = FLOOR_Y - 91
	player.reset_for_round(Vector2(640 - SPAWN_X, spawn_y))
	enemy.reset_for_round(Vector2(640 + SPAWN_X, spawn_y))

	# Reset camera
	cam.position = Vector2(640, 260)
	cam.zoom = Vector2(1.5, 1.5)
	cam.offset = Vector2.ZERO
	Engine.time_scale = 1.0
	_knockout_active = false

	# Reset timer
	round_time = 60
	_timer_label.text = "60"

	# Remove any existing power-ups
	if powerup_spawner and is_instance_valid(powerup_spawner.current_powerup):
		powerup_spawner.current_powerup.queue_free()

	# Show round announce
	await _show_round_announce()

	# Start the round
	round_active = true
	_round_timer.start()

func _show_round_announce() -> void:
	_round_label.visible = true

	# "ROUND X"
	_round_label.text = "ROUND %d" % current_round
	_round_label.modulate = Color(1, 1, 1, 0)
	var tw1 := create_tween()
	tw1.tween_property(_round_label, "modulate:a", 1.0, 0.3)
	await tw1.finished
	await get_tree().create_timer(0.8).timeout

	# "FIGHT!"
	_round_label.text = "FIGHT!"
	_round_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.1))
	var tw2 := create_tween()
	tw2.tween_property(_round_label, "modulate:a", 0.0, 0.5).set_delay(0.5)
	await tw2.finished
	_round_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.5))
	_round_label.visible = false

func _on_round_timer_tick() -> void:
	if not round_active:
		return
	round_time -= 1
	_timer_label.text = str(round_time)

	# Flash timer red when low
	if round_time <= 10:
		_timer_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.15))
	else:
		_timer_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))

	if round_time <= 0:
		_round_timer.stop()
		_on_time_up()

func _on_time_up() -> void:
	round_active = false

	# Compare HP — higher HP wins
	if player.health > enemy.health:
		await _end_round("player")
	elif enemy.health > player.health:
		await _end_round("enemy")
	else:
		# Equal HP → Sudden Death
		await _trigger_sudden_death()

func _trigger_sudden_death() -> void:
	sudden_death_active = true

	# Set both HP to 1
	player.health = 1.0
	player.max_health = 1.0
	player.health_changed.emit(player.health, player.max_health)
	hp_bar_player.max_value = 1
	hp_bar_player.value = 1

	enemy.health = 1.0
	enemy.max_health = 1.0
	enemy.health_changed.emit(enemy.health, enemy.max_health)
	hp_bar_enemy.max_value = 1
	hp_bar_enemy.value = 1

	# Show SUDDEN DEATH UI
	_sudden_death_label.visible = true
	_sudden_death_overlay.visible = true

	# Animate label
	_sudden_death_label.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(_sudden_death_label, "modulate:a", 1.0, 0.4)
	await tw.finished

	# Screen shake for drama
	effects.shake(15.0)

	await get_tree().create_timer(1.0).timeout

	# Fade out label but keep overlay
	var tw2 := create_tween()
	tw2.tween_property(_sudden_death_label, "modulate:a", 0.0, 0.5)
	await tw2.finished
	_sudden_death_label.visible = false

	round_active = true  # Resume fighting — first hit wins

func _on_fighter_died(who: String) -> void:
	if not round_active and not sudden_death_active:
		return

	round_active = false
	_round_timer.stop()

	# Determine winner (opposite of who died)
	var winner = "enemy" if who == "player" else "player"
	await _end_round(winner)

func _end_round(winner: String) -> void:
	round_active = false
	_round_timer.stop()

	# Cinematic knockout effect
	await trigger_knockout_effect()

	# Award win
	if winner == "player":
		p1_round_wins += 1
	else:
		p2_round_wins += 1

	_update_round_dots()

	# Show round result
	var result_text = "P1 WINS ROUND!" if winner == "player" else "P2 WINS ROUND!"
	_round_label.text = result_text
	_round_label.visible = true
	_round_label.modulate = Color(1, 1, 1, 0)
	var tw := create_tween()
	tw.tween_property(_round_label, "modulate:a", 1.0, 0.3)
	await tw.finished
	await get_tree().create_timer(1.5).timeout

	var tw2 := create_tween()
	tw2.tween_property(_round_label, "modulate:a", 0.0, 0.4)
	await tw2.finished
	_round_label.visible = false

	# Reset sudden death state
	if sudden_death_active:
		sudden_death_active = false
		_sudden_death_overlay.visible = false
		# Restore max HP for next round
		player.max_health = 500.0
		enemy.max_health = 500.0
		hp_bar_player.max_value = 500
		hp_bar_enemy.max_value = 500

	# Check for match end
	if p1_round_wins >= MAX_ROUND_WINS:
		_end_match("PLAYER 1 WINS!")
	elif p2_round_wins >= MAX_ROUND_WINS:
		_end_match("PLAYER 2 WINS!")
	else:
		# Next round
		current_round += 1
		await get_tree().create_timer(0.5).timeout
		_start_round()

func _update_round_dots() -> void:
	for i in MAX_ROUND_WINS:
		_round_dots_p1[i].color = Color(0.2, 0.6, 1.0) if i < p1_round_wins else Color(0.25, 0.25, 0.3)
		_round_dots_p2[i].color = Color(1.0, 0.3, 0.15) if i < p2_round_wins else Color(0.25, 0.25, 0.3)

func _end_match(msg: String) -> void:
	game_over = true
	game_over_label.text = msg + "\n(tap to restart)"
	game_over_label.visible = true

func _restart_match() -> void:
	game_over = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()

# ══════════  CINEMATIC KNOCKOUT  ══════════

## Reusable cinematic knockout effect.
## Call for: knockouts, critical hits, special moves, boss fights.
func trigger_knockout_effect() -> void:
	_knockout_active = true

	# ── 1. Determine focus point (midpoint of fighters) ──
	var focus_pos := Vector2(640, 260)
	if player and enemy and player.parts.has("torso") and enemy.parts.has("torso"):
		var pt = player.parts["torso"].global_position
		var et = enemy.parts["torso"].global_position
		focus_pos = (pt + et) / 2.0

	# ── 2. Slow motion ──
	Engine.time_scale = 0.2

	# ── 3. Camera zoom-in on the action ──
	var zoom_tween := create_tween()
	zoom_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	zoom_tween.set_speed_scale(1.0 / Engine.time_scale)
	zoom_tween.tween_property(cam, "zoom", Vector2(2.2, 2.2), 0.15) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	cam.position = focus_pos + Vector2(0, -20)

	# ── 4. Heavy screen shake ──
	effects.shake(25.0)

	# ── 5. Hold slow-mo for 0.3 real seconds ──
	await get_tree().create_timer(0.3, true, false, true).timeout

	# ── 6. Smoothly restore time_scale and zoom ──
	var restore_tween := create_tween()
	restore_tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	restore_tween.set_parallel(true)
	restore_tween.tween_method(_set_time_scale, 0.2, 1.0, 0.4) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	restore_tween.tween_property(cam, "zoom", Vector2(1.5, 1.5), 0.5) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)

	await restore_tween.finished

	# ── 7. Ensure clean state ──
	Engine.time_scale = 1.0
	_knockout_active = false

func _set_time_scale(value: float) -> void:
	Engine.time_scale = value

# ══════════  POWER-UP SPAWNER  ══════════
func _setup_powerup_spawner() -> void:
	powerup_spawner = PowerUpSpawner.new()
	powerup_spawner.name = "PowerUpSpawner"
	powerup_spawner.ground_y = FLOOR_Y
	powerup_spawner.player = player
	powerup_spawner.enemy = enemy
	add_child(powerup_spawner)
