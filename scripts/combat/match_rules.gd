class_name MatchRules
extends Resource
## Regras da luta. Arquivo: res://data/match_rules.tres
## Para ajustar: clique no .tres no FileSystem e edite no Inspector.

@export_group("Dano (fórmula A do GDD 13.1)")
## Dano base de cada acerto = Força × este valor.
@export var damage_multiplier: float = 1.0
## Variância do dano. 0.2 = sorteia entre 80% e 120% do dano base.
## Com 0, o dano é sempre igual (equivale à fórmula C sem mitigação).
@export_range(0.0, 1.0) var damage_variance: float = 0.2
## O crítico multiplica o dano por este valor.
@export var critical_multiplier: float = 1.5

@export_group("Ritmo")
## Segundos entre o começo da luta e o primeiro ataque.
@export var start_delay: float = 1.0
## Segundos entre os rounds (tempo para ver quem ganhou o round).
@export var round_break: float = 2.5

@export_group("Rounds (GDD seção 4)")
## Duração máxima de cada round. Se o tempo acabar, ganha quem tiver maior % de vida.
@export var round_time_limit: float = 30.0
## Rounds necessários para vencer a luta (2 = melhor de 3).
@export var rounds_to_win: int = 2
## true = a vida volta cheia a cada round e o nocaute vale só o round.
## false = a vida continua entre os rounds e o nocaute encerra a luta na hora.
@export var health_resets_each_round: bool = true
## true = a mana que sobra passa para o próximo round (dá para guardar a habilidade).
## false = a mana volta a 0 no começo de cada round.
@export var mana_carries_over: bool = true

@export_group("Oponente")
## Depois que a mana do oponente enche, ele espera um tempo sorteado entre estes valores para usar a habilidade.
@export var enemy_ability_delay_min: float = 0.5
@export var enemy_ability_delay_max: float = 2.0
