class_name DialogBox
extends CanvasLayer
## Conversa: nome, fala, uma linha de destaque (recompensa) e os botões.
## choices: [[texto, Callable], ...]. O último botão é o que o Esc aperta.

signal closed

var speaker := ""
var text := ""
var highlight := ""
var choices: Array = [["Fechar", Callable()]]
var buttons: Array[Button] = []


func _ready() -> void:
	layer = 10
	add_to_group("modal_screen")
	var panel := UiStyle.panel(Color("3b2616"), Color("c9a46a"))
	panel.name = "Panel"
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = -400
	panel.offset_right = 400
	panel.offset_top = -40
	panel.offset_bottom = -40
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(UiStyle.label(speaker, 26, Color("ffd35a")))
	var body := UiStyle.label(text, 22)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(body)
	if highlight != "":
		var line := UiStyle.label(highlight, 20, Color("8be673"))
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(line)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	for choice in choices:
		var button := UiStyle.button(choice[0], 190, 20)
		button.pressed.connect(_choose.bind(choice[1]))
		row.add_child(button)
		buttons.append(button)
	buttons[0].grab_focus.call_deferred()


func _choose(action: Callable) -> void:
	closed.emit()
	queue_free()
	if action.is_valid():
		action.call()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		buttons.back().pressed.emit()
		get_viewport().set_input_as_handled()
