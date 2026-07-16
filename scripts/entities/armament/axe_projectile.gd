extends Node2D

signal finished

@export var speed := 320.0
@export var damage := 15
@export var lifetime := 1.2
@export var spin_speed := 18.0
@export var camera_shake: float
@export var sound_effect: AudioStream

var direction := Vector2.RIGHT
var hit_targets: Array[Node] = []
var has_finished := false

@onready var hitbox: Area2D = $Hitbox
@onready var audio_player: AudioStreamPlayer2D = $AudioStreamPlayer2D


func _ready() -> void:
	hitbox.body_entered.connect(_on_hitbox_body_entered)

	if sound_effect:
		audio_player.stream = sound_effect
		audio_player.play()

	await get_tree().create_timer(lifetime).timeout
	finish_projectile()


func _physics_process(delta: float) -> void:
	global_position += direction.normalized() * speed * delta
	rotation += spin_speed * delta


func _on_hitbox_body_entered(body: Node2D) -> void:
	if has_finished:
		return

	if hit_targets.has(body):
		return

	if body.has_method("take_damage"):
		hit_targets.append(body)
		GameManager.shake_camera(camera_shake)
		body.take_damage(damage, global_position)
		finish_projectile()
		return

	if body is StaticBody2D or body is TileMapLayer:
		finish_projectile()


func finish_projectile() -> void:
	if has_finished:
		return

	has_finished = true

	if audio_player.playing:
		audio_player.stop()

	finished.emit()
	queue_free()
