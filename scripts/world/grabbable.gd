class_name Grabbable
extends Node3D
## Objeto que o jogador pega e solta com E (Fase 2). Ex.: saco de ração no quintal.
## Fica no chão com um Interactable ("Pegar ..."). Ao pegar, vai para a frente do
## corpo do jogador e acompanha os pulinhos dele; ao soltar, cai na frente dele.

## Emitido quando o jogador pega (carrier = Player) ou solta (carrier = null).
signal carried_changed(item: Grabbable, carrier: Node3D)

## Nome que aparece nos textos: "E: Pegar <display_name>".
@export var display_name: String = "Saco de Ração"
## Onde fica preso no corpo do jogador enquanto ele carrega (frente do peito).
@export var carry_offset: Vector3 = Vector3(0.0, 0.42, 0.4)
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
	pickup.prompt = "Pegar %s" % display_name
	pickup.action = &"grab"
	pickup.available = true
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.0
	shape.shape = sphere
	shape.position = Vector3(0, 0.3, 0)
	pickup.add_child(shape)
	add_child(pickup)
	if not has_node("Visual"):
		_build_sack()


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


# --- Visual: saco de ração voxel -------------------------------------------

func _build_sack() -> void:
	var cloth := Color("d9c79a")
	var dark := Color("b8a272")
	var parts := [
		# centro, tamanho, cor
		[Vector3(0, 0.22, 0), Vector3(0.46, 0.44, 0.3), cloth],
		[Vector3(0, 0.47, 0), Vector3(0.36, 0.08, 0.22), dark],       # boca amarrada
		[Vector3(0, 0.54, 0), Vector3(0.12, 0.08, 0.1), Color("8a6a3a")],  # nó
		[Vector3(0, 0.24, 0.152), Vector3(0.26, 0.16, 0.01), Color("e8b33a")],  # etiqueta de milho
		[Vector3(0, 0.24, 0.158), Vector3(0.1, 0.1, 0.01), Color("6a9a3a")],
	]
	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	for p in parts:
		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = p[1]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = p[2]
		mat.roughness = 0.95
		mesh.material = mat
		mi.mesh = mesh
		mi.position = p[0]
		visual.add_child(mi)
