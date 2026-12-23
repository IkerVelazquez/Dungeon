extends Node2D

@export var spawn_mode: int = 2
@export var spawn_radius: float = 200.0
@export var spawn_points: Array[Marker2D] = []
@export var spawn_delay: float = 0.8

@export var total_rounds := 3
@export var time_between_rounds := 1.5
@export var min_one_enemy_per_spawn_point := false

@export var enemies: Array[EnemySpawnData] = []

@export var auto_start := false
@export var disable_trigger_after_enter := true
@export var use_room_events := true

@export var enemies_remaining_to_next_round: int = 2

var current_enemies: int = 0
var current_round := 0

var enemies_to_spawn: Array[PackedScene] = []
var available_spawn_points: Array[Marker2D] = []

var is_spawning := false
var has_spawned := false
var room_is_cleared := false

var is_transitioning_round := false

var current_wave_id: String = ""

signal room_cleared
signal room_entered


func _ready():
	print("Enemies configurados: ", enemies.size())
	prepare_spawn_points()

	if auto_start:
		start_room_combat()


func prepare_spawn_points():
	available_spawn_points.clear()

	for point in spawn_points:
		if point != null:
			available_spawn_points.append(point)

	available_spawn_points.shuffle()

	print("Spawn points válidos: ", available_spawn_points.size())


func start_room_combat() -> void:
	if is_spawning or has_spawned:
		return

	has_spawned = true
	room_is_cleared = false
	current_round = 0

	room_entered.emit()
	start_next_round()


func start_next_round() -> void:
	if room_is_cleared:
		return

	current_round += 1

	if current_round > total_rounds:
		on_room_cleared()
		return

	current_wave_id = (
		str(get_instance_id())
		+ "_"
		+ str(current_round)
		+ "_"
		+ str(Time.get_ticks_msec())
	)

	print(
		"🌊 Iniciando ronda ",
		current_round,
		" / ",
		total_rounds,
		" | wave_id: ",
		current_wave_id
	)

	generate_enemy_list_for_round(current_round)
	await spawn_round_enemies()


func generate_enemy_list_for_round(round_number: int) -> void:
	enemies_to_spawn.clear()

	if enemies.is_empty():
		print("⚠️ No hay enemigos configurados!")
		return

	for enemy_data in enemies:
		if enemy_data == null or enemy_data.enemy_scene == null:
			print("⚠️ Configuración inválida")
			continue

		var final_chance: float = enemy_data.spawn_chance + enemy_data.chance_increase_per_round * float(round_number - 1)
		final_chance = minf(final_chance, enemy_data.max_spawn_chance)

		var roll := randf_range(0.0, 100.0)

		if roll > final_chance:
			continue

		var count := randi_range(enemy_data.min_count, enemy_data.max_count)

		print(enemy_data.enemy_name, " ronda ", round_number, ": ", count, " unidades | prob: ", final_chance, "%")

		for i in range(count):
			enemies_to_spawn.append(enemy_data.enemy_scene)

	if min_one_enemy_per_spawn_point:
		ensure_minimum_enemies_for_spawn_points(round_number)

	enemies_to_spawn.shuffle()

	print("Total enemigos ronda ", round_number, ": ", enemies_to_spawn.size())


func ensure_minimum_enemies_for_spawn_points(round_number: int) -> void:
	var valid_spawn_count := get_valid_spawn_point_count()

	while enemies_to_spawn.size() < valid_spawn_count:
		var enemy_scene := get_random_enemy_scene_for_round(round_number)

		if enemy_scene == null:
			return

		enemies_to_spawn.append(enemy_scene)


func get_valid_spawn_point_count() -> int:
	var count := 0

	for point in spawn_points:
		if point != null:
			count += 1

	return count


func get_random_enemy_scene_for_round(round_number: int) -> PackedScene:
	var valid_options: Array[EnemySpawnData] = []

	for enemy_data in enemies:
		if enemy_data == null or enemy_data.enemy_scene == null:
			continue

		var final_chance: float = enemy_data.spawn_chance + enemy_data.chance_increase_per_round * float(round_number - 1)
		final_chance = minf(final_chance, enemy_data.max_spawn_chance)

		if final_chance <= 0.0:
			continue

		valid_options.append(enemy_data)

	if valid_options.is_empty():
		return null

	var selected: EnemySpawnData = valid_options.pick_random()
	return selected.enemy_scene

