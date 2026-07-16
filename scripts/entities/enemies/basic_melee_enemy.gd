extends EnemyBase

enum EnemyTactic {
	CHASE,
	FLANK_LEFT,
	FLANK_RIGHT,
	CUT_OFF,
	WAIT_CLOSE
}

@export var tactic: EnemyTactic = EnemyTactic.CHASE
@export var flank_distance := 80.0
@export var cutoff_distance := 96.0
@export var keep_distance := 120.0
@export var wait_distance := 60.0
@export var attack_distance := 32.0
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
"res://Sounds/Effects/enemy_hit.mp3"

@onready var nav_agent: NavigationAgent2D = $NavigationAgent2D

var player_ref: PlayerBase
var move_direction: Vector2 = Vector2.ZERO
var can_see_player: bool = false
var is_aggro := false
var time_since_seen_player := 999.0
var last_known_player_position := Vector2.ZERO
var repath_timer := 0.0
var target_position := Vector2.ZERO


func _ready():
	nav_agent.path_desired_distance = 8.0
	nav_agent.target_desired_distance = 12.0
	$MoveTimer.wait_time = move_interval
	$MoveTimer.timeout.connect(_on_move_timer_timeout)
	$MoveTimer.start()
	$DeathEffect.visible = false
	
	player_ref = GameManager.current_player
	
	# Configurar RayCast
	$RayCast2D.enabled = true
	$RayCast2D.collision_mask = 1  # Solo paredes
	
	$Armament.visible = false
	$Armament.position = armament_initial_pos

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
		update_ai_target(delta)
		follow_navigation_path()
		$Armament.visible = true
		play_armament_animation()
	else:
		idle_movement(delta)
		$Armament.visible = false

	move_and_slide()
	flip_sprite()
	update_movement_animation()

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

	var target := get_tactical_target_position()
	nav_agent.target_position = target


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
		$Animations.flip_h = true
		$Armament.position = armament_final_pos
		if flip_v_armament:
			$Armament/Armament_animations.flip_v = flip_v_armament
		if flip_h_armament:
			$Armament/Armament_animations.flip_h = flip_h_armament

	elif move_direction.x > 0.05:
		$Animations.flip_h = false
		$Armament.position = armament_initial_pos
		$Armament/Armament_animations.flip_v = false
		$Armament/Armament_animations.flip_h = false

func play_armament_animation():
	var anim_player: AnimationPlayer = $Armament/Armament_animations/Armament_animation
	if anim_player.current_animation != armament_animation or not anim_player.is_playing():
		anim_player.play(armament_animation)
		
func drop_items() -> void:
	# Lista de posibles drops con sus probabilidades
	var drops = []
	
	if dropped_weapon != null and dropped_weapon.pickup_scene != null:
		drops.append({"type": "weapon", "chance": 1.0, "scene": dropped_weapon.pickup_scene})
	
	if health_potion_scene != null:
		drops.append({"type": "health_potion", "chance": drop_health_potion_chance, "scene": health_potion_scene})
	
	if shield_potion_scene != null:
		drops.append({"type": "shield_potion", "chance": drop_shield_potion_chance, "scene": shield_potion_scene})
	
	# Seleccionar un drop basado en probabilidades
	var selected_drop = _select_drop_by_chance(drops)
	
	if selected_drop != null:  # ✅ Verificar que no sea null
		_instantiate_drop(selected_drop)
		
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
	var player_pos := player_ref.global_position

	var player_velocity := Vector2.ZERO
	if "velocity" in player_ref:
		player_velocity = player_ref.velocity

	var player_forward := player_velocity.normalized()

	if player_forward == Vector2.ZERO:
		player_forward = global_position.direction_to(player_pos)

	var side_left := player_forward.rotated(-PI / 2.0)
	var side_right := player_forward.rotated(PI / 2.0)

	match tactic:
		EnemyTactic.CHASE:
			return player_pos

		EnemyTactic.FLANK_LEFT:
			return player_pos + side_left * flank_distance

		EnemyTactic.FLANK_RIGHT:
			return player_pos + side_right * flank_distance

		EnemyTactic.CUT_OFF:
			return player_pos + player_forward * cutoff_distance

		EnemyTactic.WAIT_CLOSE:
			var distance := global_position.distance_to(player_pos)

			if distance > wait_distance:
				return player_pos

			return global_position

	return player_pos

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
