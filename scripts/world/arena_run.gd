class_name ArenaRun
extends RefCounted
## Progresso da arena guardado em GameState.arena_progress:
##   {"arena": "<caminho do .tres>", "fight": <índice da próxima luta>}
## Sair para o mundo mantém. Entrar no galinheiro (ou "Voltar ao galinheiro") zera.


static func _state() -> Node:
	return Engine.get_main_loop().root.get_node_or_null("GameState")


## Índice da próxima luta nesta arena (0 se nunca começou ou se era outra arena).
static func next_fight(arena: ArenaData) -> int:
	var gs := _state()
	if gs == null or gs.arena_progress.get("arena", "") != arena.resource_path:
		return 0
	return clampi(int(gs.arena_progress.get("fight", 0)), 0, arena.fight_count() - 1)


static func set_fight(arena: ArenaData, index: int) -> void:
	var gs := _state()
	if gs:
		gs.arena_progress = {"arena": arena.resource_path, "fight": index}


static func reset() -> void:
	var gs := _state()
	if gs:
		gs.arena_progress = {}


## Registra o resultado. Retorna true se a arena foi completada agora.
static func record_result(arena: ArenaData, fight_index: int, player_won: bool) -> bool:
	if not player_won:
		set_fight(arena, fight_index)  # Perdeu: tenta a mesma luta de novo.
		return false
	if fight_index + 1 >= arena.fight_count():
		reset()
		return true
	set_fight(arena, fight_index + 1)
	return false
