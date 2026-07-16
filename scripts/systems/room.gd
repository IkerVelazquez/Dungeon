extends Node2D

@export var room_id: String = "room_1"
@export var is_active: bool = false
@export var enemies_clear_to_open: bool = true
@export var room_width: int = 320  # Ancho de la sala en píxeles
@export var room_height: int = 240  # Alto de la sala en píxeles
@export var hallway_length: int = 64  # Largo del pasillo entre salas

# Cambiar a Array (sin tipo específico) o usar Node
var doors: Array = []  # ← Cambiado: Array en lugar de Array[Door]
var spawners: Array = []  # ← Cambiado: Array en lugar de Array[Spawner]

var enemies_in_room: int = 0
var is_cleared: bool = false

func _ready():
	# Buscar puertas y spawners hijos usando grupos específicos
	doors = get_tree().get_nodes_in_group("doors_" + room_id)
	spawners = get_tree().get_nodes_in_group("spawners_" + room_id)
	
	# Iniciar inactiva
	if not is_active:
		disable_room()

func activate_room():
	print("🔴 Habitación activada: ", room_id)
	is_active = true
	is_cleared = false
	
	# Activar spawners
	for spawner in spawners:
		if spawner.has_method("activate"):
			spawner.activate()
	
	# Cerrar todas las puertasdd
	for door in doors:
		if door.has_method("close_door"):
			door.close_door()
	
	# Contar enemigos en la sala
	enemies_in_room = count_enemies_in_room()
	if enemies_in_room > 0:
		print("Enemigos en sala: ", enemies_in_room)
	else:
		on_room_cleared()

func count_enemies_in_room() -> int:
	var count = 0
	var all_enemies = get_tree().get_nodes_in_group("enemies")
	
	for enemy in all_enemies:
		if is_in_room(enemy.global_position):
			count += 1
			# Conectar señal de muerte
			if enemy.has_signal("died"):
				if not enemy.died.is_connected(_on_enemy_died):
					enemy.died.connect(_on_enemy_died.bind(enemy))
	
	return count

func is_in_room(pos: Vector2) -> bool:
	var room_rect = get_room_bounds()
	return room_rect.has_point(pos)

func get_room_bounds() -> Rect2:
	# Puedes ajustar esto según el tamaño de tu sala
	return Rect2(global_position - Vector2(500, 500), Vector2(1000, 1000))

func _on_enemy_died(enemy):
	enemies_in_room -= 1
	print("Enemigos restantes en ", room_id, ": ", enemies_in_room)
	
	if enemies_in_room <= 0 and not is_cleared:
		on_room_cleared()

func on_room_cleared():
	print("✅ Habitación despejada: ", room_id)
	is_cleared = true
	
	# Abrir todas las puertas
	for door in doors:
		if door.has_method("open_door"):
			door.open_door()
	
	# Mostrar recompensas
	spawn_rewards()

func spawn_rewards():
	print("🎁 Spawneando recompensas en ", room_id)

func disable_room():
	is_active = false
	for spawner in spawners:
		spawner.is_active = false
