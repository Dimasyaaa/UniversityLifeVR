extends Node3D
## Бесплатный электронный пропуск: контакт существующего смартфона, как в транспорте.
## Состояние турникета временное: при загрузке Spawn_Default проверка начинается заново.

const Player = preload("res://scripts/player/player.gd")

@export_range(0.08, 0.25, 0.01) var tap_distance: float = 0.16
@export_range(0.18, 0.4, 0.01) var release_distance: float = 0.23
@export_range(0.2, 3.0, 0.1) var open_duration: float = 0.65
@export_range(2.0, 15.0, 0.5) var hold_seconds: float = 7.0

@onready var _left: AnimatableBody3D = $LeftGate
@onready var _right: AnimatableBody3D = $RightGate
@onready var _sensor: Area3D = $PassageSensor
@onready var _tap_point: Marker3D = $TapPoint
@onready var _indicator: StandardMaterial3D = $Indicator.material_override as StandardMaterial3D
@onready var _status: Label3D = $Status
@onready var _success: AudioStreamPlayer3D = $Success

var _touching: bool = false
var _inside_known: bool = false
var _inside: bool = false
var _open_requested: bool = false
var _progress: float = 0.0
var _remaining: float = 0.0
var _entry_direction: bool = true


func _physics_process(delta: float) -> void:
	var player: Player = _get_player()
	if not _is_active(player):
		return
	var head: Vector3 = to_local(player.camera.global_position)
	if not _inside_known:
		_inside = head.z < -1.25
		_inside_known = true
	var occupied: bool = _sensor.overlaps_body(player) or (absf(head.x) < 1.0 and absf(head.z) < 1.12)
	var distance: float = _phone_distance(player)
	if distance > maxf(release_distance, tap_distance + 0.03):
		_touching = false
	elif distance <= tap_distance and not _touching and player.is_movement_enabled():
		_touching = true
		# Телефон должен быть открыт, а игрок — на входной стороне.
		if not _inside and head.z > 0.25 and head.z < 2.0 and not _open_requested and _progress <= 0.0:
			_begin_open(true)
			_success.play()
	# Выход из кампуса свободный; при следующем входе снова нужен телефон.
	if _inside and head.z < -0.25 and head.z > -1.20 and absf(head.x) < 1.0:
		if not _open_requested and _progress <= 0.0 and player.is_movement_enabled():
			_begin_open(false)
	if _open_requested:
		_progress = move_toward(_progress, 1.0, delta / open_duration)
		if _progress >= 1.0:
			var passed: bool = (head.z < -1.25 if _entry_direction else head.z > 1.25)
			if passed and not occupied:
				_inside = _entry_direction
				_open_requested = false
			elif not occupied and player.is_movement_enabled():
				_remaining -= delta
				if _remaining <= 0.0:
					_open_requested = false
	elif _progress > 0.0:
		if occupied:
			_open_requested = true
			_remaining = hold_seconds
		else:
			_progress = move_toward(_progress, 0.0, delta / open_duration)
			if _progress <= 0.0:
				_set_display(false)
	_left.position.x = lerpf(-0.35, -1.08, _progress)
	_right.position.x = lerpf(0.35, 1.08, _progress)


func _begin_open(entry: bool) -> void:
	_entry_direction = entry
	_open_requested = true
	_remaining = hold_seconds
	_set_display(true)


func _set_display(open: bool) -> void:
	var color: Color = Color(0.17, 0.85, 0.32) if open else Color(0.86, 0.16, 0.12)
	_indicator.albedo_color = color
	_indicator.emission = color
	_status.text = "ПРОХОД\nРАЗРЕШЁН" if open else "ПРИЛОЖИТЕ\nТЕЛЕФОН"


func _phone_distance(player: Player) -> float:
	var phone: Node3D = player.right_hand.get_node_or_null("Phone") as Node3D
	if not is_instance_valid(phone) or not phone.is_visible_in_tree():
		return INF
	var screen: XRToolsViewport2DIn3D = phone.get_node_or_null("Screen") as XRToolsViewport2DIn3D
	if not is_instance_valid(screen) or not screen.enabled:
		return INF
	return screen.global_position.distance_to(_tap_point.global_position)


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
