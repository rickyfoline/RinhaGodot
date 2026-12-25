class_name Tutorial
extends RefCounted
## Tutorial guiado e dicas de primeira vez. O estado mora em GameState.tutorial:
##   {"finished": bool, "events": [eventos já feitos], "seen": [dicas já vistas]}
## Qualquer sistema avisa o que aconteceu com Tutorial.notify(&"evento").

const STEPS_FOLDER := "res://data/tutorial/steps/"
const TOPICS_FOLDER := "res://data/tutorial/topics/"
## Prêmio por terminar (quem pula não recebe).
const REWARD_MONEY := 10

## false nos testes que não são de tutorial.
static var enabled := true
static var _steps: Array[TutorialStep] = []
static var _topics: Array[GuideTopic] = []


static func _state() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("GameState")


static func _all_steps() -> Array[TutorialStep]:
	if _steps.is_empty():
		for file in ResourceLoader.list_directory(STEPS_FOLDER):
			_steps.append(load(STEPS_FOLDER + file))
		_steps.sort_custom(func(a: TutorialStep, b: TutorialStep) -> bool: return a.order < b.order)
	return _steps


static func topics() -> Array[GuideTopic]:
	if _topics.is_empty():
		for file in ResourceLoader.list_directory(TOPICS_FOLDER):
			_topics.append(load(TOPICS_FOLDER + file))
		_topics.sort_custom(func(a: GuideTopic, b: GuideTopic) -> bool: return a.order < b.order)
	return _topics


# --- Passos ----------------------------------------------------------------------

## Passos do personagem atual (o Zé Ninguém tem um a mais: conseguir o galo).
static func steps() -> Array[TutorialStep]:
	var gs := _state()
	var character: int = gs.character_type if gs else 0
	return _all_steps().filter(func(s: TutorialStep) -> bool:
		return s.only_character == 0 or s.only_character == character)


static func is_active() -> bool:
	var gs := _state()
	return enabled and gs != null and gs.has_game() and not gs.tutorial.get("finished", false)


static func _is_done(step: TutorialStep) -> bool:
	var gs := _state()
	if gs.tutorial.get("events", []).has(String(step.event)):
		return true
	# Coisas já resolvidas no save, mesmo sem o tutorial ter visto.
	match step.event:
		&"feed_sack":
			return gs.feed_sack_stored
		&"rooster_stored":
			return not gs.owned_roosters.is_empty()
	return false


## Primeiro passo ainda não feito (null = tutorial desligado ou terminado).
static func current_step() -> TutorialStep:
	if not is_active():
		return null
	for step in steps():
		if not _is_done(step):
			return step
	return null


## Posição do passo atual, começando em 1.
static func step_number() -> int:
	return steps().find(current_step()) + 1


## Avisa que algo aconteceu. Fazer um passo antes da hora também vale.
static func notify(event: StringName) -> void:
	if not is_active():
		return
	var gs := _state()
	var events: Array = gs.tutorial.get_or_add("events", [])
	if events.has(String(event)):
		return
	events.append(String(event))
	if current_step() == null:
		gs.tutorial["finished"] = true
		if not gs.tutorial.get("rewarded", false):
			gs.tutorial["rewarded"] = true
			gs.money += REWARD_MONEY
			gs.tutorial_rewarded.emit(REWARD_MONEY)
	gs.tutorial_changed.emit()


static func skip() -> void:
	var gs := _state()
	if gs:
		gs.tutorial["finished"] = true
		gs.tutorial_changed.emit()


## Recomeça os passos e volta a mostrar as dicas. O prêmio só sai uma vez.
static func restart() -> void:
	var gs := _state()
	if gs:
		gs.tutorial = {"rewarded": gs.tutorial.get("rewarded", false)}
		gs.tutorial_changed.emit()


# --- Dicas -----------------------------------------------------------------------

static func has_seen(id: StringName) -> bool:
	var gs := _state()
	return not enabled or gs == null or gs.tutorial.get("seen", []).has(String(id))


static func mark_seen(id: StringName) -> void:
	if not has_seen(id):
		_state().tutorial.get_or_add("seen", []).append(String(id))


## Mostra o assunto do guia como dica, só na primeira vez. O cartão vira filho de `parent`.
static func show_tip_once(id: StringName, parent: Node) -> TipCard:
	var settings := parent.get_node_or_null("/root/Settings")
	if has_seen(id) or (settings and not settings.tips):
		return null
	for topic in topics():
		if topic.id == id:
			mark_seen(id)
			var card := TipCard.new()
			card.topic = topic
			parent.add_child(card)
			return card
	return null
