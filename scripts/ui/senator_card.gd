extends Button

const BoardArt = preload("res://scripts/ui/board_art.gd")
var portrait := TextureRect.new()
var caption := Label.new()
var badge := Label.new()
var rim := StyleBoxFlat.new()

func _init(seat: int) -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	rim.set_border_width_all(4)
	rim.set_corner_radius_all(12)
	rim.shadow_offset = Vector2(0, 5)
	rim.shadow_size = 9
	rim.shadow_color = Color(0, 0, 0, 0.65)
	rim.bg_color = Color("704324")
	for mode in ["normal", "disabled", "pressed"]:
		add_theme_stylebox_override(mode, rim)
	var glow := rim.duplicate() as StyleBoxFlat
	glow.border_color = Color("ffeb95")
	glow.shadow_color = Color("dd8e18")
	add_theme_stylebox_override("hover", glow)
	add_theme_stylebox_override("focus", glow)
	var art := BoardArt.portrait(seat)
	art.region.size.y *= 0.68
	portrait.texture = art
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(portrait)
	portrait.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
	portrait.offset_bottom = -44
	add_child(caption)
	caption.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	caption.offset_left = 6
	caption.offset_right = -6
	caption.offset_top = -48
	caption.offset_bottom = -6
	caption.add_theme_stylebox_override("normal", BoardArt.parchment(2))
	caption.add_theme_font_size_override("font_size", 23)
	caption.add_theme_color_override("font_color", Color("422415"))
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(badge)
	badge.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	badge.offset_left = 46
	badge.offset_right = -46
	badge.offset_top = -78
	badge.offset_bottom = -48
	var ribbon := StyleBoxTexture.new()
	ribbon.texture = preload("res://assets/ui/board/leather.png")
	badge.add_theme_stylebox_override("normal", ribbon)
	badge.add_theme_color_override("font_color", Color("ffe4a1"))
	for label in [caption, badge]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for child in get_children():
		child.mouse_filter = MOUSE_FILTER_IGNORE

func refresh(player_name: String, status: String, eligible: bool, dead: bool) -> void:
	caption.text = player_name
	badge.text = status
	badge.visible = not status.is_empty()
	disabled = not eligible
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if eligible else CURSOR_ARROW
	tooltip_text = ("Nominate " if eligible else "") + player_name
	portrait.modulate = Color("635955") if dead else Color.WHITE
	var selected := status == "NOMINEE"
	rim.border_color = Color("ffdf78") if selected or eligible else Color("bd9254")
	rim.shadow_color = Color("ffae28") if selected else Color(0, 0, 0, 0.65)
