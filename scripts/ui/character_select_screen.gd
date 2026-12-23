extends Control

@export var characters: Array[CharacterData] = []
@export var character_slot_scene: PackedScene

@export var character_unlock_popup_scene: PackedScene

# ========================================
# CURSOR VIRTUAL
# ========================================

@export_group("Virtual Cursor")
@export var cursor_speed: float = 900.0
@export var cursor_deadzone: float = 0.2

var virtual_cursor_position: Vector2 = Vector2.ZERO
var virtual_cursor_enabled: bool = false
var cursor_initialized: bool = false

@export var normal_cursor: Texture2D
@export var pressed_cursor: Texture2D

@onready var character_grid: GridContainer = $CharacterGrid
@onready var name_label: Label = $DetailsPanel/NameLabel
@onready var type_label: Label = $DetailsPanel/TypeLabel
@onready var description_label: Label = $DetailsPanel/DescriptionLabel
@onready var preview: AnimatedSprite2D = $DetailsPanel/Preview
@onready var bonuses_label: RichTextLabel = $DetailsPanel/BonusesLabel
@onready var health_label: Label = $DetailsPanel/HealthLabel
@onready var shield_label: Label = $DetailsPanel/ShieldLabel
@onready var passive_description_label: Label = $DetailsPanel/PassiveDescriptionLabel
@onready var unlock_button: Button = $DetailsPanel/UnlockButton
@onready var start_button: Button = $DetailsPanel/StartButton

@onready var all_button: Button = $Background2/Sprite2D/AllButton
@onready var common_button: Button = $Background2/Sprite2D3/CommonButton
@onready var rare_button: Button = $Background2/Sprite2D2/RareButton
@onready var epic_button: Button = $Background2/Sprite2D4/EpicButton
@onready var legendary_button: Button = $Background2/Sprite2D5/LegendaryButton
@onready var unique_button: Button = $Background2/Sprite2D6/UniqueButton

@onready var passive_container: HBoxContainer = $DetailsPanel/PassiveContainer

@onready var buy_label: Label = $DetailsPanel/UnlockButton/HBoxContainer/BuyLabel
@onready var price_label: Label = $DetailsPanel/UnlockButton/HBoxContainer/PriceLabel
@onready var coin_icon: TextureRect = $DetailsPanel/UnlockButton/HBoxContainer/CoinIcon


var selected_character: CharacterData = null
var focused_character: CharacterData = null

var character_slots: Array = []
var selected_passive: PassiveData = null

var passive_buttons: Dictionary = {}
var hovered_passive: PassiveData = null

var focused_passive: PassiveData = null

var device: int = GameManager.active_joypad_id

var virtual_cursor: TextureRect
var cursor_layer: CanvasLayer

var normal_cursor_texture: Texture2D
var pressed_cursor_texture: Texture2D

var cursor_is_pressed: bool = false

func _ready() -> void:
	
	
	start_game()
	GameManager.input_mode_changed.connect(_on_input_mode_changed)

	bonuses_label.bbcode_enabled = true

	# Preparar cursor virtual
	setup_virtual_cursor()

	# Configurar botones
	unlock_button.pressed.connect(_on_unlock_pressed)
	start_button.pressed.connect(_on_start_pressed)

	all_button.pressed.connect(_on_all_filter_pressed)
	common_button.pressed.connect(_on_common_filter_pressed)
	rare_button.pressed.connect(_on_rare_filter_pressed)
	epic_button.pressed.connect(_on_epic_filter_pressed)
	legendary_button.pressed.connect(_on_legendary_filter_pressed)
	unique_button.pressed.connect(_on_unique_filter_pressed)

	build_grid()
	disable_focus_navigation()

	# Ahora sí, establecer el modo de entrada
	_on_input_mode_changed(GameManager.current_mode)

	if not characters.is_empty():
		preview_character(characters[0])
		confirm_character(characters[0])
		
