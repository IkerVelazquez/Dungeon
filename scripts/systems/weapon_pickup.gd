extends Area2D

@export var weapon_data: WeaponData
@export var pickup_delay := 0.0
@export var prompt_text := "Presiona E para recoger"

@export var pickup_icon_size := Vector2(32, 32)

@onready var sprite: Sprite2D = $Sprite2D
@onready var prompt_label: Label = $PromptLabel
@onready var glow: Node = get_node_or_null("Glow")


var player_in_range: Node2D = null
var is_picked_up := false
var can_be_picked := true


func _ready() -> void:
	update_visual()

	prompt_label.text = prompt_text
	prompt_label.visible = false

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	if pickup_delay > 0.0:
		can_be_picked = false
		await get_tree().create_timer(pickup_delay).timeout
		can_be_picked = true


func _process(_delta: float) -> void:
	if is_picked_up:
		return

	if player_in_range == null:
		return

	if not can_be_picked:
		return

	if Input.is_action_just_pressed("interact"):
		pickup_weapon(player_in_range)


func set_weapon_data(data: WeaponData) -> void:
	weapon_data = data

	if is_node_ready():
		update_visual()


func set_pickup_delay(time: float) -> void:
	pickup_delay = time
	can_be_picked = false

	if prompt_label:
		prompt_label.visible = false

	await get_tree().create_timer(time).timeout

	can_be_picked = true

	if player_in_range and prompt_label:
		prompt_label.visible = true


func update_visual() -> void:
	if not is_node_ready():
		return

	if weapon_data == null:
		return

	if sprite and weapon_data.icon:
		sprite.texture = weapon_data.icon
		fit_pickup_icon()

	apply_rarity_glow(weapon_data.rarity)


func apply_rarity_glow(rarity: ItemRarity.Rarity) -> void:
	if glow == null:
		return

	var color := ItemRarity.get_color(rarity)

	if glow is PointLight2D:
		glow.color = color
	elif glow is Sprite2D:
		glow.modulate = Color(color.r, color.g, color.b, 0.65)
	elif glow is CanvasItem:
		glow.modulate = color


func pickup_weapon(player: Node2D) -> void:
	if is_picked_up:
		return

	if player == null:
		return

	if weapon_data == null:
		return

	if not player.has_method("pickup_weapon"):
		return

	is_picked_up = true

	if prompt_label:
		prompt_label.visible = false

	set_deferred("monitoring", false)

	call_deferred("_finish_pickup", player)


func _finish_pickup(player: Node2D) -> void:
	if not is_instance_valid(player):
		is_picked_up = false
		set_deferred("monitoring", true)
		return

	player.pickup_weapon(weapon_data)

	GameManager.notify_loot_collected(
		weapon_data.weapon_name,
		weapon_data.rarity
	)

	queue_free()


func _on_body_entered(body: Node2D) -> void:
	if is_picked_up:
		return

	if not body.is_in_group("player"):
		return

	player_in_range = body

	if can_be_picked and prompt_label:
		prompt_label.visible = true


func _on_body_exited(body: Node2D) -> void:
	if body == player_in_range:
		player_in_range = null

		if prompt_label:
			prompt_label.visible = false

func fit_pickup_icon() -> void:
	if sprite == null or sprite.texture == null:
		return

	var texture_size := sprite.texture.get_size()

	if texture_size.x <= 0 or texture_size.y <= 0:
		return

	var scale_factor: float = min(
		pickup_icon_size.x / texture_size.x,
		pickup_icon_size.y / texture_size.y
	)

	sprite.scale = Vector2.ONE * scale_factor
