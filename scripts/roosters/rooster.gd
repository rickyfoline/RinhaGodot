class_name Rooster
extends Node3D
## Um galo na arena: monta o modelo, guarda a vida atual, anda pela arena e faz as animações.
## As animações são feitas com Tween (sem esqueleto), no estilo saltitante e exagerado
## da referência de arte (voxel "de brinquedo").
##
## Movimento (Etapa 3b): o galo não fica parado de frente para o outro. Enquanto espera o
## próximo ataque ele rodeia o oponente mantendo distância; quando o ataque fica pronto
## (o BattleManager liga `wants_to_attack`), ele corre até o oponente e dá a bicada com um
## avanço (dash). Quem leva o golpe é empurrado para trás; quem esquiva pula para o lado.
##
## Fase 3: o galo lê os atributos de um RoosterData (galo do jogador) ou de uma
## RoosterSpecies (oponente) e tem um StatusController com os status ativos.
## Os números usados no combate vêm sempre de `stats` (já com os status aplicados).

## Avisa o HUD quando a vida muda.
signal health_changed(current: float, maximum: float)
## Avisa o HUD quando a mana muda.
signal mana_changed(current: float, maximum: float)
## Avisa o HUD quando a fadiga muda.
signal fatigue_changed(current: float, maximum: float)

## Tempo entre o começo da bicada e o momento do impacto (quando o dano é calculado).
const ATTACK_IMPACT_TIME := 0.14

## Espécie do galo (um .tres de res://data/species/). Usada quando não há RoosterData.
@export var species: RoosterSpecies
## Galo do jogador. Se preenchido, manda nos atributos, no apelido e nas estrelas.
var data: RoosterData
## Atributos efetivos (base + status). Leia sempre daqui.
var stats: RoosterStats:
	get:
		return status.effective_stats if status else null
## Status ativos do galo.
var status: StatusController
## Os modelos voxel têm ~45 cm de altura; esta escala deixa o galo com ~1,35 m na tela.
@export var model_scale: float = 3.0

@export_group("Movimento")
## Velocidade andando pela arena, em metros por segundo.
@export var move_speed: float = 2.4
## Quão rápido o galo gira para olhar o oponente.
@export var turn_speed: float = 10.0
## Distância (centro a centro, em metros) a partir da qual o galo consegue bicar.
@export var attack_range: float = 1.4
## Distância que o galo mantém do oponente enquanto espera o próximo ataque.
@export var preferred_distance: float = 2.6
## Força do avanço (dash) na hora da bicada.
@export var attack_dash: float = 2.6
## Distância mínima entre os dois galos (para não entrarem um no outro).
@export var min_separation: float = 0.95
## Tempo mínimo e máximo até o galo trocar o lado para onde está rodeando.
@export var strafe_change_min: float = 0.7
@export var strafe_change_max: float = 2.0

@export_group("Animação")
## Altura dos pulinhos parados (idle), em metros.
@export var idle_hop_height: float = 0.06
## Velocidade dos pulinhos parados.
@export var idle_hop_speed: float = 6.0
## Altura dos pulinhos andando.
@export var move_hop_height: float = 0.14
## Velocidade dos pulinhos andando.
@export var move_hop_speed: float = 12.0
## Distância do avanço do corpo na bicada, em metros.
@export var attack_lunge_distance: float = 0.25

var current_health: float = 0.0
var current_mana: float = 0.0
## Fadiga durante a luta. Começa na fadiga do RoosterData e só sobe.
var current_fatigue: float = 0.0
var max_fatigue: float = 100.0
## O outro galo da luta (o BattleManager preenche).
var opponent: Rooster
## Raio da área onde o galo pode andar (o BattleManager preenche a partir do cenário).
var arena_radius: float = 4.5
## true enquanto a luta está rolando (o galo anda). false = fica parado no lugar.
var fighting := false
## O BattleManager liga quando o próximo ataque está pronto: o galo vai até o oponente.
var wants_to_attack := false

