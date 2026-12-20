extends Node3D
## Локальная посадка в аудитории. Игрок, XR-отслеживание и переходы остаются общими.

const Player = preload("res://scripts/player/player.gd")
const Chair = preload("res://scripts/lecture_hall/lecture_chair.gd")

signal seat_occupied(seat: Node3D)
signal seat_vacated(seat: Node3D)

@export_range(0.5, 2.0, 0.05) var interaction_distance: float = 1.35
@onready var _stand_screen: XRToolsViewport2DIn3D = $StandPrompt

var _chairs: Array[Chair] = []
var _focused: Chair
var _current: Chair
var _player: Player
var _stand_button: Button
var _pending: bool = false
var _focus_elapsed: float = 0.0
var _shared_passenger: bool = false
var _legacy_active: bool = false
var _legacy_height_offset: float = 0.0
var _legacy_layer: int
var _legacy_mask: int
var _legacy_physics: bool


func _ready() -> void:
	for node: Node in get_parent().find_children("*", "Node3D", true, false):
		if node is Chair:
			var chair: Chair = node as Chair
			_chairs.append(chair)
			chair.seat_requested.connect(_request_sit)
	_stand_button = _stand_screen.get_scene_instance().get_node("Panel/Stand") as Button
	_stand_button.pressed.connect(_request_stand)
	SceneManager.location_unloading.connect(_on_location_unloading)
	_refresh_prompt()


func get_occupied_seat() -> Node3D:
	return _current


func is_seated() -> bool:
	return is_instance_valid(_current) and is_instance_valid(_player)


func _process(delta: float) -> void:
	if is_seated() and _shared_passenger and not bool(_player.call("is_passenger_mode")):
		_clear_seat()
	_refresh_prompt()
	_focus_elapsed += delta
	if _focus_elapsed >= 0.1:
		_focus_elapsed = 0.0
		_refresh_focus()


func _refresh_focus() -> void:
	var player: Player = _get_player()
	var best: Chair
	if not _pending and not is_seated() and _can_place(player):
		best = _hand_target(player)
		if not is_instance_valid(best):
			best = _look_target(player)
	if _focused != best:
		if is_instance_valid(_focused):
			_focused.set_highlighted(false)
		_focused = best
		if is_instance_valid(_focused):
			_focused.set_highlighted(true)


func _hand_target(player: Player) -> Chair:
	var best: Chair
	var distance: float = INF
	for hand: XRController3D in [player.left_hand, player.right_hand]:
		var area: Area3D = hand.get_node("VRGrab/GrabArea") as Area3D
		for body: Node3D in area.get_overlapping_bodies():
			var chair: Chair = body.get_parent() as Chair
			if not is_instance_valid(chair) or not _is_near(player, chair):
				continue
			var d: float = hand.global_position.distance_squared_to(body.global_position)
			if d < distance:
				distance = d
				best = chair
	return best


func _look_target(player: Player) -> Chair:
	var forward: Vector3 = -player.camera.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.001:
		return null
	forward = forward.normalized()
	var best: Chair
	var best_score: float = -INF
	for chair: Chair in _chairs:
		if not _is_near(player, chair):
			continue
		var direction: Vector3 = chair.global_position - player.camera.global_position
		direction.y = 0.0
		var distance: float = direction.length()
		var facing: float = 1.0 if distance < 0.001 else forward.dot(direction / distance)
		if facing < 0.15:
			continue
		var score: float = facing - distance * 0.45
		if score > best_score:
			best_score = score
			best = chair
	return best


func _is_near(player: Player, chair: Chair) -> bool:
	if chair not in _chairs:
		return false
	var offset: Vector3 = chair.anchor.global_position - player.global_position
	if absf(offset.y) > 0.35:
		return false
	offset = chair.anchor.global_position - player.camera.global_position
	offset.y = 0.0
	return offset.length() <= interaction_distance


func _request_sit(node: Node3D) -> void:
	var chair: Chair = node as Chair
	var player: Player = _get_player()
	if _pending or is_seated() or not is_instance_valid(chair):
		return
	if not _can_place(player) or not _is_near(player, chair):
		return
	_pending = true
	_sit.call_deferred(chair, player)


