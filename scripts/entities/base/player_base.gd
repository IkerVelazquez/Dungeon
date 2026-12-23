extends "res://scripts/entities/base/entity_base.gd"
class_name PlayerBase

enum AimMode {
	MOUSE,
	CONTROLLER
}


@export var max_health_points := 8
@export var current_health_points := 8

@export var max_shield_points := 4
@export var current_shield_points := 4

@export var roll_cooldown: float = 1.0
@export var damage_cooldown := 1.5

@export var meteor_scene: PackedScene

@export var external_knockback_friction: float = 900.0



var aim_mode: AimMode = AimMode.MOUSE
var controller_aim_direction := Vector2.RIGHT

var can_take_damage := true
var is_rolling: bool = false
var move_direction: Vector2 = Vector2.ZERO
var character_data: CharacterData = null

var melee_damage_multiplier := 1.0
var ranged_damage_multiplier := 1.0
var magic_damage_multiplier := 1.0

var melee_damage_taken_multiplier := 1.0
var projectile_damage_taken_multiplier := 1.0
var magic_damage_taken_multiplier := 1.0

var active_passive: PassiveData = null

var passive_kill_count := 0
var passive_hit_count := 0
var passive_attack_count := 0
var passive_bonus_health_percent := 0.0
var passive_slow_percent := 0.0

var temporary_damage_bonus := 1.0
var is_passive_invulnerable := false

var character_modified_speed := 90.0
var character_modified_max_health := 8

var aim_direction: Vector2 = Vector2.RIGHT
var using_gamepad_aim := false

var adrenaline_active := false
var adrenaline_duration := 3.0
var adrenaline_speed_bonus := 0.15
var adrenaline_melee_damage_bonus := 0.10

var adrenaline_activation_id := 0

var external_knockback_velocity: Vector2 = Vector2.ZERO

# =====================================================
# ILUSIONIST CURSES
# =====================================================

var illusion_slow_multiplier: float = 1.0
var illusion_slow_id: int = 0

var illusion_ice_active: bool = false
var illusion_ice_id: int = 0

@export var illusion_ice_acceleration: float = 220.0
@export var illusion_ice_friction: float = 35.0

@export var aim_deadzone := 0.25

signal player_stats_changed(
	current_health: int,
	max_health: int,
	current_shield: int,
	max_shield: int
)

signal player_died()
signal died_
signal kill_confirmed


func _ready() -> void:
	emit_stats_changed()
	var camera = get_tree().get_first_node_in_group("camera")
	if camera:
		camera.target = self
	
func _process(_delta: float) -> void:
	update_aim_direction()
	
func apply_passive(passive: PassiveData) -> void:
	active_passive = passive
	
func update_aim_direction() -> void:
	var stick_direction := Input.get_vector(
		"aim_left",
		"aim_right",
		"aim_up",
		"aim_down"
	)

	# JOYSTICK DERECHO
	if stick_direction.length() > aim_deadzone:
		using_gamepad_aim = true
		aim_direction = stick_direction.normalized()
		return

	# Si el mouse se mueve, volvemos al mouse
	if Input.get_last_mouse_velocity().length() > 0.0:
		using_gamepad_aim = false

	# MOUSE
	if not using_gamepad_aim:
		var mouse_direction := global_position.direction_to(
			get_global_mouse_position()
		)

		if mouse_direction != Vector2.ZERO:
			aim_direction = mouse_direction.normalized()
			
func get_aim_direction() -> Vector2:
	if aim_mode == AimMode.CONTROLLER:
		return controller_aim_direction

	var mouse_position := get_global_mouse_position()
	var direction := mouse_position - global_position

	if direction.length() <= 0.01:
		return Vector2.RIGHT

	return direction.normalized()

func take_damage(amount: int, damage_type: DamageType.Type = DamageType.Type.MELEE) -> void:
	if amount <= 0:
		return

	if is_passive_invulnerable:
		return

	if should_passive_ignore_damage():
		return

	if not can_take_damage:
		return

	can_take_damage = false
	# Flash blanco al recibir daño
	var camera: Camera2D = GameManager.current_camera as Camera2D

	if camera != null and camera.has_method("play_damage_flash"):
		camera.play_damage_flash()

	var old_shield := current_shield_points
	var final_amount := get_modified_incoming_damage(amount, damage_type)

	var remaining_damage: int = final_amount

	if current_shield_points > 0:
		var shield_damage: int = mini(current_shield_points, remaining_damage)
		current_shield_points -= shield_damage
		remaining_damage -= shield_damage

	if old_shield > 0 and current_shield_points <= 0:
		on_shield_broken()

	if remaining_damage > 0:
		current_health_points -= remaining_damage
		current_health_points = maxi(current_health_points, 0)
		
	activate_adrenaline()

	emit_stats_changed()

	if current_health_points <= 0:
		die()
		return

	await get_tree().create_timer(damage_cooldown).timeout
	can_take_damage = true

