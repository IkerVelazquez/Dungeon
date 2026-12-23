extends Node2D

# ==============================
# DIRECCIONES
# ==============================
const N := 1
const S := 2
const E := 4
const W := 8

const DIRS := {
	N: Vector2i(0, -1),
	S: Vector2i(0, 1),
	E: Vector2i(1, 0),
	W: Vector2i(-1, 0)
}

const OPPOSITE := {
	N: S,
	S: N,
	E: W,
	W: E
}

const DOOR_NAMES := {
	N: "Up",
	S: "Down",
	E: "Right",
	W: "Left"
}

const START_ROOM_DIR := W
# ==============================
# CONFIG
# ==============================
@export var room_size := Vector2(448, 368) # 28x23 tiles de 16
@export var start_room_size := Vector2(192, 112) # 12x7 tiles de 16
@export var room_spacing := 64
@export var min_rooms := 6
@export var max_rooms := 8

@export var room_scenes: Array[PackedScene] = []
@export var corridor_tile_texture: Texture2D
@export var corridor_edge_tile_texture: Texture2D
@export var corridor_tile_size := 64
@export var corridor_width := 5

@export var corridor_wall_scene: PackedScene
@export var corridor_wall_tile_size := 16
@export var corridor_wall_rotation_vertical := PI / 2.0

@export var start_room_scene: PackedScene
@export var fallback_player_scene: PackedScene

@export var possible_portals: Array[PortalData] = []
@export var portal_count := 3
@export var portal_spacing := 68.0
@export var portal_spawn_offset := Vector2(0, -64)

@export_group("Audio")
@export var dungeon_music: AudioStream

@onready var camera: Camera2D = $Camera2D

var player_node: PlayerBase = null
var start_room_node: Node2D
var completed_rooms := 0
var portals_spawned := false
var last_completed_room: Node2D = null


# ==============================
# DATA
# ==============================
var grid: Dictionary = {}
var room_positions: Array[Vector2i] = []
var room_nodes: Dictionary = {}

var corridor_container: Node2D

# Control de pisos y paredes
var used_corridor_tiles: Dictionary = {}
var used_corridor_walls: Dictionary = {}

var corridor_floor_positions: Array[Vector2] = []
var corridor_wall_nodes: Dictionary = {}

# Desplazamiento horizontal de pasillos verticales
@export var horizontal_corridor_offset := -8.0
@export var vertical_corridor_offset := 0.0
const START_ROOM_MAP_POSITION := Vector2i(-1, 0)

func _ready() -> void:
	randomize()

	if dungeon_music:
		AudioManager.play_music(
			dungeon_music,
			0.7,
			1.2
		)

	if room_scenes.is_empty():
		push_error("Falta asignar room_scenes.")
		return

	if corridor_tile_texture == null:
		create_temp_texture()

	# Esperar a que HUD/Minimap terminen su _ready().
	await get_tree().process_frame

	if GameManager.current_minimap:
		GameManager.current_minimap.clear_map()

	generate_dungeon()
	spawn_rooms()
	spawn_start_room()
	spawn_corridors()
	spawn_start_corridor()
	spawn_initial_player()

	if GameManager.current_minimap:
		GameManager.current_minimap.set_current_room(
			START_ROOM_MAP_POSITION
		)

		GameManager.current_minimap.set_room_cleared(
			START_ROOM_MAP_POSITION
		)
	

# ==============================
# GENERAR DUNGEON
# ==============================
func generate_dungeon():
	grid.clear()
	room_positions.clear()

	var target = randi_range(min_rooms, max_rooms)

	var start := Vector2i(0, 0)
	var reserved_start_room_cell := start + DIRS[START_ROOM_DIR]

	grid[start] = true
	room_positions.append(start)

	var frontier = [start]

	while room_positions.size() < target and not frontier.is_empty():
		var current = frontier.pick_random()

		var dirs = DIRS.keys()
		dirs.shuffle()

		var created_room := false

		for dir in dirs:
			var next = current + DIRS[dir]

			# Esta celda queda reservada para el cuarto inicial.
			if next == reserved_start_room_cell:
				continue

			if grid.has(next):
				continue

			grid[next] = true
			room_positions.append(next)
			frontier.append(next)
			created_room = true

			if room_positions.size() >= target:
				break

		if not created_room:
			frontier.erase(current)

