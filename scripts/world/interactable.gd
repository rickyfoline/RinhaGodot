class_name Interactable
extends Area3D
## Algo no mundo com que o jogador interage apertando E (porta, vizinho, loja).
## O mundo (hub.gd) decide o que acontece pelo `action`.

## Emitido quando o jogador aperta E perto daqui.
signal used(interactable: Interactable)

## Texto que aparece na tela: "E: <prompt>".
@export var prompt: String = "Entrar"
## Identificador da ação (&"arena", &"farm_store", &"bar", &"newsstand", &"coop", &"neighbor").
@export var action: StringName = &""
## false = ainda não existe no MVP: mostra "em breve".
@export var available: bool = true
## Ponto onde o jogador reaparece ao voltar daqui (ex.: saída da arena).
@export var return_point: Vector3 = Vector3.ZERO


func interact(_player: Node) -> void:
	used.emit(self)
