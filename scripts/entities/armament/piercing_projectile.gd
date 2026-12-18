extends Node2D

@export var speed: float = 450.0
@export var damage: int = 10
@export var lifetime: float = 5.0
@export var rotation_offset: float = 0.0
@export var destroy_on_wall: bool = true

var direction: Vector2 = Vector2.RIGHT
var hit_targets: Array[Node] = []
var elapsed: float = 0.0

@onready var hitbox: Area2D = $Hitbox
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	update_rotation()

	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation("default"):
		sprite.play("default")


func setup(new_direction: Vector2, new_damage: int, new_speed: float) -> void:
	direction = new_direction.normalized()
	damage = new_damage
	speed = new_speed
	update_rotation()


func _physics_process(delta: float) -> void:
	elapsed += delta

	if elapsed >= lifetime:
		queue_free()
		return

	# Avance constante en línea recta.
	global_position += direction * speed * delta


func update_rotation() -> void:
	if direction.length() <= 0.01:
		return

	rotation = direction.angle() + rotation_offset


func _on_hitbox_body_entered(body: Node2D) -> void:
	# Evita dañar al mismo enemigo más de una vez mientras lo atraviesa.
	if hit_targets.has(body):
		return

	if body.has_method("take_damage") and body.is_in_group("enemy"):
		hit_targets.append(body)
		body.take_damage(damage, global_position)
		# No llamamos a queue_free() para que siga avanzando y atraviese enemigos.
		return

	if destroy_on_wall and (body is StaticBody2D or body is TileMapLayer):
		queue_free()
