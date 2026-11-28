class_name RoosterSpecies
extends Resource
## Uma espécie (raça) de galo. Cada espécie é um .tres em res://data/species/.
## O galo do jogador (RoosterData) nasce copiando os atributos base daqui.

@export var id: StringName = &""
@export var display_name: String = "Galo"
@export_multiline var description: String = ""
## Tier 1 = galo comum, sobe até Tier 4.
@export_range(1, 4) var tier: int = 1
@export var base_stats: RoosterStats
## Modelo voxel (.glb) de res://art/roosters/.
@export var model: PackedScene
@export var icon: Texture2D
## Cores principais da espécie (ícones e UI).
@export var palette: Array[Color] = []
