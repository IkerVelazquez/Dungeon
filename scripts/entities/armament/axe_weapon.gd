extends Node2D

@export var projectile_scene: PackedScene
@export var damage := 15
@export var projectile_speed := 320.0
@export var projectile_lifetime := 1.2
@export var recovery_cooldown := 0.15

@onready var visual: Node2D = $Visual

var can_attack := true
var is_attacking := false


func attack() -> void:
	if not can_attack or is_attacking:
		return

	if projectile_scene == null:
		push_warning("El hacha no tiene projectile_scene.")
		return
	
	GameManager.shake_camera(1.0)
	can_attack = false
	is_attacking = true
	$AudioStreamPlayer.play()
	$AudioStreamPlayer2.play()

	if visual:
		visual.visible = false


	var owner_player := get_owner_player()
	var direction := Vector2.RIGHT.rotated(global_rotation)

	if owner_player:
		direction = owner_player.get_aim_direction()

	var projectile = projectile_scene.instantiate()
	get_tree().current_scene.add_child(projectile)

	projectile.global_position = global_position
	projectile.rotation = direction.angle()

	if "direction" in projectile:
		projectile.direction = direction

	if "speed" in projectile:
		projectile.speed = projectile_speed

	if "damage" in projectile:
		projectile.damage = get_final_damage()

	if "lifetime" in projectile:
		projectile.lifetime = projectile_lifetime

	if projectile.has_signal("finished"):
		await projectile.finished

	if visual:
		visual.visible = true

	await get_tree().create_timer(recovery_cooldown).timeout

	is_attacking = false
	can_attack = true


func get_owner_player() -> Node2D:
	var node := get_parent()

	while node:
		if node is PlayerBase:
			return node

		node = node.get_parent()

	return null

func get_final_damage() -> int:
	var owner_player := get_owner_player()

	if owner_player:
		return int(round(
			damage
			* owner_player.melee_damage_multiplier
			* owner_player.get_total_damage_bonus()
			* owner_player.get_adrenaline_melee_multiplier()
		))

	return damage
