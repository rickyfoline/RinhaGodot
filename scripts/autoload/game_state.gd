extends Node
## Estado global do jogo (autoload "GameState").
## Tudo que precisa sobreviver à troca de cena mora aqui: dinheiro, reputação,
## personagem escolhido, galos, inventário e progresso da arena.
## O SaveManager grava e lê este estado (to_dict / from_dict).
##
## Fase 0: só a estrutura. Os sistemas que usam cada campo chegam nas próximas fases.

signal money_changed(value: int)
signal reputation_changed(value: int)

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
## Galos do jogador (vira Array[RoosterData] na Fase 3). Por enquanto, dicionários.
var owned_roosters: Array = []
## Inventário: id do item → quantidade (Fase 2).
var inventory: Dictionary = {}
var inventory_capacity: int = 6
## Progresso da arena atual (Fase 7): região, arena e índice da luta.
var arena_progress: Dictionary = {}
## Valor apostado na luta atual (Fase 5).
var current_bet: int = 0


## Volta tudo ao estado de um jogo novo.
func reset_new_game() -> void:
	money = 0
	reputation = 0
	character_type = CharacterType.NONE
	owned_roosters = []
	inventory = {}
	inventory_capacity = 6
	arena_progress = {}
	current_bet = 0


## Converte o estado num dicionário simples (para salvar em JSON).
func to_dict() -> Dictionary:
	return {
		"version": 1,
		"money": money,
		"reputation": reputation,
		"character_type": int(character_type),
		"owned_roosters": owned_roosters.duplicate(true),
		"inventory": inventory.duplicate(true),
		"inventory_capacity": inventory_capacity,
		"arena_progress": arena_progress.duplicate(true),
	}


## Restaura o estado a partir de um dicionário salvo. Campos ausentes ficam no padrão.
func from_dict(data: Dictionary) -> void:
	reset_new_game()
	money = int(data.get("money", 0))
	reputation = int(data.get("reputation", 0))
	character_type = int(data.get("character_type", CharacterType.NONE)) as CharacterType
	owned_roosters = data.get("owned_roosters", [])
	inventory = data.get("inventory", {})
	inventory_capacity = int(data.get("inventory_capacity", 6))
	arena_progress = data.get("arena_progress", {})
