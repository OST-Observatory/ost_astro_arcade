extends TestCase


func _logic(diff := "researcher") -> MemoryLogic:
	var l := MemoryLogic.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	l.new_round(diff, rng)
	return l


func test_grids_per_difficulty() -> void:
	assert_eq(MemoryLogic.GRIDS.explorer.x * MemoryLogic.GRIDS.explorer.y, 12)
	assert_eq(MemoryLogic.GRIDS.researcher.x * MemoryLogic.GRIDS.researcher.y, 20)
	assert_eq(MemoryLogic.GRIDS.pro.x * MemoryLogic.GRIDS.pro.y, 30)


func test_board_has_pairs() -> void:
	for diff in ["explorer", "researcher", "pro"]:
		var l := _logic(diff)
		var counts := {}
		for i in l.grid.x * l.grid.y:
			var m: Dictionary = l.card(i)
			counts[m.id] = counts.get(m.id, 0) + 1
		for id in counts:
			assert_eq(counts[id], 2, "%s: motive %s must appear exactly twice" % [diff, id])
		assert_eq(counts.size(), l.pairs, "%s: distinct motives must equal pair count" % diff)


func test_find_all_pairs() -> void:
	var l := _logic("researcher")
	# Play optimally: open every card, pair them up, improve by memory.
	var open_by_id := {}
	for i in l.grid.x * l.grid.y:
		var m: Dictionary = l.card(i)
		if not open_by_id.has(m.id):
			open_by_id[m.id] = i
		else:
			assert_true(l.try_pair(open_by_id[m.id], i), "pair %s should match" % m.id)
	assert_eq(l.matches, l.pairs)
	assert_true(l.is_finished())


func test_mismatch_counts_misses() -> void:
	var l := _logic("researcher")
	var a := 0
	var b := -1
	var aid: String = l.card(a).id
	# Find a first card that has a different partner index available.
	for i in range(1, l.grid.x * l.grid.y):
		if l.card(i).id != aid:
			b = i
			break
	assert_true(b >= 0)
	var before := l.attempts
	var ok := l.try_pair(a, b)
	assert_false(ok, "different motives must not match")
	assert_eq(l.misses, 1)
	assert_eq(l.attempts, before + 1)
	assert_false(l.is_matched(a))
	assert_false(l.is_matched(b))


func test_cards_left_and_finish() -> void:
	var l := _logic("explorer")
	var total := l.grid.x * l.grid.y
	assert_eq(l.cards_left(), total)
	assert_false(l.is_finished())
	# Solve it.
	var seen := {}
	for i in total:
		var m: Dictionary = l.card(i)
		if not seen.has(m.id):
			seen[m.id] = i
		else:
			l.try_pair(seen[m.id], i)
	assert_true(l.is_finished())
	assert_eq(l.cards_left(), 0)
	assert_eq(l.matches, l.pairs)


func test_points_and_stars() -> void:
	var l := _logic("explorer")
	assert_true(l.points(5) >= l.points(90))
	# Perfect and fast -> best rating.
	var clean := MemoryLogic.new()
	clean.pairs = 4
	assert_eq(clean.stars(2.0), 3)
	# Sloppy and slow -> worst.
	var sloppy := MemoryLogic.new()
	sloppy.pairs = 4
	sloppy.misses = 8
	assert_eq(sloppy.stars(50.0), 1)
