extends "res://scripts/objects/grabbable.gd"
## Стакан можно взять после наполнения и выпить у лица по триггеру.

var _filled: bool = false

@onready var _water: MeshInstance3D = $Water


func fill() -> void:
	_filled = true
	_water.show()
	add_to_group("grabbable")


func try_use(camera: Camera3D) -> bool:
	if not _filled or not is_instance_valid(hold_target):
		return false
	var mouth: Vector3 = camera.to_global(Vector3(0, -0.13, -0.08))
	if global_position.distance_to(mouth) > 0.24:
		return false
	_filled = false
	_water.hide()
	var main: Node = get_tree().current_scene
	if is_instance_valid(main):
		var notifications: Node = main.get_node_or_null("Notifications")
		if is_instance_valid(notifications):
			notifications.call("show_message", "Кулер", "Вы выпили стакан воды.")
	queue_free()
	return true