func get_modified_incoming_damage(amount: int, damage_type: DamageType.Type) -> int:
	var multiplier := 1.0

	match damage_type:
		DamageType.Type.MELEE:
			multiplier = melee_damage_taken_multiplier

		DamageType.Type.PROJECTILE:
			multiplier = projectile_damage_taken_multiplier

		DamageType.Type.MAGIC:
			multiplier = magic_damage_taken_multiplier

		DamageType.Type.TRUE:
			multiplier = 1.0

	return max(1, int(round(amount * multiplier)))
	
func heal(amount: int) -> void:
	current_health_points = min(current_health_points + amount, max_health_points)
	emit_stats_changed()


func recover_shield(amount: int) -> void:
	current_shield_points = min(current_shield_points + amount, max_shield_points)
	emit_stats_changed()


func emit_stats_changed() -> void:
	player_stats_changed.emit(
		current_health_points,
		max_health_points,
		current_shield_points,
		max_shield_points
	)

func apply_character_data(data: CharacterData) -> void:
	if data == null:
		return

	character_data = data

	var health_multiplier := 1.0 + data.health_bonus_percent / 100.0 - data.health_penalty_percent / 100.0
	var shield_multiplier := 1.0 + data.shield_bonus_percent / 100.0 - data.shield_penalty_percent / 100.0
	var speed_multiplier := 1.0 + data.speed_bonus_percent / 100.0 - data.speed_penalty_percent / 100.0
	
	if GameManager.selected_passive:
		apply_passive(GameManager.selected_passive)
	
	max_health_points = max(1, int(round(data.base_health * health_multiplier)))
	current_health_points = max_health_points

	max_shield_points = max(0, int(round(data.base_shield * shield_multiplier)))
	current_shield_points = max_shield_points

	character_modified_speed = max(10.0, data.base_speed * speed_multiplier)
	speed = character_modified_speed
	
	character_modified_max_health = max_health_points

	melee_damage_multiplier = max(0.1, 1.0 + data.melee_damage_bonus_percent / 100.0 - data.melee_damage_penalty_percent / 100.0)
	ranged_damage_multiplier = max(0.1, 1.0 + data.ranged_damage_bonus_percent / 100.0 - data.ranged_damage_penalty_percent / 100.0)
	magic_damage_multiplier = max(0.1, 1.0 + data.magic_damage_bonus_percent / 100.0 - data.magic_damage_penalty_percent / 100.0)

	melee_damage_taken_multiplier = get_taken_damage_multiplier(
		data.melee_resistance_percent,
		data.melee_resistance_penalty_percent
	)

	projectile_damage_taken_multiplier = get_taken_damage_multiplier(
		data.projectile_resistance_percent,
		data.projectile_resistance_penalty_percent
	)

	magic_damage_taken_multiplier = get_taken_damage_multiplier(
		data.magic_resistance_percent,
		data.magic_resistance_penalty_percent
	)

	emit_stats_changed()

func get_taken_damage_multiplier(resistance_percent: float, penalty_percent: float) -> float:
	var multiplier := 1.0 - resistance_percent / 100.0 + penalty_percent / 100.0
	return max(0.1, multiplier)
	
func die() -> void:
	clear_illusion_effects()
	clear_camera_status_effects()

	player_died.emit()
	died_.emit()

	queue_free()
	
func clear_illusion_effects() -> void:
	illusion_slow_id += 1
	illusion_ice_id += 1

	illusion_slow_multiplier = 1.0
	illusion_ice_active = false
	
func clear_camera_status_effects() -> void:
	var camera: Camera2D = (
		GameManager.current_camera
		as Camera2D
	)

	if camera == null:
		return

	if camera.has_method(
		"clear_temporary_effects"
	):
		camera.clear_temporary_effects()


func handle_movement(delta: float) -> void:
	move_direction = Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)


	# =====================================================
	# KNOCKBACK EXTERNO
	# =====================================================

	if external_knockback_velocity.length() > 0.1:
		velocity = external_knockback_velocity

		external_knockback_velocity = (
			external_knockback_velocity.move_toward(
				Vector2.ZERO,
				external_knockback_friction * delta
			)
		)

		move_and_slide()
		return


	var movement_speed: float = (
		get_current_movement_speed()
	)


	# =====================================================
	# HIELO
	# =====================================================

	if illusion_ice_active:
		var desired_velocity: Vector2 = (
			move_direction
			* movement_speed
		)

		if move_direction != Vector2.ZERO:
			# Tarda en adquirir la nueva dirección.
			velocity = velocity.move_toward(
				desired_velocity,
				illusion_ice_acceleration * delta
			)
		else:
			# Continúa deslizándose.
			velocity = velocity.move_toward(
				Vector2.ZERO,
				illusion_ice_friction * delta
			)

		move_and_slide()
		return


	# =====================================================
	# MOVIMIENTO NORMAL
	# =====================================================

	velocity = (
		move_direction
		* movement_speed
	)

	move_and_slide()