func spawn_round_enemies() -> void:
	if is_spawning:
		return

	is_spawning = true
	prepare_spawn_points()

	for enemy_scene in enemies_to_spawn:
		await get_tree().create_timer(spawn_delay).timeout
		spawn_enemy(enemy_scene)

	is_spawning = false

	check_round_transition()
	
func check_round_transition() -> void:
	if is_spawning or room_is_cleared or is_transitioning_round:
		return

	# Si es la última oleada, NO se permite avanzar
	# ni limpiar la habitación mientras haya enemigos.
	if current_round >= total_rounds:
		if current_enemies <= 0:
			print("🏆 ¡SALA LIMPIADA!")
			on_room_cleared()

		return

	# Para las oleadas normales, comprobamos el umbral.
	if current_enemies > enemies_remaining_to_next_round:
		return

	is_transitioning_round = true

	notify_round_completed()

	await get_tree().create_timer(time_between_rounds).timeout

	if room_is_cleared:
		is_transitioning_round = false
		return

	is_transitioning_round = false
	start_next_round()


func spawn_enemy(enemy_scene: PackedScene) -> void:
	if enemy_scene == null:
		return

	var spawn_pos: Vector2 = get_spawn_position()

	var enemy: Node = (
		enemy_scene.instantiate()
	)


	# IMPORTANTE:
	# Metadata antes de _ready()
	enemy.set_meta(
		"source_spawner",
		self
	)

	enemy.set_meta(
		"wave_id",
		current_wave_id
	)


	get_parent().add_child(enemy)


	if enemy is Node2D:
		var enemy_2d := enemy as Node2D
		enemy_2d.global_position = spawn_pos


	register_enemy(enemy)

func register_enemy(enemy: Node) -> void:
	if enemy == null:
		return

	current_enemies += 1
	GameManager.enemy_spawned()

	if enemy.has_signal("died"):
		if not enemy.died.is_connected(
			_on_enemy_died
		):
			enemy.died.connect(
				_on_enemy_died
			)

	print(
		"👾 Enemigo registrado. Total: ",
		current_enemies
	)

func get_spawn_position() -> Vector2:
	match spawn_mode:
		0:
			var angle := randf_range(0, TAU)
			return global_position + Vector2(cos(angle), sin(angle)) * spawn_radius

		1:
			if GameManager.current_player:
				var player_pos = GameManager.current_player.global_position
				var angle := randf_range(0, TAU)
				return player_pos + Vector2(cos(angle), sin(angle)) * spawn_radius

		2:
			return get_spawn_point_position()

	return global_position


func get_spawn_point_position() -> Vector2:
	if available_spawn_points.is_empty():
		prepare_spawn_points()

	if available_spawn_points.is_empty():
		print("⚠️ No hay spawn points disponibles, usando posición del spawner")
		return global_position

	var point: Marker2D = available_spawn_points.pop_front()
	return point.global_position


func _on_enemy_died():
	current_enemies = maxi(0, current_enemies - 1)

	print("💀 Enemigos restantes: ", current_enemies)

	check_round_transition()
			
func notify_round_completed() -> void:
	if GameManager.current_player == null:
		return

	if GameManager.current_player.has_method("on_round_completed"):
		GameManager.current_player.on_round_completed()


func on_room_cleared():
	if room_is_cleared:
		return

	room_is_cleared = true
	room_cleared.emit()


func _on_active_spawner_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return

	if has_spawned:
		return

	start_room_combat()

	if disable_trigger_after_enter and has_node("Active_spawner/spawner_area"):
		$Active_spawner/spawner_area.queue_free()

func register_replacement_enemy(
	enemy: Node
) -> void:
	if enemy == null:
		return

	# NO aumentamos current_enemies.
	# NO llamamos GameManager.enemy_spawned().
	#
	# Este enemigo está ocupando el lugar
	# del Ilusionista.

	if enemy.has_signal("died"):
		if not enemy.died.is_connected(
			_on_enemy_died
		):
			enemy.died.connect(
				_on_enemy_died
			)

	print(
		"🎭 Enemigo reemplazado | Total sigue: ",
		current_enemies
	)
