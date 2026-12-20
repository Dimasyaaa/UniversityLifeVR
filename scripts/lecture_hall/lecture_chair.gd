extends Node3D
## Кресло использует общую группу interactable и подаёт запрос локальному контроллеру.

signal seat_requested(seat: Node3D)

@export var highlight_material: Material
@onready var anchor: Marker3D = $SeatAnchor
@onready var eye_target: Marker3D = $SeatEyeTarget
@onready var standing_point: Marker3D = $StandPoint
@onready var _seat_mesh: MeshInstance3D = $Seat/Mesh
@onready var _back_mesh: MeshInstance3D = $Backrest/Mesh
@onready var _hint: Label3D = $SeatHint

var _selection_enabled: bool = true
var _highlighted: bool = false


func set_selection_enabled(enabled: bool) -> void:
	_selection_enabled = enabled
	for body: StaticBody3D in [$Seat, $Backrest]:
		if enabled and not body.is_in_group("interactable"):
			body.add_to_group("interactable")
		elif not enabled and body.is_in_group("interactable"):
			body.remove_from_group("interactable")
	if not enabled:
		set_highlighted(false)


func is_access_allowed() -> bool:
	return _selection_enabled


func interact() -> void:
	if _selection_enabled:
		seat_requested.emit(self)


func set_highlighted(highlighted: bool) -> void:
	highlighted = highlighted and _selection_enabled
	if _highlighted != highlighted:
		_highlighted = highlighted
		_seat_mesh.material_overlay = highlight_material if highlighted else null
		_back_mesh.material_overlay = highlight_material if highlighted else null
		_hint.visible = highlighted