func spawn_start_room():
	if start_room_scene == null:
		push_error("Falta asignar start_room_scene.")
		return

	if not room_nodes.has(Vector2i(0, 0)):
		push_error("No existe la primera sala normal.")
		return

	var first_room := room_nodes[Vector2i(0, 0)] as Node2D

	start_room_node = start_room_scene.instantiate()
	add_child(start_room_node)

	if start_room_node.has_method("set_doors"):
		start_room_node.set_doors(false, false, false, true)

	start_room_node.global_position = first_room.global_position + Vector2(-1000, 0)

	var first_left_door := get_door_world_position(first_room, "Left")
	var start_right_door := get_door_world_position(start_room_node, "Right")

	var desired_start_right_door_pos := first_left_door - Vector2(room_spacing, 0)
	var offset := desired_start_right_door_pos - start_right_door

	start_room_node.global_position += offset
	
	start_room_node.set_meta(
	"dungeon_grid_position",
	START_ROOM_MAP_POSITION
	)

	if GameManager.current_minimap:
		GameManager.current_minimap.register_room(
			START_ROOM_MAP_POSITION,
			start_room_node
		)

		GameManager.current_minimap.register_connection(
			START_ROOM_MAP_POSITION,
			Vector2i.ZERO
		)
		
# ==============================
# SPAWN ROOMS
# ==============================
func spawn_rooms():
	room_nodes.clear()

	for pos in room_positions:
		var selected_room_scene := get_random_room_scene()

		if selected_room_scene == null:
			continue

		var room = selected_room_scene.instantiate()
		add_child(room)

		if room.has_signal("room_completed"):
			room.room_completed.connect(_on_room_completed)

		room.position = Vector2(
			pos.x * (room_size.x + room_spacing),
			pos.y * (room_size.y + room_spacing)
		)

		room_nodes[pos] = room
		
		room.set_meta(
			"dungeon_grid_position",
			pos
		)
		
		if GameManager.current_minimap:
			GameManager.current_minimap.register_room(
				pos,
				room
			)
		
		var up = grid.has(pos + DIRS[N])
		var down = grid.has(pos + DIRS[S])
		var right = grid.has(pos + DIRS[E])
		var left = grid.has(pos + DIRS[W])
		
		if pos == Vector2i(0, 0):
			left = true

		if room.has_method("set_doors"):
			room.set_doors(up, down, left, right)

func _on_room_completed(room: Node2D) -> void:
	last_completed_room = room
	completed_rooms += 1

	if room.has_meta("dungeon_grid_position"):
		var grid_position: Vector2i = room.get_meta(
			"dungeon_grid_position"
		)

		if GameManager.current_minimap:
			GameManager.current_minimap.set_room_cleared(
				grid_position
			)

	print(
		"Salas completadas: ",
		completed_rooms,
		"/",
		room_positions.size()
	)

	if completed_rooms >= room_positions.size():
		spawn_end_portals()


func spawn_end_portals() -> void:
	if portals_spawned:
		return

	if possible_portals.is_empty():
		push_warning("No hay possible_portals asignados.")
		return

	portals_spawned = true

	var center_position := global_position

	if last_completed_room and last_completed_room.has_method("get_portal_spawn_position"):
		center_position = last_completed_room.get_portal_spawn_position()
	elif GameManager.current_player:
		center_position = GameManager.current_player.global_position + portal_spawn_offset

	var portals_to_spawn := possible_portals.duplicate()
	portals_to_spawn.shuffle()

	var amount: int = mini(portal_count, portals_to_spawn.size())

	for i in range(amount):
		var portal_data: PortalData = portals_to_spawn[i]

		if portal_data == null or portal_data.portal_scene == null:
			continue

		var portal := portal_data.portal_scene.instantiate() as Node2D
		add_child(portal)

		var x_offset := float(i - (amount - 1) / 2.0) * portal_spacing
		portal.global_position = center_position + Vector2(x_offset, 0)

		if portal.has_method("setup"):
			portal.setup(portal_data)


		
func grid_to_world(pos: Vector2i) -> Vector2:
	return Vector2(
		pos.x * (room_size.x + room_spacing),
		pos.y * (room_size.y + room_spacing)
	)


# ==============================
# SPAWN CORRIDORS
# ==============================
func spawn_corridors() -> void:

	if corridor_container != null:
		corridor_container.queue_free()

	corridor_container = Node2D.new()
	corridor_container.name = "Corridors"
	add_child(corridor_container)

	used_corridor_tiles.clear()
	used_corridor_walls.clear()

	corridor_floor_positions.clear()
	corridor_wall_nodes.clear()

	var connected: Dictionary = {}

	for pos in room_positions:
		for dir in DIRS.keys():

			var neighbor: Vector2i = pos + DIRS[dir]

			if not grid.has(neighbor):
				continue

			var key := get_connection_key(pos, neighbor)

			if connected.has(key):
				continue

			connected[key] = true

			create_corridor_between(pos, neighbor, dir)

			if GameManager.current_minimap:
				GameManager.current_minimap.register_connection(
					pos,
					neighbor
				)


