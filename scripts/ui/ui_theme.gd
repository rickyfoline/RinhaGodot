extends Node
## Autoload "UiTheme": liga o visual do Figma antes de qualquer tela aparecer.


func _enter_tree() -> void:
	UiStyle.install()
