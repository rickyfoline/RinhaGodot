class_name UiStyle
extends RefCounted
## Visual "Rinha Pop" do Figma: cores, fontes, botões, painéis e peças prontas
## (tecla, pílula de recurso, retratos). Todas as telas usam este arquivo.
## Mudou uma cor aqui, muda no jogo inteiro.

# --- Cores (mesmos nomes das variáveis do Figma) --------------------------------
const WOOD_900 := Color("17123a")
const WOOD_800 := Color("251d5c")
const WOOD_700 := Color("352a80")
const WOOD_600 := Color("4b3fb0")
const BORDER_CREAM := Color("fff1c7")
const CREAM := Color("fff6dc")
const WHITE := Color("ffffff")
const SOFT := Color("c6c0f2")
const INK := Color("140f30")
const GOLD := Color("ffd23f")
const GOLD_DARK := Color("c77b00")
const GREEN := Color("4ee06a")
const GREEN_DARK := Color("13803a")
const RED := Color("f23d55")
const RED_DARK := Color("9c1230")
const BLUE := Color("38a8ff")
const ORANGE := Color("ff9a2e")
const PURPLE := Color("b684ff")
const NEUTRAL := Color("5f5b7c")
const PAPER := Color("fff8e6")
const SCRIM := Color(0.07, 0.04, 0.02, 0.6)

# --- Fontes ---------------------------------------------------------------------
const TITLE_FONT_PATH := "res://art/ui/fonts/LilitaOne-Regular.ttf"
const NUNITO_PATH := "res://art/ui/fonts/Nunito.ttf"

## Textos deste tamanho para cima usam a fonte de título (Lilita One).
const TITLE_SIZE := 20

static var _fonts := {}


static func title_font() -> Font:
	if not _fonts.has("title"):
		_fonts["title"] = load(TITLE_FONT_PATH)
	return _fonts["title"]


## Nunito com o peso pedido (600 = SemiBold, 700 = Bold, 800 = ExtraBold).
static func body_font(weight := 600) -> Font:
	if not _fonts.has(weight):
		var font := FontVariation.new()
		font.base_font = load(NUNITO_PATH)
		font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		_fonts[weight] = font
	return _fonts[weight]


# --- Textos ---------------------------------------------------------------------

static func label(text: String, size: int, color := CREAM) -> Label:
	var l := Label.new()
	l.text = text
	style_label(l, size, color)
	return l


static func style_label(l: Label, size: int, color := CREAM) -> void:
	l.add_theme_font_override("font", title_font() if size >= TITLE_SIZE else body_font(700))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)


## Contorno escuro, só para texto solto sobre o mundo 3D.
static func outline(l: Label, width := 8) -> void:
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", width)


# --- Botões ---------------------------------------------------------------------

## variant: "" (secundário), "PrimaryButton" (amarelo, um por tela) ou "DangerButton".
static func button(text: String, width := 260.0, size := 22, variant := "") -> Button:
	var b := Button.new()
	b.text = text
	if text != "":
		b.name = text.validate_node_name()
	b.custom_minimum_size = Vector2(width, 56)
	b.theme_type_variation = variant
	b.add_theme_font_size_override("font_size", size)
	return b


static func primary(b: Button) -> Button:
	b.theme_type_variation = &"PrimaryButton"
	return b


static func danger(b: Button) -> Button:
	b.theme_type_variation = &"DangerButton"
	return b


# --- Painéis --------------------------------------------------------------------

static func box(bg: Color, border: Color, border_width := 4, radius := 22, margin := 24, drop := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	if drop > 0:
		style.shadow_color = Color(0.04, 0.03, 0.14, 0.85)
		style.shadow_size = 1
		style.shadow_offset = Vector2(0, drop)
	return style


static func panel(bg := WOOD_800, border := BORDER_CREAM, margin := 24) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, 4, 22, margin))
	return p


## Cartão de dentro de um painel (fundo mais escuro, sem sombra).
static func card(border := WOOD_600, margin := 16, bg := WOOD_900) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, 3, 16, margin, 0))
	return p


