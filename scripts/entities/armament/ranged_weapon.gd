extends Node2D

@export var projectile_scene: PackedScene
@export var projectile_speed := 260.0
@export var projectile_damage := 1
@export var shoot_animation := "shoot"
@export var fire_point_pos := Vector2.ZERO

@onready var weapon_animation: AnimatedSprite2D = $Weapon_animations
@onready var fire_point: Marker2D = $Fire_point


func _ready() -> void:
	fire_point.position = fire_point_pos


func attack(target: Node2D) -> void:
	if target == null:
		return

	play_shoot_animation()

	var direction: Vector2 = (
		fire_point.global_position
		.direction_to(target.global_position)
	)

	spawn_projectile_direction(
		direction,
		target
	)


func attack_direction(direction: Vector2) -> void:
	if direction == Vector2.ZERO:
		return

	play_shoot_animation()

	spawn_projectile_direction(
		direction.normalized(),
		null
	)


func play_shoot_animation() -> void:
	if weapon_animation == null:
		return

	if weapon_animation.sprite_frames == null:
		return

	if weapon_animation.sprite_frames.has_animation(
		shoot_animation
	):
		weapon_animation.stop()
		weapon_animation.play(
			shoot_animation
		)


func spawn_projectile_direction(
	direction: Vector2,
	target: Node2D = null
) -> void:
	if projectile_scene == null:
		return

	var projectile: Node = (
		projectile_scene.instantiate()
	)

	get_tree().current_scene.add_child(
		projectile
	)

	if projectile is Node2D:
		var projectile_2d := projectile as Node2D

		projectile_2d.global_position = (
			fire_point.global_position
		)

	if "direction" in projectile:
		projectile.direction = (
			direction.normalized()
		)

	if target != null:
		if "target" in projectile:
			projectile.target = target

	if "speed" in projectile:
		projectile.speed = projectile_speed

	if "damage" in projectile:
		projectile.damage = projectile_damage
