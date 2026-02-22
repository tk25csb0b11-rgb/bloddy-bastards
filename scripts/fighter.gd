extends Node2D
class_name Fighter

signal health_changed(current_hp: float, max_hp: float)
signal stamina_changed(current_stamina: float, max_stamina: float)
signal died()
signal hit_landed(hit_pos: Vector2, hit_dir: Vector2, damage: float, hit_body: RigidBody2D)

# --- Config ---
var fighter_color: Color = Color(0.85, 0.2, 0.2)
var facing: int = 1
var is_player: bool = true

var body_layer: int  = 2
var body_mask: int   = 1 | 4 | 16
var weapon_layer: int = 8
var weapon_mask: int  = 1 | 4

# --- Health ---
var health: float     = 500.0
var max_health: float = 500.0
var is_dead: bool     = false

# --- Stamina ---
var stamina: float      = 1000.0
var max_stamina: float   = 1000.0
const STAMINA_COST: float       = 15.0
const STAMINA_REGEN: float      = 150.0  # per second
const STAMINA_REGEN_DELAY: float = 0.5   # seconds after last attack before regen starts
var _stamina_regen_cooldown: float = 0.0

# --- Body ---
var parts: Dictionary = {}
var weapon_r: RigidBody2D
var weapon_l: RigidBody2D
var _hit_cooldown_r: float = 0.0
var _hit_cooldown_l: float = 0.0
var _spawn_global_y: float = 0.0
var _walk_phase: float = 0.0
var move_direction: float = 0.0
var MOVE_FORCE: float = 4200.0
var base_move_force: float = 4200.0
var speed_boost_active: bool = false
var is_attacking: bool = false  # set by game manager when attack joystick active

# ── Dimensions ──
const HEAD_R  = 16.0
const TORSO   = Vector2(26, 54)
const U_ARM   = Vector2(12, 30)
const L_ARM   = Vector2(10, 26)
const U_LEG   = Vector2(15, 34)
const L_LEG   = Vector2(13, 30)
const WEAPON  = Vector2(6, 48)

const ANG_DAMP = 5.0
const LIN_DAMP = 0.3
const WALK_STRIDE = 0.55
const WALK_KNEE_BEND = 0.7
const WALK_SPEED = 0.08

func _ready() -> void:
	_build_ragdoll()
	_spawn_global_y = global_position.y

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_apply_muscles(delta)
	_apply_movement(delta)
	_update_stamina(delta)
	if _hit_cooldown_r > 0: _hit_cooldown_r -= delta
	if _hit_cooldown_l > 0: _hit_cooldown_l -= delta

