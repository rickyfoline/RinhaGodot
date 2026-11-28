extends SceneTree
## Teste da Fase 1 (Menus e fluxo):
##   godot --headless --path . --script res://tests/test_menus.gd
## Confere menu principal, escolha de personagem com intro, roubo do primeiro galo
## (Zé Ninguém), pausa, opções salvas e "Continuar" voltando ao mesmo estado.
## O save e as opções do jogador são guardados antes e devolvidos no fim.

const SAVE := "user://save_01.json"
const SETTINGS := "user://settings.cfg"

var _failures := 0


func _check(ok: bool, what: String) -> void:
	print(("  OK   " if ok else "  FALHA ") + what)
	if not ok:
		_failures += 1


## Roubar = pegar o galo do vizinho no colo e soltar na porta do galinheiro.
func _steal(hub: Hub, item: Interactable) -> void:
	var grabbable: Grabbable = item.get_meta("grabbable")
	hub.player.pick_up(grabbable)
	await _frames(1)
	if hub.player.carrying == grabbable:
		hub.player.global_position = Hub.COOP_DROP_POINT + Vector3(1.0, 0.1, 0)
		await _frames(1)
		hub.player.drop_carried()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _backup(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bak_teste"))


func _restore(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if FileAccess.file_exists(path + ".bak_teste"):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".bak_teste"), ProjectSettings.globalize_path(path))


func _init() -> void:
	await process_frame
	_backup(SAVE)
	_backup(SETTINGS)
	await _run()
	_restore(SAVE)
	_restore(SETTINGS)
	print("MENUS_OK" if _failures == 0 else "MENUS_FALHOU (%d)" % _failures)
	quit(_failures)


func _run() -> void:
	var gs: Node = root.get_node("GameState")
	var pause: Node = root.get_node("PauseMenu")
	gs.reset_new_game()
	_check(ProjectSettings.get_setting("application/run/main_scene") == "res://ui/main_menu.tscn", "jogo abre no menu principal")
	for bus in ["Master", "Music", "SFX"]:
		_check(AudioServer.get_bus_index(bus) >= 0, "bus de áudio '%s'" % bus)

	# --- Menu sem save ---
	change_scene_to_file("res://ui/main_menu.tscn")
	await _frames(5)
	var menu := current_scene as MainMenu
	_check(menu != null, "menu principal abre")
	_check(not menu.continue_button.visible, "sem save: Continuar escondido")
	_check(menu.start_button.visible and menu.options_button.visible and menu.quit_button.visible, "Iniciar, Opções e Sair")
	_check(not pause.can_pause(), "não pausa no menu")

	# --- Opções ---
	menu.open_options()
	await _frames(2)
	var options := menu.find_child("Options", true, false) as OptionsPanel
	_check(options != null, "Opções abre")
	options.music_slider.value = 0.3
	options.fullscreen_check.button_pressed = false
	var cfg := ConfigFile.new()
	_check(cfg.load(SETTINGS) == OK and is_equal_approx(float(cfg.get_value("audio", "music")), 0.3), "volume da música salvo em settings.cfg")
	_check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))), 0.3), "bus Music com volume 0,3")
	options.close()
	await _frames(2)

	# --- Escolha de personagem ---
	menu.start_new_game()
	await _frames(5)
	var select := current_scene as CharacterSelect
	_check(select != null, "Iniciar abre a escolha de personagem")
	_check(select.options.size() == 2 and select.options[0].id == &"heir" and select.options[1].id == &"nobody", "2 cards: Herdeiro e Zé Ninguém")
	select.choose(select.options[0])
	await _frames(2)
	_check(select.find_child("Intro", true, false) != null, "escolher mostra a intro")
	select.back_to_cards()
	await _frames(2)
	_check(select.chosen == null and select.find_child("Intro", true, false) == null, "Voltar sai da intro")
	select.choose(select.options[1])
	select.begin()
	await _frames(10)
	var hub := current_scene as Hub
	_check(hub != null, "Começar abre o mundo")
	_check(gs.character_type == 2 and gs.money == 0 and gs.owned_roosters.is_empty(), "Zé Ninguém: sem dinheiro e sem galo")
	_check(gs.item_count(&"feed_corn") == 1, "Zé Ninguém tem 1 ração")
	_check(root.get_node("SaveManager").has_save(), "começar já grava o save")

	# --- Roubo do primeiro galo ---
	var steals: Array[Interactable] = []
	for item in hub.interactables:
		if item.action == &"steal":
			steals.append(item)
	_check(steals.size() == 3, "3 galos de vizinhos para roubar")
	var juvenal: Interactable
	for item in steals:
		if item.get_meta("owner") == "Juvenal":
			juvenal = item
	var others: Array[Interactable] = []
	for item in steals:
		if item != juvenal:
			others.append(item)
	await _steal(hub, juvenal)
	_check(gs.owned_roosters.size() == 1 and gs.owned_roosters[0].nickname == "Índio", "roubou o Índio do Juvenal")
	_check(gs.reputation == -6 and gs.stolen_from.has("Juvenal"), "roubo tira 6 de reputação")
	_check(gs.owned_roosters[0].origin == RoosterData.Origin.STOLEN and not gs.owned_roosters[0].abilities.is_empty(), "galo roubado tem habilidades e origem 'roubado'")
	await _steal(hub, others[0])
	_check(gs.owned_roosters.size() == 2 and gs.reputation == -9, "rouba o segundo galo (2 baias), reputação −3")
	await _steal(hub, others[1])
	_check(gs.owned_roosters.size() == 2 and hub.hud.toast_text().contains("cheio"), "com as 2 baias cheias não rouba o terceiro")

	# --- Pausa ---
	_check(pause.can_pause(), "pausa funciona no mundo")
	pause.open()
	_check(paused and pause.is_open(), "Esc pausa o jogo")
	pause.resume()
	_check(not paused and not pause.is_open(), "Retomar despausa")
	hub.open_coop()
	await _frames(2)
	_check(not pause.can_pause(), "com o galinheiro aberto o Esc não pausa")
	hub.coop_screen.close()
	await _frames(2)
	gs.money = 37
	pause.open()
	pause.quit_to_menu()
	await _frames(10)
	_check(current_scene is MainMenu and not paused, "Sair para o menu volta ao menu")

	# --- Continuar volta ao mesmo estado ---
	menu = current_scene as MainMenu
	_check(menu.continue_button.visible, "com save: Continuar aparece")
	gs.reset_new_game()
	gs.money = 999
	_check(menu.continue_game(), "Continuar lê o save")
	await _frames(10)
	hub = current_scene as Hub
	_check(hub != null, "Continuar abre o mundo")
	_check(gs.money == 37 and gs.reputation == -9 and gs.character_type == 2, "mesmo dinheiro, reputação e personagem")
	_check(gs.owned_roosters.size() == 2 and gs.owned_roosters[0].nickname == "Índio", "mesmos galos")
	var left := 0
	for item in hub.interactables:
		if item.action == &"steal":
			left += 1
	_check(left == 1, "galos roubados não voltam ao quintal dos vizinhos")

	# --- Herdeiro ---
	gs.start_new_game(load("res://data/characters/heir.tres"))
	_check(gs.money == 50 and gs.reputation == 5 and gs.owned_roosters[0].nickname == "Carijó" and gs.item_count(&"feed_corn") == 3, "Herdeiro: R$50, reputação 5, Carijó e 3 rações")
	current_scene.queue_free()
	await _frames(3)
