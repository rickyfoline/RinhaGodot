class_name AbilityData
extends Resource
## Uma habilidade (a "carta" que o jogador ativa quando tem mana suficiente).
## Cada habilidade é um arquivo .tres em res://data/abilities/.
## Para ajustar: clique no .tres e edite no Inspector.

enum Kind {
	PRECISE_PECK, ## Bicada Certeira: o próximo ataque sai na hora, sempre acerta e multiplica o dano.
	BLEED,        ## Esporada: aplica Sangramento no oponente (dano por segundo).
	RAGE,         ## Fúria: aumenta a Velocidade de Ataque por um tempo.
}

## Nome que aparece no botão e na tela.
@export var display_name: String = "Habilidade"
## Frase curta explicando o efeito (aparece na tela de escolha).
@export_multiline var description: String = ""
@export var kind: Kind = Kind.PRECISE_PECK
## Cor do texto e do botão.
@export var color: Color = Color(1.0, 0.8, 0.2)
## Quanta mana a habilidade gasta. Fortes = 100 (mana cheia), fracas = 40.
## Com 100 de mana e custo 40, dá para usar duas vezes seguidas.
@export_range(1.0, 100.0) var mana_cost: float = 100.0

@export_group("Bicada Certeira")
## Multiplicador do dano da bicada.
@export var damage_multiplier: float = 3.0

@export_group("Sangramento")
## Dano por segundo enquanto sangra.
@export var bleed_damage_per_second: float = 4.0

@export_group("Fúria")
## +0.5 = 50% mais ataques por segundo.
@export var attack_speed_bonus: float = 0.5

@export_group("Duração")
## Duração do efeito (Sangramento e Fúria), em segundos.
@export var duration: float = 6.0
