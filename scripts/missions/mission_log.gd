class_name MissionLog
extends RefCounted
## Regras e estado das missões. O estado mora em GameState.missions e vai para o save:
##   {"active": id, "progress": n, "picked": [índices feitos], "started": bool,
##    "cooldowns": {id: hora Unix}, "done": {id: vezes}}
## Só uma missão fica ativa por vez. O mundo (MissionRunner) cuida dos objetos 3D.

const FOLDER := "res://data/missions/"

enum State { AVAILABLE, ACTIVE, COOLDOWN }

static var _catalog: Array[MissionData] = []


static func _state() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("GameState")


## Todas as missões, na ordem do campo `order`.
static func catalog() -> Array[MissionData]:
	if _catalog.is_empty():
		for file in ResourceLoader.list_directory(FOLDER):
			var mission := load(FOLDER + file) as MissionData
			if mission:
				_catalog.append(mission)
		_catalog.sort_custom(func(a: MissionData, b: MissionData) -> bool: return a.order < b.order)
	return _catalog


static func get_mission(id: StringName) -> MissionData:
	for mission in catalog():
		if mission.id == id:
			return mission
	return null


static func for_giver(giver: String) -> MissionData:
	for mission in catalog():
		if mission.giver == giver:
			return mission
	return null


## Missão em andamento (null = nenhuma).
static func active() -> MissionData:
	var gs := _state()
	return get_mission(StringName(gs.missions.get("active", ""))) if gs else null


static func progress() -> int:
	return picked().size()


## Índices dos objetos já entregues (ou dos moradores já visitados).
static func picked() -> Array[int]:
	var result: Array[int] = []
	var gs := _state()
	if gs:
		for index in gs.missions.get("picked", []):
			result.append(int(index))  # O JSON do save devolve números com vírgula.
	return result


## Encomenda já retirada? (só importa nas missões VISIT)
static func is_started() -> bool:
	var gs := _state()
	return gs != null and bool(gs.missions.get("started", false))


static func objective_done() -> bool:
	var mission := active()
	return mission != null and progress() >= mission.goal()


static func cooldown_left(mission: MissionData) -> int:
	var gs := _state()
	if gs == null:
		return 0
	return maxi(ceili(float(gs.missions.get("cooldowns", {}).get(String(mission.id), 0.0)) - gs.now()), 0)


static func times_done(mission: MissionData) -> int:
	var gs := _state()
	return int(gs.missions.get("done", {}).get(String(mission.id), 0)) if gs else 0


static func state_of(mission: MissionData) -> State:
	if active() == mission:
		return State.ACTIVE
	return State.COOLDOWN if cooldown_left(mission) > 0 else State.AVAILABLE


## Aceita a missão. Retorna false se já há outra em andamento ou se ela ainda não voltou.
static func accept(mission: MissionData) -> bool:
	var gs := _state()
	if gs == null or mission == null or active() != null or cooldown_left(mission) > 0:
		return false
	gs.missions["active"] = String(mission.id)
	gs.missions["picked"] = []
	gs.missions["started"] = false
	gs.missions_changed.emit()
	Tutorial.notify(&"mission_accepted")
	return true


## Desiste da missão ativa, sem punição.
static func abandon() -> void:
	_clear_active()
	var gs := _state()
	if gs:
		gs.missions_changed.emit()


static func _clear_active() -> void:
	var gs := _state()
	if gs:
		for key in ["active", "picked", "started"]:
			gs.missions.erase(key)


## Marca a encomenda como retirada (true) ou recomeça a entrega (false).
static func set_started(started: bool) -> void:
	var gs := _state()
	if gs == null or active() == null:
		return
	gs.missions["started"] = started
	if not started:
		gs.missions["picked"] = []
	gs.missions_changed.emit()


## Marca um objeto ou entrega como feito. Retorna false se já estava.
static func mark_done(index: int) -> bool:
	var gs := _state()
	var mission := active()
	if gs == null or mission == null or index < 0 or index >= mission.goal() or picked().has(index):
		return false
	var list := picked()
	list.append(index)
	gs.missions["picked"] = list
	gs.missions_changed.emit()
	return true


## Fecha a missão com o objetivo cumprido e paga. Retorna o texto da recompensa ("" se não deu).
static func complete() -> String:
	var gs := _state()
	var mission := active()
	if gs == null or mission == null or not objective_done():
		return ""
	var key := String(mission.id)
	var done: Dictionary = gs.missions.get_or_add("done", {})
	done[key] = int(done.get(key, 0)) + 1
	var cooldowns: Dictionary = gs.missions.get_or_add("cooldowns", {})
	cooldowns[key] = gs.now() + mission.cooldown
	_clear_active()
	gs.money += mission.reward_money
	gs.reputation += mission.reward_reputation
	var text := mission.reward_text()
	if mission.reward_item != &"" and mission.reward_item_amount > 0:
		if not gs.add_item(mission.reward_item, mission.reward_item_amount):
			text += " (Bolso cheio: o item ficou para trás)"
	gs.missions_changed.emit()
	Tutorial.notify(&"mission_completed")
	return text


## Frase curta do que fazer agora (rastreador do HUD e tela de missões).
static func objective_text() -> String:
	var mission := active()
	if mission == null:
		return ""
	if objective_done():
		return "Volte e fale com %s" % mission.giver
	if mission.kind == MissionData.Kind.VISIT and not is_started():
		return "Pegue as %s em: %s" % [mission.item_name_plural, mission.giver]
	var verb: String = ["Ache", "Leve até %s:" % mission.giver, "Entregue"][mission.kind]
	return "%s %s  %d/%d" % [verb, mission.item_name_plural, progress(), mission.goal()]
