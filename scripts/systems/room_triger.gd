extends Area2D

@export var tilemap: TileMapLayer
@export var tileSetNumber: int = 0

var open_tiles = [
	Vector2i(9,5), Vector2i(10,5), Vector2i(11,5),
	Vector2i(9,6), Vector2i(10,6), Vector2i(11,6)
]

var closed_tiles = [
	Vector2i(9,14), Vector2i(10,14), Vector2i(11,14),
	Vector2i(9,15), Vector2i(10,15), Vector2i(11,15)
]

var is_open := true

func _ready():
	body_entered.connect(_on_body_entered)

func _on_body_entered(body):
	if body.is_in_group("player"):
		toggle_door()
		$door_area.queue_free()
		

func toggle_door():
	var base_tile = tilemap.local_to_map(tilemap.to_local(global_position))
	
	# 🔥 AJUSTE CLAVE
	base_tile += Vector2i(-1, -3)
	
	for i in range(open_tiles.size()):
		var offset = Vector2i(i % 3, i / 3)
		
		if is_open:
			tilemap.set_cell(base_tile + offset, tileSetNumber, closed_tiles[i])
		else:
			tilemap.set_cell(base_tile + offset, tileSetNumber, open_tiles[i])
	
	is_open = !is_open
