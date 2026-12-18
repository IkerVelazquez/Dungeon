
extends Node2D

enum DoorOrientation {
	HORIZONTAL,
	VERTICAL
}

# ==============================
# CONFIGURACIÓN
# ==============================

@export var direction := ""
@export var orientation: DoorOrientation = DoorOrientation.HORIZONTAL

@export var horizontal_collision_size := Vector2(116, 16)
@export var vertical_collision_size := Vector2(24, 81)

@export var open_animation := "open"
@export var close_animation := "close"

@export var close_effect_position := Vector2.ZERO
@export var close_effect_animation := "default"

# ==============================
# NODOS
# ==============================

@onready var trigger_area: Area2D = $TriggerArea
@onready var trigger_collider: CollisionShape2D = $TriggerArea/CollisionShape2D

@onready var blocker: StaticBody2D = $Blocker
@onready var blocker_collider: CollisionShape2D = $Blocker/CollisionShape2D

@onready var horizontal_sprite: AnimatedSprite2D = $HorizontalSprite
@onready var vertical_sprite: AnimatedSprite2D = $VerticalSprite

@onready var close_effect: AnimatedSprite2D = $CloseEffect

@export_group("Blocker Collision Offset")

@export var horizontal_blocker_offset := Vector2.ZERO
@export var vertical_blocker_offset := Vector2.ZERO

@export_group("Door Z Index")

@export var is_lower_side_door := false
@export var closed_z_index := 1
@export var opened_z_index := 0

# Sprite que corresponde a esta puerta
var active_sprite: AnimatedSprite2D = null

var is_open := true
var blocker_original_position := Vector2.ZERO


# ==============================
# INICIALIZACIÓN
# ==============================

func _ready() -> void:

	if blocker_collider:
		blocker_original_position = blocker_collider.position

	if not trigger_area.body_entered.is_connected(_on_body_entered):
		trigger_area.body_entered.connect(_on_body_entered)

	configure_orientation()

	if close_effect:
		close_effect.visible = false
		close_effect.position = close_effect_position

		if not close_effect.animation_finished.is_connected(_on_close_effect_finished):
			close_effect.animation_finished.connect(_on_close_effect_finished)

	open(true)


# ==============================
# ORIENTACIÓN
# ==============================


func configure_orientation() -> void:

	if direction.is_empty():
		direction = name

	match direction.to_lower():

		"up", "down":
			orientation = DoorOrientation.HORIZONTAL

		"left", "right":
			orientation = DoorOrientation.VERTICAL

	# Seleccionar sprite correspondiente
	match orientation:

		DoorOrientation.HORIZONTAL:
			active_sprite = horizontal_sprite

			horizontal_sprite.visible = true
			vertical_sprite.visible = false

		DoorOrientation.VERTICAL:
			active_sprite = vertical_sprite

			horizontal_sprite.visible = false
			vertical_sprite.visible = true

	# Configurar colisiones
	setup_shape(trigger_collider)
	setup_shape(blocker_collider)
	apply_blocker_offset()

func apply_blocker_offset() -> void:

	if blocker_collider == null:
		return

	var offset := Vector2.ZERO

	match orientation:

		DoorOrientation.HORIZONTAL:
			offset = horizontal_blocker_offset

		DoorOrientation.VERTICAL:
			offset = vertical_blocker_offset

	blocker_collider.position = blocker_original_position + offset
# ==============================
# CONFIGURAR COLISIONES
# ==============================

func setup_shape(collider: CollisionShape2D) -> void:

	if collider == null:
		return

	if collider.shape == null:
		collider.shape = RectangleShape2D.new()

	if not collider.shape is RectangleShape2D:
		push_warning("La puerta necesita RectangleShape2D.")
		return

	var rect: RectangleShape2D = collider.shape.duplicate() as RectangleShape2D

	collider.shape = rect

	match orientation:

		DoorOrientation.HORIZONTAL:
			rect.size = horizontal_collision_size

		DoorOrientation.VERTICAL:
			rect.size = vertical_collision_size


# ==============================
# ABRIR PUERTA
# ==============================

func open(instant: bool = false) -> void:

	is_open = true

	if orientation == DoorOrientation.HORIZONTAL and is_lower_side_door:
		z_index = opened_z_index

	if active_sprite:

		if active_sprite.sprite_frames.has_animation(open_animation):

			active_sprite.play(open_animation)

			if instant:
				var last_frame := active_sprite.sprite_frames.get_frame_count(open_animation) - 1

				active_sprite.frame = max(0, last_frame)
				active_sprite.stop()

	blocker_collider.set_deferred("disabled", true)


# ==============================
# CERRAR PUERTA
# ==============================

func close(instant: bool = false) -> void:

	is_open = false

	if orientation == DoorOrientation.HORIZONTAL and is_lower_side_door:
		z_index = closed_z_index

	if active_sprite:

		if active_sprite.sprite_frames.has_animation(close_animation):

			active_sprite.play(close_animation)

			if instant:
				var last_frame := active_sprite.sprite_frames.get_frame_count(close_animation) - 1

				active_sprite.frame = max(0, last_frame)
				active_sprite.stop()

	blocker_collider.set_deferred("disabled", false)

	if not instant:
		play_close_effect()

# ==============================
# EFECTO DE CIERRE
# ==============================

func play_close_effect() -> void:

	if not close_effect:
		return

	close_effect.position = close_effect_position
	close_effect.visible = true
	close_effect.frame = 0
	close_effect.play(close_effect_animation)


func _on_close_effect_finished() -> void:

	close_effect.visible = false


# ==============================
# DETECTAR JUGADOR
# ==============================

func _on_body_entered(body: Node2D) -> void:

	if not is_open:
		return

	if body.is_in_group("player"):
		print("Entrando por puerta: ", direction)
