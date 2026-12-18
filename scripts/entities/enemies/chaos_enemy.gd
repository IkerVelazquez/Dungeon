extends EnemyBase
class_name ChaosEnemy


enum AttackType {
	PROJECTILE_FAN,
	GROUND_EXPLOSIONS,
	CHAOS_DASH
}


# =========================================================
# MOVIMIENTO
# =========================================================

@export var spawn_sound: AudioStream
@export_group("Movement")

@export var preferred_distance: float = 130.0
@export var chaos_move_speed: float = 55.0

@export_group("Animations")

@export var idle_animation: StringName = &"idle"
@export var walk_animation: StringName = &"walk"

# =========================================================
# ATAQUES
# =========================================================

@export_group("Attack")

@export var attack_cooldown: float = 2.2
@export var attack_warning_time: float = 0.45


# =========================================================
# ABANICO DE PROYECTILES
# =========================================================

@export_group("Projectile Fan")


@export var projectile_count: int = 5
@export var projectile_spread_degrees: float = 65.0
@export var energy_sound: AudioStream



# =========================================================
# EXPLOSIONES
# =========================================================

@export_group("Ground Explosions")

@export var explosion_scene: PackedScene
@export var explosion_count: int = 3

@export var explosion_radius_min: float = 35.0
@export var explosion_radius_max: float = 110.0

@export var explosion_delay_between: float = 0.12


# =========================================================
# DASH
# =========================================================

@export_group("Chaos Dash")

@export var dash_speed: float = 300.0
@export var dash_duration: float = 0.35
@export var dash_warning_time: float = 0.35

@export var dash_damage: int = 1

@export var dash_hazard_scene: PackedScene
@export var hazard_spawn_interval: float = 0.08


@export_group("Weapon")

@export var weapon_scene: PackedScene
@export var weapon_distance: float = 14.0

@onready var animation: AnimatedSprite2D = $Animations
@onready var weapon_pivot: Node2D = $Armament
@onready var weapon_holder: Node2D = $Armament/Weapon_holder

var weapon_instance: Node2D = null

# =========================================================
# NODOS
# =========================================================



@onready var dash_hitbox: Area2D = $DashHitbox

@onready var dash_collision: CollisionShape2D = (
	$DashHitbox/CollisionShape2D2
)


# =========================================================
# ESTADO
# =========================================================

var player: PlayerBase = null

var can_attack: bool = true
var is_attacking: bool = false
var is_dashing: bool = false

var dash_direction: Vector2 = Vector2.ZERO
var dash_time_left: float = 0.0
var hazard_time_left: float = 0.0

var last_attack: int = -1


# =========================================================
# READY
# =========================================================

func _ready() -> void:
	if dash_collision:
		dash_collision.disabled = true

	if not dash_hitbox.body_entered.is_connected(
		_on_dash_hitbox_body_entered
	):
		dash_hitbox.body_entered.connect(
			_on_dash_hitbox_body_entered
		)

	player = GameManager.current_player

	equip_weapon()
	AudioManager.play_sfx_pooled(spawn_sound,4.0)


# =========================================================
# PROCESS
# =========================================================

func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if player == null or not is_instance_valid(player):
		player = GameManager.current_player

		if player == null:
			velocity = Vector2.ZERO
			update_movement_animation()
			return

	# =====================================================
	# KNOCKBACK HEREDADO DE ENEMYBASE
	# =====================================================

	if knockback_velocity.length() > 0.1:
		velocity = knockback_velocity

		knockback_velocity = knockback_velocity.move_toward(
			Vector2.ZERO,
			knockback_friction * delta
		)

		move_and_slide()

		update_sprite_direction()

		return

	# =====================================================
	# COMPORTAMIENTO NORMAL
	# =====================================================

	aim_at_player()

	if is_dashing:
		process_dash(delta)
		update_sprite_direction()
		return

	if is_attacking:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	update_chaos_movement()

	if can_attack:
		try_attack()

	move_and_slide()

	update_sprite_direction()
	update_movement_animation()


func equip_weapon() -> void:
	if weapon_instance:
		weapon_instance.queue_free()
		weapon_instance = null

	if weapon_scene == null:
		push_warning(
			"ChaosEnemy no tiene weapon_scene asignada."
		)
		return

	weapon_instance = weapon_scene.instantiate() as Node2D

	if weapon_instance == null:
		push_warning(
			"No se pudo instanciar el arma de ChaosEnemy."
		)
		return

	weapon_holder.add_child(
		weapon_instance
	)

	weapon_instance.position = Vector2.ZERO
	
