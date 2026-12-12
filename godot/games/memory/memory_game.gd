## Astro memory: find the pairs of real sky photos and solar-system textures.
## Cards flip with a small animation; a matched pair stays face-up in green, a miss
## turns both back after a moment. Difficulty sets grid size and motive pool (easier
## motives for explorers, harder lookalikes for pros). Result follows the other games.
extends Control

const BOARD := Rect2(40, 230, 2480, 1090)   # use almost the full width, cards get big
const SEP := 20.0            # px between cards
const FLIP := 0.14           # s, one half of a flip animation
const MISS_KEEP := 0.9       # s a wrong pair stays face-up
const CARD_PAD := 12.0       # px, inset between the card edge and its image
const CAPTION_H := 50.0      # px, separate strip under the image (never on it)
const MAX_CARD := Vector2(560, 520)   # plenty of screen is free, cards should be big

var skip_intro := false   # screenshots/tests
var rng_seed := 0
var logic := MemoryLogic.new()
var _rng := RandomNumberGenerator.new()
var _grid: GridContainer
var _cards: Array[_Card] = []
var _open: Array[int] = []    # indices of the two face-up cards in this turn
var _busy := false
var _elapsed := 0.0
var _playing := false
var _status: Label
var _timer: Label
var _credits_btn: BigButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if rng_seed != 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()
	add_child(Starfield.new())
	if not skip_intro:
		var start := GameStartScreen.make(Router.current if not Router.current.is_empty() else GameRegistry.get_entry("memory"))
		add_child(start)
		await start.start_pressed
		start.queue_free()
	_start()


func _start() -> void:
	for c in get_children():
		if not (c is Starfield):
			c.queue_free()
	logic.new_round(Session.difficulty_name(), _rng)
	_open.clear()
	_busy = false
	_elapsed = 0.0
	_cards.clear()

	var title := UiTheme.label("GAME_MEMORY", UiTheme.SIZE_H2, "serif")
	title.position = Vector2(200, 42)
	add_child(title)
	var hint := UiTheme.label("MEMORY_HINT", UiTheme.SIZE_BODY, "regular", UiTheme.TEXT_DIM)
	hint.position = Vector2(880, 78)
	add_child(hint)
	_status = UiTheme.label("", UiTheme.SIZE_BODY + 4, "semibold", UiTheme.SCIENCE)
	_status.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_status.position = Vector2(1560, 52)
	add_child(_status)
	_timer = UiTheme.label("", UiTheme.SIZE_BODY + 4, "medium", UiTheme.ACCENT_HI)
	_timer.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_timer.position = Vector2(2160, 52)
	add_child(_timer)
	# Separate credits: a small "info" button opens a per-picture source/credit list, so the
	# cards stay clean (image + name only) and users can look up the sources when they want.
	_credits_btn = BigButton.make("", "info", false, 96)
	_credits_btn.custom_minimum_size = Vector2(96, 96)
	_credits_btn.position = Vector2(2420, 42)
	_credits_btn.pressed.connect(_show_credits)
	add_child(_credits_btn)

	var cols: int = logic.grid.x
	var rows: int = logic.grid.y
	var card_size := _fit(cols, rows)
	_grid = GridContainer.new()
	_grid.columns = cols
	_grid.add_theme_constant_override("h_separation", int(SEP))
	_grid.add_theme_constant_override("v_separation", int(SEP))
	var grid_w := cols * card_size.x + (cols - 1) * SEP
	var grid_h := rows * card_size.y + (rows - 1) * SEP
	_grid.position = BOARD.position + (BOARD.size - Vector2(grid_w, grid_h)) / 2.0
	add_child(_grid)
	for i in logic.grid.x * logic.grid.y:
		var m: Dictionary = logic.card(i)
		var c := _Card.new()
		c.setup(m, i, card_size)
		c.tapped.connect(_on_tapped)
		_grid.add_child(c)
		_cards.append(c)

	_playing = true
	_update_status()
	Router.step("play")


