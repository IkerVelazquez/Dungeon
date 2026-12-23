extends Control

@export_group("Layout")
@export var room_size: Vector2 = Vector2(18.0, 18.0)
@export var cell_spacing: Vector2 = Vector2(38.0, 34.0)
@export var corridor_width: float = 5.0

@export_group("Colors")
@export var unexplored_color: Color = Color(0.32, 0.32, 0.32)
@export var cleared_color: Color = Color(0.15, 0.75, 0.25)
@export var current_color: Color = Color(1.0, 0.82, 0.1)
@export var corridor_color: Color = Color(0.45, 0.45, 0.45)
@export var border_color: Color = Color(0.08, 0.08, 0.08)

@export_group("Player Marker")
@export var player_marker_radius: float = 3.0
@export var player_marker_color: Color = Color(0.1, 0.45, 1.0)

# Dimensiones reales de las salas en el mundo.
@export var world_room_size: Vector2 = Vector2(448.0, 368.0)
@export var world_start_room_size: Vector2 = Vector2(192.0, 112.0)

var rooms: Dictionary = {}
var connections: Array = []

var current_room: Vector2i = Vector2i.ZERO
var has_current_room := false


func _ready() -> void:
	GameManager.current_minimap = self
	queue_redraw()

func _process(_delta: float) -> void:
	if GameManager.current_player != null:
		queue_redraw()

func _exit_tree() -> void:
	if GameManager.current_minimap == self:
		GameManager.current_minimap = null


# =========================================================
# ROOMS
# =========================================================

func register_room(grid_position: Vector2i, room_node: Node) -> void:
	rooms[grid_position] = {
		"node": weakref(room_node),
		"cleared": false
	}

	queue_redraw()


func register_connection(from: Vector2i, to: Vector2i) -> void:
	for connection in connections:
		var a: Vector2i = connection["from"]
		var b: Vector2i = connection["to"]

		if (
			(a == from and b == to)
			or
			(a == to and b == from)
		):
			return

	connections.append({
		"from": from,
		"to": to
	})

	queue_redraw()


func set_current_room(grid_position: Vector2i) -> void:
	if not rooms.has(grid_position):
		return

	current_room = grid_position
	has_current_room = true

	queue_redraw()


func set_room_cleared(grid_position: Vector2i) -> void:
	if not rooms.has(grid_position):
		return

	var data: Dictionary = rooms[grid_position]
	data["cleared"] = true
	rooms[grid_position] = data

	queue_redraw()


func clear_map() -> void:
	rooms.clear()
	connections.clear()

	has_current_room = false

	queue_redraw()


# =========================================================
# POSICIONES
# =========================================================

func grid_to_minimap(grid_position: Vector2i) -> Vector2:
	return Vector2(
		float(grid_position.x) * cell_spacing.x,
		float(grid_position.y) * cell_spacing.y
	)


func calculate_offset() -> Vector2:
	if rooms.is_empty():
		return size * 0.5

	var min_x := INF
	var max_x := -INF
	var min_y := INF
	var max_y := -INF

	for key in rooms.keys():
		var grid_position: Vector2i = key

		min_x = min(min_x, float(grid_position.x))
		max_x = max(max_x, float(grid_position.x))
		min_y = min(min_y, float(grid_position.y))
		max_y = max(max_y, float(grid_position.y))

	var map_width: float = (
		(max_x - min_x) * cell_spacing.x
	)

	var map_height: float = (
		(max_y - min_y) * cell_spacing.y
	)

	var center_offset := Vector2(
		(size.x - map_width) * 0.5,
		(size.y - map_height) * 0.5
	)

	return center_offset - Vector2(
		min_x * cell_spacing.x,
		min_y * cell_spacing.y
	)


# =========================================================
# DRAW
# =========================================================

func _draw() -> void:
	if rooms.is_empty():
		return

	var offset: Vector2 = calculate_offset()

	_draw_connections(offset)
	_draw_rooms(offset)
	_draw_player_marker(offset)
	

