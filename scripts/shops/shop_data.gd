class_name ShopData
extends Resource
## Uma loja: nome, frase do dono e a lista de itens à venda.
## A mesma tela (ShopScreen) serve para todas as lojas. Arquivos em res://data/shops/.

@export var id: StringName = &""
@export var display_name: String = "Loja"
@export_multiline var greeting: String = ""
@export var items: Array[ItemData] = []
