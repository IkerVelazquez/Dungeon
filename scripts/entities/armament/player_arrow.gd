extends Node2D

@export var speed := 360.0
@export var damage := 1
@export var lifetime := 2.0
@export var rotation_offset := PI/2

var direction := Vector2.RIGHT
var hit_targets: Array[Node] = []

@onready var hitbox: Area2D = $Hitbox
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	hitbox.body_entered.connect(_on_hitbox_body_entered)
	update_rotation()

	await get_tree().create_timer(lifetime).timeout
	queue_free()


func update_rotation() -> void:
	if direction.length() <= 0.01:
		return

	var angle_deg: float = rad_to_deg(direction.angle())

	if angle_deg < 0.0:
		angle_deg += 360.0

	var index: int = int(round(angle_deg / 45.0)) % 8

	match index:
		0: # derecha
			sprite.rotation_degrees = 90
		1: # abajo derecha
			sprite.rotation_degrees = 135
		2: # abajo
			sprite.rotation_degrees = 180
		3: # abajo izquierda
			sprite.rotation_degrees = -135
		4: # izquierda
			sprite.rotation_degrees = -90
		5: # arriba izquierda
			sprite.rotation_degrees = -45
		6: # arriba
			sprite.rotation_degrees = 0
		7: # arriba derecha
			sprite.rotation_degrees = 45


func _physics_process(delta: float) -> void:
	update_rotation()
	global_position += direction.normalized() * speed * delta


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
