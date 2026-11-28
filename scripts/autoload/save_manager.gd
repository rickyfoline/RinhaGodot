extends Node
## Save do jogo (autoload "SaveManager").
## 1 slot só, em JSON, na pasta de dados do usuário:
## no Windows fica em %APPDATA%\Godot\app_userdata\Rinha de Galo\save_01.json
##
## Fase 0: salvar, carregar, saber se existe e apagar. A tela de "Continuar" chega na Fase 1.

const SAVE_PATH := "user://save_01.json"

## false nos testes: save_game não grava nada (não estraga o save do jogador).
var enabled := true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Grava o GameState. Retorna true se deu certo.
func save_game() -> bool:
	if not enabled:
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Não foi possível salvar: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(GameState.to_dict(), "\t"))
	return true


## Lê o save e preenche o GameState. Retorna true se deu certo.
func load_game() -> bool:
	if not has_save():
		return false
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Save corrompido em %s" % SAVE_PATH)
		return false
	GameState.from_dict(data)
	return true


func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
