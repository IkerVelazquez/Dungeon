extends Control

@export var characters: Array[CharacterData] = []
@export var character_slot_scene: PackedScene

@onready var character_grid: GridContainer = $CharacterGrid
@onready var name_label: Label = $DetailsPanel/NameLabel
@onready var type_label: Label = $DetailsPanel/TypeLabel
@onready var description_label: Label = $DetailsPanel/DescriptionLabel
@onready var preview: AnimatedSprite2D = $DetailsPanel/Preview
@onready var bonuses_label: RichTextLabel = $DetailsPanel/BonusesLabel
@onready var unlock_button: Button = $DetailsPanel/UnlockButton
@onready var start_button: Button = $StartButton

@onready var passive_container: HBoxContainer = $DetailsPanel/PassiveContainer



var selected_character: CharacterData = null

var character_slots: Array = []
var selected_passive: PassiveData = null

var passive_buttons: Dictionary = {}

func _ready() -> void:
	bonuses_label.bbcode_enabled = true

	build_grid()
	unlock_button.pressed.connect(_on_unlock_pressed)
	start_button.pressed.connect(_on_start_pressed)

	if not characters.is_empty():
		select_character(characters[0])


func build_grid() -> void:
	character_slots.clear()

	for child in character_grid.get_children():
		child.queue_free()

	for character_data in characters:
		var slot = character_slot_scene.instantiate()
		character_grid.add_child(slot)

		slot.setup(character_data)
		slot.character_pressed.connect(select_character)

		character_slots.append(slot)


func select_character(character_data: CharacterData) -> void:
	selected_character = character_data

	update_selected_slot(character_data)

	name_label.text = character_data.character_name
	type_label.text = get_character_type_name(character_data.character_type)
	description_label.text = character_data.description
	bonuses_label.parse_bbcode(get_bonus_text(character_data))

	if character_data.preview_frames:
		preview.sprite_frames = character_data.preview_frames
		preview.play("default")

	var unlocked := GameManager.is_character_unlocked(character_data)

	unlock_button.visible = not unlocked
	start_button.disabled = not unlocked
	
	show_passives(character_data)
	if not character_data.possible_passives.is_empty():
		selected_passive = character_data.possible_passives[0]
		GameManager.select_passive(selected_passive)
	
	if not unlocked:
		unlock_button.text = "Unlock " + str(character_data.unlock_cost)
		
func update_selected_slot(character_data: CharacterData) -> void:
	for slot in character_slots:
		if slot.character_data == character_data:
			slot.set_selected(true)
		else:
			slot.set_selected(false)


func _on_unlock_pressed() -> void:
	if selected_character == null:
		return

	var unlocked := GameManager.unlock_character(selected_character)

	if unlocked:
		build_grid()
		select_character(selected_character)


func _on_start_pressed() -> void:
	if selected_character == null:
		return

	if not GameManager.is_character_unlocked(selected_character):
		return

	GameManager.select_character(selected_character)

	get_tree().change_scene_to_file("res://scenes/levels/test_dungeon.tscn")


func get_character_type_name(type: CharacterData.CharacterType) -> String:
	match type:
		CharacterData.CharacterType.MELEE:
			return "Melee"
		CharacterData.CharacterType.RANGED:
			return "Distancia"
		CharacterData.CharacterType.MAGE:
			return "Mago"
		CharacterData.CharacterType.TANK:
			return "Tanque"
		CharacterData.CharacterType.HYBRID:
			return "Híbrido"

	return "Desconocido"


func get_bonus_text(data: CharacterData) -> String:
	var lines: Array[String] = []

	add_bonus_line(lines, data.health_bonus_percent, "vida")
	add_bonus_line(lines, data.shield_bonus_percent, "escudo")
	add_bonus_line(lines, data.speed_bonus_percent, "velocidad")
	add_bonus_line(lines, data.melee_damage_bonus_percent, "daño melee")
	add_bonus_line(lines, data.ranged_damage_bonus_percent, "daño distancia")
	add_bonus_line(lines, data.magic_damage_bonus_percent, "daño mágico")

	add_penalty_line(lines, data.health_penalty_percent, "vida")
	add_penalty_line(lines, data.shield_penalty_percent, "escudo")
	add_penalty_line(lines, data.speed_penalty_percent, "velocidad")
	add_penalty_line(lines, data.melee_damage_penalty_percent, "daño melee")
	add_penalty_line(lines, data.ranged_damage_penalty_percent, "daño distancia")
	add_penalty_line(lines, data.magic_damage_penalty_percent, "daño mágico")

	add_bonus_line(lines, data.melee_resistance_percent, "resistencia melee")
	add_bonus_line(lines, data.projectile_resistance_percent, "resistencia proyectiles")
	add_bonus_line(lines, data.magic_resistance_percent, "resistencia mágica")

	add_penalty_line(lines, data.melee_resistance_penalty_percent, "debilidad melee")
	add_penalty_line(lines, data.projectile_resistance_penalty_percent, "debilidad proyectiles")
	add_penalty_line(lines, data.magic_resistance_penalty_percent, "debilidad mágica")

	if lines.is_empty():
		return "Sin bonificadores"

	return "\n".join(lines)

func add_bonus_line(lines: Array[String], value: float, text: String) -> void:
	if value == 0:
		return

	lines.append("[color=#4CFF72]+%s%% %s[/color]" % [format_percent(value), text])


func add_penalty_line(lines: Array[String], value: float, text: String) -> void:
	if value == 0:
		return

	lines.append("[color=#FF4C4C]-%s%% %s[/color]" % [format_percent(value), text])


func format_percent(value: float) -> String:
	if is_equal_approx(value, round(value)):
		return str(int(round(value)))

	return str(value)
	
func show_passives(character_data: CharacterData) -> void:
	for child in passive_container.get_children():
		child.queue_free()

	passive_buttons.clear()

	for passive in character_data.possible_passives:
		if passive == null:
			continue

		var button := TextureButton.new()
		passive_container.add_child(button)

		button.custom_minimum_size = Vector2(32, 32)
		button.texture_normal = passive.icon
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.tooltip_text = passive.passive_name + "\n" + passive.description

		passive_buttons[passive] = button

		button.pressed.connect(func():
			print("Click en pasiva: ", passive.passive_name)
			select_passive(passive)
		)

	if not character_data.possible_passives.is_empty():
		select_passive(character_data.possible_passives[0])

		
func select_passive(passive: PassiveData) -> void:
	if passive == null:
		return

	selected_passive = passive
	GameManager.select_passive(passive)

	print("Pasiva seleccionada: ", passive.passive_name)

	update_passive_buttons()
	
func update_passive_buttons() -> void:
	for passive in passive_buttons.keys():
		var button: TextureButton = passive_buttons[passive]

		if passive == selected_passive:
			button.modulate = Color(1.4, 1.4, 1.4)
			button.scale = Vector2(1.15, 1.15)
		else:
			button.modulate = Color.WHITE
			button.scale = Vector2.ONE
