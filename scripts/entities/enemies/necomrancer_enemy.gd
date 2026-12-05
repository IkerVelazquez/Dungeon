extends EnemyBase
class_name NecromancerEnemy

@export var spawn_sound:AudioStream
# =========================================================
# MOVIMIENTO
# =========================================================

@export_group("Movement")

@export var preferred_distance: float = 165.0
@export var retreat_distance: float = 85.0
@export var necromancer_speed: float = 50.0


# =========================================================
# RESURRECCIÓN
# =========================================================

@export_group("Resurrection")

@export var resurrection_range: float = 280.0
@export var resurrection_cast_time: float = 1.25
@export var resurrection_cooldown: float = 3.0
@export_range(0.0, 1.0) var revived_health_ratio: float = 0.5


# =========================================================
# SOUL BURST
# =========================================================

@export_group("Soul Burst")

@export var soul_projectile_scene: PackedScene
@export var soul_projectile_count: int = 8
@export var soul_projectile_speed: float = 220.0
@export var soul_burst_distance: float = 70.0

@export var soul_burst_warning_time: float = 0.35
@export var soul_burst_cooldown: float = 6.0

@export var soul_burst_knockback: float = 300.0


# =========================================================
# DARK RITUAL
# =========================================================

@export_group("Dark Ritual")

@export var dark_ritual_start_delay: float = 2.0
@export var dark_ritual_duration: float = 10.0


# =========================================================
# ANIMACIONES
# =========================================================

@export_group("Animations")

@export var idle_animation: StringName = &"idle"
@export var walk_animation: StringName = &"walk"
@export var cast_animation: StringName = &"cast"
@export var revive_animation: StringName = &"revive"
@export var soul_burst_animation: StringName = &"soul_burst"


# =========================================================
# NODOS
# =========================================================

@onready var animation: AnimatedSprite2D = $Animations
@onready var soul_burst_area: Area2D = $SoulBurstArea
@onready var soul_burst_collision: CollisionShape2D = (
	$SoulBurstArea/CollisionShape2D
)
@onready var soul_spawn_point: Marker2D = $SoulSpawnPoint


# =========================================================
# ESTADO
# =========================================================

var player: PlayerBase = null

var is_casting: bool = false

var can_soul_burst: bool = true
var can_resurrect: bool = true

var dark_ritual_used: bool = false

var orbit_direction: float = 1.0

func _ready() -> void:
	add_to_group("necromancers")

	player = GameManager.current_player

	orbit_direction = (
		-1.0
		if randi() % 2 == 0
		else 1.0
	)

	start_dark_ritual_timer()
	AudioManager.play_sfx_pooled(spawn_sound,4.0)
	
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
	# KNOCKBACK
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
	# CASTEANDO
	# =====================================================

	if is_casting:
		velocity = Vector2.ZERO
		move_and_slide()
		return


	# =====================================================
	# DECISIONES
	# =====================================================

	if should_use_soul_burst():
		soul_burst_attack()
		return

	if can_resurrect:
		var soul := find_resurrection_soul()

		if soul != null:
			resurrect_soul(soul)
			return


	# =====================================================
	# MOVIMIENTO NORMAL
	# =====================================================

	update_movement()

	move_and_slide()

	update_sprite_direction()
	update_movement_animation()
	
	
func update_movement() -> void:
	if player == null:
		velocity = Vector2.ZERO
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


	# Demasiado cerca -> huir.
	if distance < retreat_distance:
		velocity = (
			-direction
			* necromancer_speed
			* 1.25
		)

		return


	# Demasiado lejos -> acercarse.
	if distance > preferred_distance + 35.0:
		velocity = (
			direction
			* necromancer_speed
		)

		return


	# Distancia adecuada -> rodear al jugador.
	var side_direction := Vector2(
		-direction.y,
		direction.x
	)

	velocity = (
		side_direction
		* necromancer_speed
		* orbit_direction
	)
	
func update_movement_animation() -> void:
	if animation == null:
		return

	if is_casting:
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
		if animation.animation != animation_name:
			animation.play(
				animation_name
			)
			
func should_use_soul_burst() -> bool:
	if not can_soul_burst:
		return false

	if player == null:
		return false

	var distance: float = global_position.distance_to(
		player.global_position
	)

	return distance <= soul_burst_distance
	
