class_name MainMenu
extends Control
## Menu principal (Fase 1): Iniciar, Continuar (só com save), Opções e Sair.

const CHARACTER_SELECT := "res://ui/character_select.tscn"
const HUB := "res://scenes/world/hub.tscn"

var continue_button: Button
var start_button: Button
var options_button: Button
var quit_button: Button
var _menu_box: VBoxContainer
var _overlay: Control


func _ready() -> void:
	get_tree().paused = false
	var money_hud := get_node_or_null("/root/MoneyHud")
	if money_hud:
		money_hud.visible = false
	var backdrop := MenuBackdrop.new()
	var looks: Array[CharacterLook] = [load("res://data/characters/looks/heir_look.tres"), load("res://data/characters/looks/nobody_look.tres")]
	backdrop.looks = looks
	add_child(backdrop)
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.02, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 14)
	_menu_box.position = Vector2(80, 110)
	add_child(_menu_box)
	var title := UiStyle.label("Rinha de Galo", 84, Color("ffd35a"))
	title.add_theme_constant_override("outline_size", 18)
	_menu_box.add_child(title)
	var subtitle := UiStyle.label("Cria, cuida e aposta no interior", 26, Color("fff2c0"))
	_menu_box.add_child(subtitle)
	_menu_box.add_child(Control.new())
	var save := get_node_or_null("/root/SaveManager")
	continue_button = UiStyle.button("Continuar")
	start_button = UiStyle.button("Iniciar")
	options_button = UiStyle.button("Opções")
	quit_button = UiStyle.button("Sair")
	for b in [continue_button, start_button, options_button, quit_button]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_menu_box.add_child(b)
	continue_button.visible = save != null and save.has_save()
	continue_button.pressed.connect(continue_game)
	start_button.pressed.connect(_on_start)
	options_button.pressed.connect(open_options)
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	(continue_button if continue_button.visible else start_button).grab_focus.call_deferred()


## Continuar: lê o save e volta ao mundo, no quintal.
func continue_game() -> bool:
	var save := get_node_or_null("/root/SaveManager")
	if save == null or not save.load_game():
		return false
	Hub.spawn_point = &"start"
	get_tree().change_scene_to_file(HUB)
	return true


func _on_start() -> void:
	var save := get_node_or_null("/root/SaveManager")
	if save and save.has_save():
		_confirm_new_game()
	else:
		start_new_game()


## Vai para a escolha de personagem.
func start_new_game() -> void:
	get_tree().change_scene_to_file(CHARACTER_SELECT)


func _confirm_new_game() -> void:
	var panel := UiStyle.panel()
	panel.name = "ConfirmNewGame"
	UiStyle.center(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)
	var q := UiStyle.label("Começar um jogo novo?\nO save atual será substituído quando você escolher o personagem.", 22)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(q)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var yes := UiStyle.button("Jogo novo", 200)
	var no := UiStyle.button("Cancelar", 200)
	row.add_child(yes)
	row.add_child(no)
	yes.pressed.connect(start_new_game)
	no.pressed.connect(_close_overlay)
	_show_overlay(panel)
	no.grab_focus.call_deferred()


func open_options() -> void:
	var options := OptionsPanel.new()
	options.name = "Options"
	UiStyle.center(options)
	options.closed.connect(_close_overlay)
	_show_overlay(options)


func _show_overlay(control: Control) -> void:
	_close_overlay()
	_menu_box.visible = false
	_overlay = control
	add_child(control)


func _close_overlay() -> void:
	if _overlay and is_instance_valid(_overlay) and not _overlay.is_queued_for_deletion():
		_overlay.queue_free()
	_overlay = null
	_menu_box.visible = true
	start_button.grab_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if _overlay and event.is_action_pressed("ui_cancel"):
		_close_overlay()
		get_viewport().set_input_as_handled()
