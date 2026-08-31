extends Node2D

signal room_completed(room: Node2D)

@export var room_id: String = "room_1"
@export var is_active: bool = false
@export var enemies_clear_to_open: bool = true
@export var room_width: int = 320
@export var room_height: int = 240
@export var hallway_length: int = 64

var doors: Array = []
var spawners: Array = []

var enemies_in_room: int = 0
var is_cleared: bool = false


func _ready():
	doors = get_tree().get_nodes_in_group(
		"doors_" + room_id
	)

	spawners = get_tree().get_nodes_in_group(
		"spawners_" + room_id
	)

	if not is_active:
		disable_room()


# ============================================================
# ACTIVAR ROOM
# ============================================================

func activate_room():
	print("🔴 Habitación activada: ", room_id)

	# Cada vez que el jugador entra,
	# esta pasa a ser la sala amarilla del minimapa.
	update_minimap_current_room()

	# Si ya fue completada anteriormente,
	# NO volvemos a iniciar combate.
	if is_cleared:
		is_active = true

		for door in doors:
			if door.has_method("open_door"):
				door.open_door()

		return

	is_active = true

	# Activar spawners
	for spawner in spawners:
		if spawner.has_method("activate"):
			spawner.activate()

	# Cerrar todas las puertas
	for door in doors:
		if door.has_method("close_door"):
			door.close_door()

	# Contar enemigos
	enemies_in_room = count_enemies_in_room()

	if enemies_in_room > 0:
		print(
			"Enemigos en sala: ",
			enemies_in_room
		)
	else:
		on_room_cleared()


# ============================================================
# MINIMAPA
# ============================================================

func update_minimap_current_room() -> void:
	if not has_meta("dungeon_grid_position"):
		return

	var grid_position: Vector2i = get_meta(
		"dungeon_grid_position"
	)

	if GameManager.current_minimap:
		GameManager.current_minimap.set_current_room(
			grid_position
		)


# ============================================================
# ENEMIGOS
# ============================================================

func count_enemies_in_room() -> int:
	var count := 0

	var all_enemies := get_tree().get_nodes_in_group(
		"enemies"
	)

	for enemy in all_enemies:
		if not enemy is Node2D:
			continue

		if is_in_room(enemy.global_position):
			count += 1

			if enemy.has_signal("died"):
				if not enemy.died.is_connected(
					_on_enemy_died
				):
					enemy.died.connect(
						_on_enemy_died.bind(enemy)
					)

	return count


func is_in_room(pos: Vector2) -> bool:
	var room_rect := get_room_bounds()
	return room_rect.has_point(pos)


func get_room_bounds() -> Rect2:
	return Rect2(
		global_position - Vector2(500, 500),
		Vector2(1000, 1000)
	)


func _on_enemy_died(enemy):
	enemies_in_room -= 1

	print(
		"Enemigos restantes en ",
		room_id,
		": ",
		enemies_in_room
	)

	if enemies_in_room <= 0 and not is_cleared:
		on_room_cleared()


# ============================================================
# ROOM COMPLETADA
# ============================================================

func on_room_cleared():
	# Evitar que se complete dos veces.
	if is_cleared:
		return

	print("✅ Habitación despejada: ", room_id)

	is_cleared = true

	# Abrir todas las puertas
	for door in doors:
		if door.has_method("open_door"):
			door.open_door()

	# Marcar verde en el minimapa
	if has_meta("dungeon_grid_position"):
		var grid_position: Vector2i = get_meta(
			"dungeon_grid_position"
		)

		if GameManager.current_minimap:
			GameManager.current_minimap.set_room_cleared(
				grid_position
			)

	# Informar al DungeonGenerator.
	room_completed.emit(self)

	spawn_rewards()


# ============================================================
# RECOMPENSAS
# ============================================================

func spawn_rewards():
	print(
		"🎁 Spawneando recompensas en ",
		room_id
	)


# ============================================================
# DESACTIVAR
# ============================================================

func disable_room():
	is_active = false

	for spawner in spawners:
		spawner.is_active = false
