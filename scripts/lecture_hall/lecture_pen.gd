extends RigidBody3D
## Использует протокол общего VRGrab. После отпускания ручка возвращается на парту.

@onready var _tip: Marker3D = $Tip
@onready var _notebook: Node3D = get_parent()

var _dock: Transform3D
var _hold_target: Node3D
var _available: bool = false


func _ready() -> void:
	_dock = transform


func set_available(available: bool) -> void:
	_available = available
	if not available and has_meta("grabbed_by"):
		var grabber: Node = get_meta("grabbed_by")
		if is_instance_valid(grabber):
			grabber.call("_drop")
	_reset_to_dock()


func begin_hold(target: Node3D) -> void:
	_hold_target = target
	collision_layer = 0
	global_transform = target.global_transform


func end_hold() -> void:
	_hold_target = null
	_notebook.call("end_stroke")
	_reset_to_dock()


func try_use(_camera: Camera3D) -> bool:
	# Пока ручка в руке, нажатие триггера управляет чернилами.
	return true


func update_hold(_camera: Camera3D, writing: bool, _delta: float) -> bool:
	if not is_instance_valid(_hold_target):
		return false
	global_transform = _hold_target.global_transform
	if writing:
		_notebook.call("write_tip", _tip.global_position)
	else:
		_notebook.call("end_stroke")
	return false


func _reset_to_dock() -> void:
	transform = _dock
	collision_layer = 1 if _available else 0