## Tecla desenhada, como [E] ou [Esc].
static func keycap(key: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := box(PAPER, INK, 2, 7, 0, 3)
	style.shadow_color = Color("9d97c4")
	style.content_margin_left = 8
	style.content_margin_right = 8
	p.add_theme_stylebox_override("panel", style)
	p.custom_minimum_size = Vector2(32, 30)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := label(key, 18, INK)
	l.add_theme_font_override("font", title_font())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## Pílula de recurso (dinheiro, reputação): ícone + número grande.
static func pill(icon_name: String, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := box(WOOD_900, INK, 3, 26, 6, 4)
	style.content_margin_left = 12
	style.content_margin_right = 18
	p.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	row.add_child(icon(icon_name, 30))
	var l := label("", 26, color)
	l.name = "Value"
	row.add_child(l)
	return p


# --- Imagens --------------------------------------------------------------------

static func picture(texture: Texture2D, size: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.custom_minimum_size = Vector2(size, size)
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func icon(icon_name: String, size: float) -> TextureRect:
	return picture(load("res://art/ui/icons/%s.png" % icon_name), size)


static func portrait_texture(portrait_name: String) -> Texture2D:
	var path := "res://art/ui/portraits/%s.png" % portrait_name
	return load(path) if ResourceLoader.exists(path) else null


## Retrato do galo pela espécie e pelagem. Sem desenho daquela pelagem, usa a original.
static func rooster_texture(data: RoosterData) -> Texture2D:
	var species := str(data.species.id) if data and data.species else "caipira"
	var coat := str(data.coat_id) if data else ""
	var texture := portrait_texture("%s_%s" % [species, coat])
	return texture if texture else portrait_texture("%s_original" % species)


## Quadro com o retrato dentro (busto de pessoa ou galo).
static func framed(texture: Texture2D, size: float, border := BORDER_CREAM) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(WOOD_600, border, 3, 16, 5, 0))
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.add_child(picture(texture, size - 10))
	return p


# --- Blocos de tela --------------------------------------------------------------

## Texto pequeno em maiúsculas acima de um título ("PRIMEIRA VEZ", "TUTORIAL").
static func eyebrow(text: String, color := GOLD) -> Label:
	var l := label(text.to_upper(), 13, color)
	l.add_theme_font_override("font", body_font(800))
	return l


## Texto de parágrafo (Nunito) com quebra de linha.
static func paragraph(text: String, size := 16, color := CREAM, width := 0.0) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", body_font(700))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	return l


static func row(separation := 12, alignment := BoxContainer.ALIGNMENT_BEGIN) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", separation)
	r.alignment = alignment
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r


static func column(separation := 12) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", separation)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	return c


static func spacer() -> Control:
	var s := Control.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


## Atalho no canto da tela: [tecla] o que faz.
static func key_hint(key: String, text: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := box(WOOD_900, WOOD_900, 0, 12, 5, 0)
	style.content_margin_left = 10
	style.content_margin_right = 12
	p.add_theme_stylebox_override("panel", style)
	var r := row(6)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(keycap(key))
	r.add_child(label(text, 15))
	p.add_child(r)
	return p


## Cabeçalho das telas: título, subtítulo, dinheiro e reputação, botão de fechar.
static func header(title: String, subtitle: String, close_button: Button, wallet := false, color := GOLD) -> HBoxContainer:
	var r := row(12)
	var titles := column(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_child(label(title, 34, color))
	if subtitle != "":
		titles.add_child(paragraph(subtitle, 15, SOFT))
	r.add_child(titles)
	if wallet:
		r.add_child(WalletPills.new())
	close_button.custom_minimum_size = Vector2(0, 40)
	close_button.add_theme_font_size_override("font_size", 16)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(close_button)
	return r


# --- Posição e utilidades -------------------------------------------------------

static func center(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH
	control.grow_vertical = Control.GROW_DIRECTION_BOTH


## Fundo escuro atrás de uma tela aberta.
static func shade(alpha := SCRIM.a) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(SCRIM, alpha)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	return rect


## Entrada de painel: aparece crescendo com um pequeno "pulo". Não mexe na posição,
## para não brigar com as âncoras.
static func slide_in(control: Control) -> void:
	var start := func() -> void:
		control.pivot_offset = control.size / 2.0
		control.scale = Vector2.ONE * 0.9
		control.create_tween().tween_property(control, "scale", Vector2.ONE, 0.25) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	start.call_deferred()


## Segundos como "4:05".
static func clock(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]


# --- Tema global ----------------------------------------------------------------

## Aplica o visual em todo Control do jogo (chamado pelo autoload UiTheme).
static func install() -> void:
	var theme := Theme.new()
	theme.default_font = body_font(600)
	theme.default_font_size = 16

	theme.set_color("font_color", "Label", CREAM)
	_button_theme(theme, "Button", WOOD_600, CREAM, INK)
	theme.set_type_variation("PrimaryButton", "Button")
	_button_theme(theme, "PrimaryButton", GOLD, INK, GOLD_DARK)
	theme.set_type_variation("DangerButton", "Button")
	_button_theme(theme, "DangerButton", RED, WHITE, RED_DARK)

	_button_theme(theme, "OptionButton", WOOD_600, CREAM, INK)

	theme.set_stylebox("panel", "PanelContainer", box(WOOD_800, BORDER_CREAM))
	theme.set_stylebox("panel", "Panel", box(WOOD_800, BORDER_CREAM))
	theme.set_stylebox("background", "ProgressBar", box(INK, INK, 3, 8, 0, 0))
	theme.set_stylebox("fill", "ProgressBar", box(GREEN, INK, 3, 8, 0, 0))

	for type in ["CheckBox", "CheckButton"]:
		theme.set_color("font_color", type, CREAM)
		theme.set_color("font_hover_color", type, WHITE)
		theme.set_color("font_pressed_color", type, CREAM)
		theme.set_stylebox("focus", type, _focus_box())
	var groove := box(INK, INK, 0, 6, 0, 0)
	groove.content_margin_top = 5
	groove.content_margin_bottom = 5
	theme.set_stylebox("slider", "HSlider", groove)
	var filled := box(GOLD, INK, 0, 6, 0, 0)
	theme.set_stylebox("grabber_area", "HSlider", filled)
	theme.set_stylebox("grabber_area_highlight", "HSlider", filled)

	var line_edit := box(WOOD_900, WOOD_600, 3, 12, 10, 0)
	theme.set_stylebox("normal", "LineEdit", line_edit)
	theme.set_stylebox("focus", "LineEdit", _focus_box())
	theme.set_color("font_color", "LineEdit", CREAM)

	ThemeDB.get_default_theme().merge_with(theme)
	ThemeDB.get_default_theme().default_font = theme.default_font
	ThemeDB.get_default_theme().default_font_size = theme.default_font_size


static func _button_theme(theme: Theme, type: String, bg: Color, text: Color, shadow: Color) -> void:
	var states := {
		"normal": bg,
		"hover": bg.lightened(0.12),
		"pressed": bg.darkened(0.1),
		"disabled": NEUTRAL,
	}
	for state in states:
		var style := box(states[state], INK, 3, 16, 8, 6)
		style.content_margin_left = 18
		style.content_margin_right = 18
		style.shadow_color = shadow
		if state == "pressed":
			style.shadow_offset = Vector2(0, 2)
		elif state == "disabled":
			style.shadow_color = Color("3a3752")
			style.shadow_offset = Vector2(0, 3)
		theme.set_stylebox(state, type, style)
	theme.set_stylebox("focus", type, _focus_box())
	theme.set_font("font", type, title_font())
	theme.set_font_size("font_size", type, 22)
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(item, type, text)
	theme.set_color("font_disabled_color", type, SOFT)


static func _focus_box() -> StyleBoxFlat:
	var style := box(Color.TRANSPARENT, WHITE, 4, 16, 0, 0)
	style.draw_center = false
	style.shadow_color = Color(GOLD, 0.6)
	style.shadow_size = 6
	return style