## Pop-up with the sources of every memory motive, for users who want to look them up.
## The cards themselves stay clean (image + name only); credit lives here and in CREDITS.md.
## The list is scrollable and the close button sits below it, always in reach (a non-
## scrollable list grew taller than the screen and hid the button – the last bug report).
func _show_credits() -> void:
	Audio.play("tap")
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.box(UiTheme.SURFACE_HI, Color(UiTheme.SCIENCE, 0.4), 3))
	panel.custom_minimum_size = Vector2(1500, 1240)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	panel.add_child(v)

	v.add_child(UiTheme.label("MEMORY_CREDITS_TITLE", UiTheme.SIZE_H2 + 8, "serif"))
	var intro := UiTheme.label("MEMORY_CREDITS_INTRO", UiTheme.SIZE_BODY, "regular", UiTheme.TEXT_DIM)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.custom_minimum_size = Vector2(1400, 0)
	v.add_child(intro)

	# Read the same motive list the game uses, with their per-motive credits, inside a
	# scroll view so every entry stays reachable without growing past the screen.
	if logic.motives.is_empty():
		logic.load_data()
	var sorted := logic.motives.duplicate()
	sorted.sort_custom(func(a, b): return str(a.id) < str(b.id))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(1400, 880)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	for m in sorted:
		var name := str(m.get("name", {}).get(I18n.locale, m.get("name", {}).get("en", m.id)))
		var credit := str(m.get("credit", ""))
		var line := ("–  %s: %s" % [name, credit]) if credit != "" else ("–  %s" % name)
		var l := UiTheme.label(line, UiTheme.SIZE_SMALL, "regular", UiTheme.TEXT_DIM)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(l)

	# The close button is below the scroll area, always on screen and tappable.
	var close := BigButton.make("CLOSE", "close", true, 360)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(func(): overlay.queue_free())
	v.add_child(close)


## Cards that fit the board and stay big enough for small fingers and clear images.
## Each card fills its whole cell – no wasted space at the sides (testers: cards too
## small, plenty of room left). No forced aspect ratio; the cell is the size.
func _fit(cols: int, rows: int) -> Vector2:
	var max_w := (BOARD.size.x - SEP * (cols - 1)) / cols
	var max_h := (BOARD.size.y - SEP * (rows - 1)) / rows
	var w := minf(max_w, MAX_CARD.x)
	var h := minf(max_h, MAX_CARD.y)
	return Vector2(w, h)


func _process(delta: float) -> void:
	if _playing:
		_elapsed += delta
		_timer.text = "%d:%02d" % [int(_elapsed) / 60, int(_elapsed) % 60]


func _update_status() -> void:
	_status.text = tr("MEMORY_PAIRS") % [logic.matches, logic.pairs]


func _on_tapped(index: int) -> void:
	if _busy or not _playing:
		return
	if logic.is_matched(index) or _cards[index].face_up:
		return
	_cards[index].show_face()
	Audio.play("tick", "UI", 1.3)
	_open.append(index)
	if _open.size() < 2:
		return
	# Second card: decide the turn.
	var a := _open[0]
	var b := _open[1]
	_open.clear()
	_busy = true
	var matched: bool = logic.try_pair(a, b)
	_update_status()
	if matched:
		_cards[a].lock_match()
		_cards[b].lock_match()
		Audio.play("success")
		_busy = false
		if logic.is_finished():
			_finish()
	else:
		Audio.play("fail")
		await get_tree().create_timer(MISS_KEEP).timeout
		# Turn the pair back unless the scene was left (home button) mid-wait.
		for c in [_cards[a], _cards[b]]:
			if is_instance_valid(c) and c.face_up and not c.matched:
				c.show_back()
		_busy = false


