## One memory card: a button whose face shows the motive image, the back a spacey pattern.
## Flipping hides the button's "pressed" look; matched cards stay locked.
## The image sits in its own inset field with a caption strip below it – never over the
## picture or past the card edge. The face is a VBoxContainer so the image and caption
## always get real, positive sizes (a bare Control wrapper made them collapse to zero in
## some rows – the bug the testers saw as "no image, run-on text").
## The back shows the OST logo. On "pro" the caption strip is hidden until the pair is
## found, so the lookalike pictures have to be told apart by eye, not by reading – and
## the picture uses the whole card meanwhile (pro cards are small and wide, a caption
## strip cropped most motives).
## Shared by the solo game and the two-player duel.
class_name MemoryCard
extends Button

const FLIP := 0.14           # s, one half of a flip animation
const CARD_PAD := 12.0       # px, inset between the card edge and its image
const CAPTION_H := 50.0      # px, separate strip under the image (never on it)
const LOGO := preload("res://assets/brand/ost_logo_512.png")
const LOGO_SCALE := 0.62     # logo size relative to the shorter card side

signal tapped(index: int)

var index := 0
var face_up := false
var matched := false
var _face_wrap: VBoxContainer
var _face: TextureRect
var _caption: Control
var _name: Label
var _back: Panel
var _logo: TextureRect
var _flip: Tween


func setup(motive: Dictionary, idx: int, card_size: Vector2, hide_name := false) -> void:
	index = idx
	custom_minimum_size = card_size
	size = card_size   # children need the real size for the VBox layout to work at once
	focus_mode = Control.FOCUS_NONE
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_theme_stylebox_override("normal", UiTheme.box(UiTheme.SURFACE_HI, Color(UiTheme.ACCENT, 0.5)))
	add_theme_stylebox_override("hover", UiTheme.box(UiTheme.SURFACE_HI, Color(UiTheme.ACCENT, 0.8)))
	add_theme_stylebox_override("pressed", UiTheme.box(UiTheme.SURFACE_HI, Color(UiTheme.ACCENT, 0.8)))
	# No sound here: the game plays its own tick only for taps that actually flip a card
	# (a second sound on every tap doubled up, and tapping an open card made noise).
	pressed.connect(func(): tapped.emit(index))
	resized.connect(func(): pivot_offset = size / 2.0)

	# Face container: a VBox lays out image (fills the free space) and caption (fixed
	# height) top-to-bottom, so neither can collapse to zero. It is inset from the card
	# edge (CARD_PAD) so the picture never touches the card border.
	_face_wrap = VBoxContainer.new()
	_face_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face_wrap.offset_left = CARD_PAD
	_face_wrap.offset_top = CARD_PAD * 0.7
	_face_wrap.offset_right = -CARD_PAD
	_face_wrap.offset_bottom = -CARD_PAD
	_face_wrap.add_theme_constant_override("separation", 2)
	_face_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_wrap.visible = false   # start on the back
	add_child(_face_wrap)
	# Image field: fills the wrap's width and all the height above the caption.
	_face = TextureRect.new()
	_face.texture = load(motive.texture)
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# COVERED fills the whole card and crops only the overhang, so no side is left
	# empty (the leak space the testers saw) and nothing is distorted.
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	# Round the picture's corners with the same radius as the card frame. The mask works
	# in local pixels, so it needs the on-screen size of the image (which the grid
	# container only fixes after layout) – track it via resized.
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/rounded_rect.gdshader")
	mat.set_shader_parameter("radius", UiTheme.RADIUS)
	mat.set_shader_parameter("rect_size", card_size)
	_face.material = mat
	_face.resized.connect(func(): mat.set_shader_parameter("rect_size", _face.size))
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_face.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_face_wrap.add_child(_face)
	# Caption strip: fixed height under the image, full width inside the padding.
	_caption = Control.new()
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.custom_minimum_size = Vector2(0, CAPTION_H)
	_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_face_wrap.add_child(_caption)
	_name = UiTheme.label(_tr_name(motive), 20, "medium", UiTheme.TEXT_DIM)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_child(_name)
	_caption.visible = not hide_name   # shown by lock_match once the pair is found

	# Back: dark card with the OST logo, centred.
	_back = Panel.new()
	_back.add_theme_stylebox_override("panel", UiTheme.box(Color(0.08, 0.1, 0.2, 0.95), Color(UiTheme.ACCENT, 0.55), 3))
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	_logo = TextureRect.new()
	_logo.texture = LOGO
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var logo_px := minf(card_size.x, card_size.y) * LOGO_SCALE
	_logo.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_logo.offset_left = -logo_px / 2.0
	_logo.offset_top = -logo_px / 2.0
	_logo.offset_right = logo_px / 2.0
	_logo.offset_bottom = logo_px / 2.0
	_logo.modulate = Color(1, 1, 1, 0.85)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(_logo)


func _tr_name(motive: Dictionary) -> String:
	return str(motive.get("name", {}).get(I18n.locale, motive.get("name", {}).get("en", motive.id)))


func _flip_later(to_face: bool) -> void:
	# Squash to a thin line, swap sides, grow back – a quick flip.
	if _flip and _flip.is_valid():
		_flip.kill()   # a tap can follow a flip; the newest state wins
	_flip = create_tween()
	_flip.tween_property(self, "scale:x", 0.02, FLIP).set_trans(Tween.TRANS_QUAD)
	_flip.tween_callback(func():
		_face_wrap.visible = to_face
		_back.visible = not to_face)
	_flip.tween_property(self, "scale:x", 1.0, FLIP).set_trans(Tween.TRANS_QUAD)


func show_face() -> void:
	if face_up:
		return
	face_up = true
	_flip_later(true)


func show_back() -> void:
	if not face_up or matched:
		return
	face_up = false
	_flip_later(false)


## A correct pair: keep it face-up with a coloured border and a soft glow. The optional
## `col` lets the duel mark each player's pairs in their own colour (the solo game keeps
## the default green).
func lock_match(col := UiTheme.SUCCESS) -> void:
	matched = true
	_caption.visible = true
	_face.modulate = Color(1.4, 1.4, 1.4)
	_name.add_theme_color_override("font_color", col)
	for st in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(st, UiTheme.box(Color(col, 0.22), col, 5))
	# Pulse only after the flip has finished: both tweens animate the scale, and running
	# them together swallowed the flip of the second card.
	if _flip and _flip.is_running():
		await _flip.finished
	if not is_inside_tree():
		return
	var pulse := create_tween().set_parallel()
	pulse.tween_property(self, "scale", Vector2.ONE * 1.05, 0.18).set_trans(Tween.TRANS_QUAD)
	pulse.tween_property(self, "scale", Vector2.ONE, 0.14).set_delay(0.18).set_trans(Tween.TRANS_QUAD)
