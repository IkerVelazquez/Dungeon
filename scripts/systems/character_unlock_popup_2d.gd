extends Control

@onready var dim_background: ColorRect = $DimBackground
@onready var sweep: Control = $Sweep
@onready var character_art: TextureRect = $CharacterArt

@onready var info_container: Control = $InfoContainer
@onready var unlock_label: Label = $InfoContainer/UnlockLabel
@onready var name_label: Label = $InfoContainer/NameLabel
@onready var rarity_label: Label = $InfoContainer/RarityLabel
@onready var description_label: Label = $InfoContainer/DescriptionLabel

@onready var health_label: Label = $InfoContainer/StatsContainer/HealthLabel
@onready var shield_label: Label = $InfoContainer/StatsContainer/ShieldLabel
@onready var type_label: Label = $InfoContainer/StatsContainer/TypeLabel

@onready var continue_label: Label = $ContinueLabel

var can_continue := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	grab_focus()
	
func setup(character: CharacterData) -> void:
	if character == null:
		return

	character_art.texture = character.unlock_art

	name_label.text = character.character_name.to_upper()
	description_label.text = character.description

	rarity_label.text = get_rarity_name(character.rarity)
	rarity_label.modulate = ItemRarity.get_color(character.rarity)

	health_label.text = "♥ " + str(character.base_health)
	shield_label.text = "◆ " + str(character.base_shield)
	type_label.text = get_type_name(character.character_type)

	character_art.scale = character.unlock_art_scale
	character_art.position += character.unlock_art_offset

	play_unlock_animation()
	
func play_unlock_animation() -> void:
	can_continue = false
	continue_label.visible = false

	var screen_width := get_viewport_rect().size.x

	dim_background.modulate.a = 0.0

	sweep.position.x = screen_width
	character_art.position.x += screen_width

	info_container.modulate.a = 0.0
	info_container.position.x -= 40.0

	var tween := create_tween()

	# Fondo
	tween.parallel().tween_property(
		dim_background,
		"modulate:a",
		1.0,
		0.25
	)

	# Barrido
	tween.parallel().tween_property(
		sweep,
		"position:x",
		0.0,
		0.45
	).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

	# Personaje entrando desde derecha
	tween.parallel().tween_property(
		character_art,
		"position:x",
		character_art.position.x - screen_width,
		0.55
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	await tween.finished

	show_character_information()
	
func show_character_information() -> void:
	var tween := create_tween()

	tween.parallel().tween_property(
		info_container,
		"modulate:a",
		1.0,
		0.25
	)

	tween.parallel().tween_property(
		info_container,
		"position:x",
		info_container.position.x + 40.0,
		0.25
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	await tween.finished

	await get_tree().create_timer(0.25).timeout

	continue_label.visible = true
	can_continue = true
	
func _unhandled_input(event: InputEvent) -> void:
	if not can_continue:
		return

	# A del mando / Enter / Space
	if event.is_action_pressed("ui_accept"):
		close_popup()
		get_viewport().set_input_as_handled()
		return

	# Click izquierdo
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			close_popup()
			get_viewport().set_input_as_handled()

func get_rarity_name(rarity: ItemRarity.Rarity) -> String:
	match rarity:
		ItemRarity.Rarity.COMMON:
			return "COMÚN"

		ItemRarity.Rarity.RARE:
			return "RARO"

		ItemRarity.Rarity.EPIC:
			return "ÉPICO"

		ItemRarity.Rarity.LEGENDARY:
			return "LEGENDARIO"

		ItemRarity.Rarity.UNIQUE:
			return "ÚNICO"

	return "DESCONOCIDO"
	
func get_type_name(type: CharacterData.CharacterType) -> String:
	match type:
		CharacterData.CharacterType.MELEE:
			return "MELEE"

		CharacterData.CharacterType.RANGED:
			return "DISTANCIA"

		CharacterData.CharacterType.MAGE:
			return "MAGO"

		CharacterData.CharacterType.TANK:
			return "TANQUE"

		CharacterData.CharacterType.HYBRID:
			return "HÍBRIDO"

	return "DESCONOCIDO"

func close_popup() -> void:
	if not can_continue:
		return

	can_continue = false

	var screen_width: float = get_viewport_rect().size.x

	var tween := create_tween()

	# El personaje y el sweep salen hacia la derecha
	tween.parallel().tween_property(
		sweep,
		"position:x",
		screen_width,
		0.35
	).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)

	tween.parallel().tween_property(
		character_art,
		"position:x",
		screen_width + 100.0,
		0.3
	).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)

	# El texto desaparece
	tween.parallel().tween_property(
		info_container,
		"modulate:a",
		0.0,
		0.15
	)

	# Quitamos el fondo oscuro
	tween.parallel().tween_property(
		dim_background,
		"modulate:a",
		0.0,
		0.35
	)

	await tween.finished

	queue_free()
