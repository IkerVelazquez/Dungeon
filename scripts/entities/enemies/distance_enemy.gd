extends EnemyBase


enum RangedMovementStyle {
	KEEP_DISTANCE,	# Retrocede si el jugador se acerca y avanza si está lejos
	HOLD_POSITION,	# No huye; se queda donde está mientras dispara
	ORBIT_PLAYER,	# Se mueve alrededor del jugador sin alejarse demasiado
	AGGRESSIVE,		# Se acerca al jugador hasta una distancia concreta
	KITE			# Retrocede constantemente si el jugador intenta acercarse
}

@export var spawn_sound: AudioStream
@export_group("Detection")
@export var detection_range := 600.0


@export_group("Distance")
@export var preferred_distance := 180.0
@export var too_close_distance := 100.0
@export var max_distance_from_player := 260.0

@export var movement_style: RangedMovementStyle = RangedMovementStyle.KEEP_DISTANCE


@export_group("Tactics")

@export var coordination_radius := 450.0
@export var role_refresh_time := 0.75

@export var flank_distance := 120.0
@export var spread_distance := 90.0
@export var cutoff_distance := 140.0

var role_refresh_timer := 0.0


@export_group("Weapon")
@export var weapon_scene: PackedScene
@export var weapon_distance := 14.0

@export var shoot_cooldown := 1.2


@export_group("Animations")
@export var idle_animation := "idle"
@export var walk_animation := "walk"


@export_group("Navigation")
@export var repath_time := 0.25


@export_group("Drops")

@export_range(0.0, 1.0, 0.01)
var weapon_drop_chance := 0.05

@export var dropped_weapon: WeaponData


@onready var animation: AnimatedSprite2D = $Animations
@onready var nav_agent: NavigationAgent2D = get_node_or_null("NavigationAgent2D")

@onready var weapon_pivot: Node2D = $Armament
@onready var weapon_holder: Node2D = $Armament/Weapon_holder

@onready var shoot_timer: Timer = $Shoot_timer


var player_ref: PlayerBase

var move_direction := Vector2.ZERO

var can_shoot := true
var repath_timer := 0.0

var weapon_instance: Node2D = null



func _ready() -> void:
	player_ref = GameManager.current_player

	EnemyTacticalManager.register_enemy(
		self,
		EnemyTacticalManager.CombatType.RANGED
	)

	equip_weapon()

	shoot_timer.wait_time = shoot_cooldown
	shoot_timer.one_shot = true

	if not shoot_timer.timeout.is_connected(
		_on_shoot_timer_timeout
	):
		shoot_timer.timeout.connect(
			_on_shoot_timer_timeout
		)
	AudioManager.play_sfx(spawn_sound,4.0)

func _physics_process(delta: float) -> void:
	update_player_ref()

	if player_ref == null:
		stop_moving()
		return

	if is_dead:
		return

	# Mantener compatibilidad con knockback de EnemyBase
	if knockback_velocity.length() > 0.1:
		velocity = knockback_velocity

		knockback_velocity = knockback_velocity.move_toward(
			Vector2.ZERO,
			knockback_friction * delta
		)

		move_and_slide()
		update_animation()
		return


	var distance := global_position.distance_to(
		player_ref.global_position
	)


	if distance <= detection_range:

		aim_at_player()

		update_ranged_movement(delta, distance)

		if can_shoot \
		and weapon_instance \
		and has_clear_shot():

			shoot()

	else:
		stop_moving()


	move_and_slide()

	flip_sprite()
	update_animation()


func _exit_tree() -> void:
	EnemyTacticalManager.unregister_enemy(self)
	
# ============================================================
# PLAYER
# ============================================================

func update_player_ref() -> void:
	if player_ref == null or not is_instance_valid(player_ref):
		player_ref = GameManager.current_player



# ============================================================
# WEAPON
# ============================================================

