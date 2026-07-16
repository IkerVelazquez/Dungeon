extends Camera2D

@export var target: Node2D
@export var follow_speed := 5.0
@export var offset_custom := Vector2.ZERO

var shake_intensity := 0.0
var shake_decay := 8.0

var base_offset := Vector2.ZERO

func _ready():
	make_current()
	GameManager.current_camera = self
	base_offset = offset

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