# ══════════════════  BUILD  ══════════════════
func _build_ragdoll() -> void:
	parts["torso"] = _rect("Torso", Vector2.ZERO, TORSO, 4.0)

	var neck_y = -TORSO.y / 2.0
	parts["head"] = _circle("Head", Vector2(0, neck_y - HEAD_R), HEAD_R, 0.8)
	parts["head"].gravity_scale = 0.1
	_pin(parts["torso"], parts["head"], Vector2(0, neck_y))

	# Right arm (facing side)
	var sh_r = Vector2(facing * (TORSO.x / 2.0 + 2), neck_y + 10)
	parts["uarm_r"] = _rect("UArmR", sh_r + Vector2(0, U_ARM.y / 2.0), U_ARM, 1.0)
	_pin(parts["torso"], parts["uarm_r"], sh_r)
	var elbow_r = sh_r + Vector2(0, U_ARM.y)
	parts["larm_r"] = _rect("LArmR", elbow_r + Vector2(0, L_ARM.y / 2.0), L_ARM, 0.7)
	_pin(parts["uarm_r"], parts["larm_r"], elbow_r)
	var wrist_r = elbow_r + Vector2(0, L_ARM.y)
	weapon_r = _rect("WeaponR", wrist_r + Vector2(facing * WEAPON.y / 2.0, 0),
					Vector2(WEAPON.y, WEAPON.x), 1.2, Color(0.72, 0.72, 0.78))
	weapon_r.collision_layer = weapon_layer
	weapon_r.collision_mask  = weapon_mask
	weapon_r.contact_monitor = true
	weapon_r.max_contacts_reported = 4
	weapon_r.body_entered.connect(_on_weapon_hit_r)
	_pin(parts["larm_r"], weapon_r, wrist_r)

	# Left arm (off-side)
	var sh_l = Vector2(-facing * (TORSO.x / 2.0 + 2), neck_y + 10)
	parts["uarm_l"] = _rect("UArmL", sh_l + Vector2(0, U_ARM.y / 2.0), U_ARM, 1.0)
	_pin(parts["torso"], parts["uarm_l"], sh_l)
	var elbow_l = sh_l + Vector2(0, U_ARM.y)
	parts["larm_l"] = _rect("LArmL", elbow_l + Vector2(0, L_ARM.y / 2.0), L_ARM, 0.7)
	_pin(parts["uarm_l"], parts["larm_l"], elbow_l)
	var wrist_l = elbow_l + Vector2(0, L_ARM.y)
	weapon_l = _rect("WeaponL", wrist_l + Vector2(-facing * WEAPON.y / 2.0, 0),
					Vector2(WEAPON.y, WEAPON.x), 1.2, Color(0.55, 0.4, 0.25))
	weapon_l.collision_layer = weapon_layer
	weapon_l.collision_mask  = weapon_mask
	weapon_l.contact_monitor = true
	weapon_l.max_contacts_reported = 4
	weapon_l.body_entered.connect(_on_weapon_hit_l)
	_pin(parts["larm_l"], weapon_l, wrist_l)

	# Legs
	var hip_y = TORSO.y / 2.0
	for i in 2:
		var tag = "front" if i == 0 else "back"
		var xo  = 4.0 if i == 0 else -4.0
		var hip = Vector2(xo, hip_y)
		var ul = _rect("ULeg_" + tag, hip + Vector2(0, U_LEG.y / 2.0), U_LEG, 2.0)
		parts["uleg_" + tag] = ul
		_pin(parts["torso"], ul, hip)
		var knee = hip + Vector2(0, U_LEG.y)
		var ll = _rect("LLeg_" + tag, knee + Vector2(0, L_LEG.y / 2.0), L_LEG, 1.5)
		parts["lleg_" + tag] = ll
		_pin(ul, ll, knee)

	var all: Array = parts.values()
	all.append(weapon_r); all.append(weapon_l)
	for a_i in range(all.size()):
		for b_i in range(a_i + 1, all.size()):
			all[a_i].add_collision_exception_with(all[b_i])

# ══════════════════  HELPERS  ══════════════════
func _rect(n: String, pos: Vector2, sz: Vector2, m: float,
			col: Color = fighter_color) -> RigidBody2D:
	var b := RigidBody2D.new()
	b.name = n; b.position = pos; b.mass = m
	b.angular_damp = ANG_DAMP; b.linear_damp = LIN_DAMP
	b.collision_layer = body_layer; b.collision_mask = body_mask
	b.gravity_scale = 0.35
	b.continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
	var mat := PhysicsMaterial.new()
	mat.friction = 1.0; mat.bounce = 0.0
	b.physics_material_override = mat
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new(); r.size = sz; cs.shape = r
	b.add_child(cs)
	var outline := Polygon2D.new()
	var ho = sz / 2.0 + Vector2(2, 2)
	outline.polygon = PackedVector2Array([
		Vector2(-ho.x, -ho.y), Vector2(ho.x, -ho.y),
		Vector2(ho.x,  ho.y),  Vector2(-ho.x,  ho.y)])
	outline.color = Color(0.05, 0.05, 0.08)
	b.add_child(outline)
	var v := Polygon2D.new()
	var h = sz / 2.0
	v.polygon = PackedVector2Array([
		Vector2(-h.x, -h.y), Vector2(h.x, -h.y),
		Vector2(h.x,  h.y),  Vector2(-h.x,  h.y)])
	v.color = col
	b.add_child(v)
	add_child(b)
	return b

func _circle(n: String, pos: Vector2, rad: float, m: float) -> RigidBody2D:
	var b := RigidBody2D.new()
	b.name = n; b.position = pos; b.mass = m
	b.angular_damp = ANG_DAMP; b.linear_damp = LIN_DAMP
	b.collision_layer = body_layer; b.collision_mask = body_mask
	b.gravity_scale = 0.35
	b.continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
	var mat := PhysicsMaterial.new()
	mat.friction = 1.0; mat.bounce = 0.0
	b.physics_material_override = mat
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new(); c.radius = rad; cs.shape = c
	b.add_child(cs)
	var outline := Polygon2D.new()
	var opts := PackedVector2Array()
	for i in 24:
		var a = i * TAU / 24.0
		opts.append(Vector2(cos(a), sin(a)) * (rad + 2))
	outline.polygon = opts; outline.color = Color(0.05, 0.05, 0.08)
	b.add_child(outline)
	var v := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 24:
		var a = i * TAU / 24.0
		pts.append(Vector2(cos(a), sin(a)) * rad)
	v.polygon = pts; v.color = fighter_color
	b.add_child(v)
	add_child(b)
	return b