func should_passive_ignore_damage() -> bool:
	if active_passive == null:
		return false

	if active_passive.type != PassiveData.PassiveType.DODGE_EVERY_N_HITS:
		return false

	passive_hit_count += 1

	if passive_hit_count >= 8:
		passive_hit_count = 0
		print("Pasiva: daño ignorado")
		return true

	return false
	
func on_shield_broken() -> void:
	if active_passive == null:
		return

	if active_passive.type != PassiveData.PassiveType.SHIELD_BREAK_INVULNERABILITY:
		return

	start_passive_invulnerability(3.0)


func start_passive_invulnerability(duration: float) -> void:
	is_passive_invulnerable = true

	await get_tree().create_timer(duration).timeout

	is_passive_invulnerable = false
	
func on_enemy_killed() -> void:
	if active_passive == null:
		return

	match active_passive.type:
		PassiveData.PassiveType.DAMAGE_ON_KILL:
			activate_damage_on_kill()

		PassiveData.PassiveType.HEAL_EVERY_N_KILLS:
			passive_kill_count += 1

			if passive_kill_count >= 3:
				passive_kill_count = 0

				if current_health_points < max_health_points:
					heal(1)

		PassiveData.PassiveType.SCALING_HEALTH_ON_KILL:
			apply_scaling_health_on_kill()
			
		PassiveData.PassiveType.BLOOD_THIRST:
			passive_kill_count += 1

			if passive_kill_count >= 5:
				passive_kill_count = 0
				activate_blood_thirst()
				
	kill_confirmed.emit()

func activate_blood_thirst() -> void:
	if current_health_points < max_health_points:
		heal(1)
		return

	temporary_damage_bonus = 1.10

	await get_tree().create_timer(5.0).timeout

	temporary_damage_bonus = 1.0
	
func activate_damage_on_kill() -> void:
	temporary_damage_bonus = 1.05

	await get_tree().create_timer(3.0).timeout

	temporary_damage_bonus = 1.0
	
func apply_scaling_health_on_kill() -> void:
	if passive_bonus_health_percent >= 40.0:
		return

	passive_bonus_health_percent += 5.0
	passive_slow_percent += 2.0

	passive_bonus_health_percent = min(passive_bonus_health_percent, 40.0)
	passive_slow_percent = min(passive_slow_percent, 16.0)

	if character_data:
		var new_max := int(round(character_modified_max_health * (1.0 + passive_bonus_health_percent / 100.0)))
		var health_gain := new_max - max_health_points

		max_health_points = new_max
		current_health_points += max(0, health_gain)

		speed = max(10.0, character_modified_speed * (1.0 - passive_slow_percent / 100.0))

	emit_stats_changed()
	
func modify_coin_drop_amount(amount: int) -> int:
	if active_passive == null:
		return amount

	if active_passive.type == PassiveData.PassiveType.DOUBLE_COIN_DROP:
		return amount * 2

	return amount
	
func should_projectile_pierce() -> bool:
	if active_passive == null:
		return false

	if active_passive.type != PassiveData.PassiveType.PROJECTILE_PIERCE_CHANCE:
		return false

	return randf() <= 0.15
	
func try_apply_projectile_poison(enemy: Node) -> void:
	if active_passive == null:
		return

	if active_passive.type != PassiveData.PassiveType.POISON_PROJECTILE_CHANCE:
		return

	if randf() > 0.20:
		return

	if enemy.has_method("apply_poison"):
		enemy.apply_poison(4, 1.0)
		
func on_player_attack() -> void:
	if active_passive == null:
		return

	if active_passive.type != PassiveData.PassiveType.METEOR_EVERY_N_ATTACKS:
		return

	passive_attack_count += 1

	if passive_attack_count < 5:
		return

	passive_attack_count = 0
	spawn_passive_meteor()
	
func spawn_passive_meteor() -> void:
	if meteor_scene == null:
		return

	var enemies := get_tree().get_nodes_in_group("enemy")

	if enemies.is_empty():
		enemies = get_tree().get_nodes_in_group("enemies")

	if enemies.is_empty():
		return

	var enemy := enemies.pick_random() as Node2D
	if enemy == null:
		return

	var meteor := meteor_scene.instantiate() as Node2D
	get_tree().current_scene.add_child(meteor)
	meteor.global_position = enemy.global_position
	