func update_movement_animation() -> void:
	if animation == null:
		return

	if is_attacking or is_dashing:
		return

	if velocity.length() > 1.0:
		play_animation_if_exists(
			walk_animation
		)
	else:
		play_animation_if_exists(
			idle_animation
		)


func update_sprite_direction() -> void:
	if animation == null:
		return

	if abs(velocity.x) < 0.1:
		return

	animation.flip_h = velocity.x < 0.0
	
func aim_at_player() -> void:
	if player == null:
		return

	var direction: Vector2 = (
		global_position.direction_to(
			player.global_position
		)
	)

	weapon_pivot.rotation = direction.angle()

	weapon_holder.position = Vector2(
		weapon_distance,
		0.0
	)
	
func _on_dash_hitbox_body_entered(body: Node) -> void:
	if not is_dashing:
		return

	if not body is PlayerBase:
		return

	var target := body as PlayerBase

	if target.has_method("take_damage"):
		target.take_damage(dash_damage)
		
# =========================================================
# MOVIMIENTO NORMAL
# =========================================================

func update_chaos_movement() -> void:
	if player == null:
		return

	var to_player: Vector2 = (
		player.global_position
		- global_position
	)

	var distance: float = to_player.length()

	if distance <= 0.01:
		velocity = Vector2.ZERO
		return

	var direction: Vector2 = to_player.normalized()

	# Muy cerca -> alejarse.
	if distance < preferred_distance - 25.0:
		velocity = (
			-direction
			* chaos_move_speed
		)

		return

	# Muy lejos -> acercarse.
	if distance > preferred_distance + 35.0:
		velocity = (
			direction
			* chaos_move_speed
		)

		return

	# Distancia correcta -> rodear al jugador.
	var side_direction := Vector2(
		-direction.y,
		direction.x
	)

	velocity = (
		side_direction
		* chaos_move_speed
	)


# =========================================================
# ELEGIR ATAQUE
# =========================================================

func try_attack() -> void:
	if player == null:
		return

	if is_attacking:
		return

	if not can_attack:
		return

	var distance: float = global_position.distance_to(
		player.global_position
	)

	var possible_attacks: Array[int] = []

	if distance < 70.0:
		possible_attacks = [
			AttackType.CHAOS_DASH,
			AttackType.PROJECTILE_FAN
		]

	elif distance < 180.0:
		possible_attacks = [
			AttackType.PROJECTILE_FAN,
			AttackType.GROUND_EXPLOSIONS,
			AttackType.CHAOS_DASH
		]

	else:
		possible_attacks = [
			AttackType.GROUND_EXPLOSIONS,
			AttackType.PROJECTILE_FAN
		]

	# Evitar repetir ataque.
	if possible_attacks.size() > 1:
		possible_attacks.erase(last_attack)

	if possible_attacks.is_empty():
		return

	# pick_random devuelve Variant.
	# Por eso hacemos conversión explícita.
	var selected: int = int(
		possible_attacks.pick_random()
	)

	last_attack = selected

	match selected:
		AttackType.PROJECTILE_FAN:
			print("CHAOS: ABANICO")
			projectile_fan_attack()

		AttackType.GROUND_EXPLOSIONS:
			print("CHAOS: EXPLOSIONES")
			ground_explosion_attack()

		AttackType.CHAOS_DASH:
			print("CHAOS: DASH")
			chaos_dash_attack()


# =========================================================
# ABANICO DE PROYECTILES
# =========================================================

func projectile_fan_attack() -> void:
	if is_attacking:
		return

	if weapon_instance == null:
		return

	is_attacking = true
	can_attack = false
	velocity = Vector2.ZERO
	AudioManager.play_sfx(energy_sound,4.0)

	play_animation_if_exists(
		"attack_range"
	)

	await get_tree().create_timer(
		attack_warning_time
	).timeout

	if not is_instance_valid(player):
		finish_attack()
		return

	var base_direction: Vector2 = (
		global_position.direction_to(
			player.global_position
		)
	)

	var total_spread: float = deg_to_rad(
		projectile_spread_degrees
	)

	for i: int in range(projectile_count):
		var ratio: float = 0.5

		if projectile_count > 1:
			ratio = (
				float(i)
				/ float(projectile_count - 1)
			)

		var angle: float = lerp(
			-total_spread / 2.0,
			total_spread / 2.0,
			ratio
		)

		var shot_direction: Vector2 = (
			base_direction.rotated(angle)
		)

		if weapon_instance.has_method(
			"attack_direction"
		):
			weapon_instance.attack_direction(
				shot_direction
			)

	finish_attack()


