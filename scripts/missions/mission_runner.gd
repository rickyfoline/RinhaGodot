class_name MissionRunner
extends Node3D
## A parte da missão que acontece no mundo: cria os objetos, conta o progresso,
## cuida do prazo e mostra os sinais "!" e "?". As regras ficam em MissionLog.

## Texto curto para o aviso no alto da tela.
signal message(text: String)
## A missão acabou: mission, texto da recompensa.
signal finished(mission: MissionData, reward: String)
## O prazo da encomenda acabou.
signal time_up(mission: MissionData)

const COLLECT_RADIUS := 1.2
const DELIVER_RADIUS := 3.0

var player: Player
## Nome de quem dá missão → posição no mundo.
var giver_positions: Dictionary = {}
## Prazo que falta (só com a encomenda na mão).
var time_left := 0.0
## true = uma tela está aberta: o prazo espera.
var paused := false

var _props := {}   # índice do objeto → Node3D
var _signs := {}   # quem dá → Label3D
var _arrow: Node3D
var _clock := 0.0
var _sign_tick := 0.0


func setup(for_player: Player, positions: Dictionary) -> void:
	player = for_player
	giver_positions = positions
	_arrow = MissionProps.build(&"arrow")
	add_child(_arrow)
	_arrow.hide()
	for giver: String in giver_positions:
		var sign_label := Label3D.new()
		sign_label.font_size = 120
		sign_label.outline_size = 28
		sign_label.pixel_size = 0.007
		sign_label.modulate = Color("ffd35a")
		sign_label.outline_modulate = Color("2a1a10")
		sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_label.visibility_range_begin = 4.5  # Colado na câmera ele tamparia a tela.
		sign_label.position = giver_positions[giver] + Vector3(0, 2.75, 0)
		add_child(sign_label)
		_signs[giver] = sign_label
	# Encomenda com prazo não sobrevive a sair do mundo: recomeça em quem pediu.
	var mission := MissionLog.active()
	if mission and mission.time_limit > 0.0 and MissionLog.is_started():
		MissionLog.set_started(false)
	rebuild()


# --- Objetos ---------------------------------------------------------------------

## Recria os objetos da missão ativa (só os que faltam).
func rebuild() -> void:
	clear_props()
	refresh_signs()
	var mission := MissionLog.active()
	if mission == null or mission.kind == MissionData.Kind.VISIT:
		return
	var done := MissionLog.picked()
	for i in mission.points.size():
		if done.has(i):
			continue
		var prop: Node3D
		if mission.kind == MissionData.Kind.COLLECT:
			prop = MissionProps.build(mission.item_visual)
			prop.position = mission.points[i]
			add_child(prop)
		else:
			prop = _make_carriable(mission, i)
		_props[i] = prop


func _make_carriable(mission: MissionData, index: int) -> Grabbable:
	var item: Grabbable = RunawayAnimal.new() if mission.runaway else Grabbable.new()
	item.display_name = mission.item_name
	item.prompt_text = "Pegar %s" % mission.item_name
	item.action = &"grab"
	item.set_meta("mission_index", index)
	item.position = mission.points[index]
	item.add_child(MissionProps.build(mission.item_visual))
	if item is RunawayAnimal:
		item.home = mission.points[index]
		item.threat = player
	add_child(item)
	return item


func clear_props() -> void:
	for prop: Node3D in _props.values():
		if not is_instance_valid(prop):
			continue
		if player and player.carrying == prop:
			player.take_carried()
		prop.queue_free()
	_props.clear()


func prop_count() -> int:
	return _props.size()


func prop(index: int) -> Node3D:
	return _props.get(index)


# --- Andamento -------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_clock += delta
	_sign_tick += delta
	if _sign_tick >= 1.0:  # Missões que voltaram do intervalo acendem o "!".
		_sign_tick = 0.0
		refresh_signs()
	_update_arrow()
	var mission := MissionLog.active()
	if mission == null or player == null or paused:
		return
	if mission.kind == MissionData.Kind.COLLECT:
		for index: int in _props.keys():
			var prop: Node3D = _props[index]
			prop.rotation.y += delta * 1.5
			if _flat_distance(prop.global_position, player.global_position) <= COLLECT_RADIUS:
				_collect(index)
				return
	elif mission.time_limit > 0.0 and MissionLog.is_started():
		time_left -= delta
		if time_left <= 0.0:
			MissionLog.set_started(false)
			refresh_signs()
			Sounds.play(&"error")
			message.emit("As %s esfriaram! Pegue outras em: %s." % [mission.item_name_plural, mission.giver])
			time_up.emit(mission)


func _collect(index: int) -> void:
	var mission := MissionLog.active()
	_props[index].queue_free()
	_props.erase(index)
	MissionLog.mark_done(index)
	Sounds.play(&"pickup", 0.0, 0.1)
	if not _finish_if_ready():
		message.emit("%s  %d/%d" % [mission.item_name.capitalize(), MissionLog.progress(), mission.goal()])


