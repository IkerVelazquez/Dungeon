extends EnemyBase
class_name IllusionistEnemy


@export var spawn_sound:AudioStream
@export_group("Clones")

@export var clone_scene: PackedScene
@export var clone_count: int = 3
@export var clone_spawn_radius: float = 90.0


@export_group("Shuffle")

@export var shuffle_interval: float = 4.0
@export var shuffle_warning_time: float = 0.20


@export_group("Transformation")

@export var possible_transformations: Array[PackedScene] = []

@export var transformation_delay: float = 0.35


@export_group("Visual")

@export var disappear_during_shuffle: bool = true

@export_group("Cloning")

@export var clone_delay: float = 2.0

@export_group("Movement")

@export var flee_distance: float = 150.0
@export var flee_target_distance: float = 110.0

@export var repath_time: float = 0.25

@export var max_distance_from_spawn: float = 125.0

@export var max_clone_distance: float = 110.0

@onready var nav_agent: NavigationAgent2D = (
	$NavigationAgent2D
)

var clones: Array[IllusionClone] = []

var is_transforming: bool = false
var shuffle_active: bool = false

var spawn_origin: Vector2
var repath_timer: float = 0.0


func _ready() -> void:
	can_be_resurrected = false

	spawn_origin = global_position

	nav_agent.path_desired_distance = 8.0
	nav_agent.target_desired_distance = 12.0

	call_deferred("_start_illusion")
	AudioManager.play_sfx_pooled(spawn_sound,4.0)


func _start_illusion() -> void:
	await get_tree().process_frame

	if is_dead:
		return

	await get_tree().create_timer(
		clone_delay
	).timeout

	if is_dead or is_transforming:
		return

	spawn_clones()

	_shuffle_loop()

func _physics_process(delta: float) -> void:
	if is_dead or is_transforming:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var player: PlayerBase = (
		GameManager.current_player
		as PlayerBase
	)

	if player == null:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	repath_timer -= delta

	if repath_timer <= 0.0:
		repath_timer = repath_time

		update_flee_target(player)

	move_from_navigation()

	update_movement_animation()
	
# =====================================================
# CREAR CLONES
# =====================================================

func spawn_clones() -> void:
	clear_clones()

	if clone_scene == null:
		push_warning(
			"IllusionistEnemy no tiene clone_scene."
		)
		return

	var target_parent: Node = get_parent()

	if target_parent == null:
		target_parent = get_tree().current_scene

	var start_angle: float = randf_range(
		0.0,
		TAU
	)

	for i: int in range(clone_count):
		var clone_instance: Node = (
			clone_scene.instantiate()
		)

		if not clone_instance is IllusionClone:
			clone_instance.queue_free()

			push_warning(
				"clone_scene necesita IllusionClone.gd."
			)

			continue

		var clone: IllusionClone = (
			clone_instance as IllusionClone
		)

		target_parent.add_child(clone)


		# =================================================
		# POSICIÓN DESEADA
		# =================================================

		var angle: float = (
			start_angle
			+ TAU
			* float(i)
			/ float(clone_count)
		)

		var offset: Vector2 = (
			Vector2(
				cos(angle),
				sin(angle)
			)
			* clone_spawn_radius
		)

		var desired_position: Vector2 = (
			global_position
			+ offset
		)


		# =================================================
		# AJUSTAR A NAVEGACIÓN
		# =================================================

		var valid_position: Vector2 = (
			get_valid_navigation_position(
				desired_position
			)
		)


		# Protección por si Navigation devuelve
		# un punto demasiado lejano.
		if (
			global_position.distance_to(
				valid_position
			)
			> max_clone_distance
		):
			valid_position = global_position


		clone.global_position = valid_position

		clone.setup(self)

		clones.append(clone)


# =====================================================
# LIMPIAR CLONES
# =====================================================

func clear_clones() -> void:
	for clone: IllusionClone in clones:
		if is_instance_valid(clone):
			clone.remove_without_curse()

	clones.clear()


func notify_clone_removed(
	clone: IllusionClone
) -> void:
	clones.erase(clone)


# =====================================================
# GOLPE AL ILUSIONISTA REAL
# =====================================================

func take_damage(
	_amount: int,
	_from_position: Vector2 = global_position
) -> void:
	if is_dead:
		return

	if is_transforming:
		return

	transform_into_enemy()


# =====================================================
# TRANSFORMACIÓN
# =====================================================

func transform_into_enemy() -> void:
	if is_transforming:
		return

	if possible_transformations.is_empty():
		push_warning(
			"El Ilusionista no tiene transformaciones."
		)
		return

	is_transforming = true
	shuffle_active = false
	can_take_damage = false
	velocity = Vector2.ZERO

	# Al descubrir al verdadero desaparecen
	# inmediatamente todas sus ilusiones.
	clear_clones()

	# Aquí después podemos reproducir una
	# animación especial de transformación.
	if animations != null:
		if (
			animations.sprite_frames != null
			and animations.sprite_frames.has_animation(
				"transform"
			)
		):
			animations.play("transform")

	await get_tree().create_timer(
		transformation_delay
	).timeout

	if not is_inside_tree():
		return

	spawn_transformed_enemy()


