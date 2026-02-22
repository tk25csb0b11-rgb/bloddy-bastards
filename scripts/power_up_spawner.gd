extends Node2D
class_name PowerUpSpawner

## Spawns random power-ups at intervals of 5–10 seconds.
## Only one power-up can exist at a time.
## Spawns at random X within viewport bounds, slightly above ground.

var ground_y: float = 340.0
var player: Fighter
var enemy: Fighter
var current_powerup: PowerUp = null

var _spawn_timer: Timer

func _ready() -> void:
	_spawn_timer = Timer.new()
	_spawn_timer.one_shot = true
	_spawn_timer.timeout.connect(_on_spawn_timer)
	add_child(_spawn_timer)
	_restart_timer()

func _restart_timer() -> void:
	_spawn_timer.wait_time = randf_range(5.0, 10.0)
	_spawn_timer.start()

func _on_spawn_timer() -> void:
	# Only 1 power-up at a time
	if is_instance_valid(current_powerup):
		_restart_timer()
		return

	_spawn_powerup()
	_restart_timer()

func _spawn_powerup() -> void:
	var powerup := PowerUp.new()
	powerup.name = "ActivePowerUp"

	# Randomize type (50/50)
	powerup.type = PowerUp.Type.HEALTH if randf() < 0.5 else PowerUp.Type.SPEED

	# Random X within viewport bounds
	var screen_width = get_viewport_rect().size.x
	var random_x = randf_range(50, screen_width - 50)

	# Position slightly above ground level
	# Convert screen X to world X using the camera if available
	var cam := get_viewport().get_camera_2d()
	var world_x: float
	if cam:
		# Screen center in world space, then offset by random position
		var cam_pos = cam.global_position
		var vp_size = get_viewport_rect().size
		var zoom = cam.zoom
		# World-space left edge = cam_pos.x - (vp_size.x / 2) / zoom.x
		var world_left = cam_pos.x - (vp_size.x / 2.0) / zoom.x
		var world_right = cam_pos.x + (vp_size.x / 2.0) / zoom.x
		world_x = randf_range(world_left + 50.0, world_right - 50.0)
	else:
		world_x = random_x

	powerup.global_position = Vector2(world_x, ground_y - 40.0)

	# Add to parent (game world) for correct world-space positioning
	get_parent().add_child(powerup)
	current_powerup = powerup

	# Clear reference when power-up is freed (picked up or despawned)
	powerup.tree_exiting.connect(_on_powerup_removed)

func _on_powerup_removed() -> void:
	current_powerup = null