func _pin(a: RigidBody2D, b_body: RigidBody2D, anchor: Vector2) -> PinJoint2D:
	var j := PinJoint2D.new()
	j.name = "J_" + a.name + "_" + b_body.name
	j.position = anchor
	j.disable_collision = true
	j.softness = 0.0
	add_child(j)
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b_body)
	return j

# ══════════════════  MUSCLES + WALK  ══════════════════
#
# PHASE MATH:
#   _walk_phase goes 0 → TAU (one full gait cycle = 2 steps)
#   Right leg (front): sin(_walk_phase)      → +1 at PI/2 (forward), -1 at 3PI/2 (back)
#   Left leg  (back):  sin(_walk_phase + PI) → opposite to right, always PI apart
#
#   Phase 0→PI    = right foot swings forward, left foot pushes back
#   Phase PI→TAU  = left foot swings forward, right foot pushes back
#
#   Footstep events fire when a foot PLANTS (swing → support transition)

signal footstep(side: String)  # "right" or "left"

var _smooth_speed: float = 0.0
var _idle_timer: float = 0.0
var _prev_walk_phase: float = 0.0

func _apply_muscles(delta: float) -> void:
	var torso: RigidBody2D = parts["torso"]
	var head: RigidBody2D = parts["head"]

	# ── Height spring ──
	var y_err = torso.global_position.y - _spawn_global_y
	torso.apply_central_force(Vector2(0, -y_err * 800.0))
	torso.apply_central_force(Vector2(0, -torso.linear_velocity.y * 60.0))

	# ── Head spring ──
	var desired_head_y = torso.global_position.y - TORSO.y / 2.0 - HEAD_R
	head.apply_central_force(Vector2(0, -(head.global_position.y - desired_head_y) * 500.0))
	head.apply_central_force(Vector2(-(head.global_position.x - torso.global_position.x) * 400.0, 0))

	# ── Uprighting + body tilt ──
	var up_str = 8000.0 if is_attacking else 5000.0
	var up_damp = 60.0 if is_attacking else 40.0
	var tilt = 0.0
	if abs(move_direction) > 0.05 and not is_attacking:
		tilt = move_direction * 0.08 * facing
	torso.apply_torque(-(torso.rotation - tilt) * up_str)
	torso.apply_torque(-torso.angular_velocity * up_damp)

	# ── WALK CYCLE ──
	var raw_speed = abs(torso.linear_velocity.x)
	_smooth_speed = lerp(_smooth_speed, raw_speed, delta * 10.0)
	if _smooth_speed < 2.0:
		_smooth_speed = 0.0

	# walk_blend: 0 = idle, 1 = full walk
	var walk_blend = clampf(_smooth_speed / 70.0, 0.0, 1.0)

	if walk_blend > 0.03:
		# Advance phase proportional to speed
		# At ~70 px/s → phase_speed ≈ 8.4 rad/s → ~1.3 full cycles/sec → natural walk
		_prev_walk_phase = _walk_phase
		_walk_phase += delta * _smooth_speed * 0.12
		_walk_phase = fmod(_walk_phase, TAU)

		# ── Footstep detection ──
		# Right foot plants when phase crosses PI (swing→support)
		if _prev_walk_phase < PI and _walk_phase >= PI:
			footstep.emit("right")
		# Left foot plants when phase wraps past TAU (= 0)
		if _walk_phase < _prev_walk_phase:  # wrapped around
			footstep.emit("left")

		# ── Right leg = "front" body part ──
		# sin(_walk_phase): positive = leg forward, negative = leg back
		var r_phase = _walk_phase
		var r_hip = sin(r_phase) * 0.65 * walk_blend
		var r_knee = max(0.0, -cos(r_phase)) * 0.85 * walk_blend  # bends when behind
		# Downward push on support leg (when leg is behind = pushing ground)
		var r_plant = max(0.0, -sin(r_phase)) * 150.0 * walk_blend
		_drive_leg("front", r_hip, r_knee, r_plant, torso.rotation)

		# ── Left leg = "back" body part (PI offset = always opposite) ──
		var l_phase = _walk_phase + PI
		var l_hip = sin(l_phase) * 0.65 * walk_blend
		var l_knee = max(0.0, -cos(l_phase)) * 0.85 * walk_blend
		var l_plant = max(0.0, -sin(l_phase)) * 150.0 * walk_blend
		_drive_leg("back", l_hip, l_knee, l_plant, torso.rotation)

		# ── Hip bob: torso bounces at 2× walk frequency ──
		var bob = sin(_walk_phase * 2.0) * 1.5 * walk_blend
		torso.apply_central_force(Vector2(0, bob))

		# ── Arm counter-swing (arms swing opposite to legs) ──
		var arm_swing = sin(_walk_phase) * 0.25 * walk_blend
		_rest_arm("uarm_r", facing * (-PI / 5.0) - arm_swing, 250.0)
		_rest_arm("uarm_l", -facing * (-PI / 5.0) + arm_swing, 250.0)

		_idle_timer = 0.0
	else:
		# ── IDLE: legs return to neutral ──
		_drive_leg("front", 0.0, 0.0, 0.0, torso.rotation)
		_drive_leg("back", 0.0, 0.0, 0.0, torso.rotation)

		# Arms rest
		_rest_arm("uarm_r", facing * (-PI / 5.0), 200.0)
		_rest_arm("uarm_l", -facing * (-PI / 5.0), 200.0)

		# Subtle idle breathing
		_idle_timer += delta
		var breath = sin(_idle_timer * 1.8) * 0.005
		torso.apply_torque(breath * 200.0)

	# ── Attack stabilization ──
	if is_attacking:
		torso.apply_central_force(Vector2(-torso.linear_velocity.x * 80.0, 0))
		for key in ["uleg_front", "uleg_back", "lleg_front", "lleg_back"]:
			var leg: RigidBody2D = parts[key]
			leg.apply_torque(-leg.rotation * 10000.0)
			leg.apply_torque(-leg.angular_velocity * 80.0)