# =========================================================
# EXPLOSIONES
# =========================================================

func ground_explosion_attack() -> void:
	if is_attacking:
		return

	if explosion_scene == null:
		start_attack_cooldown()
		return

	is_attacking = true
	can_attack = false
	velocity = Vector2.ZERO

	play_animation_if_exists("cast")

	await get_tree().create_timer(
		attack_warning_time
	).timeout

	for i: int in range(explosion_count):
		if not is_instance_valid(player):
			break

		spawn_random_explosion()

		if i < explosion_count - 1:
			await get_tree().create_timer(
				explosion_delay_between
			).timeout

	finish_attack()


func spawn_random_explosion() -> void:
	print("CREANDO GROUND EXPLOSION")
	if explosion_scene == null:
		return

	if player == null:
		return

	var explosion_instance: Node = (
		explosion_scene.instantiate()
	)

	if explosion_instance == null:
		return

	get_tree().current_scene.add_child(
		explosion_instance
	)

	if not explosion_instance is Node2D:
		return

	var explosion_2d := (
		explosion_instance
		as Node2D
	)

	var random_angle: float = randf_range(
		0.0,
		TAU
	)

	var random_distance: float = randf_range(
		explosion_radius_min,
		explosion_radius_max
	)

	var offset: Vector2 = (
		Vector2.RIGHT.rotated(
			random_angle
		)
		* random_distance
	)

	explosion_2d.global_position = (
		player.global_position
		+ offset
	)
	print(
		"Explosion position: ",
		explosion_2d.global_position
	)
# =========================================================
# CHAOS DASH
# =========================================================

func chaos_dash_attack() -> void:
	if is_attacking:
		return

	if player == null:
		return

	is_attacking = true
	can_attack = false

	velocity = Vector2.ZERO

	dash_direction = (
		player.global_position
		- global_position
	).normalized()

	if dash_direction == Vector2.ZERO:
		dash_direction = Vector2.RIGHT

	play_animation_if_exists(
		"dash_warning"
	)

	await get_tree().create_timer(
		dash_warning_time
	).timeout

	if not is_instance_valid(player):
		finish_attack()
		return

	start_dash()


func start_dash() -> void:
	is_dashing = true

	dash_time_left = dash_duration
	hazard_time_left = 0.0

	if dash_collision:
		dash_collision.set_deferred(
			"disabled",
			false
		)

	play_animation_if_exists("dash")


func process_dash(delta: float) -> void:
	dash_time_left -= delta
	hazard_time_left -= delta

	velocity = (
		dash_direction
		* dash_speed
	)

	move_and_slide()

	if hazard_time_left <= 0.0:
		spawn_dash_hazard()

		hazard_time_left = (
			hazard_spawn_interval
		)

	if dash_time_left <= 0.0:
		end_dash()


func end_dash() -> void:
	is_dashing = false
	is_attacking = false

	velocity = Vector2.ZERO

	if dash_collision:
		dash_collision.set_deferred(
			"disabled",
			true
		)

	start_attack_cooldown()


# =========================================================
# HAZARD DEL DASH
# =========================================================

func spawn_dash_hazard() -> void:
	if dash_hazard_scene == null:
		return

	var hazard_instance: Node = (
		dash_hazard_scene.instantiate()
	)

	if hazard_instance == null:
		return

	get_tree().current_scene.add_child(
		hazard_instance
	)

	if hazard_instance is Node2D:
		var hazard_2d := (
			hazard_instance
			as Node2D
		)

		hazard_2d.global_position = (
			global_position
		)


# =========================================================
# FIN DEL ATAQUE
# =========================================================

func finish_attack() -> void:
	is_attacking = false

	velocity = Vector2.ZERO

	start_attack_cooldown()


func start_attack_cooldown() -> void:
	can_attack = false

	await get_tree().create_timer(
		attack_cooldown
	).timeout

	if not is_inside_tree():
		return

	can_attack = true


# =========================================================
# HELPERS
# =========================================================

func play_animation_if_exists(
	animation_name: StringName
) -> void:
	if animation == null:
		return

	if animation.sprite_frames == null:
		return

	if animation.sprite_frames.has_animation(
		animation_name
	):
		animation.play(
			animation_name
		)



func has_property(
	object: Object,
	property_name: String
) -> bool:

	for property: Dictionary in object.get_property_list():
		if String(property["name"]) == property_name:
			return true

	return false