## Está carregando um objeto da missão perto de quem pediu?
func can_deliver(item: Grabbable) -> bool:
	var mission := MissionLog.active()
	return mission != null and item != null and item.has_meta("mission_index") \
		and _flat_distance(player.global_position, giver_positions.get(mission.giver, Vector3.INF)) <= DELIVER_RADIUS


## O jogador soltou um objeto. Retorna true se ele foi entregue.
func deliver(item: Grabbable) -> bool:
	if not can_deliver(item):
		return false
	var mission := MissionLog.active()
	var index: int = item.get_meta("mission_index")
	_props.erase(index)
	item.queue_free()
	MissionLog.mark_done(index)
	Sounds.play(&"buy")
	if not _finish_if_ready():
		message.emit("Entregue  %d/%d" % [MissionLog.progress(), mission.goal()])
	return true


## Pega a encomenda (missões VISIT) e começa a contar o prazo.
func start_visits() -> void:
	var mission := MissionLog.active()
	if mission == null or mission.kind != MissionData.Kind.VISIT:
		return
	time_left = mission.time_limit
	MissionLog.set_started(true)
	refresh_signs()
	Sounds.play(&"pickup")
	message.emit("Corra! Você tem %d segundos." % roundi(mission.time_limit))


## Entrega a encomenda a um morador. Retorna true se ele estava esperando.
func visit(giver: String) -> bool:
	var mission := MissionLog.active()
	if mission == null or mission.kind != MissionData.Kind.VISIT or not MissionLog.is_started():
		return false
	if not MissionLog.mark_done(mission.visit_givers.find(giver)):
		return false
	Sounds.play(&"buy")
	if not _finish_if_ready():
		refresh_signs()
		message.emit("%s recebeu  %d/%d" % [giver, MissionLog.progress(), mission.goal()])
	return true


func _finish_if_ready() -> bool:
	if not MissionLog.objective_done():
		return false
	var mission := MissionLog.active()
	if mission.return_to_giver:
		refresh_signs()
		message.emit("Tudo certo! Volte e fale com %s." % mission.giver)
	else:
		finish()
	return true


## Paga a missão com o objetivo cumprido.
func finish() -> void:
	var mission := MissionLog.active()
	var reward := MissionLog.complete()
	if reward == "":
		return
	clear_props()
	refresh_signs()
	Sounds.play(&"victory", -4.0)
	finished.emit(mission, reward)


# --- Sinais e alvo ---------------------------------------------------------------

func refresh_signs() -> void:
	var mission := MissionLog.active()
	for giver: String in _signs:
		var text := ""
		if mission == null:
			var offer := MissionLog.for_giver(giver)
			if offer and MissionLog.state_of(offer) == MissionLog.State.AVAILABLE:
				text = "!"
		elif _is_waiting(mission, giver):
			text = "?"
		_signs[giver].text = text


func sign_text(giver: String) -> String:
	return _signs[giver].text if _signs.has(giver) else ""


## Este morador espera o jogador agora?
func _is_waiting(mission: MissionData, giver: String) -> bool:
	if MissionLog.objective_done():
		return giver == mission.giver
	if mission.kind == MissionData.Kind.VISIT:
		if not MissionLog.is_started():
			return giver == mission.giver
		var index := mission.visit_givers.find(giver)
		return index >= 0 and not MissionLog.picked().has(index)
	return mission.kind == MissionData.Kind.CARRY and giver == mission.giver


## Para onde o marcador aponta. Vector3.INF = sem alvo.
func target_position() -> Vector3:
	var mission := MissionLog.active()
	if mission == null or player == null:
		return Vector3.INF
	var candidates: Array[Vector3] = []
	var carrying_item := player.carrying != null and player.carrying.has_meta("mission_index")
	if not MissionLog.objective_done() and mission.kind != MissionData.Kind.VISIT and not carrying_item:
		for prop: Node3D in _props.values():
			candidates.append(prop.global_position)
	else:
		for giver: String in giver_positions:
			if _is_waiting(mission, giver):
				candidates.append(giver_positions[giver])
	var best := Vector3.INF
	for candidate in candidates:
		if best == Vector3.INF or _flat_distance(candidate, player.global_position) < _flat_distance(best, player.global_position):
			best = candidate
	return best


func _update_arrow() -> void:
	var target := target_position()
	var mission := MissionLog.active()
	# Sobre pessoas já existe o "?"; a seta marca só os objetos.
	_arrow.visible = target != Vector3.INF and mission.kind != MissionData.Kind.VISIT \
		and not MissionLog.objective_done() and not (player.carrying and player.carrying.has_meta("mission_index"))
	if _arrow.visible:
		_arrow.global_position = target + Vector3(0, 1.1 + sin(_clock * 4.0) * 0.15, 0)
		_arrow.rotation.y = _clock * 2.0


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
