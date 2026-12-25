class_name DialogBox
extends CanvasLayer
## Conversa: nome, fala, uma linha de destaque (recompensa) e os botões.
## choices: [[texto, Callable], ...]. O primeiro é o botão principal (amarelo),
## o último é o que o Esc aperta.

signal closed

var speaker := ""
var text := ""
var highlight := ""
var choices: Array = [["Fechar", Callable()]]
var buttons: Array[Button] = []


func _ready() -> void:
	layer = 10
	add_to_group("modal_screen")
	_build()
	buttons[0].grab_focus.call_deferred()


func _build() -> void:
	var panel := UiStyle.panel()
	panel.name = "Panel"
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -400
	panel.offset_right = 400
	panel.offset_top = -40
	panel.offset_bottom = -40
	var box := UiStyle.column()
	panel.add_child(box)
	var name_plate := PanelContainer.new()
	name_plate.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.GOLD, UiStyle.INK, 3, 10, 4, 0))
	name_plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	name_plate.add_child(UiStyle.label("  %s  " % speaker, 22, UiStyle.INK))
	box.add_child(name_plate)
	box.add_child(UiStyle.paragraph(text, 18, UiStyle.CREAM, 740))
	if highlight != "":
		var line := UiStyle.card(UiStyle.WOOD_900, 10)
		line.add_child(UiStyle.paragraph(highlight, 16, UiStyle.GREEN, 700))
		box.add_child(line)
	var row := UiStyle.row(14, BoxContainer.ALIGNMENT_END)
	box.add_child(row)
	# O botão principal fica à direita; a lista "buttons" segue a ordem de choices.
	for i in choices.size():
		buttons.append(_make_button(choices[i], i == 0))
	for i in range(choices.size() - 1, -1, -1):
		row.add_child(buttons[i])
	UiStyle.slide_in(panel)


func _make_button(choice: Array, is_primary: bool) -> Button:
	var button := UiStyle.button(choice[0], 190, 20, "PrimaryButton" if is_primary else "")
	button.pressed.connect(_choose.bind(choice[1]))
	return button


func _choose(action: Callable) -> void:
	close()
	if action.is_valid():
		action.call()


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		buttons.back().pressed.emit()
		get_viewport().set_input_as_handled()
