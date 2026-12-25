class_name UiStyle
extends RefCounted
## Atalhos para montar telas por código com o mesmo visual (fonte com contorno,
## painéis de madeira escura com borda).


static func label(text: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("1a1008"))
	l.add_theme_constant_override("outline_size", maxi(4, size / 5))
	return l


static func button(text: String, width := 260.0, size := 24) -> Button:
	var b := Button.new()
	b.text = text
	if text != "":
		b.name = text.validate_node_name()
	b.custom_minimum_size = Vector2(width, 54)
	b.add_theme_font_size_override("font_size", size)
	return b


static func panel(bg := Color("3b2616"), border := Color("c9a46a"), margin := 24) -> PanelContainer:
	var p := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(4)
	style.set_corner_radius_all(16)
	style.set_content_margin_all(margin)
	p.add_theme_stylebox_override("panel", style)
	return p


static func center(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	control.grow_horizontal = Control.GROW_DIRECTION_BOTH
	control.grow_vertical = Control.GROW_DIRECTION_BOTH


## Fundo escuro atrás de uma tela aberta.
static func shade(alpha := 0.45) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0, 0, 0, alpha)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	return rect


## Segundos como "4:05".
static func clock(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]
