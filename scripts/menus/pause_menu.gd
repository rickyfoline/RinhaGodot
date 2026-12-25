extends CanvasLayer
## Pausa (autoload "PauseMenu"): Esc ou P no mundo ou na luta.
## Retomar, Guia do Criador, Opções e Sair para o menu (salva antes; luta em andamento não conta).
## Não abre por cima de telas como galinheiro e loja (grupo "modal_screen"), que usam o Esc para fechar.

const MAIN_MENU := "res://ui/main_menu.tscn"
## Cenas onde a pausa funciona (as dos menus têm o próprio Esc).
const PAUSABLE := ["Hub", "MatchArena"]

var _root: Control
var _box: VBoxContainer
var _options: OptionsPanel
var resume_button: Button
var guide_button: Button
var missions_button: Button


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = UiStyle.SCRIM
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var panel := UiStyle.panel(UiStyle.WOOD_800, UiStyle.BORDER_CREAM, 22)
	UiStyle.center(panel)
	_root.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 14)
	panel.add_child(_box)
	var title := UiStyle.label("Pausa", 40, UiStyle.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(title)
	resume_button = UiStyle.button("Retomar", 260, 22, "PrimaryButton")
	missions_button = UiStyle.button("Missões (M)")
	missions_button.pressed.connect(_open_missions)
	guide_button = UiStyle.button("Guia do Criador")
	guide_button.pressed.connect(_open_guide)
	var options_button := UiStyle.button("Opções")
	var quit_button := UiStyle.button("Sair para o menu")
	for b in [resume_button, missions_button, guide_button, options_button, quit_button]:
		_box.add_child(b)
	var saved := UiStyle.paragraph("Jogo salvo automaticamente", 13, UiStyle.SOFT)
	saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(saved)
	resume_button.pressed.connect(resume)
	options_button.pressed.connect(_open_options)
	quit_button.pressed.connect(quit_to_menu)


func is_open() -> bool:
	return _root.visible


func can_pause() -> bool:
	var scene := get_tree().current_scene
	if scene == null or not PAUSABLE.has(String(scene.name)):
		return false
	return get_tree().get_nodes_in_group("modal_screen").is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if is_open() and _options == null and _guide == null and missions_button.visible \
			and event.is_action_pressed("missions"):
		get_viewport().set_input_as_handled()
		_open_missions()
		return
	if not event.is_action_pressed("pause"):
		return
	if is_open():
		if _options:
			_close_options()
		else:
			resume()
		get_viewport().set_input_as_handled()
	elif can_pause():
		open()
		get_viewport().set_input_as_handled()


## O Quadro só existe no mundo (não no meio da luta).
func _open_missions() -> void:
	var hub := get_tree().current_scene as Hub
	resume()
	if hub:
		hub.open_missions()


func open() -> void:
	missions_button.visible = get_tree().current_scene is Hub
	_root.visible = true
	get_tree().paused = true
	resume_button.grab_focus.call_deferred()


func resume() -> void:
	_close_options()
	if _guide:
		_guide.close()
	_root.visible = false
	get_tree().paused = false


var _guide: GuideScreen


func _open_guide() -> void:
	if _guide:
		return
	_guide = GuideScreen.new()
	_guide.closed.connect(_on_guide_closed)
	_box.get_parent().visible = false  # O teclado não alcança os botões da pausa.
	_root.add_child(_guide)


func _on_guide_closed() -> void:
	_guide = null
	_box.get_parent().visible = true
	guide_button.grab_focus.call_deferred()


func _open_options() -> void:
	_options = OptionsPanel.new()
	UiStyle.center(_options)
	_options.closed.connect(_close_options)
	_box.get_parent().visible = false
	_root.add_child(_options)


func _close_options() -> void:
	if _options and is_instance_valid(_options):
		_options.queue_free()
	_options = null
	_box.get_parent().visible = true


## Sai para o menu principal e salva. Luta em andamento é abandonada: sem prêmio e o galo se cansa.
func quit_to_menu() -> void:
	var gs := get_node_or_null("/root/GameState")
	var scene := get_tree().current_scene
	if scene:
		var bm := scene.get_node_or_null("BattleManager") as BattleManager
		if bm:
			bm.forfeit()  # Sair no meio não desfaz a luta.
	var save := get_node_or_null("/root/SaveManager")
	if save and gs and gs.has_game():
		save.save_game()
	resume()
	get_tree().change_scene_to_file(MAIN_MENU)
