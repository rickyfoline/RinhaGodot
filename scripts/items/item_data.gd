class_name ItemData
extends Resource
## Um item que se compra nas lojas e vai para o Bolso (GameState.inventory, pelo id).
## Arquivos em res://data/items/.

enum Kind { FEED, HEAL, FIGHT }

@export var id: StringName = &""
@export var display_name: String = "Item"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var price: int = 5
@export var kind: Kind = Kind.FEED
## Lojas que vendem (&"farm_store", &"bar", &"newsstand"...).
@export var shops: Array[StringName] = []
## Reputação mínima para comprar.
@export var min_reputation: int = 0

@export_group("Efeito")
## Saciedade que a ração dá ao galo (itens FEED).
@export var satiety_gain: float = 0.0
## Cansaço que a cura tira do galo (itens HEAL, usados entre as lutas).
@export var tiredness_relief: float = 0.0
## Status aplicado no galo ao usar (itens FIGHT, 1x entre rounds).
@export var effect: StatusEffect


## Frase curta do efeito, para a loja e a HUD.
func effect_text() -> String:
	match kind:
		Kind.FEED:
			return "Saciedade +%d" % roundi(satiety_gain)
		Kind.HEAL:
			return "Cansaço −%d (entre as lutas, até 2 por intervalo)" % roundi(tiredness_relief)
		Kind.FIGHT:
			if effect:
				return "%s por %ds (1 vez entre rounds, tecla F na luta)" % [effect.display_name, roundi(effect.duration)]
	return ""
