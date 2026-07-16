# hallway.gd - Versión que crea el TileSet automáticamente sin necesidad de recursos externos
extends Node2D
class_name Hallway

@export var orientation: String = "horizontal"
@export var length_tiles: int = 5
@export var width_tiles: int = 3
@export var tile_size: int = 16

var tilemap: TileMapLayer

func _ready():
	create_tilemap()
	draw_hallway()

func create_tilemap():
	tilemap = TileMapLayer.new()
	tilemap.name = "TileMapLayer"
	add_child(tilemap)
	
	# Crear TileSet simple
	var tileset = TileSet.new()
	
	# Crear tile de piso (color gris)
	var floor_image = Image.create(tile_size, tile_size, false, Image.FORMAT_RGBA8)
	floor_image.fill(Color(0.4, 0.4, 0.4, 1))
	var floor_texture = ImageTexture.create_from_image(floor_image)
	var floor_source_id = tileset.add_source(floor_texture)
	
	# Crear tile de pared (color gris oscuro)
	var wall_image = Image.create(tile_size, tile_size, false, Image.FORMAT_RGBA8)
	wall_image.fill(Color(0.1, 0.1, 0.1, 1))
	var wall_texture = ImageTexture.create_from_image(wall_image)
	var wall_source_id = tileset.add_source(wall_texture)
	
	tilemap.tile_set = tileset
	
	print("✅ TileMap creado correctamente")

func draw_hallway():
	if not tilemap:
		return
	
	tilemap.clear()
	
	print("🔄 Dibujando pasillo: ", length_tiles, " tiles de largo")
	
	if orientation == "horizontal":
		draw_horizontal()
		rotation = 0
	else:
		draw_horizontal()
		rotation = deg_to_rad(90)

func draw_horizontal():
	# Dibujar piso (source 0)
	for x in range(length_tiles):
		for y in range(width_tiles):
			tilemap.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
	
	# Dibujar pared superior (source 1)
	for x in range(length_tiles):
		tilemap.set_cell(Vector2i(x, -1), 1, Vector2i(0, 0))
	
	# Dibujar pared inferior (source 1)
	for x in range(length_tiles):
		tilemap.set_cell(Vector2i(x, width_tiles), 1, Vector2i(0, 0))
