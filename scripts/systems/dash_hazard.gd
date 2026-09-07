extends Node2D

@export var damage: int = 1
@export var lifetime: float = 1.8

@onready var damage_area: Area2D = $DamageArea
@onready var collision: CollisionShape2D = (
	$DamageArea/CollisionShape2D
)

@onready var animation: AnimatedSprite2D = (
	$AnimatedSprite2D
)

var already_hit: Array[Node] = []


func _ready() -> void:
	z_index = 20

	animation.visible = true
	animation.modulate = Color.WHITE

	if animation.sprite_frames:
		if animation.sprite_frames.has_animation("active"):
			animation.play("active")
		else:
			push_warning(
				"DashHazard no tiene animación 'active'."
			)

	if not damage_area.body_entered.is_connected(
		_on_damage_area_body_entered
	):
		damage_area.body_entered.connect(
			_on_damage_area_body_entered
		)

	await get_tree().create_timer(
		lifetime
	).timeout

	queue_free()


func _on_damage_area_body_entered(
	body: Node
) -> void:
	if body in already_hit:
		return

	if not body is PlayerBase:
		return

	already_hit.append(body)

	var target := body as PlayerBase

	if target.has_method("take_damage"):
		target.take_damage(damage)
