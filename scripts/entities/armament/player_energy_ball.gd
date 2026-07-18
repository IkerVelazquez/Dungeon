extends Node2D

@export var speed := 360.0
@export var damage := 1
@export var lifetime := 0.75
@export var rotation_offset := 0.0
@export var min_speed_multiplier := 0.15

var direction := Vector2.RIGHT
var hit_targets: Array[Node] = []
var elapsed := 0.0

@onready var hitbox: Area2D = $Hitbox
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	update_rotation()


func setup(new_direction: Vector2, new_damage: int, new_speed: float) -> void:
	direction = new_direction.normalized()
	damage = new_damage
	speed = new_speed
	update_rotation()


func _physics_process(delta: float) -> void:
	elapsed += delta

	var t: float = clamp(elapsed / lifetime, 0.0, 1.0)
	var speed_multiplier: float = lerp(1.0, min_speed_multiplier, t)

	global_position += direction * speed * speed_multiplier * delta

	modulate.a = lerp(1.0, 0.0, t)

	if t >= 1.0:
		queue_free()


func update_rotation() -> void:
	if direction.length() <= 0.01:
		return

	rotation = direction.angle() + rotation_offset


func _on_hitbox_body_entered(body: Node2D) -> void:
	if hit_targets.has(body):
		return

	if body.has_method("take_damage") and body.is_in_group("enemy"):
		hit_targets.append(body)
		body.take_damage(damage, global_position)
		queue_free()
		return

	if body is StaticBody2D or body is TileMapLayer:
		queue_free()