var _alive := true
var _busy := false  # true enquanto uma animação de ataque/dano/KO está tocando
var _idle_time := 0.0
var _move_amount := 0.0  # 0 = parado, 1 = andando rápido (mistura os pulinhos)
var _impulse_velocity := Vector3.ZERO  # empurrões (dash, recuo ao levar dano, esquiva)
var _strafe_dir := 1.0
var _strafe_timer := 0.0
var _anim_tween: Tween
var _flash_material := StandardMaterial3D.new()
var _overlay_rest := Color(1, 1, 1, 0)  # cor do material por cima quando não está piscando (Fúria = laranja)

# Pivot: o nó que pula, achata e estica. ModelRoot (filho dele) só escala o modelo.
# O nó raiz (este) é que anda pela arena e gira para olhar o oponente.
@onready var pivot: Node3D = $Pivot
@onready var model_root: Node3D = $Pivot/ModelRoot


func _ready() -> void:
	status = StatusController.new()
	status.name = "StatusController"
	add_child(status)
	status.status_applied.connect(_on_status_applied)
	status.status_removed.connect(_on_status_removed)
	status.damage_tick.connect(func(amount: float, _effect: StatusEffect) -> void: take_bleed_damage(amount))
	_build_status_label()
	model_root.scale = Vector3.ONE * model_scale
	# Os modelos voxel olham para +Z, que é a "frente" deste nó.
	model_root.rotation_degrees.y = 0.0
	_idle_time = randf() * TAU  # os dois galos não pulam sincronizados
	_strafe_dir = [-1.0, 1.0].pick_random()
	_strafe_timer = randf_range(strafe_change_min, strafe_change_max)
	if data or species:
		setup(data)


## Monta o galo a partir de um RoosterData (galo do jogador ou oponente).
## Sem RoosterData, usa a `species` do Inspector com os atributos base.
func setup(new_data: RoosterData = null) -> void:
	data = new_data
	if data:
		species = data.species
	if species == null:
		push_error("O galo '%s' está sem espécie. Arraste um .tres de res://data/species/ para o campo Species no Inspector." % name)
		return
	for child in model_root.get_children():
		model_root.remove_child(child)
		child.queue_free()
	if species.model:
		var model := species.model.instantiate()
		model_root.add_child(model)
		_paint_model(model)
	_setup_flash()
	status.base_stats = data.stats if data else species.base_stats
	reset_for_match()


## Aplica a pelagem do galo e a cor do tier (ver RoosterPainter).
func _paint_model(model: Node) -> void:
	var rules := CoatRules.load_default()
	if rules == null:
		return
	# coat_id fica no RoosterData (sorteado ao nascer). Sem pelagem, usa as cores da espécie.
	var coat: RoosterCoat = rules.find_coat(data.coat_id) if data else null
	RoosterPainter.paint(model, species, coat, rules)


func reset_for_match() -> void:
	current_health = stats.health
	_alive = true
	health_changed.emit(current_health, stats.health)


## Nome que aparece na tela: apelido do galo do jogador ou nome da espécie.
func display_name() -> String:
	if data and data.nickname != "":
		return data.nickname
	return species.display_name if species else String(name)


func is_alive() -> bool:
	return _alive


## Gira na hora para olhar o oponente (usado no começo da luta).
func face_opponent_now() -> void:
	if opponent:
		var to_opp := _flat(opponent.global_position - global_position)
		if to_opp.length() > 0.001:
			rotation.y = atan2(to_opp.x, to_opp.z)


## Distância no chão (sem altura) até o oponente.
func distance_to_opponent() -> float:
	if opponent == null:
		return INF
	return _flat(opponent.global_position - global_position).length()


## true se o galo está livre e perto o bastante para bicar agora.
func can_strike() -> bool:
	return _alive and not _busy and opponent != null and distance_to_opponent() <= attack_range


func _process(delta: float) -> void:
	_process_status_label()
	if not _alive:
		return
	if fighting and opponent:
		_update_movement(delta)
	if not _busy:
		_update_hop(delta)


# --- Movimento pela arena -----------------------------------------------------

