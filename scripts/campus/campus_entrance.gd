extends Node3D
## Раздвижная входная дверь. Использует общий VRGrab (interact).

const Player = preload("res://scripts/player/player.gd")

@export_range(0.2, 3.0, 0.1) var open_duration: float = 0.8
@export_range(1.0, 15.0, 0.5) var hold_seconds: float = 5.0

@onready var _left: AnimatableBody3D = $LeftLeaf
@onready var _right: AnimatableBody3D = $RightLeaf
@onready var _sensor: Area3D = $PassageSensor

var _progress: float = 0.0
var _open_requested: bool = false
var _remaining: float = 0.0


func interact() -> void:
	var player: Player = _get_player()
	if not _is_active(player) or not player.is_movement_enabled():
		return
	_open_requested = true
	_remaining = hold_seconds


func _physics_process(delta: float) -> void:
	var player: Player = _get_player()
	if not _is_active(player):
		return
	var occupied: bool = _passage_occupied(player)
	if _open_requested:
		_progress = move_toward(_progress, 1.0, delta / open_duration)
		if _progress >= 1.0 and not occupied:
			_remaining -= delta
			if _remaining <= 0.0:
				_open_requested = false
	elif _progress > 0.0:
		if occupied:
			_open_requested = true
			_remaining = hold_seconds
		else:
			_progress = move_toward(_progress, 0.0, delta / open_duration)
	_left.position.x = lerpf(-0.4, -1.22, _progress)
	_right.position.x = lerpf(0.4, 1.22, _progress)


func _passage_occupied(player: Player) -> bool:
	var head: Vector3 = to_local(player.camera.global_position)
	return _sensor.overlaps_body(player) or (absf(head.x) < 1.1 and absf(head.z) < 0.95)


func _get_player() -> Player:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera is XRCamera3D:
		return null
	return camera.get_parent().get_parent() as Player


func _is_active(player: Player) -> bool:
	var location: Node3D = SceneManager.get_current_location()
	return (
		is_instance_valid(player) and is_instance_valid(location)
		and location.is_ancestor_of(self) and not SceneManager.is_transitioning()
		and not SaveManager.is_loading()
	)
