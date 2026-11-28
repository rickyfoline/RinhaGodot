class_name Grabbable
extends Node3D
## Algo que o jogador carrega nos braços e solta com E (Fase 2): os galos.
## Fica no chão com um Interactable ("Pegar ..."). Ao pegar, vai para a frente do
## corpo do jogador e acompanha os pulinhos dele; ao soltar, cai na frente dele.
## O visual é o nó filho "Visual" (ex.: o galo). Itens não se carregam: vão para o Bolso.

## Emitido quando o jogador pega (carrier = Player) ou solta (carrier = null).
signal carried_changed(item: Grabbable, carrier: Node3D)

## Nome que aparece nos textos: "E: Pegar <display_name>".
@export var display_name: String = "Galo"
## Texto do "E: ..." no chão. Vazio = "Pegar <display_name>".
@export var prompt_text: String = ""
## Ação do Interactable (o mundo usa &"steal" para os galos dos vizinhos).
@export var action: StringName = &"grab"
## Onde fica preso no corpo do jogador enquanto ele carrega (frente do peito).
@export var carry_offset: Vector3 = Vector3(0.0, 0.34, 0.42)
## Distância à frente do jogador onde o objeto cai ao soltar.
@export var drop_distance: float = 0.75
## Altura de queda (s) até o chão ao soltar.
@export var drop_time: float = 0.18

var carrier: Node3D
var pickup: Interactable
## Corpo de quem carrega, ignorado no raio que acha o chão ao soltar.
var carrier_body_rid: RID
var _tween: Tween


func _ready() -> void:
	pickup = Interactable.new()
	pickup.name = "Pickup"
	pickup.prompt = prompt_text if prompt_text != "" else "Pegar %s" % display_name
	pickup.action = action
	pickup.available = true
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.0
	shape.shape = sphere
	shape.position = Vector3(0, 0.3, 0)
	pickup.add_child(shape)
	add_child(pickup)


func is_carried() -> bool:
	return carrier != null


## Prende o objeto no corpo do jogador.
func grab(by: Node3D, holder: Node3D) -> void:
	if carrier:
		return
	carrier = by
	if by is CollisionObject3D:
		carrier_body_rid = (by as CollisionObject3D).get_rid()
	if _tween:
		_tween.kill()
	pickup.monitorable = false
	pickup.monitoring = false
	var parent := get_parent()
	if parent:
		parent.remove_child(self)
	holder.add_child(self)
	position = carry_offset
	rotation = Vector3.ZERO
	carried_changed.emit(self, carrier)


## Solta na frente do jogador, dentro de `world`, e deixa cair até o chão.
func drop(world: Node3D, forward: Vector3) -> void:
	if carrier == null:
		return
	var start := global_position
	var flat := Vector3(forward.x, 0.0, forward.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	var land := carrier.global_position + flat * drop_distance
	land.y = _floor_height(world, land, carrier.global_position.y)
	var yaw := atan2(flat.x, flat.z)
	carrier = null
	get_parent().remove_child(self)
	world.add_child(self)
	global_position = start
	rotation = Vector3(0, yaw, 0)
	pickup.monitorable = true
	pickup.monitoring = true
	if is_inside_tree():
		_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween.tween_property(self, "global_position", land, drop_time)
		# Achata um pouco ao bater no chão e volta.
		_tween.tween_property(self, "scale", Vector3(1.12, 0.82, 1.12), 0.06)
		_tween.tween_property(self, "scale", Vector3.ONE, 0.12)
	else:
		global_position = land
	carried_changed.emit(self, null)


## Chão debaixo do ponto (raio para baixo). Sem nada, usa a altura do jogador.
func _floor_height(world: Node3D, at: Vector3, fallback: float) -> float:
	if not world.is_inside_tree():
		return fallback
	var space := world.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 3.0)
	query.collide_with_areas = false
	if carrier_body_rid.is_valid():
		query.exclude = [carrier_body_rid]
	var hit := space.intersect_ray(query)
	return hit.position.y if hit else fallback


## Troca o texto do "E: ..." (ex.: galo roubado que já é seu vira "Pegar Índio").
func set_prompt(text: String, new_action: StringName = &"grab") -> void:
	prompt_text = text
	action = new_action
	if pickup:
		pickup.prompt = text
		pickup.action = new_action


## Solta direto num lugar (sem queda), ex.: o galo roubado indo para o cercadinho.
func place(world: Node3D, at: Vector3) -> void:
	if _tween:
		_tween.kill()
	var was_carried := carrier != null
	carrier = null
	if get_parent():
		get_parent().remove_child(self)
	world.add_child(self)
	global_position = at
	scale = Vector3.ONE
	pickup.monitorable = true
	pickup.monitoring = true
	if was_carried:
		carried_changed.emit(self, null)
