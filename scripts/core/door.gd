extends Node2D

enum DoorOrientation {
	HORIZONTAL,
	VERTICAL
}

@export var direction := ""
@export var open_texture: Texture2D
@export var closed_texture: Texture2D
@export var orientation: DoorOrientation = DoorOrientation.HORIZONTAL

@export var horizontal_collision_size := Vector2(116, 16)
@export var vertical_collision_size := Vector2(24, 81)

@export var rotate_sprite_with_orientation: bool = true

@export var close_effect_position := Vector2.ZERO
@export var close_effect_animation := "default"

@onready var trigger_area: Area2D = $TriggerArea
@onready var trigger_collider: CollisionShape2D = $TriggerArea/CollisionShape2D

@onready var blocker: StaticBody2D = $Blocker
@onready var blocker_collider: CollisionShape2D = $Blocker/CollisionShape2D

@onready var close_effect: AnimatedSprite2D = $CloseEffect
@onready var sprite_node: Sprite2D = $Sprite2D

var is_open := true


func _ready() -> void:
	trigger_area.body_entered.connect(_on_body_entered)

	configure_orientation()

	if close_effect:
		close_effect.visible = false
		close_effect.position = close_effect_position

		if not close_effect.animation_finished.is_connected(
			_on_close_effect_finished
		):
			close_effect.animation_finished.connect(
				_on_close_effect_finished
			)

	if is_open:
		open()
	else:
		close()


func configure_orientation() -> void:
	setup_shape(trigger_collider)
	setup_shape(blocker_collider)

	if not rotate_sprite_with_orientation:
		return

	match orientation:
		DoorOrientation.HORIZONTAL:
			sprite_node.rotation = 0.0

		DoorOrientation.VERTICAL:
			sprite_node.rotation = deg_to_rad(90.0)


func setup_shape(collider: CollisionShape2D) -> void:
	if collider == null:
		return

	if collider.shape == null:
		collider.shape = RectangleShape2D.new()

	if not collider.shape is RectangleShape2D:
		push_warning(
			"La puerta necesita RectangleShape2D."
		)
		return

	# Hace único el recurso para esta instancia.
	var rect: RectangleShape2D = (
		collider.shape.duplicate() as RectangleShape2D
	)

	collider.shape = rect

	match orientation:
		DoorOrientation.HORIZONTAL:
			rect.size = horizontal_collision_size

		DoorOrientation.VERTICAL:
			rect.size = vertical_collision_size


func open() -> void:
	is_open = true

	if open_texture:
		sprite_node.texture = open_texture

	blocker_collider.set_deferred(
		"disabled",
		true
	)


func close() -> void:
	is_open = false

	if closed_texture:
		sprite_node.texture = closed_texture

	blocker_collider.set_deferred(
		"disabled",
		false
	)

	play_close_effect()


func _on_body_entered(body: Node2D) -> void:
	if not is_open:
		return

	if body.is_in_group("player"):
		print(
			"Entrando por puerta: ",
			direction
		)


func play_close_effect() -> void:
	if not close_effect:
		return

	close_effect.position = close_effect_position
	close_effect.visible = true
	close_effect.frame = 0
	close_effect.play(
		close_effect_animation
	)


func _on_close_effect_finished() -> void:
	close_effect.visible = false
