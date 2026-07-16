extends Node2D

@export var room_scene: PackedScene  # Arrastra tu cuarto aquí
@export var grid_width: int = 3
@export var grid_height: int = 3
@export var room_spacing: int = 400

var rooms: Dictionary = {}

func _ready():
	generate_test_dungeon()

func generate_test_dungeon():
	print("🏰 Generando nivel de prueba...")
	
	# Generar cuartos en grilla
	for x in range(grid_width):
		for y in range(grid_height):
			var room_pos = Vector2(x * room_spacing, y * room_spacing)
			var room = create_room(room_pos, Vector2i(x, y))
			rooms[Vector2i(x, y)] = room
	
	# Conectar cuartos con puertas
	connect_rooms()
	
	# Posicionar al jugador en el primer cuarto
	place_player()
	
	print("✅ Nivel generado con ", rooms.size(), " cuartos")

func create_room(position: Vector2, grid_pos: Vector2i) -> Node2D:
	if not room_scene:
		print("⚠️ Error: No hay room_scene asignada")
		return null
	
	var room = room_scene.instantiate()
	room.position = position
	room.room_id = "room_" + str(grid_pos.x) + "_" + str(grid_pos.y)
	room.room_type = "normal"
	
	# Si es el primer cuarto, marcarlo como inicio
	if grid_pos == Vector2i(0, 0):
		room.room_type = "start"
	
	add_child(room)
	print("✅ Cuarto creado en: ", position)
	return room

func connect_rooms():
	for pos in rooms.keys():
		var room = rooms[pos]
		
		# Verificar vecino derecha
		var right_pos = pos + Vector2i(1, 0)
		if rooms.has(right_pos):
			create_door(room, "right", rooms[right_pos])
		
		# Verificar vecino izquierda
		var left_pos = pos + Vector2i(-1, 0)
		if rooms.has(left_pos):
			create_door(room, "left", rooms[left_pos])
		
		# Verificar vecino arriba
		var up_pos = pos + Vector2i(0, -1)
		if rooms.has(up_pos):
			create_door(room, "up", rooms[up_pos])
		
		# Verificar vecino abajo
		var down_pos = pos + Vector2i(0, 1)
		if rooms.has(down_pos):
			create_door(room, "down", rooms[down_pos])

func create_door(from_room: Node2D, direction: String, to_room: Node2D):
	# Buscar el punto de puerta en la habitación
	var doors_node = from_room.get_node("Doors")
	if not doors_node:
		print("⚠️ La habitación no tiene nodo 'Doors'")
		return
	
	var door_point = doors_node.get_node(direction) if doors_node.has_node(direction) else null
	if not door_point:
		print("⚠️ No hay punto de puerta en dirección: ", direction)
		return
	
	# Crear puerta (asumiendo que tienes door.tscn)
	var door_scene = preload("res://scenes/entities/door.tscn")
	if not door_scene:
		print("⚠️ No se encuentra door.tscn")
		return
	
	var door = door_scene.instantiate()
	door.global_position = door_point.global_position
	door.direction = direction
	door.target_room = to_room
	door.is_locked = false
	
	add_child(door)
	
	# Guardar referencia en la habitación
	from_room.doors[direction] = door
	print("🚪 Puerta creada en dirección: ", direction)

func place_player():
	# Buscar el cuarto de inicio (room_type == "start")
	var start_room = null
	for room in rooms.values():
		if room.room_type == "start":
			start_room = room
			break
	
	if not start_room:
		print("⚠️ No se encontró cuarto de inicio")
		return
	
	# Buscar el spawn point del jugador
	var spawn_point = start_room.get_node("PlayerSpawn")
	if not spawn_point:
		print("⚠️ El cuarto de inicio no tiene PlayerSpawn")
		return
	
	# Posicionar al jugador
	if GameManager.current_player:
		GameManager.current_player.global_position = spawn_point.global_position
		print("✅ Jugador posicionado en cuarto de inicio")
	
	# Activar el cuarto de inicio
	start_room.activate_room()
