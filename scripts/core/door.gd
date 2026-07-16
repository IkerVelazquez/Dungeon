extends Node2D

enum DoorOrientation {
	HORIZONTAL,
	VERTICAL
}

@export var direction := "" # "up", "down", "left", "right"
@export var open_texture: Texture2D
@export var closed_texture: Texture2D
@export var orientation: DoorOrientation = DoorOrientation.HORIZONTAL

@export var horizontal_collision_size := Vector2(64, 24)
@export var vertical_collision_size := Vector2(24, 64)

@export var close_effect_position := Vector2.ZERO
@export var close_effect_animation := "default"

@onready var close_effect: AnimatedSprite2D = $CloseEffect
@onready var collider: CollisionShape2D = $Area2D/CollisionShape2D
@onready var area: Area2D = $Area2D
@onready var sprite_node: Sprite2D = $Sprite2D

var is_open := true


func _ready():
	
	area.body_entered.connect(_on_body_entered)

	if open_texture:
		sprite_node.texture = open_texture
		
	if closed_texture:
		sprite_node.texture = closed_texture
	
	if close_effect:
		close_effect.visible = false
		close_effect.position = close_effect_position
		
		if not close_effect.animation_finished.is_connected(_on_close_effect_finished):
			close_effect.animation_finished.connect(_on_close_effect_finished)

	apply_collision_orientation()


func apply_collision_orientation():
	if collider.shape == null:
		collider.shape = RectangleShape2D.new()

	if not collider.shape is RectangleShape2D:
		push_warning("La puerta necesita un RectangleShape2D para cambiar orientación.")
		return

	var rect := collider.shape as RectangleShape2D

	# Importante: duplicar para que cada instancia tenga su propio shape
	rect = rect.duplicate()
	collider.shape = rect

	match orientation:
		DoorOrientation.HORIZONTAL:
			rect.size = horizontal_collision_size

		DoorOrientation.VERTICAL:
			rect.size = vertical_collision_size
			
# ==============================
# DETECTAR JUGADOR
# ==============================
func _on_body_entered(body):
	if not is_open:
		return

	if body.is_in_group("player"):
		print("Entrando por puerta:", direction)

func open():
	is_open = true

	if open_texture:
		sprite_node.texture = open_texture

	if collider:
		collider.set_deferred("diabled", true)


func close():
	is_open = false

	if closed_texture:
		sprite_node.texture = closed_texture

	if collider:
		collider.disabled = false

	play_close_effect()
	
	
func play_close_effect():
	if not close_effect:
		return

	close_effect.position = close_effect_position
	close_effect.visible = true
	close_effect.frame = 0
	close_effect.play(close_effect_animation)


func _on_close_effect_finished():
	close_effect.visible = false
