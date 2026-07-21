extends Node2D

@export var damage := 12
@export var fall_height := 160.0
@export var fall_time := 0.45
@export var impact_active_time := 0.12
@export var camera_shake := 4.0
@export var fall_animation := "fall"
@export var impact_animation := "impact"
@export var impact_sound: AudioStream

@onready var meteor_sprite: AnimatedSprite2D = $MeteorSprite
@onready var impact_sprite: AnimatedSprite2D = $ImpactSprite
@onready var hitbox: Area2D = $Hitbox
@onready var collision: CollisionShape2D = $Hitbox/CollisionShape2D

var hit_enemies: Array[Node] = []
var impact_position := Vector2.ZERO


func _ready() -> void:
	impact_position = global_position

	hitbox.monitoring = false
	collision.disabled = true

	impact_sprite.visible = false
	meteor_sprite.visible = true

	meteor_sprite.global_position = impact_position + Vector2(0, -fall_height)

	if meteor_sprite.sprite_frames and meteor_sprite.sprite_frames.has_animation(fall_animation):
		meteor_sprite.play(fall_animation)

	if not hitbox.body_entered.is_connected(_on_hitbox_body_entered):
		hitbox.body_entered.connect(_on_hitbox_body_entered)

	fall_to_target()


func fall_to_target() -> void:
	var tween := create_tween()
	tween.tween_property(meteor_sprite, "global_position", impact_position, fall_time)
	await tween.finished

	impact()


func impact() -> void:
	meteor_sprite.visible = false
	impact_sprite.visible = true
	impact_sprite.frame = 0

	if impact_sprite.sprite_frames and impact_sprite.sprite_frames.has_animation(impact_animation):
		impact_sprite.play(impact_animation)

	if impact_sound:
		AudioManager.play_sfx(impact_sound)

	if GameManager.has_method("shake_camera"):
		GameManager.shake_camera(camera_shake)

	hit_enemies.clear()

	hitbox.monitoring = true
	collision.disabled = false

	await get_tree().create_timer(impact_active_time).timeout

	hitbox.monitoring = false
	collision.disabled = true

	if impact_sprite.sprite_frames and impact_sprite.sprite_frames.has_animation(impact_animation):
		await impact_sprite.animation_finished

	queue_free()


func _on_hitbox_body_entered(body: Node2D) -> void:
	if hit_enemies.has(body):
		return

	if body.has_method("take_damage") and body.is_in_group("enemy"):
		hit_enemies.append(body)
		body.take_damage(damage, global_position)