func _draw_player_marker(offset: Vector2) -> void:
	if GameManager.current_player == null:
		return

	var player := GameManager.current_player as Node2D

	if player == null:
		return

	var player_world_position: Vector2 = player.global_position
	var player_map_position: Vector2

	# =========================================
	# 1. COMPROBAR SI ESTÁ DENTRO DE UNA SALA
	# =========================================

	for key in rooms.keys():
		var grid_position: Vector2i = key
		var data: Dictionary = rooms[grid_position]

		var room_ref: WeakRef = data["node"]
		var room_node := room_ref.get_ref() as Node2D

		if not is_instance_valid(room_node):
			continue

		var actual_world_size: Vector2 = get_room_world_size(grid_position)

		var local_position: Vector2 = room_node.to_local(
			player_world_position
		)

		# Comprobar si el jugador está dentro de los límites.
		if (
			local_position.x >= 0.0
			and local_position.x <= actual_world_size.x
			and local_position.y >= 0.0
			and local_position.y <= actual_world_size.y
		):
			var marker_offset := Vector2(
				(local_position.x / actual_world_size.x - 0.5) * room_size.x,
				(local_position.y / actual_world_size.y - 0.5) * room_size.y
			)

			player_map_position = (
				grid_to_minimap(grid_position)
				+ offset
				+ marker_offset
			)

			draw_circle(
				player_map_position,
				player_marker_radius,
				player_marker_color
			)

			return

	# =========================================
	# 2. SI NO ESTÁ EN UNA SALA, BUSCAR PASILLO
	# =========================================

	var closest_distance := INF
	var found_corridor := false

	for connection in connections:
		var from: Vector2i = connection["from"]
		var to: Vector2i = connection["to"]

		if not rooms.has(from) or not rooms.has(to):
			continue

		var from_data: Dictionary = rooms[from]
		var to_data: Dictionary = rooms[to]

		var from_ref: WeakRef = from_data["node"]
		var to_ref: WeakRef = to_data["node"]

		var room_a := from_ref.get_ref() as Node2D
		var room_b := to_ref.get_ref() as Node2D

		if not is_instance_valid(room_a) or not is_instance_valid(room_b):
			continue

		# Obtener el centro real de ambas habitaciones.
		var center_a: Vector2 = (
			room_a.global_position
			+ get_room_world_size(from) * 0.5
		)

		var center_b: Vector2 = (
			room_b.global_position
			+ get_room_world_size(to) * 0.5
		)

		var segment: Vector2 = center_b - center_a

		if segment.length_squared() == 0.0:
			continue

		# Proyectar la posición del jugador sobre la conexión.
		var t: float = clampf(
			(player_world_position - center_a).dot(segment)
			/ segment.length_squared(),
			0.0,
			1.0
		)

		var closest_point: Vector2 = center_a + segment * t

		var distance: float = player_world_position.distance_to(
			closest_point
		)

		if distance < closest_distance:
			closest_distance = distance

			var map_a: Vector2 = grid_to_minimap(from) + offset
			var map_b: Vector2 = grid_to_minimap(to) + offset

			player_map_position = map_a.lerp(map_b, t)

			found_corridor = true

	# =========================================
	# 3. DIBUJAR MARCADOR
	# =========================================

	if found_corridor:
		draw_circle(
			player_map_position,
			player_marker_radius,
			player_marker_color
		)


func get_room_world_size(grid_position: Vector2i) -> Vector2:
	if grid_position == Vector2i(-1, 0):
		return world_start_room_size

	return world_room_size

	

func _draw_connections(offset: Vector2) -> void:
	for connection in connections:
		var from: Vector2i = connection["from"]
		var to: Vector2i = connection["to"]

		var start: Vector2 = grid_to_minimap(from) + offset
		var end: Vector2 = grid_to_minimap(to) + offset

		draw_line(
			start,
			end,
			corridor_color,
			corridor_width,
			true
		)


func _draw_rooms(offset: Vector2) -> void:
	for key in rooms.keys():
		var grid_position: Vector2i = key
		var data: Dictionary = rooms[grid_position]

		var map_position: Vector2 = (
			grid_to_minimap(grid_position)
			+ offset
		)

		var color := unexplored_color

		if bool(data["cleared"]):
			color = cleared_color
		elif (
			has_current_room
			and grid_position == current_room
		):
			color = current_color

		var rect := Rect2(
			map_position - room_size * 0.5,
			room_size
		)

		draw_rect(rect, color, true)
		draw_rect(
			rect,
			border_color,
			false,
			2.0
		)
