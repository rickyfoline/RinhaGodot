extends Node
## Estado global do jogo (autoload "GameState").
## Tudo que precisa sobreviver à troca de cena mora aqui: dinheiro, reputação,
## personagem escolhido, galos, inventário e progresso da arena.
## O SaveManager grava e lê este estado (to_dict / from_dict).
##
## Os sistemas que usam cada campo chegam fase a fase (galos desde a Fase 3).

signal money_changed(value: int)
signal reputation_changed(value: int)
## Missão aceita, avançada, entregue ou abandonada (MissionLog).
signal missions_changed
## O passo do tutorial mudou (Tutorial).
signal tutorial_changed
## O tutorial foi terminado e o prêmio pago.
signal tutorial_rewarded(amount: int)

## Tipo de personagem escolhido na Fase 1.
enum CharacterType { NONE, HEIR, NOBODY }

var money: int = 0:
	set(value):
		money = maxi(value, 0)
		money_changed.emit(money)

var reputation: int = 0:
	set(value):
		reputation = value
		reputation_changed.emit(reputation)

var character_type: CharacterType = CharacterType.NONE
## Galos do jogador.
var owned_roosters: Array[RoosterData] = []
## Inventário: id do item → quantidade (Fase 2).
var inventory: Dictionary = {}
var inventory_capacity: int = 6
## Progresso da arena atual (Fase 7): região, arena e índice da luta.
var arena_progress: Dictionary = {}
## Baias do galinheiro: quantos galos dá para ter (mínimo 2, para dar para criar).
var coop_slots: int = 2
## Índice em owned_roosters do galo que vai para a luta.
var active_index: int = 0
## Ovo no ninho: {} ou {"ready_at": hora Unix, "rooster": dicionário do filhote}.
var egg: Dictionary = {}
## Só para testes: soma segundos ao relógio (descanso e ovo usam o relógio real).
var time_offset: float = 0.0
## Vizinhos que já tiveram o galo roubado (Fase 1, Zé Ninguém).
var stolen_from: Array[String] = []
## Curas que ainda dá para usar até a próxima luta (GDD: até 2 entre as lutas).
const HEAL_USES_PER_BREAK := 2
var heal_uses_left: int = HEAL_USES_PER_BREAK
## O saco de ração do quintal já foi guardado no galinheiro (Fase 2; 1 vez por jogo).
var feed_sack_stored: bool = false
## Missões (ver MissionLog): {"active", "progress", "picked", "cooldowns", "done"}.
var missions: Dictionary = {}
## Tutorial (ver o autoload Tutorial): {"finished", "events", "tips"}.
var tutorial: Dictionary = {}


## Volta tudo ao estado de um jogo novo.
func reset_new_game() -> void:
	money = 0
	reputation = 0
	character_type = CharacterType.NONE
	owned_roosters = []
	inventory = {}
	inventory_capacity = 6
	arena_progress = {}
	heal_uses_left = HEAL_USES_PER_BREAK
	stolen_from = []
	coop_slots = 2
	active_index = 0
	egg = {}
	feed_sack_stored = false
	missions = {}
	tutorial = {}


## Começa um jogo novo com o personagem escolhido na Fase 1.
func start_new_game(option: CharacterOption) -> void:
	reset_new_game()
	character_type = option.character_type as CharacterType
	money = option.starting_money
	reputation = option.starting_reputation
	if option.starter_species:
		owned_roosters.append(RoosterData.create_random(option.starter_species, option.starter_nickname))
	if option.starting_feed > 0:
		add_item(&"feed_corn", option.starting_feed)


## Relógio usado pelo descanso e pelo ovo (segundos Unix, continua com o jogo fechado).
func now() -> float:
	return Time.get_unix_time_from_system() + time_offset


## Galo que vai para a luta (null se não tem galo).
func active_rooster() -> RoosterData:
	if owned_roosters.is_empty():
		return null
	active_index = clampi(active_index, 0, owned_roosters.size() - 1)
	return owned_roosters[active_index]


func has_free_slot() -> bool:
	return owned_roosters.size() < coop_slots


## Põe um galo numa baia livre. Retorna false se o galinheiro está cheio.
func add_rooster(rooster: RoosterData) -> bool:
	if rooster == null or not has_free_slot():
		return false
	owned_roosters.append(rooster)
	return true


## Tira um galo (venda). Ajusta qual é o galo da luta.
func remove_rooster(rooster: RoosterData) -> void:
	var index := owned_roosters.find(rooster)
	if index < 0:
		return
	owned_roosters.remove_at(index)
	if active_index >= index and active_index > 0:
		active_index -= 1


## Já existe um jogo em andamento (personagem escolhido)?
func has_game() -> bool:
	return character_type != CharacterType.NONE


## Quantidade de um item no Bolso.
func item_count(id: StringName) -> int:
	return int(inventory.get(String(id), 0))


## Põe itens no Bolso. Cada tipo de item ocupa um espaço (limite: inventory_capacity).
## Retorna false se não couber um tipo novo.
func add_item(id: StringName, amount := 1) -> bool:
	var key := String(id)
	if amount <= 0:
		return false
	if not inventory.has(key) and inventory.size() >= inventory_capacity:
		return false
	inventory[key] = item_count(id) + amount
	return true


## Tira itens do Bolso. Retorna false se não há o bastante.
func remove_item(id: StringName, amount := 1) -> bool:
	var have := item_count(id)
	if amount <= 0 or have < amount:
		return false
	if have == amount:
		inventory.erase(String(id))
	else:
		inventory[String(id)] = have - amount
	return true


## Fecha uma luta: soma o prêmio e muda a reputação.
func apply_match_result(prize: int, reputation_change: int) -> void:
	money += prize
	reputation += reputation_change


## Converte o estado num dicionário simples (para salvar em JSON).
func to_dict() -> Dictionary:
	return {
		"version": 1,
		"money": money,
		"reputation": reputation,
		"character_type": int(character_type),
		"owned_roosters": owned_roosters.map(func(r: RoosterData) -> Dictionary: return r.to_dict()),
		"inventory": inventory.duplicate(true),
		"inventory_capacity": inventory_capacity,
		"arena_progress": arena_progress.duplicate(true),
		"stolen_from": stolen_from.duplicate(),
		"coop_slots": coop_slots,
		"active_index": active_index,
		"egg": egg.duplicate(true),
		"feed_sack_stored": feed_sack_stored,
		"missions": missions.duplicate(true),
		"tutorial": tutorial.duplicate(true),
	}


## Restaura o estado a partir de um dicionário salvo. Campos ausentes ficam no padrão.
func from_dict(data: Dictionary) -> void:
	reset_new_game()
	money = int(data.get("money", 0))
	reputation = int(data.get("reputation", 0))
	character_type = int(data.get("character_type", CharacterType.NONE)) as CharacterType
	for rooster_data in data.get("owned_roosters", []):
		var rooster := RoosterData.from_dict(rooster_data)
		if rooster:
			owned_roosters.append(rooster)
	inventory = data.get("inventory", {})
	inventory_capacity = int(data.get("inventory_capacity", 6))
	arena_progress = data.get("arena_progress", {})
	for who in data.get("stolen_from", []):
		stolen_from.append(String(who))
	coop_slots = maxi(int(data.get("coop_slots", 2)), 2)
	active_index = int(data.get("active_index", 0))
	egg = data.get("egg", {})
	feed_sack_stored = bool(data.get("feed_sack_stored", false))
	missions = data.get("missions", {})
	tutorial = data.get("tutorial", {})