func get_connection_key(a: Vector2i, b: Vector2i) -> String:
	var first := a
	var second := b

	if b.x < a.x or b.x == a.x and b.y < a.y:
		first = b
		second = a

	return "%s:%s" % [first, second]



# ==============================
# PASILLO ENTRE SALAS
# ==============================
func create_corridor_between(a: Vector2i, b: Vector2i, dir_from_a: int) -> void:
	if not room_nodes.has(a) or not room_nodes.has(b):
		push_warning("No existen nodos de sala para conectar: %s -> %s" % [a, b])
		return

	var room_a := room_nodes[a] as Node2D
	var room_b := room_nodes[b] as Node2D

	var door_a_name: String = DOOR_NAMES[dir_from_a]
	var door_b_name: String = DOOR_NAMES[OPPOSITE[dir_from_a]]

	var start := get_door_world_position(room_a, door_a_name)
	var end := get_door_world_position(room_b, door_b_name)

	create_corridor_path(start, end, dir_from_a)


func create_corridor_thick(start: Vector2, end: Vector2) -> void:
	var diff := end - start

	if diff.length() == 0:
		return

	var dir := diff.normalized()
	var distance := diff.length()

	var step_size: float = float(min(corridor_tile_size, corridor_wall_tile_size))
	var steps: int = int(ceil(distance / step_size))
	if steps <= 0:
		steps = 1

	var perp := Vector2(-dir.y, dir.x)
	var half: int = int(corridor_width / 2)

	var is_vertical: bool = abs(dir.y) > abs(dir.x)
	var wall_rotation: float = 0.0

	if is_vertical:
		wall_rotation = corridor_wall_rotation_vertical

	for i in range(steps + 1):
		var center := start + dir * corridor_tile_size * i

		for w in range(-half, half + 1):
			var offset := perp * corridor_tile_size * w
			spawn_corridor_tile(center + offset)

		var wall_offset_a := perp * corridor_tile_size * float(half + 1)
		var wall_offset_b := perp * corridor_tile_size * float(-(half + 1))

		spawn_corridor_wall_tile(center + wall_offset_a, wall_rotation)
		spawn_corridor_wall_tile(center + wall_offset_b, wall_rotation)
		
func get_door_world_position(room: Node2D, door_name: String) -> Vector2:
	var path := "Doors/" + door_name

	if not room.has_node(path):
		push_warning("La sala %s no tiene puerta: %s" % [room.name, path])
		return room.global_position

	var door := room.get_node(path) as Node2D
	return door.global_position


# ==============================
# CREAR PASILLO
# ==============================

func create_corridor_path(start: Vector2, end: Vector2, dir_from_a: int) -> void:

	start = snap_to_tile(start)
	end = snap_to_tile(end)

	# Los pasillos horizontales siempre conservan la Y inicial.
	# Los verticales siempre conservan la X inicial.

	if is_horizontal(dir_from_a):
		end.y = start.y
	else:
		end.x = start.x

	print(
		"PASILLO ALINEADO: ",
		"Start: ", start,
		" | End: ", end,
		" | Dirección: ", dir_from_a
	)

	create_corridor_segment(start, end)



func create_corridor_segment(start: Vector2, end: Vector2) -> void:

	start = snap_to_tile(start)
	end = snap_to_tile(end)

	var diff := end - start
	var distance := diff.length()

	if distance == 0:
		spawn_corridor_stamp(start, Vector2.RIGHT)
		return

	var direction := diff.normalized()

	var steps: int = int(round(distance / float(corridor_tile_size)))

	for i in range(steps + 1):

		var center := start + direction * corridor_tile_size * i

		spawn_corridor_stamp(center, direction)

	# =================================
	# EXTENSIÓN DEL EXTREMO DERECHO
	# =================================

	if abs(direction.x) > abs(direction.y):

		# Agregar un sello adicional hacia la derecha.
		if direction.x > 0:

			var extra_center := end + Vector2.RIGHT * corridor_tile_size

			spawn_corridor_stamp(extra_center, direction)



func spawn_start_corridor():
	if start_room_node == null:
		return

	if not room_nodes.has(Vector2i(0, 0)):
		return

	var first_room := room_nodes[Vector2i(0, 0)] as Node2D

	var start_door_pos := get_door_world_position(start_room_node, "Right")
	var first_room_door_pos := get_door_world_position(first_room, "Left")

	create_corridor_path(start_door_pos, first_room_door_pos, E)

	