func _process(delta: float) -> void:

	if not virtual_cursor_enabled:
		return

	if GameManager.active_joypad_id == -1:
		return

	var joypad_id := GameManager.active_joypad_id

	var stick := Vector2(
		Input.get_joy_axis(joypad_id, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(joypad_id, JOY_AXIS_LEFT_Y)
	)

	var strength := stick.length()

	if strength < cursor_deadzone:
		stick = Vector2.ZERO
	else:
		stick = stick.normalized() * minf(
			(strength - cursor_deadzone) / (1.0 - cursor_deadzone),
			1.0
		)

	if stick != Vector2.ZERO:

		virtual_cursor_position += stick * cursor_speed * delta

		var screen_size := get_viewport().get_visible_rect().size

		virtual_cursor_position.x = clampf(
			virtual_cursor_position.x,
			0.0,
			screen_size.x
		)

		virtual_cursor_position.y = clampf(
			virtual_cursor_position.y,
			0.0,
			screen_size.y
		)

		# Actualizar posición del cursor visual.
		update_virtual_cursor_position()


	# Cambiar textura solamente cuando cambia el estado.
	var is_pressed := Input.is_joy_button_pressed(
		GameManager.active_joypad_id,
		JOY_BUTTON_A
	)

	if cursor_is_pressed != is_pressed:

		cursor_is_pressed = is_pressed

		if cursor_is_pressed:
			virtual_cursor.texture = pressed_cursor_texture
		else:
			virtual_cursor.texture = normal_cursor_texture

	# Simular clic con A.
	if Input.is_action_just_pressed("ui_accept"):
		virtual_mouse_click()

func start_game() -> void:
	
	$Background2.visible = false
	$CharacterGrid.visible = false
	$DetailsPanel.visible = false
	$Background1.visible = false
		
func setup_virtual_cursor() -> void:
	normal_cursor_texture = resize_cursor(normal_cursor, Vector2i(64, 64))
	pressed_cursor_texture = resize_cursor(pressed_cursor, Vector2i(64, 64))

	cursor_layer = CanvasLayer.new()
	cursor_layer.layer = 100
	add_child(cursor_layer)

	virtual_cursor = TextureRect.new()
	virtual_cursor.texture = normal_cursor_texture
	virtual_cursor.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	virtual_cursor.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	virtual_cursor.size = Vector2(64, 64)
	virtual_cursor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	virtual_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE

	cursor_layer.add_child(virtual_cursor)
	virtual_cursor.visible = false
	
func disable_focus_navigation() -> void:

	# Personajes
	for slot in character_slots:
		slot.focus_mode = Control.FOCUS_NONE

	# Botones principales
	unlock_button.focus_mode = Control.FOCUS_NONE
	start_button.focus_mode = Control.FOCUS_NONE

	# Filtros
	all_button.focus_mode = Control.FOCUS_NONE
	common_button.focus_mode = Control.FOCUS_NONE
	rare_button.focus_mode = Control.FOCUS_NONE
	epic_button.focus_mode = Control.FOCUS_NONE
	legendary_button.focus_mode = Control.FOCUS_NONE
	unique_button.focus_mode = Control.FOCUS_NONE

	# Pasivas
	for data in passive_buttons.values():

		var button: TextureButton = data["button"]

		button.focus_mode = Control.FOCUS_NONE
		
func _on_input_mode_changed(new_mode: GameManager.InputMode) -> void:
	match new_mode:
		GameManager.InputMode.XBOX:
			virtual_cursor_enabled = true

			# Recuperar la posición actual del mouse.
			sync_cursor_position()

			Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)

			virtual_cursor.visible = true
			virtual_cursor.texture = normal_cursor_texture

		GameManager.InputMode.TOUCH:
			# Colocar el mouse donde estaba el cursor virtual.
			Input.warp_mouse(virtual_cursor_position)

			virtual_cursor_enabled = false
			virtual_cursor.visible = false

			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

			Input.set_custom_mouse_cursor(
				normal_cursor_texture,
				Input.CURSOR_ARROW,
				Vector2(24, 12)
			)
			
func update_virtual_cursor_position() -> void:

	if virtual_cursor == null:
		return

	virtual_cursor.position = virtual_cursor_position - Vector2(24, 12)
	
