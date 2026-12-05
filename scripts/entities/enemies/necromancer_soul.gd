extends Node2D
class_name NecromancerSoul


var enemy_scene: PackedScene = null
var original_max_health: int = 1
var source_spawner: Node = null
var wave_id: String = ""

var revive_world_position: Vector2 = Vector2.ZERO
var is_being_revived: bool = false


@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var animation_player: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	add_to_group("necromancer_souls")

	# IMPORTANTE:
	# No usamos top_level porque el Soul se instancia
	# bajo el mismo padre que el enemigo.
	scale = Vector2.ONE
	rotation = 0.0

	z_index = 50

	visible = true
	modulate = Color.WHITE
	self_modulate = Color.WHITE

	# El visual siempre queda centrado en el root.
	sprite.position = Vector2.ZERO
	sprite.rotation = 0.0
	sprite.offset = Vector2.ZERO
	sprite.centered = true
	sprite.visible = true
	sprite.modulate = Color.WHITE
	sprite.self_modulate = Color.WHITE

	if sprite.sprite_frames != null:
		if sprite.sprite_frames.has_animation("idle"):
			sprite.play("idle")

	# PRUEBA:
	# detenemos AnimationPlayer para comprobar
	# que no esté alterando el Soul.
	if animation_player != null:
		animation_player.stop()

	queue_redraw()


func setup(
	scene: PackedScene,
	enemy_max_health: int,
	spawner: Node,
	enemy_wave_id: String,
	death_position: Vector2
) -> void:

	enemy_scene = scene
	original_max_health = enemy_max_health
	source_spawner = spawner
	wave_id = enemy_wave_id

	revive_world_position = death_position

	# Posición mundial exacta donde murió el enemigo.
	global_position = death_position

	sprite.position = Vector2.ZERO

	queue_redraw()

	print(
		"💀 CREACIÓN | death: ",
		death_position,
		" | root: ",
		global_position,
		" | sprite: ",
		sprite.global_position
	)


#func _draw() -> void:
	## Punto rojo de diagnóstico.
	#draw_circle(
		#Vector2.ZERO,
		#8.0,
		#Color.RED
	#)


func can_be_revived() -> bool:
	return (
		not is_being_revived
		and enemy_scene != null
	)


func disappear() -> void:
	if is_being_revived:
		return

	is_being_revived = true

	if sprite.sprite_frames != null:
		if sprite.sprite_frames.has_animation("disappear"):
			sprite.play("disappear")
			await sprite.animation_finished

	queue_free()