func spawn_corridor_stamp(center: Vector2, direction: Vector2) -> void:

	# Detectar orientación correctamente
	var is_horizontal: bool = abs(direction.x) > abs(direction.y)

	# =================================
	# DESPLAZAMIENTO DE HORIZONTALES
	# =================================

	if is_horizontal:
		center.x += horizontal_corridor_offset
	else:
		center.y += vertical_corridor_offset

	# =================================
	# DIRECCIÓN PERPENDICULAR
	# =================================

	var perp: Vector2

	if is_horizontal:
		perp = Vector2.UP
	else:
		perp = Vector2.RIGHT

	# =================================
	# ANCHO DEL PASILLO
	# =================================

	var radius: int = int(floor(corridor_width / 2.0))

	# =================================
	# GENERAR PISO
	# =================================

	for offset_index in range(-radius, radius + 1):
		var tile_pos := center + perp * corridor_tile_size * offset_index

		var is_edge: bool = abs(offset_index) == radius

		var selected_texture: Texture2D = corridor_tile_texture
		var flip_h := false
		var rotation := 0.0

		if is_edge and corridor_edge_tile_texture != null:
			selected_texture = corridor_edge_tile_texture

			if not is_horizontal:
				# Girar la textura de borde en pasillos verticales.
				rotation = 180.0

				# Reflejar horizontalmente solamente el borde izquierdo.
				if offset_index == -radius:
					flip_h = true
					
			else:
				rotation = 90-0
				
				if offset_index == -radius:
					flip_h = true

		spawn_corridor_tile(tile_pos, selected_texture, flip_h, rotation)

	# =================================
	# GENERAR MUROS
	# =================================

	var wall_rotation: float = 0.0

	if not is_horizontal:
		wall_rotation = corridor_wall_rotation_vertical

	var wall_pos_a := center + perp * corridor_tile_size * float(radius + 1)
	var wall_pos_b := center - perp * corridor_tile_size * float(radius + 1)

	# Pared derecha
	spawn_corridor_wall_tile(wall_pos_a, wall_rotation)

	# Pared izquierda: girar 180 grados en pasillos verticales
	var left_wall_rotation: float = wall_rotation

	if not is_horizontal:
		left_wall_rotation += PI

	spawn_corridor_wall_tile(wall_pos_b, left_wall_rotation)


func spawn_corridor_tile(
	pos: Vector2,
	texture: Texture2D = null,
	flip_h: bool = false,
	rotation_degrees: float = 0.0
) -> void:

	var tile_key := Vector2i(
		int(round(pos.x / 16.0)),
		int(round(pos.y / 16.0))
	)

	if used_corridor_tiles.has(tile_key):
		return

	used_corridor_tiles[tile_key] = true

	var floor_rect := Rect2(
		pos - Vector2.ONE * corridor_tile_size / 2.0,
		Vector2.ONE * corridor_tile_size
	)

	# Eliminar paredes que se superponen con el piso.
	for wall_key in corridor_wall_nodes.keys().duplicate():
		var wall: Node2D = corridor_wall_nodes[wall_key]

		if not is_instance_valid(wall):
			corridor_wall_nodes.erase(wall_key)
			continue

		var wall_rect := Rect2(
			wall.global_position - Vector2.ONE * corridor_wall_tile_size / 2.0,
			Vector2.ONE * corridor_wall_tile_size
		)

		if floor_rect.intersects(wall_rect):
			used_corridor_walls.erase(wall_key)
			wall.queue_free()
			corridor_wall_nodes.erase(wall_key)

	corridor_floor_positions.append(pos)

	var sprite := Sprite2D.new()
	sprite.texture = texture if texture != null else corridor_tile_texture
	sprite.centered = true
	sprite.position = pos

	# Orientación de la textura.
	sprite.flip_h = flip_h
	sprite.rotation_degrees = rotation_degrees

	corridor_container.add_child(sprite)



func snap_to_tile(pos: Vector2) -> Vector2:
	var tile_size := 16.0

	return Vector2(
		round(pos.x / tile_size) * tile_size,
		round(pos.y / tile_size) * tile_size
	)


func is_horizontal(dir: int) -> bool:
	return dir == E or dir == W