func _update_movement(delta: float) -> void:
	var to_opp := _flat(opponent.global_position - global_position)
	var dist := to_opp.length()
	var dir := to_opp / dist if dist > 0.001 else _forward()
	var side := dir.cross(Vector3.UP) * _strafe_dir
	var desired := Vector3.ZERO

	if not _busy:
		_strafe_timer -= delta
		if _strafe_timer <= 0.0:
			_strafe_dir = -_strafe_dir if randf() < 0.7 else _strafe_dir
			_strafe_timer = randf_range(strafe_change_min, strafe_change_max)

		if wants_to_attack:
			# Vai para cima do oponente, chegando um pouco de lado.
			if dist > attack_range * 0.85:
				desired = dir + side * 0.3
		else:
			# Rodeia o oponente: corrige a distância e anda de lado.
			var radial := clampf((dist - preferred_distance) * 1.5, -1.0, 1.0)
			desired = dir * radial + side * 0.85

		# Não deixa encostar na parede da arena: puxa para dentro e troca o lado.
		var from_center := _flat(global_position)
		var edge := from_center.length() - (arena_radius - 1.0)
		if edge > 0.0:
			desired -= from_center.normalized() * edge * 2.0
			if edge > 0.6 and _strafe_timer > 0.3:
				_strafe_dir = -_strafe_dir
				_strafe_timer = 0.3

	if desired.length() > 1.0:
		desired = desired.normalized()
	_move_amount = lerpf(_move_amount, desired.length(), 1.0 - exp(-6.0 * delta))

	var velocity := desired * move_speed + _impulse_velocity
	_impulse_velocity = _impulse_velocity.move_toward(Vector3.ZERO, 9.0 * delta)
	var new_pos := global_position + velocity * delta

	# Separação mínima entre os galos.
	var sep := _flat(new_pos - opponent.global_position)
	if sep.length() < min_separation:
		var push_dir := sep.normalized() if sep.length() > 0.001 else -dir
		new_pos = opponent.global_position + push_dir * min_separation
		new_pos.y = global_position.y

	# Fica dentro da arena.
	var flat := Vector2(new_pos.x, new_pos.z)
	var limit := arena_radius - 0.5
	if flat.length() > limit:
		flat = flat.normalized() * limit
	global_position = Vector3(flat.x, global_position.y, flat.y)

	# Sempre olhando para o oponente.
	var target_yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))


func _update_hop(delta: float) -> void:
	# Pulinhos contínuos (abs(sin) dá o formato de "quique"). Andando, pula mais rápido e mais alto.
	_idle_time += delta * lerpf(idle_hop_speed, move_hop_speed, _move_amount)
	var hop := absf(sin(_idle_time))
	pivot.position = Vector3(0.0, hop * lerpf(idle_hop_height, move_hop_height, _move_amount), 0.0)
	# Achata um pouco quando encosta no chão, estica um pouco no alto.
	var squash := lerpf(0.94, 1.03, hop)
	pivot.scale = Vector3(1.0 / sqrt(squash), squash, 1.0 / sqrt(squash))
	# Inclina um pouco para a frente quando está correndo.
	pivot.rotation.x = lerpf(pivot.rotation.x, deg_to_rad(10.0) * _move_amount, 1.0 - exp(-8.0 * delta))


# --- Ataque, dano, erro -------------------------------------------------------

