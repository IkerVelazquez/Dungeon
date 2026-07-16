extends Resource
class_name RoomData

@export var room_name: String = "Room"
@export var room_scene: PackedScene  # La escena del cuarto
@export var room_size: Vector2i = Vector2i(10, 10)  # Tamaño en tiles
@export var room_type: String = "normal"  # normal, start, end, shop, treasure
@export var possible_exits: Array[Vector2i] = []  # Direcciones de salida (arriba, abajo, izq, der)
@export var min_enemies: int = 3
@export var max_enemies: int = 6
