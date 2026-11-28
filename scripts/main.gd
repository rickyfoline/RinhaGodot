extends Control
## Cena inicial provisória da Fase 0. Só mostra que o projeto abre e que os
## autoloads estão ativos. Vira o Menu Principal na Fase 1.

@onready var info: Label = %Info


func _ready() -> void:
	var version := Engine.get_version_info()
	info.text = "Fase 0 pronta\nGodot %s.%s.%s  •  GameState e SaveManager ativos\nSave existente: %s" % [
		version.major, version.minor, version.patch,
		"sim" if SaveManager.has_save() else "não",
	]
