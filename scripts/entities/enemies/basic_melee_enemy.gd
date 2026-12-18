extends EnemyBase

enum EnemyTactic {
	CHASE,
	FLANK_LEFT,
	FLANK_RIGHT,
	CUT_OFF,
	WAIT_CLOSE
}

@export var spawn_sound: AudioStream
@export var tactic: EnemyTactic = EnemyTactic.CHASE
@export var keep_distance := 120.0
@export var wait_distance := 60.0
@export var attack_distance := 60.0
@export var move_interval: float = 1.0
@export var detection_range: float = 1000.0  # Aumentado
@export var vision_angle: float = 180.0  # Ángulo completo (puedes reducirlo después)
@export var armament_animation: String 
@export var flip_v_armament: bool = false
@export var flip_h_armament: bool = false
@export var dropped_weapon: WeaponData
@export var armament_initial_pos: Vector2
@export var armament_final_pos: Vector2
@export var aggro_memory_time := 4.0
@export var repath_time := 0.25

@export_group("Team Tactics")
@export var flank_distance: float = 90.0
@export var cutoff_distance: float = 110.0

@export_group("Melee Attack")
@export var attack_windup := 0.35
@export var attack_duration := 0.18
@export var attack_recovery := 0.45
@export var knockback_distance := 150

@export var idle_armament_animation := "idle"
@export var warning_armament_animation := "warning"
@export var attack_armament_animation := "swing"
"res://Sounds/Effects/enemy_hit.mp3"

@export_group("Tactical Coordination")
@export var coordination_radius := 350.0
@export var tactical_spacing := 85.0
@export var role_refresh_time := 0.75
@export var max_tactical_enemies := 5

@export_group("Drops")
@export_range(0.0, 1.0, 0.01)
var weapon_drop_chance := 0.08

@onready var nav_agent: NavigationAgent2D = $NavigationAgent2D
@onready var attack_collision: CollisionShape2D = \
	$Armament/Armament_animations/Armament_area/Armament_colision

var player_ref: PlayerBase
var move_direction: Vector2 = Vector2.ZERO
var can_see_player: bool = false
var is_aggro := false
var time_since_seen_player := 999.0
var last_known_player_position := Vector2.ZERO
var repath_timer := 0.0
var target_position := Vector2.ZERO

var is_attacking := false
var attack_on_cooldown := false

var tactical_role: EnemyTactic = EnemyTactic.CHASE
var role_refresh_timer := 0.0

func _ready():
	nav_agent.path_desired_distance = 8.0
	nav_agent.target_desired_distance = 12.0
	$MoveTimer.wait_time = move_interval
	$MoveTimer.timeout.connect(_on_move_timer_timeout)
	$MoveTimer.start()
	$DeathEffect.visible = false
	attack_collision.disabled = true
	
	player_ref = GameManager.current_player
	
	# Configurar RayCast
	$RayCast2D.enabled = true
	$RayCast2D.collision_mask = 1  # Solo paredes
	
	$Armament.visible = false
	$Armament.position = armament_initial_pos
	
	EnemyTacticalManager.register_enemy(
		self,
		EnemyTacticalManager.CombatType.MELEE
	)
	AudioManager.play_sfx_pooled(spawn_sound,4.0)

func _physics_process(delta):
	
	update_player_ref()
	if player_ref == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return
		
	if is_dead:
		return

	if knockback_velocity.length() > 0.1:
		velocity = knockback_velocity
		knockback_velocity = knockback_velocity.move_toward(Vector2.ZERO, knockback_friction * delta)

		move_and_slide()
		update_movement_animation()
		return

	update_player_awareness(delta)

	if is_aggro:
		$Armament.visible = true

		var distance_to_player: float = global_position.distance_to(
			player_ref.global_position
		)

		if distance_to_player <= attack_distance:
			velocity = Vector2.ZERO
			face_player()

			if not is_attacking and not attack_on_cooldown:
				var attack_allowed: bool = (
					EnemyTacticalManager.request_melee_attack(self)
				)

				if attack_allowed:
					start_melee_attack()

		else:
			if not is_attacking:
				update_ai_target(delta)
				follow_navigation_path()
				play_idle_armament_animation()

	else:
		idle_movement(delta)
		$Armament.visible = false

	move_and_slide()
	flip_sprite()
	update_movement_animation()

func _exit_tree() -> void:
	EnemyTacticalManager.release_melee_attack(self)
	EnemyTacticalManager.unregister_enemy(self)
			
