class_name Minimap
extends Control
## Mapa desenhado em 2D, com o norte para cima. Pequeno: no canto, seguindo o
## jogador, com os nomes das zonas. Grande (Tab): o mundo todo, com todos os nomes.

const SMALL_SIZE := Vector2(220, 200)
## Metros que cabem na largura do mapa pequeno.
const SMALL_VIEW := 56.0
## Mapa grande: pixels por metro e borda esquerda a contar do centro da tela.
const BIG_SCALE := 6.0
const BIG_LEFT := -240.0
const REDRAW_EVERY := 0.08
## No mapa pequeno, só o lugar mais perto (a menos disto, em metros) ganha nome.
const NEAR_LABEL := 12.0

## Nomes das zonas e onde escrever cada um (x, z).
const ZONES := [
	["Bairro", Vector2(-36, 4)], ["Comércio", Vector2(24, -11)],
	["Fazenda", Vector2(-8, -38)], ["Seu Quintal", Vector2(0, 19)],
]
const KIND_COLORS := {
	&"home": Color("fff6dc"), &"coop": Color("ff9a2e"), &"farm_store": Color("4ee06a"), &"bar": Color("f23d55"),
	&"newsstand": Color("38a8ff"), &"black_market": Color("b684ff"), &"arena": Color("ffd23f"),
	&"board": Color("fff1c7"), &"barn": Color("f23d55"), &"neighbor": Color("38a8ff"),
}

var player: Player
var missions: MissionRunner
## O mesmo vetor `places` do Hub.
var places: Array[Dictionary] = []
var target := Vector3.INF
var big := false:
	set(value):
		big = value
		_place()

var _clock := 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place()


func _place() -> void:
	if big:
		set_anchors_preset(Control.PRESET_CENTER)
		var area := MapLayout.BOUNDS
		var full := area.size * BIG_SCALE
		# Um pouco à direita, para sobrar lugar ao cartão do galo e ao tutorial.
		offset_left = BIG_LEFT
		offset_right = BIG_LEFT + full.x
		offset_top = -full.y / 2.0
		offset_bottom = full.y / 2.0
	else:
		set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		offset_left = 16
		offset_right = 16 + SMALL_SIZE.x
		offset_top = -16 - SMALL_SIZE.y
		offset_bottom = -16
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	if _clock >= REDRAW_EVERY:
		_clock = 0.0
		queue_redraw()


## Ponto do mundo (x, z) na tela do minimapa.
func to_map(x: float, z: float) -> Vector2:
	if big:
		return (Vector2(x, z) - MapLayout.BOUNDS.position) * (size.x / MapLayout.BOUNDS.size.x)
	var center := Vector2(player.global_position.x, player.global_position.z) if player else Vector2.ZERO
	return size / 2.0 + (Vector2(x, z) - center) * (size.x / SMALL_VIEW)


func _rect(r: Rect2) -> Rect2:
	var a := to_map(r.position.x, r.position.y)
	return Rect2(a, to_map(r.end.x, r.end.y) - a)


func _draw() -> void:
	if player == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.WOOD_900)
	draw_rect(_rect(MapLayout.BOUNDS), Color("5c9140"))
	for road: Rect2 in MapLayout.ROADS:
		draw_rect(_rect(road), Color("c9a06a"))
	for lot: Dictionary in MapLayout.LOTS:
		draw_rect(_rect(lot["yard"]), Color("86b85c"))
		draw_rect(_rect(lot["yard"]), Color("e8e0d0"), false, 1.0)
		_draw_house(lot["house"], Color(lot["roof"]))
	for filler in MapLayout.FILLER_HOUSES:
		_draw_house(filler[0], Color("8a6a52"))
	for building: Array in MapLayout.BUILDINGS:
		var at: Vector3 = building[0]
		var area: Vector2 = building[1]
		draw_rect(_rect(Rect2(Vector2(at.x, at.z) - area / 2.0, area)), Color(building[2]))
	var font := UiStyle.title_font()
	for place in places:
		var at := to_map(place["pos"].x, place["pos"].z)
		draw_circle(at, 6.0 if big else 4.5, UiStyle.INK)
		draw_circle(at, 4.5 if big else 3.0, KIND_COLORS.get(place["kind"], UiStyle.CREAM))
		var mark := missions.sign_text(place["name"]) if missions else ""
		if mark != "":
			_text(font, at + Vector2(0, -5), mark, 20, UiStyle.GOLD)
		if big:
			_text(font, at + Vector2(0, -16 if place["kind"] == &"bar" else 17), place["name"], 14, UiStyle.CREAM)
	var near := {} if big else _nearest_place()
	if not near.is_empty():
		_text(font, to_map(near["pos"].x, near["pos"].z) + Vector2(0, 16), near["name"], 13, UiStyle.CREAM)
	for zone in ZONES:
		_text(font, to_map(zone[1].x, zone[1].y), zone[0], 22 if big else 15, UiStyle.GOLD)
	if target != Vector3.INF:
		# Fora do mapa pequeno, o alvo fica preso na beirada, na direção certa.
		var at := to_map(target.x, target.z).clamp(Vector2(8, 8), size - Vector2(8, 8))
		draw_circle(at, 7.0, UiStyle.INK)
		draw_circle(at, 5.0, UiStyle.GOLD)
	var me := to_map(player.global_position.x, player.global_position.z)
	var yaw := player.body.rotation.y
	var ahead := Vector2(sin(yaw), cos(yaw))
	var side := ahead.orthogonal()
	var arrow := PackedVector2Array([me + ahead * 10.0, me - ahead * 6.0 + side * 6.0, me - ahead * 6.0 - side * 6.0])
	draw_colored_polygon(arrow, UiStyle.WHITE)
	arrow.append(arrow[0])
	draw_polyline(arrow, UiStyle.INK, 2.0)
	draw_rect(Rect2(Vector2.ZERO, size), UiStyle.BORDER_CREAM, false, 4.0)


func _nearest_place() -> Dictionary:
	var best := {}
	var best_dist := NEAR_LABEL
	for place in places:
		var d := Vector2(place["pos"].x - player.global_position.x, place["pos"].z - player.global_position.z).length()
		if d < best_dist:
			best = place
			best_dist = d
	return best


func _draw_house(center: Vector3, color: Color) -> void:
	draw_rect(_rect(Rect2(center.x - 2.5, center.z - 2.0, 5.0, 4.0)), color)


## Texto centrado em `at`, com contorno escuro.
func _text(font: Font, at: Vector2, text: String, font_size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := at - Vector2(width / 2.0, -font_size * 0.35)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, UiStyle.INK)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
