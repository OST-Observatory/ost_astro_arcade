## Memory duel: two players, one shared board, taking turns (like the classic memory).
## A correct pair scores for the current player and he goes again; a miss passes the turn.
## First to run out of pairs – or the higher score on a full board – wins. The duel reuses
## the same MemoryCard and MemoryLogic board as the solo game.
class_name MemoryDuel
extends Control

const BOARD := Rect2(40, 230, 2480, 1090)
const SEP := 20.0
const MISS_KEEP := 0.9
const MAX_CARD := Vector2(560, 520)
const COLORS := [Color("4dd0e1"), Color("ffb347")]

var skip_intro := false   # screenshots/tests
var rng_seed := 0
var logic := MemoryDuelLogic.new()
var _rng := RandomNumberGenerator.new()
var _grid: GridContainer
var _cards: Array[MemoryCard] = []
var _open: Array[int] = []    # indices of the two face-up cards in this turn
var _busy := false
var _playing := false
var _turn_panel: Panel
var _turn: Label
var _score_labels: Array[Label] = []
var _score_panels: Array[Panel] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if rng_seed != 0:
		_rng.seed = rng_seed
	else:
		_rng.randomize()
	add_child(Starfield.new())
	_start()


func _start() -> void:
	for c in get_children():
		if not (c is Starfield):
			c.queue_free()
	logic.new_round(Session.difficulty_name(), _rng)
	_open.clear()
	_busy = false
	_cards.clear()
	_score_labels.clear()
	_score_panels.clear()

	var title := UiTheme.label("GAME_MEMORY_DUEL", UiTheme.SIZE_H2, "serif")
	title.position = Vector2(200, 42)
	add_child(title)
	# Turn banner: a clear, coloured strip telling who is up, hard to miss.
	_turn_panel = Panel.new()
	_turn_panel.position = Vector2(830, 30)
	_turn_panel.size = Vector2(680, 130)
	_turn_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_turn_panel)
	_turn = UiTheme.label("", UiTheme.SIZE_H2 - 6, "serif", UiTheme.BG)
	_turn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_turn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_turn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_panel.add_child(_turn)
	for p in 2:
		var panel := Panel.new()
		panel.position = Vector2(1540 + p * 480, 30)
		panel.size = Vector2(460, 130)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(panel)
		_score_panels.append(panel)
		var score := UiTheme.label("", UiTheme.SIZE_BODY + 4, "bold", UiTheme.BG)
		score.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		score.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(score)
		_score_labels.append(score)
	_update_hud()

	var cols: int = logic.logic.grid.x
	var rows: int = logic.logic.grid.y
	var card_size := _fit(cols, rows)
	_grid = GridContainer.new()
	_grid.columns = cols
	_grid.add_theme_constant_override("h_separation", int(SEP))
	_grid.add_theme_constant_override("v_separation", int(SEP))
	var grid_w := cols * card_size.x + (cols - 1) * SEP
	var grid_h := rows * card_size.y + (rows - 1) * SEP
	_grid.position = BOARD.position + (BOARD.size - Vector2(grid_w, grid_h)) / 2.0
	add_child(_grid)
	for i in logic.logic.grid.x * logic.logic.grid.y:
		var m: Dictionary = logic.card(i)
		var c := MemoryCard.new()
		c.setup(m, i, card_size)
		c.tapped.connect(_on_tapped)
		_grid.add_child(c)
		_cards.append(c)

	_playing = true
	Router.step("duel_play")


## Cards that fit the board and stay big enough for small fingers and clear images –
## the same rule as the solo game.
func _fit(cols: int, rows: int) -> Vector2:
	var max_w := (BOARD.size.x - SEP * (cols - 1)) / cols
	var max_h := (BOARD.size.y - SEP * (rows - 1)) / rows
	var w := minf(max_w, MAX_CARD.x)
	var h := minf(max_h, MAX_CARD.y)
	return Vector2(w, h)


func _update_hud() -> void:
	# The turn banner is filled with the active player's colour; the inactive player's
	# score panel is dimmed so it is always clear who is up.
	var active := logic.current_player
	_turn.text = tr("MEM_DUEL_TURN") % (active + 1)
	_turn_panel.add_theme_stylebox_override("panel", UiTheme.box(COLORS[active], Color(COLORS[active], 0.8), 3, 26))
	for p in 2:
		_score_panels[p].add_theme_stylebox_override("panel",
			UiTheme.box(Color(COLORS[p], 1.0 if p == active else 0.35), Color(COLORS[p], 0.8), 3, 26))
		_score_labels[p].modulate.a = 1.0 if p == active else 0.55
		_score_labels[p].text = tr("MEM_DUEL_SCORES") % [p + 1, logic.scores[p]]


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
	var a := _open[0]
	var b := _open[1]
	_open.clear()
	_busy = true
	var matched: bool = logic.try_pair(a, b)
	_update_hud()
	if matched:
		# Mark both cards of the pair in the player's colour (each player's pairs stay
		# visually distinct on the shared board, per the tester's suggestion).
		var owner := logic.owner_of(a)
		_cards[a].lock_match(COLORS[owner] if owner >= 0 else UiTheme.SUCCESS)
		_cards[b].lock_match(COLORS[owner] if owner >= 0 else UiTheme.SUCCESS)
		Audio.play("success")
		_busy = false
		if logic.is_finished():
			_finish()
		else:
			# Same player found a pair: they go again (classic memory) – the HUD already
			# shows their colour; add a short spoken-style hint line.
			_turn.text = tr("MEM_DUEL_AGAIN") % (logic.current_player + 1)
	else:
		Audio.play("fail")
		await get_tree().create_timer(MISS_KEEP).timeout
		for c in [_cards[a], _cards[b]]:
			if is_instance_valid(c) and c.face_up and not c.matched:
				c.show_back()
		_busy = false


func _finish() -> void:
	_playing = false
	var w := logic.winner()
	Router.complete({"mode": "duel", "scores": logic.scores, "winner": w, "pairs": logic.pairs()})
	Audio.play("success")
	Confetti.burst(self)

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

	var trophy := UiTheme.icon("trophy", 200, UiTheme.ACCENT if w < 0 else COLORS[w])
	trophy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(trophy)
	var head := UiTheme.label(tr("MEM_DUEL_DRAW") if w < 0 else tr("MEM_DUEL_WINS") % (w + 1),
		UiTheme.SIZE_TITLE - 20, "serif", UiTheme.TEXT if w < 0 else COLORS[w])
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var scores := UiTheme.label(tr("MEM_DUEL_RESULT") % [logic.scores[0], logic.scores[1], logic.pairs()],
		UiTheme.SIZE_H2, "medium", UiTheme.TEXT)
	scores.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(scores)
	v.add_child(ResultActions.make("MEM_DUEL_REMATCH", "refresh", _start, 1700.0, false))
	Router.step("duel_done")