func set_cursor_texture(texture: Texture2D) -> void:

	if texture == null:
		return

	var small_cursor := resize_cursor(
		texture,
		Vector2i(64, 64)
	)


func virtual_mouse_click() -> void:

	var click := InputEventMouseButton.new()

	click.button_index = MOUSE_BUTTON_LEFT
	click.position = virtual_cursor_position
	click.global_position = virtual_cursor_position
	click.pressed = true

	Input.parse_input_event(click)

	# Liberar botón
	var release := click.duplicate() as InputEventMouseButton
	release.pressed = false

	Input.parse_input_event(release)
			
func resize_cursor(texture: Texture2D, new_size: Vector2i) -> ImageTexture:
	if texture == null:
		return null

	var original_image := texture.get_image()
	var original_size := original_image.get_size()

	var scale_factor := minf(
		float(new_size.x) / original_size.x,
		float(new_size.y) / original_size.y
	)

	var scaled_size := Vector2i(
		roundi(original_size.x * scale_factor),
		roundi(original_size.y * scale_factor)
	)

	original_image.resize(
		scaled_size.x,
		scaled_size.y,
		Image.INTERPOLATE_NEAREST
	)

	var final_image := Image.create(
		new_size.x,
		new_size.y,
		false,
		Image.FORMAT_RGBA8
	)

	final_image.fill(Color.TRANSPARENT)

	var offset := (new_size - scaled_size) / 2
	final_image.blit_rect(
		original_image,
		Rect2i(Vector2i.ZERO, scaled_size),
		offset
	)

	return ImageTexture.create_from_image(final_image)

	
func _on_all_filter_pressed() -> void:
	apply_rarity_filter(-1)


func _on_common_filter_pressed() -> void:
	apply_rarity_filter(ItemRarity.Rarity.COMMON)


func _on_rare_filter_pressed() -> void:
	apply_rarity_filter(ItemRarity.Rarity.RARE)


func _on_epic_filter_pressed() -> void:
	apply_rarity_filter(ItemRarity.Rarity.EPIC)


func _on_legendary_filter_pressed() -> void:
	apply_rarity_filter(ItemRarity.Rarity.LEGENDARY)


func _on_unique_filter_pressed() -> void:
	apply_rarity_filter(ItemRarity.Rarity.UNIQUE)
	
func apply_rarity_filter(rarity: int) -> void:
	for slot in character_slots:
		var character: CharacterData = slot.character_data

		if rarity == -1:
			slot.visible = true
		else:
			slot.visible = character.rarity == rarity


	
func build_grid() -> void:
	character_slots.clear()

	for child in character_grid.get_children():
		child.queue_free()

	for character_data in characters:
		var slot = character_slot_scene.instantiate()
		character_grid.add_child(slot)

		slot.setup(character_data)
		slot.focus_mode = Control.FOCUS_NONE

		slot.character_focused.connect(preview_character)
		slot.character_pressed.connect(confirm_character)

		character_slots.append(slot)
		
	
	
func set_initial_focus() -> void:
	if character_slots.is_empty():
		return

	var first_slot: Control = character_slots[0]
	first_slot.call_deferred("grab_focus")
	
func get_passive_button_list() -> Array[TextureButton]:
	var buttons: Array[TextureButton] = []

	for passive in passive_buttons.keys():
		var data: Dictionary = passive_buttons[passive]
		var button: TextureButton = data["button"]

		buttons.append(button)

	return buttons
	
