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


func _ready() -> void:
	layer = 5
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.07, 0.04, 0.72)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	_rooster_label = _make_label(20, Color("fff2c0"))
	_arena_label = _make_label(18, Color("ffd35a"))
	box.add_child(_rooster_label)
	box.add_child(_arena_label)

	_prompt = _make_label(28, Color.WHITE)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -150
	_prompt.offset_bottom = -110
	_prompt.offset_left = -400
	_prompt.offset_right = 400
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.visible = false
	add_child(_prompt)

	_toast = _make_label(24, Color("ffe9a0"))
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 24
	_toast.offset_bottom = 64
	_toast.offset_left = -500
	_toast.offset_right = 500
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	add_child(_toast)

	_help = _make_label(15, Color(1, 1, 1, 0.75))
	_help.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_help.offset_left = -640
	_help.offset_right = -16
	_help.offset_top = 16
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_help.text = "WASD andar • Shift correr • Espaço pular\nE interagir • Botão direito gira a câmera • M missões • H guia"
	add_child(_help)

	waypoint = WaypointMarker.new()
	add_child(waypoint)
	_build_trackers()


func _make_label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("1a1008"))
	label.add_theme_constant_override("outline_size", 8)
	return label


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


## Coluna da direita: passo do tutorial em cima e missão ativa embaixo.
func _build_trackers() -> void:
	var column := VBoxContainer.new()
	column.name = "Trackers"
	column.add_theme_constant_override("separation", 10)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	column.offset_left = -376
	column.offset_right = -16
	column.offset_top = 72
	tutorial_panel = _tracker(column, Color("ffd35a"))
	_tutorial_title = tutorial_panel.find_child("Title", true, false)
	_tutorial_text = tutorial_panel.find_child("Text", true, false)
	var skip := UiStyle.button("Pular tutorial", 150, 15)
	skip.custom_minimum_size.y = 32
	skip.focus_mode = Control.FOCUS_NONE  # Espaço pula no jogo, não aperta o botão.
	skip.size_flags_horizontal = Control.SIZE_SHRINK_END
	skip.pressed.connect(func() -> void: skip_tutorial_pressed.emit())
	_tutorial_text.get_parent().add_child(skip)
	mission_panel = _tracker(column, Color("8be673"))
	_mission_title = mission_panel.find_child("Title", true, false)
	_mission_text = mission_panel.find_child("Text", true, false)


func _tracker(parent: Control, accent: Color) -> PanelContainer:
	var panel := UiStyle.panel(Color(0.1, 0.07, 0.04, 0.85), accent, 14)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	for entry in [["Title", 20, accent], ["Text", 17, Color.WHITE]]:
		var label := UiStyle.label("", entry[1], entry[2])
		label.name = entry[0]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
	parent.add_child(panel)
	panel.hide()
	return panel


func show_tutorial_step(step: TutorialStep, number: int, total: int) -> void:
	tutorial_panel.visible = step != null
	if step:
		_tutorial_title.text = "%s  (%d/%d)" % [step.title, number, total]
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
		_prompt.text = carry_text
		_prompt.visible = true
		return
	if target == null:
		_prompt.visible = false
		return
	_prompt.text = "E: %s%s" % [target.prompt, "" if target.available else "  (em breve)"]
	_prompt.visible = true


func prompt_text() -> String:
	return _prompt.text if _prompt.visible else ""


func toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.5)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


func toast_text() -> String:
	return _toast.text


## Atualiza o painel do galo e da arena a partir do GameState.
func refresh(game_state: Node, arena: ArenaData) -> void:
	if game_state == null or game_state.owned_roosters.is_empty():
		_rooster_label.text = "Sem galo!\nRoube o galo de um vizinho no Bairro (oeste)"
	else:
		var r: RoosterData = game_state.active_rooster()
		var name := r.nickname if r.nickname != "" else (r.species.display_name if r.species else "Galo")
		var state := "pronto para lutar" if r.can_fight() else "EXAUSTO"
		var skills := ", ".join(PackedStringArray(r.abilities.map(func(a: AbilityData) -> String: return a.display_name)))
		if game_state.has_method("now") and r.is_resting(game_state.now()):
			state = "descansando"
		_rooster_label.text = "%s %s — %s (%d/%d galos)\nHabilidades: %s\nSaciedade %d • Fadiga %d/100 (cansaço %d • desgaste %d)" % [
			name, "★".repeat(r.stars) if r.stars > 0 else "☆", state, game_state.owned_roosters.size(), game_state.coop_slots,
			skills if skills != "" else "nenhuma", roundi(r.satiety), roundi(r.fatigue()), roundi(r.tiredness), roundi(r.wear)]
	if arena == null:
		_arena_label.text = ""
		return
	var next := ArenaRun.next_fight(arena)
	_arena_label.text = "%s: Luta %d/%d — %s" % [arena.display_name, next + 1, arena.fight_count(),
		arena.opponents[next].display_name if next < arena.fight_count() else ""]