func spawn_corridor_wall_tile(pos: Vector2, rot: float) -> void:

	if corridor_wall_scene == null:
		return

	var wall_key := Vector2i(
		int(round(pos.x / 16.0)),
		int(round(pos.y / 16.0))
	)

	# Evitar paredes duplicadas
	if used_corridor_walls.has(wall_key):
		return

	# Evitar paredes que obstruyan las entradas de las habitaciones
	if is_near_room_door(pos):
		return

	# Comprobar intersección con el piso
	var wall_rect := Rect2(
		pos - Vector2.ONE * corridor_wall_tile_size / 2.0,
		Vector2.ONE * corridor_wall_tile_size
	)

	for floor_pos in corridor_floor_positions:

		var floor_rect := Rect2(
			floor_pos - Vector2.ONE * corridor_tile_size / 2.0,
			Vector2.ONE * corridor_tile_size
		)

		if wall_rect.intersects(floor_rect):
			return

	# Crear pared
	var wall := corridor_wall_scene.instantiate() as Node2D

	corridor_container.add_child(wall)

	wall.global_position = pos
	wall.rotation = rot

	used_corridor_walls[wall_key] = true
	corridor_wall_nodes[wall_key] = wall
	
func create_temp_texture() -> void:
	var img := Image.create(corridor_tile_size, corridor_tile_size, false, Image.FORMAT_RGBA8)
	img.fill(Color.YELLOW)
	corridor_tile_texture = ImageTexture.create_from_image(img)

func get_random_room_scene() -> PackedScene:
	if room_scenes.is_empty():
		push_error("No hay escenas de salas asignadas en room_scenes.")
		return null

	var valid_rooms := room_scenes.filter(func(scene): return scene != null)

	if valid_rooms.is_empty():
		push_error("Todas las escenas en room_scenes están vacías.")
		return null

	return valid_rooms.pick_random()

func spawn_player() -> void:
	var scene_to_spawn: PackedScene = fallback_player_scene

	if GameManager.selected_character and GameManager.selected_character.player_scene:
		scene_to_spawn = GameManager.selected_character.player_scene

	if scene_to_spawn == null:
		push_error("No hay player_scene seleccionado ni fallback_player_scene.")
		return

	player_node = scene_to_spawn.instantiate()
	add_child(player_node)

	var spawn_pos := global_position

	if start_room_node and start_room_node.has_node("PlayerSpawn"):
		spawn_pos = start_room_node.get_node("PlayerSpawn").global_position
	elif start_room_node:
		spawn_pos = start_room_node.global_position

	player_node.global_position = spawn_pos

	if camera:
		camera.target = player_node

	if player_node.has_method("apply_character_data"):
		player_node.apply_character_data(GameManager.selected_character)

func spawn_player_at(spawn_position: Vector2) -> void:
	var scene_to_spawn: PackedScene = fallback_player_scene

	if GameManager.selected_character and GameManager.selected_character.player_scene:
		scene_to_spawn = GameManager.selected_character.player_scene

	if scene_to_spawn == null:
		push_error("No hay escena de player asignada.")
		return

	player_node = scene_to_spawn.instantiate()
	add_child(player_node)

	player_node.global_position = spawn_position

	GameManager.register_player(player_node)
	GameManager.restore_player_state(player_node)

	if player_node.has_signal("died_"):
		player_node.died_.connect(_on_player_died)

	if camera:
		camera.target = player_node

	print("Player creado en: ", spawn_position)

		
func _on_player_died() -> void:
	print("Player murió")

	GameManager.save_player_state(player_node)
	GameManager.unregister_player(player_node)

	GameManager.remaining_lives -= 1
	print("Vidas restantes: ", GameManager.remaining_lives)

	if GameManager.remaining_lives <= 0:
		game_over()
		return

	await get_tree().create_timer(1.0).timeout

	var respawn_pos := GameManager.current_checkpoint_position

	if respawn_pos == Vector2.ZERO:
		respawn_pos = get_default_spawn_position()

	spawn_player_at(respawn_pos)
	
func spawn_initial_player() -> void:
	var spawn_pos := get_default_spawn_position()
	GameManager.current_checkpoint_position = spawn_pos
	spawn_player_at(spawn_pos)
	
func game_over() -> void:
	print("GAME OVER")
	get_tree().change_scene_to_file("res://scenes/ui/game_over.tscn")

func get_default_spawn_position() -> Vector2:
	if start_room_node and start_room_node.has_node("PlayerSpawn"):
		return start_room_node.get_node("PlayerSpawn").global_position

	if start_room_node:
		return start_room_node.global_position

	return global_position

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

func is_near_room_door(pos: Vector2) -> bool:

	for room in room_nodes.values():

		if not is_instance_valid(room):
			continue

		for door_name in ["Up", "Down", "Left", "Right"]:

			var door_pos := get_door_world_position(room, door_name)

			var distance := pos.distance_to(door_pos)

			if distance <= corridor_tile_size:
				return true

	return false