func configure_focus_navigation() -> void:
	if character_slots.is_empty():
		return

	var passive_list: Array[TextureButton] = get_passive_button_list()

	# Todos los personajes reciben foco
	for slot in character_slots:
		if not slot.visible:
			continue

		slot.focus_mode = Control.FOCUS_ALL

	# Todas las pasivas reciben foco
	for button in passive_list:
		button.focus_mode = Control.FOCUS_ALL

	unlock_button.focus_mode = Control.FOCUS_ALL
	start_button.focus_mode = Control.FOCUS_ALL

	# ========================================
	# BOTÓN CENTRAL ACTUAL
	# ========================================

	var action_button: Control

	if unlock_button.visible:
		action_button = unlock_button
	else:
		action_button = start_button

	# Tomamos el personaje más cercano al lado derecho del grid
	var character_exit: Control = get_rightmost_character()

	if character_exit == null:
		return

	# PERSONAJES ↔ UNLOCK / JUGAR
	character_exit.focus_neighbor_right = action_button.get_path()
	action_button.focus_neighbor_left = character_exit.get_path()

	# ========================================
	# UNLOCK / JUGAR ↔ PASIVAS
	# ========================================

	if not passive_list.is_empty():
		var first_passive: TextureButton = passive_list[0]

		action_button.focus_neighbor_right = first_passive.get_path()
		first_passive.focus_neighbor_left = action_button.get_path()

		# Navegación horizontal explícita entre pasivas
		for i in range(passive_list.size()):
			var button: TextureButton = passive_list[i]

			if i > 0:
				button.focus_neighbor_left = passive_list[i - 1].get_path()

			if i < passive_list.size() - 1:
				button.focus_neighbor_right = passive_list[i + 1].get_path()
				
func get_rightmost_character() -> Control:
	var rightmost: Control = null

	for slot in character_slots:
		if not slot.visible:
			continue

		if rightmost == null:
			rightmost = slot
		elif slot.global_position.x > rightmost.global_position.x:
			rightmost = slot

	return rightmost

func confirm_character(character_data: CharacterData) -> void:
	if character_data == null:
		return

	selected_character = character_data

	update_selected_slot(character_data)

	var unlocked := GameManager.is_character_unlocked(character_data)

	unlock_button.visible = not unlocked
	start_button.disabled = not unlocked

	if not unlocked:
		buy_label.text = "COMPRAR"
		price_label.text = " " + str(character_data.unlock_cost)
		coin_icon.visible = true
		coin_icon.visible = not unlocked
	

	show_passives(character_data)
	
func preview_character(character_data: CharacterData) -> void:
	if character_data == null:
		return

	focused_character = character_data

	name_label.text = character_data.character_name
	type_label.text = get_character_type_name(character_data.character_type)
	description_label.text = character_data.description
	bonuses_label.parse_bbcode(get_bonus_text(character_data))

	update_character_stats(character_data)

	if character_data.preview_frames:
		preview.sprite_frames = character_data.preview_frames
		preview.scale = character_data.preview_scale
		preview.play("default")

#func configure_focus() -> void:
	#if character_slots.is_empty():
		#return
#
	#for slot in character_slots:
		#slot.focus_mode = Control.FOCUS_ALL
#
	#unlock_button.focus_mode = Control.FOCUS_ALL
	#start_button.focus_mode = Control.FOCUS_ALL
	#
	#var last_slot: Control = character_slots[character_slots.size() - 1]
#
	#last_slot.focus_neighbor_right = unlock_button.get_path()
	#unlock_button.focus_neighbor_left = last_slot.get_path()
	#
	#unlock_button.focus_neighbor_bottom = start_button.get_path()
	#start_button.focus_neighbor_top = unlock_button.get_path()
	
#func select_character(character_data: CharacterData) -> void:
	#selected_character = character_data
#
	#update_selected_slot(character_data)
#
	#name_label.text = character_data.character_name
	#type_label.text = get_character_type_name(character_data.character_type)
	#description_label.text = character_data.description
	#bonuses_label.parse_bbcode(get_bonus_text(character_data))
#
	#if character_data.preview_frames:
		#preview.sprite_frames = character_data.preview_frames
		#preview.scale = character_data.preview_scale
		#preview.play("default")
#
	#var unlocked := GameManager.is_character_unlocked(character_data)
#
	#unlock_button.visible = not unlocked
	#start_button.disabled = not unlocked
	#
	#show_passives(character_data)
	#if not character_data.possible_passives.is_empty():
		#selected_passive = character_data.possible_passives[0]
		#GameManager.select_passive(selected_passive)
	#
	#if not unlocked:
		#unlock_button.text = "Unlock " + str(character_data.unlock_cost)
		#
	#update_character_stats(character_data)
	
