extends Button

@export var common_frame: Texture2D
@export var rare_frame: Texture2D
@export var epic_frame: Texture2D
@export var legendary_frame: Texture2D
@export var unique_frame: Texture2D

@export var source_size := Vector2(64, 64)
@export var slot_size := Vector2(25, 25)

@export var press_sound: AudioStream
@export var selected_scale := Vector2(1.15, 1.15)
@export var normal_scale := Vector2.ONE

@export var select_sound : AudioStream

@export var border_offset := Vector2(0, -8)

@onready var visual_root: Control = $VisualRoot
@onready var frame: TextureRect = $VisualRoot/Frame
@onready var character_icon: TextureRect = $VisualRoot/Icon
@onready var lock_overlay: ColorRect = $VisualRoot/LockOverlay
@onready var cost_label: Label = $VisualRoot/CostLabel
@onready var focus_border: Panel = $VisualRoot/FocusBorder

var character_data: CharacterData
var is_selected := false
var is_focused := false

var last_input_was_mouse_or_gamepad := false

signal character_pressed(character_data: CharacterData)
signal character_focused(character_data: CharacterData)


func _ready() -> void:
	apply_layout()

	focus_entered.connect(_on_focus_entered)
	focus_exited.connect(_on_focus_exited)

	
func _on_focus_entered() -> void:
	if InputManager.using_gamepad:
		is_focused = true
		update_visual_state()

		if press_sound:
			AudioManager.play_sfx(press_sound)

		character_focused.emit(character_data)


func _on_focus_exited() -> void:
	is_focused = false
	update_visual_state()

	
func apply_selected_border() -> void:
	var style := StyleBoxFlat.new()

	style.bg_color = Color.TRANSPARENT
	style.border_color = Color("#E8B84D")
	style.set_border_width_all(3)

	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_left = 3
	style.corner_radius_bottom_right = 3

	focus_border.add_theme_stylebox_override("panel", style)
	
func apply_focus_border() -> void:
	var style := StyleBoxFlat.new()

	style.bg_color = Color.TRANSPARENT
	style.border_color = Color("#FFFFFF")
	style.set_border_width_all(2)

	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4

	focus_border.add_theme_stylebox_override("panel", style)
	
	
func apply_normal_border() -> void:
	var style := StyleBoxFlat.new()

	style.bg_color = Color.TRANSPARENT
	style.border_color = Color.TRANSPARENT
	style.set_border_width_all(0)

	focus_border.add_theme_stylebox_override("panel", style)

func setup(data: CharacterData) -> void:
	character_data = data
	apply_layout()

	var unlocked := GameManager.is_character_unlocked(character_data)

	frame.texture = get_frame_for_rarity(character_data.rarity)

	if unlocked:
		character_icon.texture = character_data.icon
	else:
		if character_data.locked_icon:
			character_icon.texture = character_data.locked_icon
		else:
			character_icon.texture = character_data.icon

	character_icon.modulate = Color.WHITE

	lock_overlay.visible = not unlocked
	cost_label.visible = not unlocked

	if not unlocked:
		cost_label.text = str("?")
	else:
		cost_label.text = ""


func apply_layout() -> void:
	custom_minimum_size = slot_size
	size = slot_size
	clip_contents = false

	visual_root.position = Vector2.ZERO
	visual_root.size = source_size
	visual_root.scale = slot_size / source_size
	visual_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	frame.position = Vector2.ZERO
	frame.size = source_size
	frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	focus_border.position = border_offset
	focus_border.size = source_size
	focus_border.mouse_filter = Control.MOUSE_FILTER_IGNORE

	character_icon.position = Vector2.ZERO
	character_icon.size = source_size
	character_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	character_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE

	lock_overlay.position = Vector2.ZERO
	lock_overlay.size = source_size
	lock_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE

	cost_label.position = Vector2.ZERO
	cost_label.size = source_size
	cost_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

func update_visual_state() -> void:
	if is_selected:
		apply_selected_border()
	elif is_focused:
		apply_focus_border()
	else:
		apply_normal_border()
		
func get_frame_for_rarity(rarity: ItemRarity.Rarity) -> Texture2D:
	match rarity:
		ItemRarity.Rarity.COMMON:
			return common_frame
		ItemRarity.Rarity.RARE:
			return rare_frame
		ItemRarity.Rarity.EPIC:
			return epic_frame
		ItemRarity.Rarity.LEGENDARY:
			return legendary_frame
		ItemRarity.Rarity.UNIQUE:
			return unique_frame

	return common_frame


func _pressed() -> void:
	if not last_input_was_mouse_or_gamepad:
		return

	if select_sound:
		AudioManager.play_sfx(select_sound)

	if not InputManager.using_gamepad:
		character_focused.emit(character_data)

	character_pressed.emit(character_data)
	
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			last_input_was_mouse_or_gamepad = true

	elif event is InputEventJoypadButton:
		if event.pressed:
			last_input_was_mouse_or_gamepad = true

	elif event is InputEventKey:
		if event.pressed:
			last_input_was_mouse_or_gamepad = false
	
func set_selected(value: bool) -> void:
	is_selected = value

	if is_selected:
		play_selected_style()
	else:
		play_normal_style()

	update_visual_state()

func play_selected_style() -> void:
	var tween := create_tween()
	tween.tween_property(
		visual_root,
		"scale",
		(slot_size / source_size) * selected_scale,
		0.08
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	modulate = Color(1.15, 1.15, 1.15)


func play_normal_style() -> void:
	var tween := create_tween()
	tween.tween_property(
		visual_root,
		"scale",
		slot_size / source_size,
		0.08
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	modulate = Color.WHITE
