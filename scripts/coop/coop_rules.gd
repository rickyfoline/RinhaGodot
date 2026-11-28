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
## Tempo (segundos reais) que o galo fica preso na baia depois de descansar.
@export var rest_cooldown: float = 600.0
## Tempo (segundos reais) para o ovo chocar.
@export var egg_hatch_time: float = 600.0
## Saciedade que cada pai gasta para pôr um ovo.
@export var egg_satiety_cost: float = 20.0
