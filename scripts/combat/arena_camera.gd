class_name ArenaCamera
extends Camera3D
## Câmera da luta: fica alta e afastada, olhando a arena de cima na diagonal,
## e acompanha devagar o ponto entre os dois galos.
## Quando os galos se afastam, ela recua um pouco para os dois caberem na tela.
## O tremor do crítico (BattleManager) usa h_offset/v_offset e continua funcionando.

## Posição da câmera em relação ao ponto que ela olha. Y = altura, Z = distância para trás.
@export var offset: Vector3 = Vector3(0.0, 6.5, 8.5)
## Altura do ponto que a câmera olha (mais ou menos o meio do corpo do galo).
@export var look_height: float = 0.5
## 0 = câmera parada no centro da arena; 1 = segue totalmente o meio dos galos.
@export_range(0.0, 1.0) var follow_amount: float = 0.6
## Quão rápido a câmera alcança o ponto que deve olhar.
@export var follow_speed: float = 2.5
## Quanto a câmera recua para cada metro de distância entre os galos (acima de 2 m).
@export var zoom_out_per_meter: float = 0.35

var _targets: Array[Node3D] = []
var _focus := Vector3.ZERO
var _extra_distance := 0.0


func _ready() -> void:
	_apply(1.0)


## Define quem a câmera acompanha e já posiciona sem suavizar.
func set_targets(targets: Array) -> void:
	_targets.clear()
	for t in targets:
		if t is Node3D:
			_targets.append(t)
	_apply(1.0)


func _process(delta: float) -> void:
	_apply(1.0 - exp(-follow_speed * delta))


func _apply(weight: float) -> void:
	var mid := Vector3.ZERO
	var spread := 0.0
	if not _targets.is_empty():
		for t in _targets:
			mid += t.global_position
		mid /= _targets.size()
		if _targets.size() >= 2:
			spread = _targets[0].global_position.distance_to(_targets[1].global_position)
	mid.y = 0.0
	_focus = _focus.lerp(mid * follow_amount, weight)
	_extra_distance = lerpf(_extra_distance, maxf(spread - 2.0, 0.0) * zoom_out_per_meter, weight)
	var look_point := _focus + Vector3.UP * look_height
	var dir := offset.normalized()
	global_position = look_point + dir * (offset.length() + _extra_distance)
	look_at(look_point, Vector3.UP)
