extends StaticBody3D

signal page_requested(direction: int)

@export var direction: int = 1


func set_available(available: bool) -> void:
	collision_layer = 1 if available else 0
	visible = available


func interact() -> void:
	if collision_layer != 0 and is_visible_in_tree():
		page_requested.emit(direction)
