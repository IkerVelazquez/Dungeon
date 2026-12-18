extends Node2D


@export_group("Explosion")

@export var warning_duration: float = 0.8
@export var active_duration: float = 0.15
@export var damage: int = 1


@export_group("Audio")

@export var warning_sound: AudioStream
@export var explosion_sound: AudioStream


@export_group("Camera Shake")

@export var shake_strength: float = 1.5


@onready var warning_animation: AnimatedSprite2D = $WarningSprite
@onready var explosion_animation: AnimatedSprite2D = $ExplosionSprite

@onready var area: Area2D = $DamageArea

@onready var collision: CollisionShape2D = (
	$DamageArea/CollisionShape2D
)


var already_hit: Array[Node] = []
var explosion_active: bool = false


func _ready() -> void:
	collision.disabled = true

	# Conectamos detección de cuerpos.
	if not area.body_entered.is_connected(
		_on_damage_area_body_entered
	):
		area.body_entered.connect(
			_on_damage_area_body_entered
		)

	# =========================
	# WARNING
	# =========================

	warning_animation.visible = true
	explosion_animation.visible = false

	if warning_animation.sprite_frames != null:
		if warning_animation.sprite_frames.has_animation(
			"warning"
		):
			warning_animation.play("warning")

	if warning_sound != null:
		AudioManager.play_sfx(warning_sound)

	await get_tree().create_timer(
		warning_duration
	).timeout

	explode()


func explode() -> void:

	# =========================
	# VISUAL
	# =========================

	warning_animation.visible = false
	explosion_animation.visible = true

	if explosion_animation.sprite_frames != null:
		if explosion_animation.sprite_frames.has_animation(
			"explode"
		):
			explosion_animation.play("explode")


	# =========================
	# AUDIO
	# =========================

	if explosion_sound != null:
		AudioManager.play_sfx(explosion_sound)


	# =========================
	# CAMERA SHAKE
	# =========================

	if GameManager.has_method("shake_camera"):
		GameManager.shake_camera(
			shake_strength
		)


	# =========================
	# ACTIVAR EXPLOSIÓN
	# =========================

	explosion_active = true

	collision.set_deferred(
		"disabled",
		false
	)

	# Esperamos a que física registre el cambio.
	await get_tree().physics_frame
	await get_tree().physics_frame


	# =========================
	# DAÑAR A QUIEN YA ESTÉ DENTRO
	# =========================

	var bodies: Array[Node2D] = (
		area.get_overlapping_bodies()
	)

	print(
		"💥 Bodies dentro de explosión: ",
		bodies.size()
	)

	for body: Node2D in bodies:
		print(
			"💥 Detectado: ",
			body.name
		)

		if body is PlayerBase:
			damage_player(
				body as PlayerBase
			)


	# =========================
	# DURACIÓN ACTIVA
	# =========================

	await get_tree().create_timer(
		active_duration
	).timeout

	explosion_active = false

	collision.set_deferred(
		"disabled",
		true
	)


	# =========================
	# ESPERAR ANIMACIÓN
	# =========================

	if (
		explosion_animation.sprite_frames != null
		and explosion_animation.sprite_frames.has_animation(
			"explode"
		)
	):

		if explosion_animation.is_playing():
			await explosion_animation.animation_finished


	queue_free()


func _on_damage_area_body_entered(
	body: CharacterBody2D
) -> void:

	if not explosion_active:
		return

	print(
		"💥 body_entered: ",
		body.name
	)

	if body is PlayerBase:
		damage_player(
			body as PlayerBase
		)


func damage_player(player: PlayerBase) -> void:
	if player in already_hit:
		return

	already_hit.append(player)

	print(
		"💥 JUGADOR GOLPEADO | daño: ",
		damage
	)

	player.take_damage(
		damage,
		DamageType.Type.TRUE
	)
