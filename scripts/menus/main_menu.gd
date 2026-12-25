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
	# Sombra só do lado esquerdo, atrás dos botões.
	var gradient := Gradient.new()
	gradient.set_color(0, Color(UiStyle.WOOD_900, 0.85))
	gradient.set_color(1, Color(UiStyle.WOOD_900, 0.0))
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.width = 256
	var shade := TextureRect.new()
	shade.texture = gradient_texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 620
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	_menu_box = UiStyle.column(14)
	_menu_box.position = Vector2(72, 80)
	add_child(_menu_box)
	var title := UiStyle.label("Rinha de Galo", 76, UiStyle.GOLD)
	UiStyle.outline(title, 14)
	_menu_box.add_child(title)
	var subtitle := UiStyle.paragraph("Cria, cuida e vence no interior", 18, UiStyle.CREAM)
	_menu_box.add_child(subtitle)
	_menu_box.add_child(Control.new())
	var save := get_node_or_null("/root/SaveManager")
	var has_save: bool = save != null and save.has_save()
	continue_button = UiStyle.button("Continuar", 320, 22, "PrimaryButton")
	start_button = UiStyle.button("Jogo novo", 320, 22, "" if has_save else "PrimaryButton")
	options_button = UiStyle.button("Opções", 320)
	quit_button = UiStyle.button("Sair", 320)
	for b in [continue_button, start_button, options_button, quit_button]:
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_menu_box.add_child(b)
	var hints := UiStyle.row(8)
	hints.add_child(UiStyle.key_hint("↑ ↓", "Navegar"))
	hints.add_child(UiStyle.key_hint("Enter", "Confirmar"))
	add_child(hints)
	hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hints.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hints.offset_right = -20
	hints.offset_bottom = -16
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
	var q := UiStyle.label("Começar um jogo novo?", 28, UiStyle.GOLD)
	q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(q)
	var note := UiStyle.paragraph("O save atual será substituído quando você escolher o personagem.", 16, UiStyle.CREAM, 420)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	var row := UiStyle.row(16, BoxContainer.ALIGNMENT_CENTER)
	box.add_child(row)
	var no := UiStyle.button("Cancelar", 200)
	var yes := UiStyle.button("Começar", 200, 22, "DangerButton")
	row.add_child(no)
	row.add_child(yes)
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