func equip_weapon() -> void:

	if weapon_instance:
		weapon_instance.queue_free()
		weapon_instance = null


	if weapon_scene == null:
		push_warning(
			"El enemigo ranged no tiene weapon_scene asignada."
		)
		return


	weapon_instance = weapon_scene.instantiate() as Node2D

	weapon_holder.add_child(weapon_instance)

	weapon_instance.position = Vector2.ZERO



func aim_at_player() -> void:

	if player_ref == null:
		return


	var direction := global_position.direction_to(
		player_ref.global_position
	)


	weapon_pivot.rotation = direction.angle()

	weapon_holder.position = Vector2(
		weapon_distance,
		0
	)



func get_tactical_position() -> Vector2:
	if player_ref == null:
		return global_position

	if EnemyTacticalManager.has_slot(self):
		return EnemyTacticalManager.get_slot_position(self)

	return global_position

# ============================================================
# MOVEMENT
# ============================================================

func update_ranged_movement(
	delta: float,
	distance: float
) -> void:

	var target_position := global_position


	match movement_style:

		RangedMovementStyle.KEEP_DISTANCE:

			target_position = get_keep_distance_target(
				distance
			)


		RangedMovementStyle.HOLD_POSITION:

			stop_moving()
			return


		RangedMovementStyle.ORBIT_PLAYER:

			target_position = get_orbit_target(
				distance
			)


		RangedMovementStyle.AGGRESSIVE:

			target_position = get_aggressive_target(
				distance
			)


		RangedMovementStyle.KITE:

			target_position = get_kite_target(
				distance
			)


	move_towards_position(
		target_position,
		delta
	)


func get_keep_distance_target(
	distance: float
) -> Vector2:

	var tactical_position := get_tactical_position()


	if distance < too_close_distance:

		var away_direction: Vector2 = (
			player_ref.global_position.direction_to(
				global_position
			)
		)


		return (
			global_position
			+ away_direction * 80.0
		)


	var distance_to_slot: float = (
		global_position.distance_to(
			tactical_position
		)
	)


	if distance_to_slot > 20.0:

		return tactical_position


	return global_position


func get_kite_target(
	distance: float
) -> Vector2:

	var away_direction := (
		player_ref.global_position
			.direction_to(global_position)
	)


	if distance < preferred_distance:

		return (
			global_position
			+ away_direction * preferred_distance
		)


	if distance > max_distance_from_player:

		return get_tactical_position()


	return global_position



func get_aggressive_target(
	distance: float
) -> Vector2:

	if distance > preferred_distance:

		return get_tactical_position()


	return global_position



func get_orbit_target(
	distance: float
) -> Vector2:

	var to_player := global_position.direction_to(
		player_ref.global_position
	)


	var tangent := to_player.rotated(PI / 2.0)


	# La mitad orbita hacia un lado
	# y la otra mitad hacia el contrario
	if get_instance_id() % 2 == 0:
		tangent *= -1.0


	var radial_adjustment := Vector2.ZERO


	# Si se acercó demasiado, alejarse
	if distance < too_close_distance:

		radial_adjustment = -to_player


	# Si está demasiado lejos, acercarse
	elif distance > preferred_distance:

		radial_adjustment = to_player


	var final_direction := (
		tangent
		+ radial_adjustment * 0.75
	).normalized()


	return (
		global_position
		+ final_direction * 100.0
	)



func move_towards_position(
	target_position: Vector2,
	delta: float
) -> void:

	if global_position.distance_to(
		target_position
	) < 8.0:

		stop_moving()
		return


	if nav_agent:

		repath_timer -= delta


		if repath_timer <= 0.0:

			repath_timer = repath_time

			nav_agent.target_position = target_position


		if nav_agent.is_navigation_finished():

			stop_moving()
			return


		var next_position := (
			nav_agent.get_next_path_position()
		)


		move_direction = (
			global_position.direction_to(
				next_position
			)
		)


	else:

		move_direction = (
			global_position.direction_to(
				target_position
			)
		)


	var separation := apply_separation()


	move_direction = (
		move_direction
		+ separation * 0.5
	).normalized()


	velocity = move_direction * speed



# ============================================================
# ENEMY SEPARATION
# ============================================================

