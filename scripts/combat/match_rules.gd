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

## Quando a vida NÃO volta cheia: parte da vida que falta que o galo recupera no
## intervalo entre rounds, com fadiga 0 (cai até 0 com fadiga máxima).
@export_range(0.0, 1.0, 0.05) var between_round_heal: float = 0.5

@export_group("Fadiga")
## Fadiga máxima. Chegar aqui na luta = derrota parcial (ou vitória por pontos, se for o oponente).
## Começar a luta com fadiga nesse valor = o galo não pode lutar.
@export var max_fatigue: float = 100.0
## Fadiga ganha por segundo de round, para um galo com Estamina 100.
## Mais Estamina = sobe mais devagar (taxa × 100 / Estamina).
@export var fatigue_per_second: float = 0.3
## Fadiga extra a cada ataque que o galo dá.
@export var fatigue_per_attack: float = 0.2
## Desgaste permanente somado depois de cada luta (nunca volta).
@export var wear_per_match: float = 4.0

@export_group("Itens")
## Duração do "ROUND X" quando o jogador tem item de luta (tempo para apertar F).
@export var pre_round_with_item: float = 2.0

@export_group("Aposta zero")
## Luta com aposta 0 não deixa cansaço, desgaste nem fome (o Zé Ninguém consegue treinar sem dinheiro).
@export var free_fights_cost_nothing: bool = true

@export_group("Saciedade")
## Saciedade perdida a cada luta (vença ou perca).
@export var satiety_per_match: float = 25.0
## Quanto a fome tira no máximo de Força e Velocidade de Ataque (0,3 = papo vazio luta a 70%).
@export_range(0.0, 0.9, 0.05) var hunger_max_penalty: float = 0.3

@export_group("Regeneração de vida")
## Vida recuperada por segundo durante o round com fadiga 0.
@export var regen_base: float = 3.0
## Vida por segundo perto da fadiga máxima. Nunca chega a 0.
@export var regen_min: float = 0.3
## Formato da queda: 1 = linha reta; maior que 1 = cai rápido no começo.
@export_range(0.2, 4.0, 0.1) var regen_curve: float = 1.0


@export_group("Mana")
## Mana ganha a cada acerto normal.
@export var mana_per_hit: float = 12.0
## Mana ganha num acerto crítico.
@export var mana_per_critical: float = 18.0
## Mana ganha ao levar um golpe (freio contra bola de neve).
@export var mana_when_hit: float = 5.0

@export_group("Oponente")
## Depois que a mana do oponente enche, ele espera um tempo sorteado entre estes valores para usar a habilidade.
@export var enemy_ability_delay_min: float = 0.5
@export var enemy_ability_delay_max: float = 2.0


## Vida por segundo conforme o descanso do galo (1 = fadiga 0, 0 = fadiga máxima).
func health_regen_for(freshness: float) -> float:
	return regen_min + (regen_base - regen_min) * pow(clampf(freshness, 0.0, 1.0), regen_curve)
