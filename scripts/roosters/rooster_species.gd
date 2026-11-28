class_name RoosterSpecies
extends Resource
## Uma espécie (raça) de galo. Cada espécie é um .tres em res://data/species/.
## O galo do jogador (RoosterData) nasce copiando os atributos base daqui.

@export var id: StringName = &""
@export var display_name: String = "Galo"
@export_multiline var description: String = ""
## Tier 1 = galo comum, sobe até Tier 5 (Lendário).
@export_range(1, 5) var tier: int = 1
@export var base_stats: RoosterStats
## Modelo voxel (.glb) de res://art/roosters/.
@export var model: PackedScene
@export var icon: Texture2D
## Cores principais da espécie (ícones e UI).
@export var palette: Array[Color] = []

@export_group("Cores do modelo")
## Casas da textura de paleta (0, 1, 2...) que a pelagem pinta com a cor principal (corpo).
@export var coat_primary_slots: PackedInt32Array = []
## Casas pintadas com a cor secundária da pelagem (asas e cauda).
@export var coat_secondary_slots: PackedInt32Array = []
## Casas pintadas com a cor terciária da pelagem (peito e pescoço).
@export var coat_tertiary_slots: PackedInt32Array = []
## Casas pintadas com a cor do tier (crista e pontas da cauda): mostram a raridade.
@export var accent_slots: PackedInt32Array = []
