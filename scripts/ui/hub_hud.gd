class_name HubHud
extends CanvasLayer
## HUD do mundo: texto "E: ..." perto de algo, avisos rápidos (toast),
## painel do galo (cansaço, desgaste) e progresso da arena.
## O dinheiro e a reputação já aparecem pelo MoneyHud (autoload).

var _prompt: Label
var _toast: Label
var _toast_tween: Tween
var _rooster_label: Label
var _arena_label: Label
var _help: Label


var _rooster_frame: PanelContainer
var _portrait: TextureRect
var _satiety: ProgressBar
var _fatigue: ProgressBar
var _satiety_value: Label
var _fatigue_value: Label
var _state: Label
var _bars: Control
var _prompt_panel: PanelContainer
var _prompt_key: PanelContainer
var _toast_panel: PanelContainer
var _quest_hint: PanelContainer
var minimap: Minimap


func _ready() -> void:
	layer = 5
	_build_rooster_card()

	_prompt_panel = PanelContainer.new()
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var prompt_style := UiStyle.box(UiStyle.WOOD_900, UiStyle.GOLD, 3, 18, 12, 4)
	prompt_style.content_margin_left = 20
	prompt_style.content_margin_right = 20
	_prompt_panel.add_theme_stylebox_override("panel", prompt_style)
	var prompt_row := UiStyle.row(10, BoxContainer.ALIGNMENT_CENTER)
	_prompt_panel.add_child(prompt_row)
	_prompt_key = UiStyle.keycap("E")
	prompt_row.add_child(_prompt_key)
	_prompt = UiStyle.label("", 22, UiStyle.WHITE)
	prompt_row.add_child(_prompt)
	add_child(_prompt_panel)
	_prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt_panel.offset_left = 0
	_prompt_panel.offset_right = 0
	_prompt_panel.offset_top = -100
	_prompt_panel.offset_bottom = -100
	_prompt_panel.visible = false

	_toast_panel = PanelContainer.new()
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.WOOD_800, UiStyle.GOLD, 3, 14, 12, 6))
	# Largura fixa com quebra de linha: avisos longos não passam por cima dos cartões.
	_toast = UiStyle.paragraph("", 17, UiStyle.GOLD, 470)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast)
	add_child(_toast_panel)
	_toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_panel.offset_left = 0
	_toast_panel.offset_right = 0
	_toast_panel.offset_top = 84
	_toast_panel.offset_bottom = 84
	_toast_panel.modulate.a = 0.0

	var hints := UiStyle.row(8, BoxContainer.ALIGNMENT_END)
	hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for hint in [["Tab", "Mapa"], ["M", "Missões"], ["H", "Guia"], ["Esc", "Pausa"]]:
		hints.add_child(UiStyle.key_hint(hint[0], hint[1]))
	add_child(hints)
	hints.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	hints.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hints.offset_right = -16
	hints.offset_bottom = -12

	_quest_hint = PanelContainer.new()
	_quest_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest_hint.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.WOOD_900, UiStyle.WOOD_900, 0, 16, 10, 4))
	var quest_row := UiStyle.row(10)
	_quest_hint.add_child(quest_row)
	quest_row.add_child(UiStyle.icon("notebook", 34))
	quest_row.add_child(UiStyle.label("Há serviços no Quadro  •  M", 17))
	add_child(_quest_hint)
	_quest_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_quest_hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_quest_hint.offset_left = -16
	_quest_hint.offset_right = -16
	_quest_hint.offset_top = 82

	waypoint = WaypointMarker.new()
	add_child(waypoint)
	_build_trackers()
	minimap = Minimap.new()
	minimap.name = "Minimap"
	add_child(minimap)
	# Atrás do resto do HUD: o mapa grande nunca esconde avisos, prompts nem painéis.
	move_child(minimap, 0)


