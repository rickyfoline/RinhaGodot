class_name ArenaData
extends Resource
## Uma arena: a sequência de oponentes e a recompensa por completar.
## Arquivo em res://data/world/. A ordem da lista é a ordem das lutas.

@export var id: StringName = &""
@export var display_name: String = "Arena"
## Oponentes em ordem de dificuldade (Luta 1, Luta 2, ...).
@export var opponents: Array[OpponentProfile] = []
## Reputação extra ao vencer a última luta.
@export var completion_reputation: int = 5
## Dinheiro extra ao vencer a última luta.
@export var completion_money: int = 30


func fight_count() -> int:
	return opponents.size()