## Drive a single leg. hip_angle = how far forward/back, knee_angle = bend, plant = downward push
func _drive_leg(tag: String, hip_angle: float, knee_angle: float, plant_force: float, torso_rot: float) -> void:
	var ul: RigidBody2D = parts["uleg_" + tag]
	var ll: RigidBody2D = parts["lleg_" + tag]

	# Idle spread so legs don't overlap
	var spread = 0.04 if tag == "front" else -0.04

	# Upper leg target = torso rotation + hip swing + spread
	var upper_target = torso_rot + hip_angle + spread
	ul.apply_torque((upper_target - ul.rotation) * 6000.0)
	ul.apply_torque(-ul.angular_velocity * 35.0)

	# Lower leg follows upper + knee bend
	var lower_target = upper_target + knee_angle
	ll.apply_torque((lower_target - ll.rotation) * 5000.0)
	ll.apply_torque(-ll.angular_velocity * 30.0)

	# Downward push on support foot — keeps feet "on ground"
	if plant_force > 0.0:
		ll.apply_central_force(Vector2(0, plant_force))

func _rest_arm(key: String, target: float, force: float) -> void:
	var arm: RigidBody2D = parts[key]
	arm.apply_torque((target - arm.rotation) * force)
	arm.apply_torque(-arm.angular_velocity * 8.0)

func _apply_movement(_delta: float) -> void:
	var torso: RigidBody2D = parts["torso"]
	if abs(move_direction) > 0.05:
		torso.apply_central_force(Vector2(move_direction * MOVE_FORCE, 0))
	else:
		# BRAKING: strong friction prevents sliding
		var vx = torso.linear_velocity.x
		if abs(vx) > 1.0:
			torso.apply_central_force(Vector2(-vx * 120.0, 0))
		else:
			torso.linear_velocity.x = 0.0

# ══════════════════  COMBAT  ══════════════════
func swing_arm(side: String, drag_dir: Vector2, strength: float = 1.0) -> void:
	if is_dead:
		return
	# Stamina gate — need at least STAMINA_COST to attack
	if stamina < STAMINA_COST:
		return
	stamina -= STAMINA_COST
	stamina = maxf(stamina, 0.0)
	_stamina_regen_cooldown = STAMINA_REGEN_DELAY
	stamina_changed.emit(stamina, max_stamina)

	var uarm: RigidBody2D = parts["uarm_" + side]
	var larm: RigidBody2D = parts["larm_" + side]
	var wpn: RigidBody2D = weapon_r if side == "r" else weapon_l

	var torque_dir = drag_dir.x * facing
	var torque_mag = strength * 8000.0

	uarm.apply_torque_impulse(torque_dir * torque_mag)
	larm.apply_torque_impulse(torque_dir * torque_mag * 0.5)
	wpn.apply_torque_impulse(torque_dir * torque_mag * 0.3)

func quick_swing(side: String, strength: float = 1.0) -> void:
	var dir = Vector2(facing, -0.3).normalized()
	swing_arm(side, dir, strength)

func move_forward(force: float = 6000.0) -> void:
	parts["torso"].apply_central_impulse(Vector2(facing * force, 0))