## Cartão do galo no canto: retrato, saciedade, fadiga e a próxima luta da arena.
func _build_rooster_card() -> void:
	_rooster_frame = PanelContainer.new()
	_rooster_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rooster_frame.position = Vector2(16, 16)
	_rooster_frame.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.WOOD_900, UiStyle.BORDER_CREAM, 2, 18, 12, 4))
	add_child(_rooster_frame)
	var row := UiStyle.row(12)
	_rooster_frame.add_child(row)
	var frame := UiStyle.framed(null, 84)
	_portrait = frame.get_child(0)
	row.add_child(frame)
	var lines := UiStyle.column(4)
	lines.custom_minimum_size = Vector2(250, 0)
	row.add_child(lines)
	_rooster_label = UiStyle.paragraph("", 20, UiStyle.CREAM, 250)
	_rooster_label.add_theme_font_override("font", UiStyle.title_font())
	lines.add_child(_rooster_label)
	var bars := UiStyle.column(4)
	_bars = bars
	lines.add_child(bars)
	for entry in [["Saciedade", UiStyle.GREEN], ["Fadiga", UiStyle.ORANGE]]:
		var line := UiStyle.row(8)
		var caption := UiStyle.label(entry[0], 13)
		caption.custom_minimum_size = Vector2(72, 0)
		line.add_child(caption)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("fill", UiStyle.box(entry[1], entry[1], 0, 5, 0, 0))
		line.add_child(bar)
		var value := UiStyle.label("", 13)
		value.custom_minimum_size = Vector2(28, 0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		bars.add_child(line)
		if entry[0] == "Saciedade":
			_satiety = bar
			_satiety_value = value
		else:
			_fatigue = bar
			_fatigue_value = value
	_state = UiStyle.paragraph("", 12, UiStyle.SOFT, 250)
	lines.add_child(_state)
	_arena_label = UiStyle.paragraph("", 13, UiStyle.GOLD, 250)
	lines.add_child(_arena_label)


# --- Tutorial e missão ativa -------------------------------------------------------

## Aperta "Pular tutorial".
signal skip_tutorial_pressed

var waypoint: WaypointMarker
var tutorial_panel: PanelContainer
var mission_panel: PanelContainer
var _tutorial_title: Label
var _tutorial_text: Label
var _mission_title: Label
var _mission_text: Label
var _tutorial_step: Label
var _tutorial_bar: ProgressBar


## Tutorial embaixo do cartão do galo (esquerda); missão ativa à direita.
func _build_trackers() -> void:
	var left := _tracker_column(Control.PRESET_TOP_LEFT, 16, 176)
	left.name = "TutorialColumn"
	var right := _tracker_column(Control.PRESET_TOP_RIGHT, -336, 82)
	right.name = "Trackers"
	# O tutorial fica logo abaixo do cartão do galo, seja qual for a altura dele.
	_rooster_frame.resized.connect(func() -> void: left.offset_top = _rooster_frame.position.y + _rooster_frame.size.y + 12)
	tutorial_panel = _tracker(left, "Tutorial", UiStyle.GREEN)
	_tutorial_step = tutorial_panel.find_child("Eyebrow", true, false)
	_tutorial_title = tutorial_panel.find_child("Title", true, false)
	_tutorial_text = tutorial_panel.find_child("Text", true, false)
	_tutorial_bar = ProgressBar.new()
	_tutorial_bar.show_percentage = false
	_tutorial_bar.custom_minimum_size = Vector2(0, 8)
	_tutorial_text.get_parent().add_child(_tutorial_bar)
	var skip := UiStyle.button("Pular tutorial (Alt)", 190, 15)
	skip.custom_minimum_size.y = 34
	skip.focus_mode = Control.FOCUS_NONE  # Espaço pula no jogo, não aperta o botão.
	skip.size_flags_horizontal = Control.SIZE_SHRINK_END
	skip.pressed.connect(func() -> void: skip_tutorial_pressed.emit())
	_tutorial_text.get_parent().add_child(skip)
	mission_panel = _tracker(right, "Missão ativa", UiStyle.GOLD)
	_mission_title = mission_panel.find_child("Title", true, false)
	_mission_text = mission_panel.find_child("Text", true, false)


func _tracker_column(preset: Control.LayoutPreset, left: int, top: int) -> VBoxContainer:
	var column := UiStyle.column(10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	column.set_anchors_and_offsets_preset(preset)
	column.offset_left = left
	column.offset_right = left + 320
	column.offset_top = top
	return column


func _tracker(parent: Control, caption: String, accent: Color) -> PanelContainer:
	var panel := UiStyle.panel(UiStyle.WOOD_800, accent, 14)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.column(6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	var eyebrow := UiStyle.eyebrow(caption, accent)
	eyebrow.name = "Eyebrow"
	box.add_child(eyebrow)
	var title := UiStyle.paragraph("", 20, UiStyle.CREAM, 280)
	title.add_theme_font_override("font", UiStyle.title_font())
	title.name = "Title"
	box.add_child(title)
	var text := UiStyle.paragraph("", 15, UiStyle.CREAM, 280)
	text.name = "Text"
	box.add_child(text)
	parent.add_child(panel)
	panel.hide()
	return panel


func show_tutorial_step(step: TutorialStep, number: int, total: int) -> void:
	tutorial_panel.visible = step != null
	if step:
		_tutorial_title.text = step.title
		_tutorial_step.text = "TUTORIAL  •  PASSO %d/%d" % [number, total]
		_tutorial_bar.max_value = total
		_tutorial_bar.value = number
		_tutorial_text.text = step.text


## seconds < 0 = missão sem prazo correndo.
func show_mission(mission: MissionData, objective: String, seconds := -1) -> void:
	mission_panel.visible = mission != null
	if mission:
		_mission_title.text = mission.title
		_mission_text.text = objective + ("\nTempo: %s" % UiStyle.clock(seconds) if seconds >= 0 else "")


## Texto fixo enquanto o jogador carrega algo ("E: Soltar ..."); vazio = usa o alvo.
var carry_text := ""


## Mostra "E: <ação>" (ou esconde quando não há nada perto).
func show_prompt(target: Interactable) -> void:
	if carry_text != "":
		_set_prompt(carry_text)
		return
	if target == null:
		_set_prompt("")
		return
	_set_prompt("E: %s%s" % [target.prompt, "" if target.available else "  (em breve)"])


var _prompt_text := ""


## "E: ..." vira a tecla desenhada + o texto.
func _set_prompt(text: String) -> void:
	_prompt_text = text
	_prompt_key.visible = text.begins_with("E: ")
	_prompt.text = text.trim_prefix("E: ")
	_prompt_panel.visible = text != ""


func prompt_text() -> String:
	return _prompt_text


func toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_panel.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.5)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.6)


func toast_text() -> String:
	return _toast.text


## Só chama para o Quadro quando há mesmo um serviço livre.
func refresh_quest_hint() -> void:
	_quest_hint.visible = MissionLog.active() == null and MissionLog.catalog().any(
		func(m: MissionData) -> bool: return MissionLog.state_of(m) == MissionLog.State.AVAILABLE)


## Atualiza o cartão do galo e da arena a partir do GameState.
func refresh(game_state: Node, arena: ArenaData) -> void:
	var has_rooster: bool = game_state != null and not game_state.owned_roosters.is_empty()
	_portrait.get_parent().visible = has_rooster
	_bars.visible = has_rooster
	_state.visible = has_rooster
	refresh_quest_hint()
	if not has_rooster:
		_rooster_label.text = "Sem galo!\nRoube o galo de um vizinho no Bairro (oeste)"
	else:
		var r: RoosterData = game_state.active_rooster()
		var name := r.nickname if r.nickname != "" else (r.species.display_name if r.species else "Galo")
		var state := "pronto para lutar" if r.can_fight() else "EXAUSTO"
		if game_state.has_method("now") and r.is_resting(game_state.now()):
			state = "descansando"
		var skills := ", ".join(PackedStringArray(r.abilities.map(func(a: AbilityData) -> String: return a.display_name)))
		_portrait.texture = UiStyle.rooster_texture(r)
		_rooster_label.text = "%s %s" % [name, "★".repeat(r.stars) if r.stars > 0 else "☆"]
		_satiety.value = r.satiety
		_satiety_value.text = str(roundi(r.satiety))
		_fatigue.value = r.fatigue()
		_fatigue_value.text = str(roundi(r.fatigue()))
		_state.text = "%s  •  %d/%d galos  •  %s" % [state, game_state.owned_roosters.size(), game_state.coop_slots,
			skills if skills != "" else "sem habilidade"]
	if arena == null:
		_arena_label.text = ""
		return
	var next := ArenaRun.next_fight(arena)
	_arena_label.text = "%s: Luta %d/%d — %s" % [arena.display_name, next + 1, arena.fight_count(),
		arena.opponents[next].display_name if next < arena.fight_count() else ""]