func soul_burst_attack() -> void:
	if is_casting:
		return

	if not can_soul_burst:
		return

	is_casting = true
	can_soul_burst = false

	velocity = Vector2.ZERO

	play_animation_if_exists(
		soul_burst_animation
	)

	await get_tree().create_timer(
		soul_burst_warning_time
	).timeout

	if not is_inside_tree():
		return

	spawn_radial_souls()

	apply_soul_burst_knockback()

	is_casting = false

	start_soul_burst_cooldown()
	
func spawn_radial_souls() -> void:
	if soul_projectile_scene == null:
		return

	if soul_projectile_count <= 0:
		return

	var angle_step: float = (
		TAU
		/ float(soul_projectile_count)
	)

	for i: int in range(
		soul_projectile_count
	):
		var angle: float = (
			angle_step
			* float(i)
		)

		var direction := Vector2.RIGHT.rotated(
			angle
		)

		spawn_soul_projectile(
			direction
		)
		
func spawn_soul_projectile(
	direction: Vector2
) -> void:

	var projectile: Node = (
		soul_projectile_scene.instantiate()
	)

	if projectile == null:
		return

	get_tree().current_scene.add_child(
		projectile
	)

	if projectile is Node2D:
		var projectile_2d := (
			projectile as Node2D
		)

		projectile_2d.global_position = (
			soul_spawn_point.global_position
		)

	if "direction" in projectile:
		projectile.direction = (
			direction.normalized()
		)

	if "speed" in projectile:
		projectile.speed = (
			soul_projectile_speed
		)
		
func start_soul_burst_cooldown() -> void:
	await get_tree().create_timer(
		soul_burst_cooldown
	).timeout

	if not is_inside_tree():
		return

	can_soul_burst = true
	
func find_resurrection_soul() -> NecromancerSoul:
	var closest_soul: NecromancerSoul = null
	var closest_distance: float = INF

	var my_wave_id: String = get_meta(
		"wave_id",
		""
	)

	if my_wave_id.is_empty():
		return null

	for node: Node in get_tree().get_nodes_in_group(
		"necromancer_souls"
	):
		if not node is NecromancerSoul:
			continue

		var soul: NecromancerSoul = (
			node as NecromancerSoul
		)

		if not soul.can_be_revived():
			continue

		# Solo Souls de MI ronda.
		if soul.wave_id != my_wave_id:
			continue

		var distance: float = global_position.distance_to(
			soul.revive_world_position
		)

		if distance > resurrection_range:
			continue

		if distance < closest_distance:
			closest_distance = distance
			closest_soul = soul

	return closest_soul
	
	
func resurrect_soul(
	soul: NecromancerSoul
) -> void:

	if is_casting:
		return

	if not can_resurrect:
		return

	if soul == null:
		return

	if not is_instance_valid(soul):
		return

	is_casting = true
	can_resurrect = false

	soul.is_being_revived = true

	velocity = Vector2.ZERO

	play_animation_if_exists(
		revive_animation
	)

	await get_tree().create_timer(
		resurrection_cast_time
	).timeout

	if not is_instance_valid(soul):
		is_casting = false
		start_resurrection_cooldown()
		return

	spawn_revived_enemy(
		soul
	)

	is_casting = false

	start_resurrection_cooldown()
	
