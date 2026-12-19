## Shared base of the solo memory game and the two-player duel: board layout, card grid,
## the tap/flip/turn flow, the fact bar under the board, the picture-credits dialog and
## the result panel frame.
## Subclasses supply the rules through a few hooks (_board_logic, _try_pair, _pair_found,
## _pair_missed, _match_color), so a fix to the board or the tap flow applies to both.
class_name MemoryTable
extends Control

const BOARD := Rect2(40, 230, 2480, 1090)   # use almost the full width, cards get big
const SEP := 20.0            # px between cards
const MISS_KEEP := 0.9       # s a wrong pair stays face-up
const MAX_CARD := Vector2(560, 520)   # plenty of screen is free, cards should be big
# Shared card geometry lives on MemoryCard; alias here so the layout test reads it the
# same way.
const FLIP := MemoryCard.FLIP
const CARD_PAD := MemoryCard.CARD_PAD
const CAPTION_H := MemoryCard.CAPTION_H
const CREDITS_POS := Vector2(2420, 42)
## Bar under the board: after each found pair it tells something about the object.
const FACT_BAR := Rect2(40, 1334, 2480, 96)

var skip_intro := false   # screenshots/tests
var rng_seed := 0
var _rng := RandomNumberGenerator.new()
var _grid: GridContainer
var _cards: Array[MemoryCard] = []
var _open: Array[int] = []    # indices of the face-up cards in this turn
var _busy := false
var _playing := false
var _paused := false          # e.g. while the credits dialog is open (stops the clock)
var _fact_name: Label
var _fact_text: Label
var _fact_fade: Tween


# --- hooks for the subclasses -------------------------------------------------------

## The MemoryLogic holding the board (cards, matched state, motives).
func _board_logic() -> MemoryLogic:
	return null


## Checks the pair `a`/`b` with the game's rules; true if it matched.
func _try_pair(_a: int, _b: int) -> bool:
	return false


## Border colour for a found pair.
func _match_color(_index: int) -> Color:
	return UiTheme.SUCCESS


## Called after a matched pair is locked (update HUD, check for the end of the game).
func _pair_found() -> void:
	pass


## Called right after a miss, before the cards turn back (update HUD).
func _pair_missed() -> void:
	pass


# --- shared setup -------------------------------------------------------------------

func _setup_table() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if rng_seed != 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()
	add_child(Starfield.new())


## Removes everything but the starfield and resets the turn state (new round / rematch).
func _clear_table() -> void:
	for c in get_children():
		if not (c is Starfield):
			c.queue_free()
	_open.clear()
	_busy = false
	_paused = false
	_cards.clear()


## Cards that fit the board and stay big enough for small fingers and clear images.
## Each card fills its whole cell – no wasted space at the sides (testers: cards too
## small, plenty of room left). No forced aspect ratio; the cell is the size.
func _fit(cols: int, rows: int) -> Vector2:
	var max_w := (BOARD.size.x - SEP * (cols - 1)) / cols
	var max_h := (BOARD.size.y - SEP * (rows - 1)) / rows
	return Vector2(minf(max_w, MAX_CARD.x), minf(max_h, MAX_CARD.y))


## Builds the card grid for the current board, centred in BOARD.
func _build_board() -> void:
	var logic := _board_logic()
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
	for i in logic.card_count():
		var c := MemoryCard.new()
		c.setup(logic.card(i), i, card_size, logic.names_hidden())
		c.tapped.connect(_on_tapped)
		_grid.add_child(c)
		_cards.append(c)
	_add_fact_bar()


## The fact bar starts with a hint; each found pair replaces it with name + fact.
func _add_fact_bar() -> void:
	var panel := PanelContainer.new()
	panel.position = FACT_BAR.position
	panel.size = FACT_BAR.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiTheme.box(Color(UiTheme.SURFACE_HI, 0.85), Color(UiTheme.SCIENCE, 0.35), 2))
	add_child(panel)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	_fact_name = UiTheme.label("", UiTheme.SIZE_BODY - 2, "semibold", UiTheme.ACCENT_HI)
	_fact_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_fact_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fact_name.visible = false
	row.add_child(_fact_name)
	_fact_text = UiTheme.label("MEMORY_FACT_HINT", UiTheme.SIZE_BODY - 2, "regular", UiTheme.TEXT_DIM)
	_fact_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fact_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fact_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_fact_text)


## Shows the name and the short fact of the motive at card `index` in the fact bar.
func _show_fact(index: int) -> void:
	var logic := _board_logic()
	var m: Dictionary = logic.card_motive(index)
	var text := logic.fact(str(m.id), I18n.locale)
	if text == "":
		return
	var names: Dictionary = m.get("name", {})
	_fact_name.text = str(names.get(I18n.locale, names.get("en", m.id)))
	_fact_name.visible = true
	_fact_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_fact_text.text = text
	_fact_text.add_theme_color_override("font_color", UiTheme.TEXT)
	if _fact_fade and _fact_fade.is_valid():
		_fact_fade.kill()
	_fact_name.modulate.a = 0.0
	_fact_text.modulate.a = 0.0
	_fact_fade = create_tween().set_parallel()
	_fact_fade.tween_property(_fact_name, "modulate:a", 1.0, 0.35)
	_fact_fade.tween_property(_fact_text, "modulate:a", 1.0, 0.35)


# --- tap flow -----------------------------------------------------------------------

func _on_tapped(index: int) -> void:
	if _busy or _paused or not _playing:
		return
	if _board_logic().is_matched(index) or _cards[index].face_up:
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
	if _try_pair(a, b):
		var col := _match_color(a)
		_cards[a].lock_match(col)
		_cards[b].lock_match(col)
		_show_fact(a)
		Audio.play("success")
		_busy = false
		_pair_found()
	else:
		_pair_missed()
		Audio.play("fail")
		await get_tree().create_timer(MISS_KEEP).timeout
		# Turn the pair back unless the scene was left (home button) mid-wait.
		for c in [_cards[a], _cards[b]]:
			if is_instance_valid(c) and c.face_up and not c.matched:
				c.show_back()
		_busy = false


# --- credits dialog -----------------------------------------------------------------

## Small "info" button that opens the per-picture source/credit list, so the cards stay
## clean (image + name only).
func _add_credits_button() -> void:
	var btn := BigButton.make("", "info", false, 96)
	btn.custom_minimum_size = Vector2(96, 96)
	btn.position = CREDITS_POS
	btn.pressed.connect(_show_credits)
	add_child(btn)


## Pop-up with the sources of every memory motive, for users who want to look them up.
## The list is scrollable and the close button sits below it, always in reach (a non-
## scrollable list grew taller than the screen and hid the button). The game clock is
## paused while it is open, so looking up sources costs no points.
func _show_credits() -> void:
	Audio.play("tap")
	_paused = true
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
	var logic := _board_logic()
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
		var title := str(m.get("name", {}).get(I18n.locale, m.get("name", {}).get("en", m.id)))
		var credit := str(m.get("credit", ""))
		var line := ("–  %s: %s" % [title, credit]) if credit != "" else ("–  %s" % title)
		var l := UiTheme.label(line, UiTheme.SIZE_SMALL, "regular", UiTheme.TEXT_DIM)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		list.add_child(l)

	# The close button is below the scroll area, always on screen and tappable.
	var close := BigButton.make("CLOSE", "close", true, 360)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(func():
		_paused = false
		overlay.queue_free())
	v.add_child(close)


# --- result frame -------------------------------------------------------------------

## Dims the board and returns the centred column of the result panel to fill.
func _result_column() -> VBoxContainer:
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
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 34)
	panel.add_child(v)
	return v
