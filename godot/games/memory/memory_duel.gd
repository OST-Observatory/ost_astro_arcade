## Memory duel: two players, one shared board, taking turns (like the classic memory).
## A correct pair scores for the current player, who goes again; a miss passes the turn.
## Once the board is cleared, the higher score wins (equal scores: draw). Board, cards and
## tap flow come from MemoryTable, shared with the solo game.
class_name MemoryDuel
extends MemoryTable

const COLORS := [Color("4dd0e1"), Color("ffb347")]

var logic := MemoryDuelLogic.new()
var _turn_panel: Panel
var _turn: Label
var _score_labels: Array[Label] = []
var _score_panels: Array[Panel] = []


func _ready() -> void:
	_setup_table()
	_start()


func _start() -> void:
	_clear_table()
	logic.new_round(Session.difficulty_name(), _rng)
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
		panel.position = Vector2(1540 + p * 420, 30)
		panel.size = Vector2(400, 130)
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

	_add_credits_button()
	_build_board()

	_playing = true
	Router.step("duel_play")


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


func _board_logic() -> MemoryLogic:
	return logic.logic


func _try_pair(a: int, b: int) -> bool:
	return logic.try_pair(a, b)


## Each player's pairs stay visually distinct on the shared board (tester's suggestion).
func _match_color(index: int) -> Color:
	var who := logic.owner_of(index)
	return COLORS[who] if who >= 0 else UiTheme.SUCCESS


func _pair_found() -> void:
	_update_hud()
	if logic.is_finished():
		_finish()
	else:
		# Same player found a pair: they go again (classic memory) – the HUD already
		# shows their colour; add a short hint line.
		_turn.text = tr("MEM_DUEL_AGAIN") % (logic.current_player + 1)


func _pair_missed() -> void:
	_update_hud()


func _finish() -> void:
	_playing = false
	var w := logic.winner()
	Router.complete({"mode": "duel", "scores": logic.scores, "winner": w, "pairs": logic.pairs()})
	Audio.play("success")
	Confetti.burst(self)

	var v := _result_column()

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
