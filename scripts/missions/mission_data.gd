class_name MissionData
extends Resource
## Uma missão que paga sem precisar lutar. Cada missão é um .tres em res://data/missions/.
## Para criar outra, duplique um arquivo e mude os campos no Inspector.

enum Kind {
	COLLECT,  ## Achar itens espalhados (basta encostar neles).
	CARRY,    ## Carregar objetos no colo, um por vez, até quem pediu.
	VISIT,    ## Pegar a encomenda com quem pediu e entregar a vários moradores.
}

@export var id: StringName = &""
@export var title: String = "Missão"
## Quem pede: o nome do vizinho ou do lugar no mundo.
@export var giver: String = ""
@export_multiline var description: String = ""
@export_multiline var offer_line: String = ""
@export_multiline var done_line: String = ""
@export var order: int = 0

@export_group("Objetivo")
@export var kind: Kind = Kind.COLLECT
@export var item_name: String = "item"
@export var item_name_plural: String = "itens"
## Visual do objeto (ver MissionProps).
@export var item_visual: StringName = &"egg"
## Onde os objetos aparecem no mundo (COLLECT e CARRY).
@export var points: PackedVector3Array = []
## Quem recebe a encomenda (VISIT).
@export var visit_givers: PackedStringArray = []
## Os objetos fogem do jogador (pintinhos).
@export var runaway: bool = false
## Prazo em segundos depois de pegar a encomenda (VISIT). 0 = sem prazo.
@export var time_limit: float = 0.0
## Depois do objetivo, precisa voltar a quem pediu para receber.
@export var return_to_giver: bool = true

@export_group("Recompensa")
@export var reward_money: int = 10
@export var reward_reputation: int = 1
@export var reward_item: StringName = &""
@export var reward_item_amount: int = 0
## Segundos até a missão poder ser feita de novo (hora real).
@export var cooldown: float = 300.0


## Quantos objetos ou entregas a missão tem.
func goal() -> int:
	return visit_givers.size() if kind == Kind.VISIT else points.size()


func reward_text() -> String:
	var parts := PackedStringArray(["R$%d" % reward_money])
	if reward_reputation != 0:
		parts.append("reputação %+d" % reward_reputation)
	if reward_item != &"" and reward_item_amount > 0:
		var item := ItemCatalog.get_item(reward_item)
		parts.append("%d× %s" % [reward_item_amount, item.display_name if item else String(reward_item)])
	return "  •  ".join(parts)
