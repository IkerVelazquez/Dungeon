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

var rooms: Dictionary = {}
var connections: Array = []

var current_room: Vector2i = Vector2i.ZERO
var has_current_room := false


func _ready() -> void:
	GameManager.current_minimap = self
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

		if (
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
