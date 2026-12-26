class_name YardRooster
extends Grabbable
## Galo solto no quintal do vizinho: passeia e cisca até alguém pegar.
## Só anda dentro de `yard`. Solto fora dele, fica ciscando onde caiu.

const SPEED := 0.7

var yard := Rect2()
## Ponto que ele evita (onde o vizinho fica).
var porch := Vector3.INF
var _rng := RandomNumberGenerator.new()
var _wait := 1.0
var _target := Vector3.INF
var _clock := 0.0


func _physics_process(delta: float) -> void:
	if is_carried() or (_tween and _tween.is_running()) or yard.size == Vector2.ZERO:
		_target = Vector3.INF
		return
	var visual := get_node_or_null("Visual") as Rooster
	if _target != Vector3.INF:
		var to := _target - global_position
		to.y = 0.0
		if to.length() < 0.1:
			_target = Vector3.INF
			_wait = _rng.randf_range(0.4, 1.2)
			return
		global_position += to.normalized() * SPEED * delta
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), 1.0 - exp(-8.0 * delta))
		_clock += delta
		if visual:
			visual.position.y = absf(sin(_clock * 8.0)) * 0.06
		return
	_wait -= delta
	if _wait > 0.0:
		return
	if visual:
		visual.position.y = 0.0
	if _rng.randf() < 0.55 and visual:
		visual.peck_ground()
		_wait = _rng.randf_range(0.8, 1.8)
	else:
		_target = _random_spot()
		_wait = 0.5


## Um lugar dentro do quintal, longe da cerca e do vizinho. INF = fora do quintal.
func _random_spot() -> Vector3:
	var inner := yard.grow(-1.0)
	if not inner.grow(0.5).has_point(Vector2(global_position.x, global_position.z)):
		return Vector3.INF
	for attempt in 8:
		var spot := Vector3(_rng.randf_range(inner.position.x, inner.end.x), global_position.y,
			_rng.randf_range(inner.position.y, inner.end.y))
		if porch == Vector3.INF or Vector2(spot.x - porch.x, spot.z - porch.z).length() > 2.0:
			return spot
	return Vector3.INF


func is_walking() -> bool:
	return _target != Vector3.INF
