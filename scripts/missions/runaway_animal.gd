class_name RunawayAnimal
extends Grabbable
## Bichinho que passeia e foge do jogador, sem sair de um círculo em volta de `home`.
## Correndo (Shift) o jogador é mais rápido que ele.

@export var wander_speed: float = 0.8
@export var flee_speed: float = 3.6
@export var flee_distance: float = 3.0
@export var roam_radius: float = 3.2

var home := Vector3.ZERO
## De quem ele foge.
var threat: Node3D
var _heading := 0.0
var _turn_in := 0.0
var _clock := 0.0


func _physics_process(delta: float) -> void:
	if is_carried():
		return
	_clock += delta
	_turn_in -= delta
	var speed := wander_speed
	var away := Vector3.ZERO
	if threat:
		away = global_position - threat.global_position
		away.y = 0.0
	if threat and away.length() < flee_distance:
		speed = flee_speed
		_heading = atan2(away.x, away.z)
	elif _turn_in <= 0.0:
		_turn_in = randf_range(0.8, 2.0)
		_heading = randf_range(-PI, PI)
	var step := Vector3(sin(_heading), 0, cos(_heading)) * speed * delta
	var next := global_position + step
	var from_home := Vector2(next.x - home.x, next.z - home.z)
	if from_home.length() > roam_radius:
		# Chegou na borda: escorrega por ela em vez de sair.
		from_home = from_home.normalized() * roam_radius
		next = Vector3(home.x + from_home.x, next.y, home.z + from_home.y)
	global_position = next
	rotation.y = lerp_angle(rotation.y, _heading, 1.0 - exp(-12.0 * delta))
	var visual := get_node_or_null("Visual") as Node3D
	if visual:
		visual.position.y = absf(sin(_clock * (16.0 if speed > 1.0 else 7.0))) * 0.08


## Solto no caminho, ele passa a morar onde caiu.
func drop(world: Node3D, forward: Vector3) -> void:
	super.drop(world, forward)
	if _tween:
		_tween.kill()
		scale = Vector3.ONE
	var land := global_position
	land.y = 0.0
	# Ele ignora paredes: o círculo dele tem que caber dentro do mapa.
	var edge := roam_radius + 0.5
	land.x = clampf(land.x, -35.0 + edge, 35.0 - edge)
	land.z = clampf(land.z, -44.5 + edge, 34.0 - edge)
	global_position = land
	home = land
