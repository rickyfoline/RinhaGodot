class_name TutorialStep
extends Resource
## Um passo do tutorial guiado. O passo termina quando o jogo avisa o `event`
## (Tutorial.notify). Arquivos em res://data/tutorial/steps/.

@export var event: StringName = &""
@export var title: String = ""
@export_multiline var text: String = ""
## Ação do lugar para onde o marcador aponta (vazio = sem marcador).
@export var target: StringName = &""
## 0 = todos; 1 = só Herdeiro; 2 = só Zé Ninguém (GameState.CharacterType).
@export var only_character: int = 0
@export var order: int = 0