func update_character_stats(data: CharacterData) -> void:
	var health_multiplier: float = (
		1.0
		+ data.health_bonus_percent / 100.0
		- data.health_penalty_percent / 100.0
	)

	var shield_multiplier: float = (
		1.0
		+ data.shield_bonus_percent / 100.0
		- data.shield_penalty_percent / 100.0
	)


	var final_health: int = maxi(
		1,
		int(round(data.base_health * health_multiplier))
	)

	var final_shield: int = maxi(
		0,
		int(round(data.base_shield * shield_multiplier))
	)

	health_label.text = "♥  " + str(final_health)
	shield_label.text = "◆  " + str(final_shield)
		
func update_selected_slot(character_data: CharacterData) -> void:
	for slot in character_slots:
		if slot.character_data == character_data:
			slot.set_selected(true)
		else:
			slot.set_selected(false)


func _on_unlock_pressed() -> void:
	if selected_character == null:
		return

	var character_to_restore: CharacterData = selected_character

	var unlocked := GameManager.unlock_character(character_to_restore)

	if not unlocked:
		return

	show_character_unlock_popup(character_to_restore)
	$UnlockSound.play()

	build_grid()
	preview_character(character_to_restore)
	confirm_character(character_to_restore)

	call_deferred(
		"restore_character_focus",
		character_to_restore
	)
	
func show_character_unlock_popup(character: CharacterData) -> void:
	if character_unlock_popup_scene == null:
		return

	var popup := character_unlock_popup_scene.instantiate()

	add_child(popup)
	popup.setup(character)
	
func restore_character_focus(character_data: CharacterData) -> void:
	for slot in character_slots:
		if slot.character_data == character_data:
			slot.grab_focus()
			return

	if not character_slots.is_empty():
		character_slots[0].grab_focus()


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
	focused_passive = null
	for child in passive_container.get_children():
		child.queue_free()

	passive_buttons.clear()

	for passive in character_data.possible_passives:
		if passive == null:
			continue

		# Contenedor vertical:
		# icono arriba + nombre abajo
		var passive_box := VBoxContainer.new()
		passive_box.custom_minimum_size = Vector2(90, 75)
		passive_box.alignment = BoxContainer.ALIGNMENT_CENTER
		passive_container.add_child(passive_box)

		# Marco alrededor del icono
		var frame_panel := PanelContainer.new()
		frame_panel.custom_minimum_size = Vector2(44, 44)
		passive_box.add_child(frame_panel)

		# Botón
		var button := TextureButton.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(40, 40)
		button.texture_normal = passive.icon
		button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		button.ignore_texture_size = true

		frame_panel.add_child(button)
		
		button.focus_entered.connect(
			func():
				if InputManager.using_gamepad:
					focused_passive = passive
					update_passive_buttons()
		)

		button.focus_exited.connect(
			func():
				if focused_passive == passive:
					focused_passive = null

				update_passive_buttons()
		)

		# Nombre debajo
		var name_label := Label.new()
		name_label.text = passive.passive_name
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_label.custom_minimum_size.x = 90

		passive_box.add_child(name_label)

		# Guardamos tanto botón como marco
		passive_buttons[passive] = {
			"button": button,
			"frame": frame_panel,
			"label": name_label
		}

		button.pressed.connect(
			func():
				select_passive(passive)
		)
		
		button.mouse_entered.connect(
			func():
				_on_passive_hover(passive, true)
		)

		button.mouse_exited.connect(
			func():
				_on_passive_hover(passive, false)
		)

		button.focus_entered.connect(
			func():
				_on_passive_hover(passive, true)
		)

		button.focus_exited.connect(
			func():
				_on_passive_hover(passive, false)
		)

	if not character_data.possible_passives.is_empty():
		select_passive(character_data.possible_passives[0])
		
	

func _on_passive_hover(passive: PassiveData, hovering: bool) -> void:
	if hovering:
		hovered_passive = passive
	elif hovered_passive == passive:
		hovered_passive = null

	update_passive_buttons()
	
func select_passive(passive: PassiveData) -> void:
	if passive == null:
		return

	selected_passive = passive
	GameManager.select_passive(passive)

	passive_description_label.text = passive.description

	update_passive_buttons()
	