func start_melee_attack() -> void:
	if is_attacking:
		return

	if player_ref == null:
		return


	is_attacking = true
	attack_on_cooldown = true
	velocity = Vector2.ZERO

	face_player()

	play_warning_animation()

	await get_tree().create_timer(attack_windup).timeout

	if is_dead:
		is_attacking = false
		attack_on_cooldown = false

		EnemyTacticalManager.release_melee_attack(self)

		return

	play_attack_animation()

	await get_tree().create_timer(attack_duration).timeout

	is_attacking = false

	EnemyTacticalManager.release_melee_attack(self)

	await get_tree().create_timer(
		attack_recovery
	).timeout

	attack_on_cooldown = false

	
func play_idle_armament_animation() -> void:
	var anim_player: AnimationPlayer = \
		$Armament/Armament_animations/Armament_animation

	if anim_player.current_animation != idle_armament_animation:
		anim_player.play(idle_armament_animation)


func play_warning_animation() -> void:
	var anim_player: AnimationPlayer = \
		$Armament/Armament_animations/Armament_animation

	print("Animaciones disponibles: ", anim_player.get_animation_list())
	print("Buscando warning: ", warning_armament_animation)

	if anim_player.has_animation(warning_armament_animation):
		anim_player.play(warning_armament_animation)
	else:
		print("❌ NO EXISTE LA ANIMACIÓN: ", warning_armament_animation)


func play_attack_animation() -> void:
	var anim_player: AnimationPlayer = \
		$Armament/Armament_animations/Armament_animation

	print("Buscando swing: ", attack_armament_animation)

	if anim_player.has_animation(attack_armament_animation):
		anim_player.play(attack_armament_animation)
	else:
		print("❌ NO EXISTE LA ANIMACIÓN: ", attack_armament_animation)


	anim_player.play(attack_armament_animation)
	
func finish_melee_attack() -> void:
	is_attacking = false

	await get_tree().create_timer(attack_recovery).timeout

	attack_on_cooldown = false
	
func face_player() -> void:
	if player_ref == null:
		return

	var direction_to_player := (
		player_ref.global_position - global_position
	)

	if direction_to_player.x < 0:
		move_direction.x = -1
	elif direction_to_player.x > 0:
		move_direction.x = 1

	flip_sprite()
	
func check_line_of_sight() -> bool:
	if not player_ref:
		return false

	var distance := global_position.distance_to(player_ref.global_position)

	if distance > detection_range:
		return false

	var to_player := (player_ref.global_position - global_position).normalized()

	var forward_direction := Vector2.RIGHT
	if $Animations.flip_h:
		forward_direction = Vector2.LEFT

	var angle_to_player := rad_to_deg(forward_direction.angle_to(to_player))

	if abs(angle_to_player) > vision_angle / 2:
		return false

	$RayCast2D.target_position = to_player * distance
	$RayCast2D.force_raycast_update()

	if not $RayCast2D.is_colliding():
		return true

	var collider = $RayCast2D.get_collider()

	if collider == player_ref:
		return true

	return false

func update_ai_target(delta: float) -> void:
	if not player_ref:
		return

	repath_timer -= delta

	if repath_timer > 0.0:
		return

	repath_timer = repath_time

	var tactical_target: Vector2 = get_tactical_target_position()

	nav_agent.target_position = tactical_target


func follow_navigation_path() -> void:
	if nav_agent.is_navigation_finished():
		velocity = Vector2.ZERO
		return

	var next_pos := nav_agent.get_next_path_position()
	var path_direction := global_position.direction_to(next_pos)
	var separation := apply_separation()

	move_direction = (path_direction + separation * 0.6).normalized()
	var desired_velocity = move_direction * speed
	velocity = velocity.move_toward(desired_velocity, 200 * get_physics_process_delta_time())
	
func chase_player(delta):
	var to_player = (player_ref.global_position - global_position).normalized()
	move_direction = to_player
	velocity = move_direction * speed * 1

func idle_movement(delta):
	# Movimiento más lento cuando no persigue
	velocity = move_direction * speed * 0

func _on_move_timer_timeout():
	if can_see_player:
		# Si ve al player, actualizar dirección más frecuentemente
		move_direction = (player_ref.global_position - global_position).normalized()
		$MoveTimer.wait_time = 0.3
	else:
		# Movimiento aleatorio
		move_direction = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
		$MoveTimer.wait_time = randf_range(1.0, 2.0)

func flip_sprite():
	if move_direction.x < -0.05:
		# Personaje mirando a la izquierda
		$Animations.flip_h = true

		#$Armament.position = armament_final_pos

		# Espejar TODO el arma
		$Armament.scale.x = -1.0
		$Armament.scale.y = 1.0

	elif move_direction.x > 0.05:
		# Personaje mirando a la derecha
		$Animations.flip_h = false

		#$Armament.position = armament_initial_pos

		# Orientación original
		$Armament.scale.x = 1.0
		$Armament.scale.y = 1.0

