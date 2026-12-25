class_name WaypointMarker
extends Control
## Marcador do objetivo na tela: fica sobre o alvo e, se ele está fora da câmera,
## encosta na borda apontando o lado certo.

const MARGIN := Vector2(70, 90)
const COLOR := Color("ffd35a")

## Alvo no mundo. Vector3.INF = escondido.
var target := Vector3.INF
var player: Node3D
var _label: Label
var _angle := PI / 2.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label = UiStyle.label("", 18, COLOR)
	_label.position = Vector2(-60, 16)
	_label.custom_minimum_size = Vector2(120, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	visible = target != Vector3.INF and camera != null and player != null
	if not visible:
		return
	var distance := Vector2(target.x - player.global_position.x, target.z - player.global_position.z).length()
	visible = distance > 2.5  # Já chegou: não atrapalha.
	_label.text = "%d m" % roundi(distance)
	var screen := get_viewport_rect().size
	var center := screen * 0.5
	var point := target + Vector3(0, 2.0, 0)
	var spot := camera.unproject_position(point)
	var behind := camera.is_position_behind(point)
	if behind:
		spot = center * 2.0 - spot
		spot.y = screen.y  # Atrás da câmera: embaixo da tela.
	var inside := Rect2(MARGIN, screen - MARGIN * 2.0)
	if not behind and inside.has_point(spot):
		_angle = PI / 2.0
	else:
		_angle = (spot - center).angle()
		spot = spot.clamp(inside.position, inside.end)
	position = spot
	queue_redraw()


func _draw() -> void:
	var tip := Vector2.from_angle(_angle)
	var side := tip.orthogonal()
	var points := PackedVector2Array([tip * 15.0, side * 12.0 - tip * 9.0, -side * 12.0 - tip * 9.0])
	draw_colored_polygon(points, COLOR)
	points.append(points[0])
	draw_polyline(points, Color("1a1008"), 3.0, true)
