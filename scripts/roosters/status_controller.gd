class_name StatusController
extends Node
## Cuida dos status ativos de um galo: aplica, conta o tempo, tira quando expira
## e calcula os atributos efetivos. Fica como filho do galo na arena.
##
## Os atributos efetivos são recalculados a partir dos atributos base sempre
## que um status entra ou sai. A vida atual NÃO é mexida aqui: quem controla a
## vida é o galo. O Sangramento só avisa o dano pelo sinal `damage_tick`.

## Um status entrou (ou foi renovado).
signal status_applied(effect: StatusEffect)
## Um status saiu (expirou ou foi removido).
signal status_removed(effect: StatusEffect)
## Os atributos efetivos mudaram.
signal stats_changed(effective: RoosterStats)
## Dano de status (Sangramento), uma vez por segundo.
signal damage_tick(amount: float, effect: StatusEffect)

## Intervalo entre os danos de Sangramento, em segundos.
const TICK_INTERVAL := 1.0

## Atributos sem status (do galo do jogador ou da espécie).
var base_stats: RoosterStats:
	set(value):
		base_stats = value
		_recalculate()
## Atributos com os status aplicados. Leia daqui no combate.
var effective_stats: RoosterStats

## id do status → {effect, time_left, tick}
var _active: Dictionary = {}


## Aplica um status. Se já estiver ativo, renova o tempo (não acumula).
func apply_status(effect: StatusEffect) -> void:
	if effect == null:
		return
	if not effect.is_implemented:
		push_warning("Status '%s' ainda não tem efeito no MVP." % effect.display_name)
		return
	var renewed := _active.has(effect.id)
	_active[effect.id] = {"effect": effect, "time_left": effect.duration, "tick": 0.0}
	if not renewed:
		_recalculate()
	status_applied.emit(effect)


## Tira um status antes do tempo.
func remove_status(id: StringName) -> void:
	if not _active.has(id):
		return
	var effect: StatusEffect = _active[id].effect
	_active.erase(id)
	_recalculate()
	status_removed.emit(effect)


## Tira todos os status (fim de round ou de luta).
func clear_all() -> void:
	for id in _active.keys():
		remove_status(id)


func has_status(id: StringName) -> bool:
	return _active.has(id)


## Segundos restantes do status (0 se não estiver ativo, INF se permanente).
func time_left(id: StringName) -> float:
	if not _active.has(id):
		return 0.0
	var entry: Dictionary = _active[id]
	return INF if entry.effect.is_permanent else float(entry.time_left)


## Status ativos, na ordem em que entraram.
func active_effects() -> Array[StatusEffect]:
	var list: Array[StatusEffect] = []
	for entry in _active.values():
		list.append(entry.effect)
	return list


func _process(delta: float) -> void:
	advance(delta)


## Avança o tempo dos status. Separado do _process para os testes poderem
## simular segundos sem esperar.
func advance(delta: float) -> void:
	for id in _active.keys():
		var entry: Dictionary = _active[id]
		var effect: StatusEffect = entry.effect
		if effect.damage_per_second > 0.0:
			entry.tick += delta
			while entry.tick >= TICK_INTERVAL - 0.0001:  # folga para erro de arredondamento
				entry.tick -= TICK_INTERVAL
				damage_tick.emit(effect.damage_per_second * TICK_INTERVAL, effect)
		if effect.is_permanent:
			continue
		entry.time_left -= delta
		if entry.time_left <= 0.0001:
			remove_status(id)


func _recalculate() -> void:
	if base_stats == null:
		effective_stats = null
		return
	effective_stats = base_stats.duplicate()
	for entry in _active.values():
		var effect: StatusEffect = entry.effect
		if effect.damage_per_second > 0.0 and effect.value == 0.0 \
				and effect.modifier != StatusEffect.ModifierType.NULLIFY \
				and effect.modifier != StatusEffect.ModifierType.MAXIMIZE:
			continue  # Só causa dano, não muda atributo.
		var current := effective_stats.get_attribute(effect.attribute)
		effective_stats.set_attribute(effect.attribute, effect.modify(current))
	stats_changed.emit(effective_stats)
