extends TestCase


func _duel(diff := "researcher") -> MemoryDuelLogic:
	var d := MemoryDuelLogic.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	d.new_round(diff, rng)
	return d


## The duel reuses the same board and pairs as the solo game.
func test_shares_board_with_solo() -> void:
	var d := _duel("explorer")
	assert_eq(d.logic.grid.x * d.logic.grid.y, MemoryLogic.GRIDS["explorer"].x * MemoryLogic.GRIDS["explorer"].y)
	assert_eq(d.pairs(), MemoryLogic.GRIDS["explorer"].x * MemoryLogic.GRIDS["explorer"].y / 2)
	var counts := {}
	for i in d.logic.grid.x * d.logic.grid.y:
		var m: Dictionary = d.card(i)
		counts[m.id] = counts.get(m.id, 0) + 1
	for id in counts:
		assert_eq(counts[id], 2, "pair %s appears twice" % id)


## A match scores for the current player and he keeps the turn.
func test_match_scores_and_keeps_turn() -> void:
	var d := _duel()
	assert_eq(d.current_player, 0)
	# Find the two cards of the first motive.
	var ids := {}
	var a := -1
	var b := -1
	for i in d.logic.grid.x * d.logic.grid.y:
		var m: Dictionary = d.card(i)
		if not ids.has(m.id):
			ids[m.id] = i
		else:
			a = ids[m.id]
			b = i
			break
	assert_true(d.try_pair(a, b), "first pair matches")
	assert_eq(d.scores[0], MemoryDuelLogic.POINTS_PER_PAIR)
	assert_eq(d.pairs_found[0], 1)
	assert_eq(d.current_player, 0, "winner keeps the turn")
	# Both cards of the pair are attributed to the finding player, for the colour coding.
	assert_eq(d.owner_of(a), 0)
	assert_eq(d.owner_of(b), 0)
	var other := -1
	for i in d.logic.grid.x * d.logic.grid.y:
		if i != a and i != b:
			other = i
			break
	assert_true(other >= 0)
	assert_eq(d.owner_of(other), -1, "unmatched card has no owner")


## A miss passes the turn to the other player without points.
func test_miss_passes_turn() -> void:
	var d := _duel()
	var a := 0
	var b := -1
	var aid: String = d.card(a).id
	for i in range(1, d.logic.grid.x * d.logic.grid.y):
		if d.card(i).id != aid:
			b = i
			break
	assert_false(d.try_pair(a, b), "different motives do not match")
	assert_eq(d.scores[0], 0)
	assert_eq(d.current_player, 1, "turn passed")
	assert_eq(d.misses, 1)


## Solving the whole board ends the game with a winner; draws are decided by scores.
func test_full_game_winner_and_draw() -> void:
	var d := _duel("explorer")
	# Player 0 plays first and, remembering positions, clears the board alone.
	var seen := {}
	for i in d.logic.grid.x * d.logic.grid.y:
		var m: Dictionary = d.card(i)
		if not seen.has(m.id):
			seen[m.id] = i
		else:
			d.try_pair(seen[m.id], i)
	assert_true(d.is_finished())
	assert_eq(d.winner(), 0)
	assert_eq(d.scores[0], d.pairs() * MemoryDuelLogic.POINTS_PER_PAIR)
	assert_eq(d.scores[1], 0)
	# A draw is decided purely by the scores (trivial rule, tested directly).
	var d2 := _duel("explorer")
	d2.scores = [MemoryDuelLogic.POINTS_PER_PAIR, MemoryDuelLogic.POINTS_PER_PAIR]
	assert_eq(d2.winner(), -1, "equal scores -> draw")
	d2.scores = [MemoryDuelLogic.POINTS_PER_PAIR, 0]
	assert_eq(d2.winner(), 0)
	d2.scores = [0, MemoryDuelLogic.POINTS_PER_PAIR]
	assert_eq(d2.winner(), 1)


## An invalid pair (same card twice, or a matched card) neither scores nor passes the turn.
func test_invalid_pair_keeps_turn() -> void:
	var d := _duel("explorer")
	assert_false(d.try_pair(0, 0))
	assert_eq(d.current_player, 0, "no turn change for the same card twice")
	assert_eq(d.misses, 0)
	var partner := -1
	for i in range(1, d.logic.card_count()):
		if d.card(i).id == d.card(0).id:
			partner = i
	assert_true(d.try_pair(0, partner))
	assert_false(d.try_pair(0, partner))
	assert_eq(d.current_player, 0, "no turn change for an already matched pair")
	assert_eq(d.scores[0], MemoryDuelLogic.POINTS_PER_PAIR)