## Bicada: agacha, avança para cima do oponente esticando, pousa achatando e volta.
func play_attack() -> void:
	_impulse_velocity += _forward() * attack_dash
	var d := attack_lunge_distance
	var t := _new_anim_tween()
	t.tween_property(pivot, "rotation:x", 0.0, 0.06)
	t.parallel().tween_property(pivot, "scale", Vector3(1.15, 0.8, 1.15), 0.06)
	t.tween_property(pivot, "position", Vector3(0.0, 0.22, d), 0.08) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(pivot, "scale", Vector3(0.88, 1.18, 0.88), 0.08)
	t.tween_property(pivot, "position", Vector3(0.0, 0.0, d * 0.85), 0.05)
	t.parallel().tween_property(pivot, "scale", Vector3(1.2, 0.82, 1.2), 0.05)
	t.tween_property(pivot, "position", Vector3.ZERO, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(pivot, "scale", Vector3.ONE, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Recebe dano: atualiza a vida, mostra o número e reage (ou cai, se zerar).
func take_damage(amount: float, is_critical: bool) -> void:
	if not _alive:
		return
	current_health = maxf(current_health - amount, 0.0)
	health_changed.emit(current_health, stats.health)
	Sounds.play(&"crit" if is_critical else &"hit", 0.0, 0.08)
	if is_critical:
		_spawn_floating_text("%d!" % int(amount), Color(1.0, 0.82, 0.15), 110)
		_spawn_floating_text("CRÍTICO", Color(1.0, 0.45, 0.1), 56, 0.45)
	else:
		_spawn_floating_text(str(int(amount)), Color.WHITE, 80)
	_flash()
	if current_health <= 0.0:
		_alive = false
	else:
		_play_hit(is_critical)


## O ataque do oponente errou: esquiva com um pulo para o lado.
func show_miss() -> void:
	_spawn_floating_text("MISS", Color(0.75, 0.8, 0.9), 64)
	Sounds.play(&"miss", -3.0, 0.1)
	var s: float = [-1.0, 1.0].pick_random()
	_impulse_velocity += _right() * s * 3.2 - _forward() * 0.8
	var t := _new_anim_tween()
	t.tween_property(pivot, "position", Vector3(0.2 * s, 0.25, -0.05), 0.09) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(pivot, "rotation:z", deg_to_rad(-15.0 * s), 0.09)
	t.tween_property(pivot, "position", Vector3.ZERO, 0.15) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(pivot, "rotation:z", 0.0, 0.15)


func _play_hit(is_critical: bool) -> void:
	# Empurrão de verdade para trás (o galo desliza pela arena).
	_impulse_velocity += -_forward() * (4.2 if is_critical else 2.8)
	var push := 0.2 if is_critical else 0.1
	var t := _new_anim_tween()
	t.tween_property(pivot, "position", Vector3(0.0, 0.05, -push), 0.05)
	t.parallel().tween_property(pivot, "scale", Vector3(1.15, 0.82, 1.15), 0.05)
	t.parallel().tween_property(pivot, "rotation:x", deg_to_rad(-12.0), 0.05)
	# tremidinha
	t.tween_property(pivot, "position", Vector3(0.04, 0.0, -push * 0.7), 0.03)
	t.tween_property(pivot, "position", Vector3(-0.04, 0.0, -push * 0.7), 0.03)
	t.tween_property(pivot, "position", Vector3.ZERO, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(pivot, "scale", Vector3.ONE, 0.18)
	t.parallel().tween_property(pivot, "rotation:x", 0.0, 0.18)


# --- Fim de luta --------------------------------------------------------------

## Nocaute: pulo, tomba e some numa nuvem de cubinhos.
func play_ko() -> void:
	_alive = false
	fighting = false
	var t := _new_anim_tween()
	t.tween_property(pivot, "position", Vector3(0.0, 0.5, -0.3), 0.2) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(pivot, "rotation_degrees:x", -90.0, 0.35)
	t.tween_property(pivot, "position:y", 0.15, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(pivot, "scale", Vector3(1.2, 0.8, 1.2), 0.18)
	t.tween_interval(0.5)
	t.tween_callback(_burst_into_cubes)


## Vitória: vira para a câmera e dá pulinhos altos e felizes sem parar.
func play_victory() -> void:
	fighting = false
	var cam := get_viewport().get_camera_3d()
	if cam:
		var to_cam := _flat(cam.global_position - global_position)
		var target := rotation.y + wrapf(atan2(to_cam.x, to_cam.z) - rotation.y, -PI, PI)
		create_tween().tween_property(self, "rotation:y", target, 0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var t := _new_anim_tween()
	t.set_loops()
	t.tween_property(pivot, "rotation:x", 0.0, 0.01)
	t.tween_property(pivot, "scale", Vector3(1.15, 0.82, 1.15), 0.08)
	t.tween_property(pivot, "position:y", 0.45, 0.2) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(pivot, "scale", Vector3(0.88, 1.15, 0.88), 0.2)
	t.tween_property(pivot, "position:y", 0.0, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(pivot, "scale", Vector3.ONE, 0.18)
	t.tween_interval(0.12)


func _burst_into_cubes() -> void:
	var cube_material := StandardMaterial3D.new()
	cube_material.albedo_color = Color(0.95, 0.92, 0.85)
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * 0.09
	cube.material = cube_material
	var burst := CPUParticles3D.new()
	burst.mesh = cube
	burst.one_shot = true
	burst.amount = 40
	burst.lifetime = 0.9
	burst.explosiveness = 1.0
	burst.direction = Vector3.UP
	burst.spread = 70.0
	burst.initial_velocity_min = 2.0
	burst.initial_velocity_max = 4.0
	burst.scale_amount_min = 0.6
	burst.scale_amount_max = 1.6
	burst.position = Vector3(0.0, 0.4, 0.0)
	add_child(burst)
	burst.emitting = true
	pivot.visible = false


# --- Utilidades ---------------------------------------------------------------

## Frente do galo no chão (o modelo olha para +Z deste nó).
func _forward() -> Vector3:
	return _flat(global_transform.basis.z).normalized()


## Lado direito do galo no chão.
func _right() -> Vector3:
	return _flat(global_transform.basis.x).normalized()


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Cisca: duas ou três bicadas no chão (galos soltos no quintal).
func peck_ground() -> void:
	if fighting or _busy or not _alive or not is_inside_tree():
		return
	var tween := _new_anim_tween()
	for i in randi_range(2, 3):
		tween.tween_property(pivot, "rotation:x", deg_to_rad(48.0), 0.12)
		tween.tween_property(pivot, "rotation:x", 0.0, 0.14)
		tween.tween_interval(0.1)


## Cria um tween novo para o Pivot, cancelando a animação anterior.
func _new_anim_tween() -> Tween:
	if _anim_tween and _anim_tween.is_valid():
		_anim_tween.kill()
	pivot.rotation.z = 0.0
	_busy = true
	_anim_tween = create_tween()
	_anim_tween.finished.connect(func() -> void: _busy = false)
	return _anim_tween


## Material branco por cima do modelo, usado para piscar ao levar dano.
func _setup_flash() -> void:
	_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_material.albedo_color = Color(1, 1, 1, 0)
	for mesh in model_root.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = _flash_material


func _flash(color := Color(1, 1, 1, 0.85)) -> void:
	_flash_material.albedo_color = color
	create_tween().tween_property(_flash_material, "albedo_color", _overlay_rest, 0.18)


## Número (ou texto) que salta da cabeça do galo, sobe e some.
func _spawn_floating_text(text: String, color: Color, size: int, extra_height := 0.0) -> void:
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.font_size = size
	label.outline_size = int(size * 0.3)
	label.outline_modulate = Color(0.1, 0.05, 0.05)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	# A câmera agora fica mais longe, então o texto é um pouco maior.
	label.pixel_size = 0.0055
	get_parent().add_child(label)
	label.global_position = global_position + Vector3(randf_range(-0.2, 0.2), 1.3 + extra_height * 0.8, 0.3)
	label.scale = Vector3.ONE * 0.4
	var t := label.create_tween()
	t.tween_property(label, "scale", Vector3.ONE * 1.25, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(label, "scale", Vector3.ONE, 0.08)
	t.tween_property(label, "global_position:y", label.global_position.y + 0.5, 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(label, "modulate:a", 0.0, 0.6).set_delay(0.25)
	t.parallel().tween_property(label, "outline_modulate:a", 0.0, 0.6).set_delay(0.25)
	t.tween_callback(label.queue_free)


# --- Rounds, mana e habilidades (Etapas 4 e 5) ---------------------------------

## Prepara o galo para um round novo: volta à posição inicial, limpa animações
## e efeitos e, se as regras pedirem, enche a vida e zera a mana.
func reset_for_round(start_transform: Transform3D, refill_health: bool, reset_mana := true) -> void:
	if _anim_tween and _anim_tween.is_valid():
		_anim_tween.kill()
	_busy = false
	for child in get_children():
		if child is CPUParticles3D:
			child.queue_free()
	pivot.visible = true
	pivot.position = Vector3.ZERO
	pivot.rotation = Vector3.ZERO
	pivot.scale = Vector3.ONE
	global_transform = start_transform
	_impulse_velocity = Vector3.ZERO
	_move_amount = 0.0
	wants_to_attack = false
	status.clear_all()
	if refill_health or current_health <= 0.0:
		current_health = stats.health
	_alive = true
	fighting = true
	health_changed.emit(current_health, stats.health)
	if reset_mana:
		set_mana(0.0)


func set_mana(value: float) -> void:
	current_mana = clampf(value, 0.0, stats.max_mana)
	mana_changed.emit(current_mana, stats.max_mana)


func is_mana_full() -> bool:
	return current_mana >= stats.max_mana


## Dano de Sangramento: tira vida sem empurrar, número vermelho pequeno.
func take_bleed_damage(amount: float) -> void:
	if not _alive:
		return
	current_health = maxf(current_health - amount, 0.0)
	health_changed.emit(current_health, stats.health)
	_spawn_floating_text(str(int(amount)), Color(0.95, 0.25, 0.25), 60)
	_flash(Color(1.0, 0.15, 0.15, 0.6))
	if current_health <= 0.0:
		_alive = false


## Texto grande da habilidade em cima do galo, com um pulinho de "poder".
func show_ability(text: String, color: Color) -> void:
	_spawn_floating_text(text, color, 72, 0.6)
	_flash(Color(color.r, color.g, color.b, 0.8))
	if not _busy:
		var t := _new_anim_tween()
		t.tween_property(pivot, "scale", Vector3(1.2, 0.8, 1.2), 0.07)
		t.tween_property(pivot, "position:y", 0.5, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.parallel().tween_property(pivot, "scale", Vector3(0.85, 1.2, 0.85), 0.15)
		t.tween_property(pivot, "position:y", 0.0, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(pivot, "scale", Vector3.ONE, 0.15)


## Fúria: o galo fica com um brilho laranja enquanto dura.
func set_rage_visual(active: bool) -> void:
	_overlay_rest = Color(1.0, 0.45, 0.1, 0.28) if active else Color(1, 1, 1, 0)
	_flash_material.albedo_color = _overlay_rest


# --- Status (Fase 3) -------------------------------------------------------------

var _status_label: Label3D


func _build_status_label() -> void:
	_status_label = Label3D.new()
	_status_label.name = "StatusLabel"
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.no_depth_test = true
	_status_label.font_size = 40
	_status_label.outline_size = 10
	_status_label.pixel_size = 0.005
	_status_label.position = Vector3(0.0, 2.05, 0.0)
	add_child(_status_label)


func _process_status_label() -> void:
	if _status_label == null or status == null:
		return
	var parts: PackedStringArray = []
	for effect in status.active_effects():
		var left := status.time_left(effect.id)
		var suffix := "" if is_inf(left) else " %ds" % ceili(left)
		parts.append("[%s%s]" % [effect.display_name, suffix])
	_status_label.text = "  ".join(parts)
	var effects := status.active_effects()
	_status_label.modulate = effects[-1].color if not effects.is_empty() else Color.WHITE


func _on_status_applied(effect: StatusEffect) -> void:
	if effect.id == &"rage":
		set_rage_visual(true)


func _on_status_removed(effect: StatusEffect) -> void:
	if effect.id == &"rage":
		set_rage_visual(false)


# --- Fadiga e regeneração ---------------------------------------------------------

func set_fatigue(value: float) -> void:
	current_fatigue = clampf(value, 0.0, max_fatigue)
	fatigue_changed.emit(current_fatigue, max_fatigue)


func is_exhausted() -> bool:
	return current_fatigue >= max_fatigue - 0.001


## 1 = descansado, 0 = esgotado. Usado pela regeneração de vida.
func freshness() -> float:
	return 1.0 - current_fatigue / max_fatigue if max_fatigue > 0.0 else 0.0


## Recupera vida sem passar do máximo e sem mostrar número (regeneração contínua).
func heal(amount: float) -> void:
	if not _alive or amount <= 0.0:
		return
	current_health = minf(current_health + amount, stats.health)
	health_changed.emit(current_health, stats.health)