func _finish() -> void:
	_playing = false
	var stars := logic.stars(_elapsed)
	var pts := logic.points(_elapsed)
	var rank := Scores.submit("memory", Session.player_name, pts, stars, {"pairs": logic.pairs, "misses": logic.misses})
	Router.complete({"score": pts, "stars": stars, "seconds": snappedf(_elapsed, 0.1), "misses": logic.misses})

	Audio.play("success")
	# Confetti rains in front of everything (own CanvasLayer), so the result overlay
	# never covers it.
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	var confetti := Confetti.new()
	layer.add_child(confetti)

	# Readable result over a dimmed background (the starfield behind stays, but quiet).
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 180
	panel.offset_top = 120
	panel.offset_right = -180
	panel.offset_bottom = -90
	panel.add_theme_stylebox_override("panel", UiTheme.box(Color(0.05, 0.07, 0.12, 0.94), Color(UiTheme.SCIENCE, 0.45), 3))
	add_child(panel)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 34)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(v)

	var done := UiTheme.label("MEMORY_DONE", UiTheme.SIZE_TITLE - 20, "serif", UiTheme.SUCCESS)
	done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(done)
	var star_row := HBoxContainer.new()
	star_row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in 3:
		star_row.add_child(UiTheme.icon("star" if i < stars else "star_border", 150, UiTheme.ACCENT))
	v.add_child(star_row)

	var cols := HBoxContainer.new()
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 140)
	v.add_child(cols)
	var res := VBoxContainer.new()
	res.alignment = BoxContainer.ALIGNMENT_CENTER
	res.add_theme_constant_override("separation", 20)
	cols.add_child(res)
	for line in [
		[tr("MEMORY_RESULT") % [logic.pairs, logic.misses, int(_elapsed) / 60, int(_elapsed) % 60], UiTheme.SIZE_BODY + 4, "regular", UiTheme.TEXT],
		[tr("AST_SCORE") % pts, UiTheme.SIZE_H2 + 10, "bold", UiTheme.ACCENT_HI],
		[tr("AST_RANK") % [Session.player_name, int(rank.get("rank_today", 0))], UiTheme.SIZE_BODY + 4, "medium", UiTheme.TEXT_DIM]]:
		var l := UiTheme.label(line[0], line[1], line[2], line[3])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		res.add_child(l)

	var lb := VBoxContainer.new()
	lb.alignment = BoxContainer.ALIGNMENT_CENTER
	lb.add_theme_constant_override("separation", 14)
	var lb_title := UiTheme.label("LB_TODAY_TITLE", UiTheme.SIZE_H2 - 6, "serif", UiTheme.ACCENT_HI)
	lb_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.add_child(lb_title)
	lb.add_child(LeaderboardTable.make("memory", true, 6, str(rank.entry.id), 760.0, true))
	cols.add_child(lb)

	v.add_child(ResultActions.make("MEMORY_AGAIN", "refresh", _start, 1700.0, false))
	Router.step("solved")


## One card: a button whose face shows the motive image, the back a spacey pattern.
## Flipping hides the button's "pressed" look; matched cards stay locked.
## The image sits in its own inset field with a caption strip below it – never over the
## picture or past the card edge. The face is a VBoxContainer so the image and caption
## always get real, positive sizes (a bare Control wrapper made them collapse to zero in
## some rows – the bug the testers saw as "no image, run-on text").
class _Card:
	extends Button

	signal tapped(index: int)

	var index := 0
	var face_up := false
	var matched := false
	var _face_wrap: VBoxContainer
	var _face: TextureRect
	var _caption: Control
	var _name: Label
	var _back: Panel
	var _star: Label
	var _flip: Tween


	func setup(motive: Dictionary, idx: int, size: Vector2) -> void:
		index = idx
		custom_minimum_size = size
		self.size = size   # children need the real size for the VBox layout to work at once
		focus_mode = Control.FOCUS_NONE
		auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		add_theme_stylebox_override("normal", UiTheme.box(UiTheme.SURFACE_HI, Color(UiTheme.ACCENT, 0.5)))
		add_theme_stylebox_override("hover", UiTheme.box(UiTheme.SURFACE_HI, Color(UiTheme.ACCENT, 0.8)))
		add_theme_stylebox_override("pressed", UiTheme.box(UiTheme.SURFACE_HI, Color(UiTheme.ACCENT, 0.8)))
		pressed.connect(func():
			Audio.play("tap")
			tapped.emit(index))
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
		mat.set_shader_parameter("rect_size", size)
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

		# Back: dark card with the star glyph.
		_back = Panel.new()
		_back.add_theme_stylebox_override("panel", UiTheme.box(Color(0.08, 0.1, 0.2, 0.95), Color(UiTheme.ACCENT, 0.55), 3))
		_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_back)
		_star = UiTheme.icon("stars", int(minf(size.x, size.y) * 0.45), UiTheme.ACCENT)
		_star.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_back.add_child(_star)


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


	## A correct pair: keep it face-up with a green border and a soft glow.
	func lock_match() -> void:
		matched = true
		_face.modulate = Color(1.4, 1.4, 1.4)
		_name.add_theme_color_override("font_color", UiTheme.SUCCESS)
		for st in ["normal", "hover", "pressed"]:
			add_theme_stylebox_override(st, UiTheme.box(Color(UiTheme.SUCCESS, 0.22), UiTheme.SUCCESS, 5))
		var pulse := create_tween().set_parallel()
		pulse.tween_property(self, "scale", Vector2.ONE * 1.05, 0.18).set_trans(Tween.TRANS_QUAD)
		pulse.tween_property(self, "scale", Vector2.ONE, 0.14).set_delay(0.18).set_trans(Tween.TRANS_QUAD)
