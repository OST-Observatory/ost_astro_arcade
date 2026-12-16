## Astro memory: find the pairs of real sky photos and solar-system textures.
## Cards flip with a small animation; a matched pair stays face-up in green, a miss
## turns both back after a moment. Difficulty sets grid size and motive pool (easier
## motives for explorers, harder lookalikes for pros). Result follows the other games.
extends MemoryTable

## The visitor picked a mode (awaited instead of polling, see quiz_game.gd).
signal _mode_chosen(mode: String)

var logic := MemoryLogic.new()
var _elapsed := 0.0
var _status: Label
var _timer: Label


func _ready() -> void:
	_setup_table()
	if not skip_intro:
		var start := GameStartScreen.make(Router.current if not Router.current.is_empty() else GameRegistry.get_entry("memory"))
		add_child(start)
		await start.start_pressed
		start.queue_free()
		if await _pick_mode() == "duel":
			var duel := MemoryDuel.new()
			duel.rng_seed = rng_seed
			add_child(duel)
			return
	_start()


## Solo round or a duel for two players on the same board (taking turns, classic memory).
func _pick_mode() -> String:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 50)
	add_child(v)
	var t := UiTheme.label("MEMORY_MODE", UiTheme.SIZE_H2 + 10, "serif")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	v.add_child(row)
	for m in [["solo", "person", "MEMORY_MODE_SOLO", "MEMORY_MODE_SOLO_DESC"],
			["duel", "groups", "MEMORY_MODE_DUEL", "MEMORY_MODE_DUEL_DESC"]]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(760, 520)
		b.focus_mode = Control.FOCUS_NONE
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		var col := VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 24)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(col)
		var ic := UiTheme.icon(m[1], 180, UiTheme.ACCENT if m[0] == "solo" else UiTheme.SCIENCE)
		ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(ic)
		var label := UiTheme.label(m[2], UiTheme.SIZE_H2, "serif", UiTheme.TEXT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(label)
		var desc := UiTheme.label(m[3], UiTheme.SIZE_BODY - 2, "regular", UiTheme.TEXT_DIM)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size = Vector2(680, 0)
		desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(desc)
		b.pressed.connect(func():
			Audio.play("tap")
			_mode_chosen.emit(m[0]))
		row.add_child(b)
	var mode: String = await _mode_chosen
	v.queue_free()
	return mode


func _start() -> void:
	_clear_table()
	logic.new_round(Session.difficulty_name(), _rng)
	_elapsed = 0.0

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
	_add_credits_button()
	_build_board()

	_playing = true
	_update_status()
	Router.step("play")


func _process(delta: float) -> void:
	if _playing and not _paused:
		_elapsed += delta
		_timer.text = "%d:%02d" % [int(_elapsed) / 60, int(_elapsed) % 60]


func _update_status() -> void:
	_status.text = tr("MEMORY_PAIRS") % [logic.matches, logic.pairs]


func _board_logic() -> MemoryLogic:
	return logic


func _try_pair(a: int, b: int) -> bool:
	return logic.try_pair(a, b)


func _pair_found() -> void:
	_update_status()
	if logic.is_finished():
		_finish()


func _pair_missed() -> void:
	_update_status()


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
	var v := _result_column()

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
		[tr("MEMORY_RESULT") % [logic.pairs, int(_elapsed) / 60, int(_elapsed) % 60, logic.misses], UiTheme.SIZE_BODY + 4, "regular", UiTheme.TEXT],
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
