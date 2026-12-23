extends Camera2D

@export var target: Node2D
@export var follow_speed := 5.0
@export var offset_custom := Vector2.ZERO

@export_group("Damage Flash")

@export var damage_flash_alpha: float = 0.45
@export var damage_flash_duration: float = 0.12

@export_group("Illusionist Effects")

@export var normal_zoom: float = 4.0
@export var slow_zoom: float = 5.5

@export var slow_zoom_in_time: float = 0.20
@export var slow_zoom_out_time: float = 0.30

@export var ice_flash_duration: float = 0.12
@export var ice_border_fade_in: float = 0.15
@export var ice_border_fade_out: float = 0.30

@onready var ice_flash: ColorRect = (
	$IceEffectLayer/IceFlash
)

@onready var ice_border: TextureRect = (
	$IceEffectLayer/IceBorder
)

var shake_intensity := 0.0
var shake_decay := 8.0

var base_offset := Vector2.ZERO

var slow_effect_active: bool = false
var ice_effect_active: bool = false

var zoom_tween: Tween = null
var ice_flash_tween: Tween = null
var ice_border_tween: Tween = null

func _ready():
	make_current()
	GameManager.current_camera = self
	base_offset = offset
	zoom = Vector2(
		normal_zoom,
		normal_zoom
	)

	if ice_flash != null:
		ice_flash.modulate.a = 0.0

	if ice_border != null:
		ice_border.modulate.a = 0.0

func _process(delta):
	if target == null:
		return

	var desired_position = target.global_position + offset_custom
	global_position = global_position.lerp(desired_position, follow_speed * delta)
	
	if shake_intensity > 0:
		offset = base_offset + Vector2(
			randf_range(-1, 1),
			randf_range(-1, 1)
		) * shake_intensity

		shake_intensity = lerp(shake_intensity, 0.0, shake_decay * delta)
	else:
		offset = base_offset
		
func shake(amount: float):
	shake_intensity = max(shake_intensity, amount)
	
func play_damage_flash() -> void:
	if ice_flash == null:
		return

	if ice_flash_tween != null:
		ice_flash_tween.kill()

	ice_flash.modulate.a = damage_flash_alpha

	ice_flash_tween = create_tween()

	ice_flash_tween.tween_property(
		ice_flash,
		"modulate:a",
		0.0,
		damage_flash_duration
	)
	
func start_ice_effect() -> void:
	ice_effect_active = true

	# =====================================================
	# FLASH BLANCO
	# =====================================================

	if ice_flash != null:
		if ice_flash_tween != null:
			ice_flash_tween.kill()

		ice_flash.modulate.a = 0.85

		ice_flash_tween = create_tween()

		ice_flash_tween.tween_property(
			ice_flash,
			"modulate:a",
			0.0,
			ice_flash_duration
		)


	# =====================================================
	# MARCO DE HIELO
	# =====================================================

	if ice_border != null:
		if ice_border_tween != null:
			ice_border_tween.kill()

		ice_border_tween = create_tween()

		ice_border_tween.tween_property(
			ice_border,
			"modulate:a",
			1.0,
			ice_border_fade_in
		)


func stop_ice_effect() -> void:
	ice_effect_active = false

	if ice_border == null:
		return

	if ice_border_tween != null:
		ice_border_tween.kill()

	ice_border_tween = create_tween()

	ice_border_tween.tween_property(
		ice_border,
		"modulate:a",
		0.0,
		ice_border_fade_out
	)
	
func start_slow_effect() -> void:
	slow_effect_active = true

	set_target_zoom(
		slow_zoom,
		slow_zoom_in_time
	)


func stop_slow_effect() -> void:
	slow_effect_active = false

	set_target_zoom(
		normal_zoom,
		slow_zoom_out_time
	)


func set_target_zoom(
	target_zoom: float,
	duration: float
) -> void:
	if zoom_tween != null:
		zoom_tween.kill()

	zoom_tween = create_tween()

	zoom_tween.tween_property(
		self,
		"zoom",
		Vector2(
			target_zoom,
			target_zoom
		),
		duration
	).set_trans(
		Tween.TRANS_QUAD
	).set_ease(
		Tween.EASE_OUT
	)
	
func clear_temporary_effects() -> void:
	# =====================================================
	# HIELO
	# =====================================================

	ice_effect_active = false

	if ice_flash_tween != null:
		ice_flash_tween.kill()

	if ice_border_tween != null:
		ice_border_tween.kill()

	if ice_flash != null:
		ice_flash.modulate.a = 0.0

	if ice_border != null:
		ice_border.modulate.a = 0.0


	# =====================================================
	# LENTITUD / ZOOM
	# =====================================================

	slow_effect_active = false

	if zoom_tween != null:
		zoom_tween.kill()

	zoom = Vector2(
		normal_zoom,
		normal_zoom
	)
