extends Node2D

@export var projectile_scene: PackedScene
@export var damage := 8
@export var projectile_speed := 360.0
@export var attack_cooldown := 0.35
@export var shoot_animation := "shoot"
@export var idle_animation := "idle"
@export var sound_effect: AudioStream

@onready var fire_point: Marker2D = $FirePoint
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer")

var can_attack := true


func _ready() -> void:
	if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation(idle_animation):
		animated_sprite.play(idle_animation)


func attack() -> void:
	if not can_attack:
		return

	if projectile_scene == null:
		return

	var owner_player := get_owner_player()

	if owner_player and owner_player.has_method("on_player_attack"):
		owner_player.on_player_attack()

	can_attack = false

	play_shoot_animation()

	AudioManager.play_sfx(sound_effect)

	spawn_projectile()

	await get_tree().create_timer(attack_cooldown).timeout
	can_attack = true


func play_shoot_animation() -> void:
	if not animated_sprite.sprite_frames:
		return

	if not animated_sprite.sprite_frames.has_animation(shoot_animation):
		return

	animated_sprite.stop()
	animated_sprite.frame = 0
	animated_sprite.play(shoot_animation)
	
	if animation_player and animation_player.has_animation(shoot_animation):
		animation_player.stop()
		animation_player.play(shoot_animation)


	if not animated_sprite.animation_finished.is_connected(_on_shoot_animation_finished):
		animated_sprite.animation_finished.connect(_on_shoot_animation_finished)


func _on_shoot_animation_finished() -> void:
	if animated_sprite.animation != shoot_animation:
		return

	if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation(idle_animation):
		animated_sprite.play(idle_animation)
		

func spawn_projectile() -> void:
	var projectile = projectile_scene.instantiate()
	get_tree().current_scene.add_child(projectile)

	projectile.global_position = fire_point.global_position

	var direction := Vector2.RIGHT.rotated(global_rotation)

	if "direction" in projectile:
		projectile.direction = direction

	if "speed" in projectile:
		projectile.speed = projectile_speed

	if "damage" in projectile:
		projectile.damage = get_final_damage()


func get_final_damage() -> int:
	var owner_player := get_owner_player()

	if owner_player and "ranged_damage_multiplier" in owner_player:
		return int(round(damage * owner_player.ranged_damage_multiplier * owner_player.temporary_damage_bonus))

	return damage


func get_owner_player() -> Node2D:
	var node := get_parent()

	while node:
		if node is PlayerBase:
			return node

		node = node.get_parent()

	return null
