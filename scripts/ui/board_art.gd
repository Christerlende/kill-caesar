extends RefCounted

const SENATORS = preload("res://assets/ui/board/senators.png")
const PAPER = preload("res://assets/ui/board/paper.png")

static func portrait(seat: int) -> AtlasTexture:
	var tile := AtlasTexture.new()
	tile.atlas = SENATORS
	var cell := SENATORS.get_size() / Vector2(3, 2)
	var origin := Vector2(seat % 3, floori(seat / 3.0)) * cell
	tile.region = Rect2(origin, cell).grow(-8)
	tile.filter_clip = true
	return tile

static func bust(side: float) -> TextureRect:
	var view := TextureRect.new()
	view.custom_minimum_size = Vector2(side, side)
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return view

static func parchment(padding: float) -> StyleBoxTexture:
	var paper := StyleBoxTexture.new()
	paper.texture = PAPER
	paper.set_content_margin_all(padding)
	return paper
