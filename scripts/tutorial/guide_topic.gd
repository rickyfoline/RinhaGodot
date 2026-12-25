class_name GuideTopic
extends Resource
## Um assunto do Guia do Criador. Também aparece sozinho, como dica, na primeira vez
## que o jogador abre a tela ligada a ele. Arquivos em res://data/tutorial/topics/.

@export var id: StringName = &""
@export var title: String = ""
@export_multiline var text: String = ""
@export var order: int = 0
