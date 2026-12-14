extends Node3D
## Локальная зона отдыха: четыре места и одна кнопка вставания.

const Player = preload("res://scripts/player/player.gd")
const Seat = preload("res://scripts/campus/campus_seat.gd")

@export_range(0.45, 0.9, 0.05) var stand_prompt_distance: float = 0.65
@onready var _stand_screen: XRToolsViewport2DIn3D = $StandPrompt

var _seats: Array[Seat] = []
var _selected: Seat
var _player: Player
var _stand_action: Button
var _placement_pending: bool = false


func _ready() -> void:
	for node: Node in find_children("*", "Node3D", true, false):
		if node is Seat:
			var seat: Seat = node as Seat
			_seats.append(seat)
			seat.seat_requested.connect(_on_seat_requested)
	_stand_action = _stand_screen.get_scene_instance().get_node("Panel/Margin/Stand") as Button
	_stand_action.pressed.connect(_on_stand_requested)
	_refresh_prompt()


func _process(_delta: float) -> void:
	if is_instance_valid(_selected) and (not is_instance_valid(_player) or not _player.is_passenger_mode()):
		_selected = null
		_player = null
		_set_seat_selection(true)
	_refresh_prompt()


func _on_seat_requested(node: Node3D) -> void:
	var seat: Seat = node as Seat
	var player: Player = _get_player()
	if _placement_pending or is_instance_valid(_selected) or seat not in _seats:
		return
	if not _can_place(player) or player.is_passenger_mode():
		return
	if player.camera.global_position.distance_to(seat.passenger_eye_target.global_position) > 2.0:
		return
	_placement_pending = true
	# Телепорт внутри сцены выполняется вне обработки физических событий руки.
	_sit.call_deferred(seat, player)


func _sit(seat: Seat, player: Player) -> void:
	_placement_pending = false
	if not is_instance_valid(seat) or not _can_place(player) or player.is_passenger_mode():
		return
	if not player.enter_passenger_mode(seat.passenger_anchor, seat.passenger_eye_target):
		return
	_selected = seat
	_player = player
	_set_seat_selection(false)
	_stand_screen.global_transform = seat.passenger_eye_target.global_transform
	_stand_screen.global_position -= _stand_screen.global_basis.z * stand_prompt_distance
	_stand_screen.global_position.y -= 0.16
	_refresh_prompt()


func _on_stand_requested() -> void:
	if _placement_pending or not is_instance_valid(_selected) or not _can_place(_player):
		return
	if not _player.is_passenger_mode():
		return
	_placement_pending = true
	_stand.call_deferred()


func _stand() -> void:
	_placement_pending = false
	if not is_instance_valid(_selected) or not _can_place(_player) or not _player.is_passenger_mode():
		return
	if not _standing_point_clear(_player, _selected.standing_point):
		var main: Node = get_tree().current_scene
		if is_instance_valid(main):
			var notifications: Node = main.get_node_or_null("Notifications")
			if is_instance_valid(notifications):
				notifications.call("show_message", "Кампус", "Место перед скамейкой занято.")
		return
	if _player.place_at_spawn(_selected.standing_point):
		_selected = null
		_player = null
		_set_seat_selection(true)
	_refresh_prompt()


func _standing_point_clear(player: Player, marker: Marker3D) -> bool:
	# Проверяем свободное пространство под стоящую капсулу, а не сидячую.
	var capsule: CapsuleShape3D = player.body_collision.shape.duplicate() as CapsuleShape3D
	capsule.height = maxf(capsule.radius * 2.0, player.eye_height + 0.15)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, marker.global_position + Vector3.UP * (capsule.height * 0.5 + 0.03))
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _set_seat_selection(enabled: bool) -> void:
	for seat: Seat in _seats:
		seat.set_selection_enabled(enabled)


func _refresh_prompt() -> void:
	var available: bool = (
		is_instance_valid(_selected) and is_instance_valid(_player)
		and _player.is_passenger_mode() and _can_place(_player)
		and not _placement_pending
	)
	if _stand_screen.visible != available:
		_stand_screen.visible = available
	if _stand_screen.enabled != available:
		_stand_screen.enabled = available
	_stand_action.disabled = not available


func _can_place(player: Player) -> bool:
	var location: Node3D = SceneManager.get_current_location()
	return (
		is_instance_valid(player) and player.is_movement_enabled()
		and is_instance_valid(location) and location.is_ancestor_of(self)
		and not SceneManager.is_transitioning() and not SaveManager.is_loading()
	)


func _get_player() -> Player:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera is XRCamera3D:
		return null
	return camera.get_parent().get_parent() as Player
