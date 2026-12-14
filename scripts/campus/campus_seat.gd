extends Node3D
## Одно место скамейки. Выбор идёт через общую группу interactable.

signal seat_requested(seat: Node3D)

@onready var passenger_anchor: Marker3D = $PassengerAnchor
@onready var passenger_eye_target: Marker3D = $PassengerEyeTarget
@onready var standing_point: Marker3D = $StandingPoint

var _selection_enabled: bool = true


func set_selection_enabled(enabled: bool) -> void:
	_selection_enabled = enabled


func is_access_allowed() -> bool:
	return _selection_enabled


func interact() -> void:
	if _selection_enabled:
		seat_requested.emit(self)