func get_blood_fury_multiplier() -> float:
	if active_passive == null:
		return 1.0

	if active_passive.type != PassiveData.PassiveType.BLOOD_FURY:
		return 1.0

	if max_health_points <= 0:
		return 1.0

	var health_percent: float = (
		float(current_health_points) /
		float(max_health_points)
	)

	var lost_percent: float = 1.0 - health_percent

	# Cada 10% de vida perdida = +5% de daño
	var stacks: int = int(floor(lost_percent * 10.0))

	var bonus: float = float(stacks) * 0.05

	return 1.0 + bonus
	
func get_total_damage_bonus() -> float:
	return temporary_damage_bonus * get_blood_fury_multiplier()

func on_round_completed() -> void:
	if active_passive == null:
		return

	if active_passive.type != PassiveData.PassiveType.MIRACLE:
		return

	if current_shield_points < max_shield_points:
		recover_shield(1)
	elif current_health_points < max_health_points:
		heal(1)

func activate_adrenaline() -> void:
	if active_passive == null:
		return

	if active_passive.type != PassiveData.PassiveType.ADRENALINE:
		return

	adrenaline_active = true
	adrenaline_activation_id += 1

	var current_activation: int = adrenaline_activation_id

	update_adrenaline_speed()

	await get_tree().create_timer(adrenaline_duration).timeout

	if current_activation != adrenaline_activation_id:
		return

	adrenaline_active = false
	update_adrenaline_speed()
	
func update_adrenaline_speed() -> void:
	var multiplier := 1.0

	multiplier -= passive_slow_percent / 100.0

	if adrenaline_active:
		multiplier += adrenaline_speed_bonus

	speed = max(
		10.0,
		character_modified_speed * multiplier
	)
	
func get_adrenaline_melee_multiplier() -> float:
	if adrenaline_active:
		return 1.0 + adrenaline_melee_damage_bonus

	return 1.0

func get_final_melee_damage(base_damage: int) -> int:
	var final_damage := float(base_damage)

	final_damage *= melee_damage_multiplier
	final_damage *= get_total_damage_bonus()

	if adrenaline_active:
		final_damage *= 1.0 + adrenaline_melee_damage_bonus

	return int(round(final_damage))

func get_final_ranged_damage(base_damage: int) -> int:
	var final_damage := float(base_damage)

	final_damage *= ranged_damage_multiplier
	final_damage *= get_total_damage_bonus()

	return int(round(final_damage))

func apply_external_knockback(
	direction: Vector2,
	force: float
) -> void:
	if direction == Vector2.ZERO:
		return

	external_knockback_velocity = (
		direction.normalized()
		* force
	)

func apply_illusion_slow(
	slow_percent: float,
	duration: float
) -> void:
	illusion_slow_id += 1

	var current_id: int = illusion_slow_id

	var clamped_slow: float = clampf(
		slow_percent,
		0.0,
		0.9
	)

	illusion_slow_multiplier = (
		1.0
		- clamped_slow
	)

	print(
		"🐌 Lentitud: ",
		clamped_slow * 100.0,
		"% durante ",
		duration,
		"s"
	)


	# =====================================================
	# ZOOM
	# =====================================================

	var camera: Camera2D = (
		GameManager.current_camera
		as Camera2D
	)

	if camera != null:
		if camera.has_method(
			"start_slow_effect"
		):
			camera.start_slow_effect()


	# =====================================================
	# DURACIÓN
	# =====================================================

	await get_tree().create_timer(
		duration
	).timeout

	if current_id != illusion_slow_id:
		return

	illusion_slow_multiplier = 1.0


	# =====================================================
	# RESTAURAR CÁMARA
	# =====================================================

	if camera != null:
		if camera.has_method(
			"stop_slow_effect"
		):
			camera.stop_slow_effect()

	print(
		"🐌 Slow terminado"
	)


func apply_illusion_ice(
	duration: float
) -> void:
	illusion_ice_id += 1

	var current_id: int = illusion_ice_id

	illusion_ice_active = true

	print(
		"🧊 Movimiento de hielo durante ",
		duration,
		"s"
	)


	# =====================================================
	# EFECTO VISUAL
	# =====================================================

	var camera: Camera2D = (
		GameManager.current_camera
		as Camera2D
	)

	if camera != null:
		if camera.has_method(
			"start_ice_effect"
		):
			camera.start_ice_effect()

	GameManager.shake_camera(
		2.5
	)


	# =====================================================
	# DURACIÓN
	# =====================================================

	await get_tree().create_timer(
		duration
	).timeout

	if current_id != illusion_ice_id:
		return

	illusion_ice_active = false


	# =====================================================
	# QUITAR EFECTO
	# =====================================================

	if camera != null:
		if camera.has_method(
			"stop_ice_effect"
		):
			camera.stop_ice_effect()

	print(
		"🧊 Hielo terminado"
	)

func get_current_movement_speed() -> float:
	return speed * illusion_slow_multiplier
	
