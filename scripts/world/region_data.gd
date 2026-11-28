class_name RegionData
extends Resource
## Uma região do mapa (no MVP só existe o "Interior"). Guarda as arenas dela.

@export var id: StringName = &""
@export var display_name: String = "Região"
@export var arenas: Array[ArenaData] = []
