extends Area2D
class_name DungeonPortal

@export var interact_action := "interact"
@export var idle_animation := "idle"

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var portal_data: PortalData = null
var player_inside := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation(idle_animation):
		animated_sprite.play(idle_animation)


func setup(data: PortalData) -> void:
	portal_data = data


func _process(_delta: float) -> void:
	if not player_inside:
		return

	if Input.is_action_just_pressed(interact_action):
		enter_portal()


func enter_portal() -> void:
	if portal_data == null:
		return

	if portal_data.target_scene_path.is_empty():
		return

	get_tree().change_scene_to_file(portal_data.target_scene_path)


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_inside = true


func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_inside = false