func play_armament_animation():
	var anim_player: AnimationPlayer = $Armament/Armament_animations/Armament_animation
	if anim_player.current_animation != armament_animation or not anim_player.is_playing():
		anim_player.play(armament_animation)
		
func drop_items() -> void:
	# Primero comprobar arma por separado
	if dropped_weapon != null and dropped_weapon.pickup_scene != null:
		if randf() <= weapon_drop_chance:
			drop_weapon_item()
			return

	# Si no cayó arma, comprobar consumibles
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

	# Posibilidad de que no caiga absolutamente nada
	var drop_roll := randf()

	var total_drop_chance := (
		drop_health_potion_chance
		+ drop_shield_potion_chance
	)

	if drop_roll > min(total_drop_chance, 1.0):
		return

	var selected_drop = _select_drop_by_chance(drops)

	if selected_drop != null:
		_instantiate_drop(selected_drop)
		
func drop_weapon_item() -> void:
	var instance = dropped_weapon.pickup_scene.instantiate()

	get_parent().add_child(instance)

	instance.global_position = global_position

	if instance.has_method("set_weapon_data"):
		instance.set_weapon_data(dropped_weapon)
		
func _select_drop_by_chance(drops: Array):
	if drops.is_empty():
		return null  # ✅ Retorna null en lugar de Dictionary vacío
	
	# Calcular probabilidades acumulativas
	var total_chance = 0.0
	for drop in drops:
		total_chance += drop.chance
	
	if total_chance <= 0:
		return null  # ✅ Retorna null
	
	var random_value = randf() * total_chance
	var accumulated = 0.0
	
	for drop in drops:
		accumulated += drop.chance
		if random_value <= accumulated:
			return drop
	
	return drops[-1]  # Fallback
	
	
func _instantiate_drop(drop_data: Dictionary) -> void:
	var instance = drop_data.scene.instantiate()
	get_parent().add_child(instance)
	instance.global_position = global_position
	
	if drop_data.type == "weapon" and instance.has_method("set_weapon_data"):
		instance.set_weapon_data(dropped_weapon)

func get_tactical_target_position() -> Vector2:
	if player_ref == null:
		return global_position

	var distance_to_player: float = global_position.distance_to(
		player_ref.global_position
	)

	# Cuando ya estamos cerca, dejamos de perseguir el slot.
	# Vamos directamente hacia el jugador.
	if distance_to_player <= 80.0:
		return player_ref.global_position

	# Lejos del jugador sí usamos el slot para rodearlo.
	if EnemyTacticalManager.has_slot(self):
		return EnemyTacticalManager.get_slot_position(self)

	return player_ref.global_position
	

func chase_player_with_memory(delta: float) -> void:
	repath_timer -= delta

	if repath_timer <= 0.0:
		repath_timer = repath_time

		if player_ref:
			last_known_player_position = player_ref.global_position

		nav_agent.target_position = last_known_player_position

	if nav_agent.is_navigation_finished():
		velocity = Vector2.ZERO
		return

	var next_path_position := nav_agent.get_next_path_position()
	move_direction = global_position.direction_to(next_path_position)
	velocity = move_direction * speed
	
func update_player_awareness(delta: float) -> void:
	var sees_player := check_line_of_sight()

	if sees_player:
		is_aggro = true
		time_since_seen_player = 0.0
		last_known_player_position = player_ref.global_position
	else:
		time_since_seen_player += delta

		if time_since_seen_player >= aggro_memory_time:
			is_aggro = false
			
func update_player_ref() -> void:
	if player_ref == null or not is_instance_valid(player_ref):
		player_ref = GameManager.current_player
		
func apply_separation() -> Vector2:
	var separation := Vector2.ZERO
	var enemies := get_tree().get_nodes_in_group("enemy")

	for enemy in enemies:
		if enemy == self:
			continue

		var dist := global_position.distance_to(enemy.global_position)

		if dist > 0.0 and dist < 32.0:
			separation += enemy.global_position.direction_to(global_position) * (32.0 - dist)

	return separation.normalized()
		

func on_death() -> void:
	drop_items()


func _on_armament_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, DamageType.Type.MELEE)
		apply__knockback()
		
func apply__knockback() -> void:
	if player_ref == null:
		return

	var distance: float = global_position.distance_to(
		player_ref.global_position
	)

	if distance > knockback_distance:
		return

	var direction: Vector2 = (
		global_position.direction_to(
			player_ref.global_position
		)
	)

	if player_ref.has_method(
		"apply_external_knockback"
	):
		player_ref.apply_external_knockback(
			direction,
			knockback_distance
		)
		

func enable_attack_hitbox() -> void:
	attack_collision.set_deferred("disabled", false)


func disable_attack_hitbox() -> void:
	attack_collision.set_deferred("disabled", true)
