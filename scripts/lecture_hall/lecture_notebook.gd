extends Node3D
## Конспект игрока. Перемещается к выбранному креслу и хранит листы до выхода из зала.

const PageTab = preload("res://scripts/lecture_hall/lecture_page_tab.gd")
const PAGE_SIZE := Vector2(0.30, 0.225)
const PIXEL_SIZE := Vector2i(512, 384)
const INK := Color("#233c68")
const PAGE_LIMIT := 12

@onready var _book: StaticBody3D = $Book
@onready var _cover_hinge: Node3D = $Book/CoverHinge
@onready var _page_hinge: Node3D = $Book/PageHinge
@onready var _page: MeshInstance3D = $Book/PageHinge/Page
@onready var _page_number: Label3D = $Book/PageControls/PageNumber
@onready var _previous_tab: PageTab = $Book/PageControls/Previous
@onready var _next_tab: PageTab = $Book/PageControls/Next
@onready var _pen: RigidBody3D = $Pen
@onready var _seat_controller: Node = $"../Seating"

var _paper: Image
var _pages: Array[Image] = []
var _page_index: int = 0
var _texture: ImageTexture
var _last_point := Vector2i(-1, -1)
var _open: bool = false
var _active: bool = false
var _cover_tween: Tween
var _page_tween: Tween


func _ready() -> void:
	_paper = _create_sheet()
	_pages.append(_paper)
	_texture = ImageTexture.create_from_image(_paper)
	var material := StandardMaterial3D.new()
	material.albedo_texture = _texture
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_page.material_override = material
	_previous_tab.page_requested.connect(_turn_page)
	_next_tab.page_requested.connect(_turn_page)
	_show_page_controls(false)
	_seat_controller.seat_occupied.connect(_on_seat_occupied)
	_seat_controller.seat_vacated.connect(_on_seat_vacated)


func _create_sheet() -> Image:
	var paper := Image.create(PIXEL_SIZE.x, PIXEL_SIZE.y, false, Image.FORMAT_RGB8)
	paper.fill(Color("#fff9e9"))
	for row: int in range(36, PIXEL_SIZE.y, 25):
		paper.fill_rect(Rect2i(0, row, PIXEL_SIZE.x, 1), Color("#b4c9d9"))
	paper.fill_rect(Rect2i(40, 0, 1, PIXEL_SIZE.y), Color("#dcaaa5"))
	return paper


func _on_seat_occupied(chair: Node3D) -> void:
	var anchor: Marker3D = chair.get_node("SeatAnchor")
	global_transform = anchor.global_transform
	global_position += anchor.global_basis * Vector3(0, 0.782, -0.38)
	_active = true
	visible = true
	_book.collision_layer = 1
	_pen.call("set_available", true)


func _on_seat_vacated(_chair: Node3D) -> void:
	_active = false
	_set_open(false, false)
	_pen.call("set_available", false)
	_book.collision_layer = 0
	hide()


func interact() -> void:
	if _active:
		_set_open(not _open)


func _set_open(open: bool, animate: bool = true) -> void:
	_open = open
	_page.visible = open
	end_stroke()
	_show_page_controls(false)
	if _cover_tween != null:
		_cover_tween.kill()
	if _page_tween != null:
		_page_tween.kill()
	_page_hinge.rotation.z = 0.0
	var angle: float = PI if open else 0.0
	if animate:
		_cover_tween = create_tween()
		_cover_tween.tween_property(_cover_hinge, "rotation:z", angle, 0.23).set_trans(Tween.TRANS_SINE)
		_cover_tween.tween_callback(_show_page_controls.bind(open))
	else:
		_cover_hinge.rotation.z = angle
		_show_page_controls(open)


func _show_page_controls(show_controls: bool) -> void:
	_page_number.visible = show_controls
	_page_number.text = "Лист %d" % (_page_index + 1)
	_previous_tab.set_available(show_controls and _page_index > 0)
	_next_tab.set_available(show_controls and _page_index < PAGE_LIMIT - 1)


func _turn_page(direction: int) -> void:
	if not _active or not _open or (_page_tween != null and _page_tween.is_running()):
		return
	var target: int = _page_index + direction
	if target < 0 or target >= PAGE_LIMIT:
		return
	end_stroke()
	_page_tween = create_tween().set_trans(Tween.TRANS_SINE)
	_page_tween.tween_property(_page_hinge, "rotation:z", PI * 0.48, 0.12)
	_page_tween.tween_callback(_select_page.bind(target))
	_page_tween.tween_property(_page_hinge, "rotation:z", 0.0, 0.14)


func _select_page(index: int) -> void:
	if index == _pages.size():
		_pages.append(_create_sheet())
	_page_index = index
	_paper = _pages[index]
	_texture.update(_paper)
	_show_page_controls(true)


func end_stroke() -> void:
	_last_point = Vector2i(-1, -1)


func write_tip(world_tip: Vector3) -> void:
	var point := _page.to_local(world_tip)
	var half := PAGE_SIZE * 0.5
	# QuadMesh использует локальную плоскость XY. Z — расстояние от пера до листа.
	if not _active or not _open or (_page_tween != null and _page_tween.is_running()) \
		or absf(point.z) > 0.026 \
		or absf(point.x) >= half.x or absf(point.y) >= half.y:
		end_stroke()
		return
	var uv := Vector2(point.x / PAGE_SIZE.x + 0.5, 0.5 - point.y / PAGE_SIZE.y)
	var pixel := Vector2i(uv * Vector2(PIXEL_SIZE)).clamp(Vector2i(2, 2), PIXEL_SIZE - Vector2i(3, 3))
	if pixel == _last_point:
		return
	var from := _last_point
	if from.x < 0 or from.distance_to(pixel) > 90.0:
		from = pixel
	var steps := maxi(1, ceili(from.distance_to(pixel)))
	for step: int in range(steps + 1):
		var stamp := Vector2i(Vector2(from).lerp(Vector2(pixel), float(step) / steps))
		_paper.fill_rect(Rect2i(stamp - Vector2i(2, 2), Vector2i(5, 5)), INK)
	_last_point = pixel
	_texture.update(_paper)
