extends Node2D

@export var speed := 260.0
@export var damage := 1
@export var lifetime := 4.0
@export var rotation_offset := PI / 2.0

var direction := Vector2.UP
var hit_targets: Array[Node] = []

@onready var hitbox: Area2D = $Hitbox


func _ready() -> void:
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	update_rotation()

	await get_tree().create_timer(lifetime).timeout
	queue_free()


func _physics_process(delta: float) -> void:
	global_position += direction.normalized() * speed * delta
	update_rotation()


func update_rotation() -> void:
	if direction.length() <= 0.01:
		return

	rotation = direction.angle() + rotation_offset


func _on_hitbox_body_entered(body: Node2D) -> void:
	if hit_targets.has(body):
		return

	if body.is_in_group("player") and body.has_method("take_damage"):
		hit_targets.append(body)
		body.take_damage(damage)
		queue_free()
