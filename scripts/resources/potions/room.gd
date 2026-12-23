extends Node2D

@onready var door_up = $Doors/Up
@onready var door_down = $Doors/Down
@onready var door_left = $Doors/Left
@onready var door_right = $Doors/Right

@onready var enemy_spawner = $spawn
@onready var wall_layer: TileMapLayer = $TileMapLayer

@onready var chest_spawn: Marker2D = get_node_or_null("ChestSpawn")
@onready var portal_spawn: Marker2D = get_node_or_null("PortalSpawn")

@export var wall_source_id := 0
@export var wall_up_atlas_coords := Vector2i(3, 2)
@export var wall_down_atlas_coords := Vector2i(2, 1)
@export var wall_left_atlas_coords := Vector2i(1, 2)
@export var wall_right_atlas_coords := Vector2i(6, 1)
@export var wall_alternative_tile := 0

@export var door_gap_tiles := 6

@export var up_door_cell := Vector2i(14, -1)
@export var down_door_cell := Vector2i(14, 22)
@export var left_door_cell := Vector2i(-1, 11)
@export var right_door_cell := Vector2i(27, 11)

@export var chest_scene: PackedScene

signal room_completed(room: Node2D)

var chest_spawned := false
var room_already_completed := false


func _ready():
	if enemy_spawner:
		enemy_spawner.room_entered.connect(_on_room_entered)
		enemy_spawner.room_cleared.connect(_on_room_cleared)


func set_doors(up: bool, down: bool, left: bool, right: bool):
	door_up.visible = up
	door_down.visible = down
	door_left.visible = left
	door_right.visible = right

	set_door_wall_gap(up_door_cell, true, not up, wall_up_atlas_coords)
	set_door_wall_gap(down_door_cell, true, not down, wall_down_atlas_coords)
	set_door_wall_gap(left_door_cell, false, not left, wall_left_atlas_coords)
	set_door_wall_gap(right_door_cell, false, not right, wall_right_atlas_coords)

	open_existing_doors()


func open_existing_doors():
	for door in [door_up, door_down, door_left, door_right]:
		if door.visible and door.has_method("open"):
			door.open()


func _on_room_entered():
	if has_meta("dungeon_grid_position"):
		var grid_position: Vector2i = get_meta("dungeon_grid_position")

		if GameManager.current_minimap:
			GameManager.current_minimap.set_current_room(grid_position)

	close_doors()

	if has_node("Checkpoint"):
		GameManager.current_checkpoint_position = $Checkpoint.global_position


func _on_room_cleared():
	if room_already_completed:
		return

	room_already_completed = true

	if has_meta("dungeon_grid_position"):
		var grid_position: Vector2i = get_meta("dungeon_grid_position")

		if GameManager.current_minimap:
			GameManager.current_minimap.set_room_cleared(grid_position)

	open_doors()

	await get_tree().create_timer(1.5).timeout
	spawn_chest()

	room_completed.emit(self)


func close_doors():
	for door in [door_up, door_down, door_left, door_right]:
		if door.visible and door.has_method("close"):
			door.close()


func open_doors():
	for door in [door_up, door_down, door_left, door_right]:
		if door.visible and door.has_method("open"):
			door.open()


func set_door_wall_gap(
	center_cell: Vector2i,
	horizontal: bool,
	should_fill: bool,
	atlas_coords: Vector2i
):
	if not should_fill:
		return

	var start_offset := -int(door_gap_tiles / 2)

	for i in range(door_gap_tiles):
		var cell := center_cell

		if horizontal:
			cell.x += start_offset + i
		else:
			cell.y += start_offset + i

		# Primera hilera: posición original.
		wall_layer.set_cell(
			cell,
			wall_source_id,
			atlas_coords,
			wall_alternative_tile
		)

		# Segunda hilera: solamente para paredes superiores e inferiores.
		if horizontal:
			var extra_cell := cell

			if center_cell.y < 0:
				# Pared superior: agregar una hilera arriba.
				extra_cell.y -= 1
			else:
				# Pared inferior: agregar una hilera abajo.
				extra_cell.y += 1

			wall_layer.set_cell(
				extra_cell,
				wall_source_id,
				atlas_coords,
				wall_alternative_tile
			)

func spawn_chest() -> void:
	if chest_spawned:
		return

	if chest_scene == null:
		return

	chest_spawned = true

	var chest = chest_scene.instantiate()
	add_child(chest)

	if chest_spawn:
		chest.global_position = chest_spawn.global_position
	else:
		chest.global_position = global_position


func get_portal_spawn_position() -> Vector2:
	if portal_spawn:
		return portal_spawn.global_position

	return global_position
