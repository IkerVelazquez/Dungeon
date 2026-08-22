extends Node

var using_gamepad := false

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		set_gamepad_mode()

	elif event is InputEventJoypadMotion:
		if abs(event.axis_value) > 0.2:
			set_gamepad_mode()

	elif event is InputEventMouseMotion:
		set_mouse_mode()

	elif event is InputEventMouseButton:
		set_mouse_mode()


func set_gamepad_mode() -> void:
	if using_gamepad:
		return

	using_gamepad = true
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func set_mouse_mode() -> void:
	if not using_gamepad:
		return

	using_gamepad = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
