extends Area2D
class_name Door

@export var tilemap: TileMapLayer  # Arrastra el TileMapLayer en el inspector
@export var door_cell: Vector2i  # Posición de la puerta en el tilemap
@export var closed_tile: Vector2i = Vector2i(1, 0)  # Tile de puerta cerrada
@export var open_tile: Vector2i = Vector2i(0, 0)   # Tile de puerta abierta

var is_closed: bool = false

func _ready():
	body_entered.connect(_on_body_entered)

func _on_body_entered(body):
	if body.name == "Player" and not is_closed:
		close_door()

func close_door():
	is_closed = true
	if tilemap:
		tilemap.set_cell(door_cell, 0, closed_tile)
		print("Puerta cerrada en: ", door_cell)

func open_door():
	is_closed = false
	if tilemap:
		tilemap.set_cell(door_cell, 0, open_tile)
		print("Puerta abierta en: ", door_cell)