func spawn_revived_enemy(soul: NecromancerSoul) -> void:
	if soul == null:
		return

	if soul.enemy_scene == null:
		soul.queue_free()
		return

	var enemy: Node = soul.enemy_scene.instantiate()

	if enemy == null:
		return


	# =====================================================
	# METADATA ANTES DE _ready()
	# =====================================================

	enemy.set_meta(
		"necromancer_revived",
		true
	)

	enemy.set_meta(
		"wave_id",
		soul.wave_id
	)

	if soul.source_spawner != null:
		if is_instance_valid(soul.source_spawner):
			enemy.set_meta(
				"source_spawner",
				soul.source_spawner
			)


	# =====================================================
	# MISMO PADRE QUE LOS ENEMIGOS ORIGINALES
	# =====================================================

	var target_parent: Node = null

	if soul.source_spawner != null:
		if is_instance_valid(soul.source_spawner):
			target_parent = soul.source_spawner.get_parent()

	if target_parent == null:
		target_parent = get_tree().current_scene


	# Guardamos ANTES la posición mundial.
	var revive_position: Vector2 = soul.revive_world_position

	target_parent.add_child(enemy)


	# =====================================================
	# POSICIÓN
	# =====================================================

	if enemy is Node2D:
		var enemy_2d := enemy as Node2D

		enemy_2d.global_position = revive_position
		enemy_2d.visible = true
		enemy_2d.modulate = Color.WHITE


	await get_tree().process_frame

	if not is_instance_valid(enemy):
		return


	# =====================================================
	# 50% DE VIDA
	# =====================================================

	if enemy is EnemyBase:
		var revived_enemy := enemy as EnemyBase

		revived_enemy.current_health = max(
			1,
			int(
				float(revived_enemy.max_health)
				* revived_health_ratio
			)
		)

		revived_enemy.is_dead = false
		revived_enemy.can_take_damage = true


	# =====================================================
	# ASPECTO FANTASMAL
	# =====================================================

	var sprite: AnimatedSprite2D = (
		enemy.get_node_or_null("Animations")
	)

	if sprite != null:
		sprite.visible = true

		sprite.modulate = Color(
			0.75,
			0.9,
			1.0,
			0.60
		)


	# Si tiene arma, vuelve a mostrarla.
	var armament: CanvasItem = (
		enemy.get_node_or_null("Armament")
		as CanvasItem
	)

	if armament != null:
		armament.visible = true


	# =====================================================
	# REGISTRARLO EN LA RONDA
	# =====================================================

	if soul.source_spawner != null:
		if is_instance_valid(soul.source_spawner):
			if soul.source_spawner.has_method("register_enemy"):
				soul.source_spawner.register_enemy(enemy)


	print(
		"👻 REVIVIDO: ",
		enemy.name,
		" en ",
		revive_position
	)


	soul.queue_free()
	
func start_resurrection_cooldown() -> void:
	await get_tree().create_timer(
		resurrection_cooldown
	).timeout

	if not is_inside_tree():
		return

	can_resurrect = true
	

func start_dark_ritual_timer() -> void:
	print("🌑 Esperando ritual...")

	await get_tree().create_timer(
		dark_ritual_start_delay
	).timeout

	if not is_inside_tree():
		return

	if is_dead:
		return

	if dark_ritual_used:
		return

	print("🌑 TIMER COMPLETO")

	start_dark_ritual()
	
func start_dark_ritual() -> void:
	if is_dead:
		return
	
	if dark_ritual_used:
		return

	dark_ritual_used = true

	play_animation_if_exists(
		cast_animation
	)

	var darkness: Node = (
		get_tree().get_first_node_in_group(
			"darkness_effect"
		)
	)

	if darkness == null:
		print(
			"⚠️ No existe DarknessEffect"
		)
		return

	if darkness.has_method("start_ritual"):
		darkness.start_ritual(
			self,
			dark_ritual_duration
		)

	print(
		"🌑 RITUAL OSCURO INICIADO"
	)
	
func apply_soul_burst_knockback() -> void:
	if player == null:
		return

	var distance: float = global_position.distance_to(
		player.global_position
	)

	if distance > soul_burst_distance:
		return

	var direction: Vector2 = (
		global_position.direction_to(
			player.global_position
		)
	)

	if player.has_method(
		"apply_external_knockback"
	):
		player.apply_external_knockback(
			direction,
			soul_burst_knockback
		)
		
func on_death() -> void:
	stop_dark_ritual()

	call_deferred(
		"_check_remaining_necromancers"
	)
	
func _check_remaining_necromancers() -> void:
	var necromancers: Array[Node] = (
		get_tree().get_nodes_in_group("necromancers")
	)

	var another_necromancer_alive: bool = false

	for necromancer: Node in necromancers:
		if necromancer == self:
			continue

		if not is_instance_valid(necromancer):
			continue

		if "is_dead" in necromancer:
			if necromancer.is_dead:
				continue

		another_necromancer_alive = true
		break

	if another_necromancer_alive:
		return

	clear_remaining_souls()
	
func clear_remaining_souls() -> void:
	var souls: Array[Node] = (
		get_tree().get_nodes_in_group(
			"necromancer_souls"
		)
	)

	for soul: Node in souls:
		if not is_instance_valid(soul):
			continue

		soul.queue_free()
		
func stop_dark_ritual() -> void:
	var darkness: Node = (
		get_tree().get_first_node_in_group(
			"darkness_effect"
		)
	)

	if darkness == null:
		return

	if darkness.has_method("stop_ritual"):
		darkness.stop_ritual(self)
