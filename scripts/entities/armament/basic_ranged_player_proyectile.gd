extends Node2D

@export var speed := 360.0
@export var damage := 1
@export var lifetime := 2.0
@export var rotation_offset := PI / 2.0

var direction := Vector2.RIGHT
var hit_targets: Array[Node] = []
var should_pierce := false

@onready var hitbox: Area2D = $Hitbox
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	hitbox.body_entered.connect(_on_hitbox_body_entered)

	update_rotation()
	roll_passive_pierce()

	await get_tree().create_timer(lifetime).timeout
	queue_free()


func roll_passive_pierce() -> void:
	should_pierce = false

	if GameManager.current_player and GameManager.current_player.has_method("should_projectile_pierce"):
		should_pierce = GameManager.current_player.should_projectile_pierce()


func update_rotation() -> void:
	if direction.length() <= 0.01:
		return

	var angle_deg: float = rad_to_deg(direction.angle())

	if angle_deg < 0.0:
		angle_deg += 360.0

	var index: int = int(round(angle_deg / 45.0)) % 8

	match index:
		0:
			sprite.rotation_degrees = 90
		1:
			sprite.rotation_degrees = 135
		2:
			sprite.rotation_degrees = 180
		3:
			sprite.rotation_degrees = -135
		4:
			sprite.rotation_degrees = -90
		5:
			sprite.rotation_degrees = -45
		6:
			sprite.rotation_degrees = 0
		7:
			sprite.rotation_degrees = 45


func _physics_process(delta: float) -> void:
	global_position += direction.normalized() * speed * delta


func _on_hitbox_body_entered(body: Node2D) -> void:
	if hit_targets.has(body):
		return

	if body.has_method("take_damage") and body.is_in_group("enemy"):
		hit_targets.append(body)
		body.take_damage(damage, global_position)

		if GameManager.current_player and GameManager.current_player.has_method("try_apply_projectile_poison"):
			GameManager.current_player.try_apply_projectile_poison(body)

		if not should_pierce:
			queue_free()

		return

	if body is StaticBody2D or body is TileMapLayer:
		queue_free()
