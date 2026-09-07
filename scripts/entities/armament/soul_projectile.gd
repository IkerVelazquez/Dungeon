extends Area2D
class_name SoulProjectile


@export var speed: float = 220.0
@export var damage: int = 1
@export var lifetime: float = 3.0

var direction: Vector2 = Vector2.RIGHT


@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)

	if sprite.sprite_frames:
		if sprite.sprite_frames.has_animation("fly"):
			sprite.play("fly")

	await get_tree().create_timer(lifetime).timeout

	if is_inside_tree():
		queue_free()


func _physics_process(delta: float) -> void:
	global_position += (
		direction.normalized()
		* speed
		* delta
	)

	rotation = direction.angle()


func _on_body_entered(body: Node) -> void:
	if not body is PlayerBase:
		return

	var player := body as PlayerBase

	player.take_damage(
		damage,
		DamageType.Type.MAGIC
	)

	queue_free()