func _sit(chair: Chair, player: Player) -> void:
	_pending = false
	if is_seated() or not is_instance_valid(chair) or not _can_place(player) or not _is_near(player, chair):
		return
	# В объединённой архитектуре используется штатный пассажирский режим.
	# В исходном модуле 7 его нет: локальная совместимая посадка не меняет Player Prefab.
	_shared_passenger = player.has_method("enter_passenger_mode") and player.has_method("is_passenger_mode")
	if _shared_passenger:
		if not bool(player.call("enter_passenger_mode", chair.anchor, chair.eye_target)):
			return
	elif not _enter_legacy_seat(player, chair):
		return
	_player = player
	_current = chair
	for item: Chair in _chairs:
		item.set_selection_enabled(false)
	_focused = null
	_stand_screen.global_transform = chair.eye_target.global_transform
	_stand_screen.global_position += chair.eye_target.global_basis * Vector3(0.53, -0.10, -0.83)
	_stand_button.text = "Встать"
	_refresh_prompt()
	seat_occupied.emit(chair)


func _enter_legacy_seat(player: Player, chair: Chair) -> bool:
	if not player.place_at_spawn(chair.anchor):
		return false
	player.release_held_objects()
	_legacy_layer = player.collision_layer
	_legacy_mask = player.collision_mask
	_legacy_physics = player.is_physics_processing()
	var adjustment: Vector3 = chair.eye_target.global_position - player.camera.global_position
	player.global_position += Vector3(adjustment.x, 0, adjustment.z)
	_legacy_height_offset = adjustment.y
	player.xr_origin.position.y += _legacy_height_offset
	# Останавливаем только физическое перемещение тела, не обработку рук или XR.
	player.velocity = Vector3.ZERO
	player.collision_layer = 0
	player.collision_mask = 0
	player.set_physics_process(false)
	player.reset_physics_interpolation()
	_legacy_active = true
	return true


func _request_stand() -> void:
	if _pending or not is_seated() or not _can_place(_player):
		return
	_pending = true
	_stand.call_deferred()


func _stand() -> void:
	_pending = false
	if not is_seated() or not _can_place(_player):
		return
	if not _standing_point_clear(_player, _current.standing_point):
		_stand_button.text = "Место занято"
		return
	if not _player.place_at_spawn(_current.standing_point):
		return
	_restore_legacy()
	_clear_seat()


func _standing_point_clear(player: Player, marker: Marker3D) -> bool:
	var capsule: CapsuleShape3D = player.body_collision.shape.duplicate() as CapsuleShape3D
	var standing_height: float = player.to_local(player.camera.global_position).y
	if _legacy_active:
		standing_height -= _legacy_height_offset
	capsule.height = maxf(capsule.radius * 2.0, maxf(player.eye_height, standing_height) + 0.15)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, marker.global_position + Vector3.UP * (capsule.height * 0.5 + 0.025))
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _restore_legacy() -> void:
	if not _legacy_active:
		return
	if is_instance_valid(_player):
		_player.xr_origin.position.y -= _legacy_height_offset
		_player.collision_layer = _legacy_layer
		_player.collision_mask = _legacy_mask
		_player.velocity = Vector3.ZERO
		_player.set_physics_process(_legacy_physics)
		_player.reset_physics_interpolation()
	_legacy_active = false
	_legacy_height_offset = 0.0


func _clear_seat() -> void:
	var former: Chair = _current
	_current = null
	_player = null
	_shared_passenger = false
	for chair: Chair in _chairs:
		if is_instance_valid(chair):
			chair.set_selection_enabled(true)
	_refresh_prompt()
	if is_instance_valid(former):
		seat_vacated.emit(former)


func _refresh_prompt() -> void:
	if not is_instance_valid(_stand_button):
		return
	var enabled: bool = is_seated() and not _pending and _can_place(_player)
	_stand_button.disabled = not enabled
	if _stand_screen.enabled != enabled:
		_stand_screen.enabled = enabled
	_stand_screen.visible = enabled


func _get_player() -> Player:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not camera is XRCamera3D:
		return null
	return camera.get_parent().get_parent() as Player


func _can_place(player: Player) -> bool:
	return is_instance_valid(player) and player.is_movement_enabled() \
		and SceneManager.get_current_location() == get_parent() \
		and not SceneManager.is_transitioning() and not SaveManager.is_loading()


func _on_location_unloading(_location_id: StringName) -> void:
	if is_seated():
		_restore_legacy()
		_clear_seat()


func _exit_tree() -> void:
	_restore_legacy()
