class_name ModalCard
extends DialogBox
## Aviso no meio da tela (serviço feito, prazo acabou, ovo chocou): imagem, título,
## texto, pílulas de recompensa e botões. Funciona como a DialogBox.

var image: Texture2D
var accent := UiStyle.GOLD
## [[nome do ícone, texto, cor], ...]
var rewards: Array = []
var footnote := ""


func _build() -> void:
	add_child(UiStyle.shade())
	var panel := UiStyle.panel(UiStyle.WOOD_800, accent, 28)
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(430, 0)
	UiStyle.center(panel)
	add_child(panel)
	var box := UiStyle.column()
	panel.add_child(box)
	if image:
		var picture := UiStyle.picture(image, 96)
		picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(picture)
	var title := UiStyle.label(speaker, 34, accent)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var body := UiStyle.paragraph(text, 16, UiStyle.CREAM, 380)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(body)
	if not rewards.is_empty():
		var pills := UiStyle.row(10, BoxContainer.ALIGNMENT_CENTER)
		for reward in rewards:
			var pill := UiStyle.pill(reward[0], reward[2])
			(pill.find_child("Value", true, false) as Label).text = reward[1]
			pills.add_child(pill)
		box.add_child(pills)
	for note in [[highlight, UiStyle.GREEN], [footnote, UiStyle.SOFT]]:
		if note[0] != "":
			var line := UiStyle.paragraph(note[0], 14, note[1], 380)
			line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(line)
	var row := UiStyle.row(14, BoxContainer.ALIGNMENT_CENTER)
	box.add_child(row)
	for i in choices.size():
		buttons.append(_make_button(choices[i], i == 0))
	for i in range(choices.size() - 1, -1, -1):
		row.add_child(buttons[i])
	UiStyle.slide_in(panel)