func update_passive_buttons() -> void:
	for passive in passive_buttons.keys():
		var data: Dictionary = passive_buttons[passive]

		var button: TextureButton = data["button"]
		var frame: PanelContainer = data["frame"]
		var label: Label = data["label"]

		if passive == selected_passive:
			apply_selected_passive_style(
				button,
				frame,
				label
			)

		elif passive == focused_passive:
			apply_focused_passive_style(
				button,
				frame,
				label
			)

		else:
			apply_normal_passive_style(
				button,
				frame,
				label
			)
			
func apply_focused_passive_style(
	button: TextureButton,
	frame: PanelContainer,
	label: Label
) -> void:
	var style := StyleBoxFlat.new()

	style.bg_color = Color("#211916")
	style.border_color = Color.WHITE
	style.set_border_width_all(2)

	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4

	frame.add_theme_stylebox_override(
		"panel",
		style
	)

	button.modulate = Color(1.08, 1.08, 1.08)
	label.modulate = Color.WHITE
			
func apply_hover_passive_style(
	button: TextureButton,
	frame: PanelContainer,
	label: Label
) -> void:
	var style := StyleBoxFlat.new()

	style.bg_color = Color("#261D19")
	style.border_color = Color("#F3E4C5")

	style.set_border_width_all(2)

	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4

	frame.add_theme_stylebox_override(
		"panel",
		style
	)

	button.modulate = Color(1.08, 1.08, 1.08)
	label.modulate = Color("#F3E4C5")
	
	
func apply_selected_passive_style(
	button: TextureButton,
	frame: PanelContainer,
	label: Label
) -> void:
	var style := StyleBoxFlat.new()

	style.bg_color = Color("#2B211B")
	style.border_color = Color("#E8B84D")

	style.set_border_width_all(3)

	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4

	frame.add_theme_stylebox_override(
		"panel",
		style
	)

	button.modulate = Color(1.15, 1.15, 1.15)
	label.modulate = Color("#F3D77A")
	
func apply_normal_passive_style(
	button: TextureButton,
	frame: PanelContainer,
	label: Label
) -> void:
	var style := StyleBoxFlat.new()

	style.bg_color = Color("#211916")
	style.border_color = Color("#5A4438")

	style.set_border_width_all(1)

	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4

	frame.add_theme_stylebox_override(
		"panel",
		style
	)

	button.modulate = Color.WHITE
	label.modulate = Color("#D8C8B7")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		print("CLIC DETECTADO EN PANTALLA")
	# Mouse físico: cambiar a TOUCH solamente si estamos usando el mando.
	if event is InputEventMouseMotion:
		if virtual_cursor_enabled:
			GameManager.set_input_mode(GameManager.InputMode.TOUCH)
		return

	if event is InputEventMouseButton:
		if virtual_cursor_enabled:
			GameManager.set_input_mode(GameManager.InputMode.TOUCH)
		return

	# Mando Xbox.
	if event is InputEventJoypadMotion:
		if event.device == GameManager.active_joypad_id:
			if absf(event.axis_value) > cursor_deadzone:
				GameManager.set_input_mode(GameManager.InputMode.XBOX)

	elif event is InputEventJoypadButton:
		if event.device == GameManager.active_joypad_id:
			GameManager.set_input_mode(GameManager.InputMode.XBOX)

func sync_cursor_position() -> void:
	var mouse_position := get_viewport().get_mouse_position()
	var screen_size := get_viewport().get_visible_rect().size

	virtual_cursor_position = mouse_position
	virtual_cursor_position.x = clampf(virtual_cursor_position.x, 0.0, screen_size.x)
	virtual_cursor_position.y = clampf(virtual_cursor_position.y, 0.0, screen_size.y)

	cursor_initialized = true
	update_virtual_cursor_position()


func _on_new_run_button_pressed() -> void:
	$NewRunButton.visible = false
	$Background2.visible = true
	$CharacterGrid.visible = true
	$DetailsPanel.visible = true
	$Background1.visible = true
	$CharacterSelectAnimation.play("FadeIn")


	
