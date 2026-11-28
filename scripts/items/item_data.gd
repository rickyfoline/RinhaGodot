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
## Vida curada (itens HEAL).
@export var heal_amount: float = 0.0
## Status aplicado (itens FIGHT).
@export var effect: StatusEffect