func move_backward(force: float = 4500.0) -> void:
	parts["torso"].apply_central_impulse(Vector2(-facing * force, 0))

func _on_weapon_hit_r(other: Node) -> void:
	_handle_weapon_hit(other, weapon_r, _hit_cooldown_r, "r")

func _on_weapon_hit_l(other: Node) -> void:
	_handle_weapon_hit(other, weapon_l, _hit_cooldown_l, "l")

func _handle_weapon_hit(other: Node, wpn: RigidBody2D, cooldown: float, side: String) -> void:
	if is_dead or cooldown > 0.0:
		return
	var owner_node = other.get_parent()
	if owner_node == self or not (owner_node is Fighter):
		return
	var speed = wpn.linear_velocity.length()
	if speed < 30.0:
		return
	var dmg = speed * 0.12
	if other.name == "Head":
		dmg *= 2.5
	elif other.name == "Torso":
		dmg *= 1.2
	else:
		dmg *= 0.6
	owner_node.take_damage(dmg, other.global_position, wpn.linear_velocity)
	other.apply_central_impulse(wpn.linear_velocity.normalized() * speed * 4.0)
	hit_landed.emit(other.global_position, wpn.linear_velocity, dmg, other)
	if side == "r":
		_hit_cooldown_r = 0.18
	else:
		_hit_cooldown_l = 0.18

func take_damage(amount: float, _hit_pos: Vector2 = Vector2.ZERO, _hit_dir: Vector2 = Vector2.ZERO) -> void:
	if is_dead:
		return
	health -= amount
	health = max(health, 0.0)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		_die()

func _die() -> void:
	is_dead = true
	for p in parts.values():
		p.angular_damp = 1.0
		p.linear_damp  = 0.1
		p.gravity_scale = 1.0
	for w in [weapon_r, weapon_l]:
		w.angular_damp = 1.0
		w.linear_damp  = 0.1
		w.gravity_scale = 1.0
	died.emit()

# ══════════════════  STAMINA  ══════════════════
func _update_stamina(delta: float) -> void:
	# Cooldown after attacking before regen starts
	if _stamina_regen_cooldown > 0.0:
		_stamina_regen_cooldown -= delta
		return
	# Regenerate stamina when not attacking
	if not is_attacking and stamina < max_stamina:
		var prev = stamina
		stamina = clampf(stamina + STAMINA_REGEN * delta, 0.0, max_stamina)
		if stamina != prev:
			stamina_changed.emit(stamina, max_stamina)

# ══════════════════  POWER-UP EFFECTS  ══════════════════
func apply_health_boost(amount: float) -> void:
	if is_dead or health <= 0.0:
		return
	health = clampf(health + amount, 0.0, max_health)
	health_changed.emit(health, max_health)

func apply_speed_boost(multiplier: float, duration: float) -> void:
	if speed_boost_active:
		return
	speed_boost_active = true
	MOVE_FORCE = base_move_force * multiplier
	await get_tree().create_timer(duration).timeout
	MOVE_FORCE = base_move_force
	speed_boost_active = false

# ══════════════════  ROUND RESET  ══════════════════
func reset_for_round(new_position: Vector2) -> void:
	# Reset state
	is_dead = false
	health = max_health
	stamina = max_stamina
	MOVE_FORCE = base_move_force
	speed_boost_active = false
	is_attacking = false
	move_direction = 0.0
	_hit_cooldown_r = 0.0
	_hit_cooldown_l = 0.0
	_walk_phase = 0.0
	_smooth_speed = 0.0
	_idle_timer = 0.0
	_prev_walk_phase = 0.0
	_stamina_regen_cooldown = 0.0

	# Emit updated UI values
	health_changed.emit(health, max_health)
	stamina_changed.emit(stamina, max_stamina)

	# Reset position — move all parts relative to new position
	var offset = new_position - position
	position = new_position
	_spawn_global_y = new_position.y

	# Reset physics on all body parts
	for p: RigidBody2D in parts.values():
		p.linear_velocity = Vector2.ZERO
		p.angular_velocity = 0.0
		p.rotation = 0.0
		p.angular_damp = ANG_DAMP
		p.linear_damp = LIN_DAMP
		p.gravity_scale = 0.35
	for w: RigidBody2D in [weapon_r, weapon_l]:
		w.linear_velocity = Vector2.ZERO
		w.angular_velocity = 0.0
		w.rotation = 0.0
		w.angular_damp = ANG_DAMP
		w.linear_damp = LIN_DAMP
		w.gravity_scale = 0.35