func apply_separation() -> Vector2:
	var separation := Vector2.ZERO

	for enemy in get_tree().get_nodes_in_group("enemy"):

		if enemy == self:
			continue

		if enemy == null:
			continue

		if not is_instance_valid(enemy):
			continue

		if not (enemy is Node2D):
			continue

		var enemy_2d := enemy as Node2D

		var distance: float = global_position.distance_to(
			enemy_2d.global_position
		)

		if distance > 0.0 and distance < 40.0:

			separation += (
				enemy_2d.global_position.direction_to(global_position)
				* (40.0 - distance)
			)

	if separation.length() > 0.0:
		return separation.normalized()

	return Vector2.ZERO
		



# ============================================================
# SHOOTING
# ============================================================

func has_clear_shot() -> bool:
	# Por ahora se mantiene igual.
	#
	# Luego podemos meter aquí un RayCast2D
	# para:
	#
	# jugador visible -> disparar
	# pared -> no disparar

	return true



func shoot() -> void:

	if weapon_instance == null:

		push_warning(
			"No hay arma instanciada en el enemigo ranged."
		)

		return


	if not weapon_instance.has_method("attack"):

		push_warning(
			"El arma no tiene método attack()."
		)

		return


	can_shoot = false

	shoot_timer.start()


	weapon_instance.attack(
		player_ref
	)



func _on_shoot_timer_timeout() -> void:
	can_shoot = true



# ============================================================
# VISUAL
# ============================================================

func stop_moving() -> void:

	move_direction = Vector2.ZERO
	velocity = Vector2.ZERO



func flip_sprite() -> void:

	if player_ref == null:
		return


	if player_ref.global_position.x < global_position.x:

		animation.flip_h = true

	else:

		animation.flip_h = false



func update_animation() -> void:

	if velocity.length() > 1.0:

		play_animation(
			walk_animation
		)

	else:

		play_animation(
			idle_animation
		)



func play_animation(
	anim_name: String
) -> void:

	if animation.animation == anim_name:
		return


	if animation.sprite_frames \
	and animation.sprite_frames.has_animation(
		anim_name
	):

		animation.play(
			anim_name
		)



# ============================================================
# DROPS
# ============================================================

func on_death() -> void:
	drop_items()



func drop_items() -> void:

	# -----------------------------
	# ARMA
	# -----------------------------

	if dropped_weapon != null \
	and dropped_weapon.pickup_scene != null:

		if randf() <= weapon_drop_chance:

			drop_weapon()

			# Si cae arma, no cae poción
			return


	# -----------------------------
	# POCIONES
	# -----------------------------

	var drops := []


	if health_potion_scene != null:

		drops.append({
			"type": "health_potion",
			"chance": drop_health_potion_chance,
			"scene": health_potion_scene
		})


	if shield_potion_scene != null:

		drops.append({
			"type": "shield_potion",
			"chance": drop_shield_potion_chance,
			"scene": shield_potion_scene
		})


	if drops.is_empty():
		return


	var selected_drop = _select_drop_by_chance(
		drops
	)


	if selected_drop != null:
		_instantiate_drop(
			selected_drop
		)



func drop_weapon() -> void:

	if dropped_weapon == null:
		return


	if dropped_weapon.pickup_scene == null:
		return


	var instance = (
		dropped_weapon.pickup_scene.instantiate()
	)


	get_parent().add_child(
		instance
	)


	instance.global_position = (
		global_position
	)


	if instance.has_method(
		"set_weapon_data"
	):

		instance.set_weapon_data(
			dropped_weapon
		)



func _select_drop_by_chance(
	drops: Array
):

	if drops.is_empty():
		return null


	var roll := randf()


	var accumulated := 0.0


	for drop in drops:

		accumulated += drop["chance"]


		if roll <= accumulated:

			return drop


	return null



func _instantiate_drop(
	drop_data: Dictionary
) -> void:

	var instance = (
		drop_data["scene"].instantiate()
	)


	get_parent().add_child(
		instance
	)


	instance.global_position = global_position
