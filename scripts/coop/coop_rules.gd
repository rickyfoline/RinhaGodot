class_name CoopRules
extends Resource
## Números do galinheiro. Arquivo: res://data/coop/coop_rules.tres.

## Ração que o galinheiro usa para alimentar.
@export var feed_item: ItemData
## Cansaço tirado por descanso com o papo cheio (com o papo vazio tira metade).
@export var rest_recovery: float = 40.0
## Saciedade gasta a cada descanso.
@export var rest_satiety_cost: float = 10.0
## Rações no Bolso num jogo novo.
@export var starting_feed: int = 3
