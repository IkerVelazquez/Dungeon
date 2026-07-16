extends Node2D

var speed = 800
var direction = Vector2.RIGHT
var damage = 10

func _ready():
	rotation = atan2(direction.y, direction.x) + PI / 2
	await get_tree().create_timer(3.0).timeout
	queue_free()

func _process(delta):
	global_position += direction * speed * delta

func _on_area_entered(area):
	# Si colisiona con un enemigo
	var enemy = area.get_parent()
	if enemy is EnemyBase:
		enemy.take_damage(damage)
		queue_free()