func spawn_transformed_enemy() -> void:
	if possible_transformations.is_empty():
		return

	var selected_scene: PackedScene = (
		possible_transformations.pick_random()
	)

	if selected_scene == null:
		return

	var new_enemy: Node = selected_scene.instantiate()

	if new_enemy == null:
		return

	var old_position: Vector2 = global_position
	var target_parent: Node = get_parent()

	if target_parent == null:
		target_parent = get_tree().current_scene


	# =====================================================
	# CONSERVAR METADATA DE LA OLEADA
	# =====================================================

	var source_spawner: Node = null

	if has_meta("source_spawner"):
		source_spawner = (
			get_meta("source_spawner") as Node
		)

		new_enemy.set_meta(
			"source_spawner",
			source_spawner
		)

	if has_meta("wave_id"):
		new_enemy.set_meta(
			"wave_id",
			get_meta("wave_id")
		)


	# =====================================================
	# CREAR NUEVO ENEMIGO
	# =====================================================

	target_parent.add_child(new_enemy)

	if new_enemy is Node2D:
		var enemy_2d: Node2D = (
			new_enemy as Node2D
		)

		enemy_2d.global_position = old_position


	# =====================================================
	# REEMPLAZAR EN EL SPAWNER
	# =====================================================

	if (
		source_spawner != null
		and source_spawner.has_method(
			"register_replacement_enemy"
		)
	):
		source_spawner.register_replacement_enemy(
			new_enemy
		)


	print(
		"🎭 Ilusionista transformado en: ",
		new_enemy.name
	)


	# MUY IMPORTANTE:
	# No usamos die().
	#
	# Si usáramos die(), el spawner y GameManager
	# contarían una muerte que realmente no ocurrió.

	queue_free()


# =====================================================
# INTERCAMBIAR POSICIONES
# =====================================================

func _shuffle_loop() -> void:
	while is_inside_tree():
		await get_tree().create_timer(
			shuffle_interval
		).timeout

		if not is_inside_tree():
			return

		if is_transforming or is_dead:
			return

		await shuffle_positions()


func shuffle_positions() -> void:
	if shuffle_active:
		return

	clean_invalid_clones()

	if clones.is_empty():
		return

	shuffle_active = true

	var participants: Array[Node2D] = []

	participants.append(self)

	for clone: IllusionClone in clones:
		if is_instance_valid(clone):
			participants.append(clone)

	if participants.size() <= 1:
		shuffle_active = false
		return


	# =====================================================
	# GUARDAR POSICIONES
	# =====================================================

	var positions: Array[Vector2] = []

	for participant: Node2D in participants:
		positions.append(
			participant.global_position
		)


	# =====================================================
	# EFECTO DE DESAPARICIÓN
	# =====================================================

	if disappear_during_shuffle:
		set_illusion_group_visible(
			participants,
			false
		)

	await get_tree().create_timer(
		shuffle_warning_time
	).timeout

	if not is_inside_tree():
		return


	# =====================================================
	# MEZCLAR
	# =====================================================

	positions.shuffle()

	for i: int in range(participants.size()):
		if not is_instance_valid(
			participants[i]
		):
			continue

		participants[i].global_position = (
			positions[i]
		)

		if participants[i].has_method(
			"reset_movement_origin"
		):
			participants[i].reset_movement_origin()


	# =====================================================
	# REAPARECER
	# =====================================================

	if disappear_during_shuffle:
		set_illusion_group_visible(
			participants,
			true
		)

	shuffle_active = false


func set_illusion_group_visible(
	participants: Array[Node2D],
	value: bool
) -> void:
	for participant: Node2D in participants:
		if not is_instance_valid(participant):
			continue

		var participant_sprite: AnimatedSprite2D = (
			participant.get_node_or_null(
				"Animations"
			) as AnimatedSprite2D
		)

		if participant_sprite != null:
			participant_sprite.visible = value


func clean_invalid_clones() -> void:
	var valid_clones: Array[IllusionClone] = []

	for clone: IllusionClone in clones:
		if is_instance_valid(clone):
			valid_clones.append(clone)

	clones = valid_clones


func on_death() -> void:
	clear_clones()

func update_flee_target(
	player: PlayerBase
) -> void:
	var distance_to_player: float = (
		global_position.distance_to(
			player.global_position
		)
	)

	# Si el jugador está suficientemente lejos,
	# no necesitamos seguir huyendo.
	if distance_to_player > flee_distance:
		nav_agent.target_position = (
			global_position
		)
		return


	var flee_direction: Vector2 = (
		player.global_position.direction_to(
			global_position
		)
	)

	if flee_direction == Vector2.ZERO:
		flee_direction = Vector2.RIGHT


	var desired_position: Vector2 = (
		global_position
		+ flee_direction
		* flee_target_distance
	)


	# =====================================================
	# NO ALEJARSE DEMASIADO DE SU SPAWN
	# =====================================================

	var from_origin: Vector2 = (
		desired_position
		- spawn_origin
	)

	if (
		from_origin.length()
		> max_distance_from_spawn
	):
		desired_position = (
			spawn_origin
			+ from_origin.normalized()
			* max_distance_from_spawn
		)


	# =====================================================
	# LLEVAR EL OBJETIVO AL NAVIGATION MAP
	# =====================================================

	var navigation_map: RID = (
		nav_agent.get_navigation_map()
	)

	if navigation_map.is_valid():
		desired_position = (
			NavigationServer2D.map_get_closest_point(
				navigation_map,
				desired_position
			)
		)


	nav_agent.target_position = (
		desired_position
	)


func move_from_navigation() -> void:
	if nav_agent.is_navigation_finished():
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var next_position: Vector2 = (
		nav_agent.get_next_path_position()
	)

	var direction: Vector2 = (
		global_position.direction_to(
			next_position
		)
	)

	velocity = (
		direction
		* speed
	)

	move_and_slide()
	
func get_valid_navigation_position(
	desired_position: Vector2
) -> Vector2:
	var navigation_map: RID = (
		nav_agent.get_navigation_map()
	)

	if not navigation_map.is_valid():
		return global_position

	return NavigationServer2D.map_get_closest_point(
		navigation_map,
		desired_position
	)

func reset_movement_origin() -> void:
	spawn_origin = global_position
