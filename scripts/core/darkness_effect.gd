extends CanvasLayer
class_name DarknessEffect


@export var final_vision_radius: float = 0.13

@onready var darkness_rect: ColorRect = $Darkness


var darkness_value: float = 0.0

var active_ritual_sources: Dictionary = {}

var darkness_tween: Tween = null

var ritual_active: bool = false


func _ready() -> void:
	add_to_group("darkness_effect")

	set_darkness(0.0)


func _process(_delta: float) -> void:
	update_player_position()


func update_player_position() -> void:
	var player: PlayerBase = GameManager.current_player

	if player == null:
		return

	var viewport_size: Vector2 = (
		get_viewport().get_visible_rect().size
	)

	if viewport_size.x <= 0.0:
		return

	if viewport_size.y <= 0.0:
		return


	# Posición real del jugador en pantalla.
	var screen_position: Vector2 = (
		player.get_global_transform_with_canvas().origin
	)


	var normalized_position := Vector2(
		screen_position.x / viewport_size.x,
		screen_position.y / viewport_size.y
	)


	var shader_material := (
		darkness_rect.material
		as ShaderMaterial
	)

	if shader_material == null:
		return


	shader_material.set_shader_parameter(
		"player_position",
		normalized_position
	)




func set_darkness(value: float) -> void:
	darkness_value = clampf(
		value,
		0.0,
		1.0
	)

	var material := (
		darkness_rect.material
		as ShaderMaterial
	)

	if material:
		material.set_shader_parameter(
			"darkness",
			darkness_value
		)

		material.set_shader_parameter(
			"vision_radius",
			final_vision_radius
		)
		
func start_ritual(
	source: Node,
	duration: float
) -> void:

	if source == null:
		return

	var source_id: int = source.get_instance_id()

	# Este Nigromante ya tiene ritual activo.
	if active_ritual_sources.has(source_id):
		return


	active_ritual_sources[source_id] = true


	print(
		"🌑 Fuente de ritual añadida: ",
		source_id,
		" | activas: ",
		active_ritual_sources.size()
	)


	# Si ya se está oscureciendo, no reiniciamos.
	if active_ritual_sources.size() > 1:
		return


	if darkness_tween != null:
		if darkness_tween.is_valid():
			darkness_tween.kill()


	darkness_tween = create_tween()

	darkness_tween.tween_method(
		set_darkness,
		darkness_value,
		1.0,
		duration * (1.0 - darkness_value)
	)
	
func stop_ritual(
	source: Node
) -> void:

	if source == null:
		return

	var source_id: int = source.get_instance_id()

	active_ritual_sources.erase(
		source_id
	)


	print(
		"🌤 Fuente de ritual eliminada: ",
		source_id,
		" | restantes: ",
		active_ritual_sources.size()
	)


	# Otro Nigromante sigue manteniendo la oscuridad.
	if not active_ritual_sources.is_empty():
		return


	if darkness_tween != null:
		if darkness_tween.is_valid():
			darkness_tween.kill()


	darkness_tween = create_tween()

	darkness_tween.tween_method(
		set_darkness,
		darkness_value,
		0.0,
		0.75
	)
	
