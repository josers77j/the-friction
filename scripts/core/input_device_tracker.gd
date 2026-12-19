extends Node

enum DeviceType {
	KEYBOARD_MOUSE,
	GAMEPAD,
}

signal device_changed(device: int)

var current_device: int = DeviceType.KEYBOARD_MOUSE


func _input(event: InputEvent) -> void:
	var detected: int = current_device
	if event is InputEventJoypadButton and event.pressed:
		detected = DeviceType.GAMEPAD
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.25:
		detected = DeviceType.GAMEPAD
	elif event is InputEventKey and event.pressed:
		detected = DeviceType.KEYBOARD_MOUSE
	elif event is InputEventMouseButton and event.pressed:
		detected = DeviceType.KEYBOARD_MOUSE
	elif event is InputEventMouseMotion and event.relative.length_squared() > 4.0:
		detected = DeviceType.KEYBOARD_MOUSE

	if detected != current_device:
		current_device = detected
		device_changed.emit(current_device)
