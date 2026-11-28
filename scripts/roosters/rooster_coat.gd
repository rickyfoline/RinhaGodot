class_name RoosterCoat
extends Resource
## Uma pelagem (cor do corpo) de galo. Cada pelagem é um .tres em res://data/coats/.
## A pelagem só troca as cores do corpo, das asas e do peito. A crista e as pontas
## da cauda ficam com a cor do tier (ver CoatRules), para a raridade ser visível.

@export var id: StringName = &""
## Nome mostrado no jogo (ex.: "Carijó").
@export var display_name: String = "Pelagem"
## Ligado = mantém as cores originais da espécie (não pinta o corpo).
@export var keep_species_colors: bool = false
## Cor principal (corpo).
@export var primary: Color = Color.WHITE
## Cor secundária (asas e cauda).
@export var secondary: Color = Color.GRAY
## Cor terciária (peito e pescoço, nas espécies que têm essas partes separadas).
@export var tertiary: Color = Color.WHITE
## Peso no sorteio: quanto maior, mais comum. 0 = nunca sai no sorteio.
@export_range(0.0, 100.0) var weight: float = 10.0
