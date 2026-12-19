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


## The difficulty's own level comes first: a pro board holds every pro motive (there are
## fewer than 15), an explorer board only explorer motives (there are more than 6).
func test_pool_prefers_own_level() -> void:
	for seed in [1, 2, 3, 4, 5]:
		var counts := {}
		var l := MemoryLogic.new()
		l.load_data()
		for m in l.motives:
			counts[int(m.level)] = counts.get(int(m.level), 0) + 1
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		l.new_round("explorer", rng)
		for i in l.card_count():
			assert_eq(int(l.card(i).level), 0, "explorer board only has explorer motives")
		rng.seed = seed
		l.new_round("pro", rng)
		var pro := {}
		for i in l.card_count():
			if int(l.card(i).level) == 2:
				pro[l.card(i).id] = true
		assert_eq(pro.size(), mini(counts.get(2, 0), l.pairs), "pro board uses all pro motives first")


## A card cannot be paired with itself, and matched cards cannot be paired again.
func test_invalid_pairs_change_nothing() -> void:
	var l := _logic("explorer")
	assert_false(l.try_pair(0, 0), "same card twice is no pair")
	assert_eq(l.matches, 0)
	assert_eq(l.attempts, 0)
	var partner := -1
	for i in range(1, l.card_count()):
		if l.card(i).id == l.card(0).id:
			partner = i
	assert_true(l.try_pair(0, partner))
	assert_false(l.try_pair(0, partner), "matched pair cannot score twice")
	assert_eq(l.matches, 1)
	assert_eq(l.attempts, 1)


## Good play with the unavoidable misses of a perfect memory (~0.6 per pair) and a
## realistic pace still reaches 3 stars.
func test_good_play_gets_three_stars() -> void:
	var l := MemoryLogic.new()
	l.pairs = 15
	l.misses = 10
	assert_eq(l.stars(80.0), 3)
	assert_true(l.points(80.0) > l.pairs * 100 / 2, "good play keeps more than half the points")


## Every motive has a short fact in all three languages (shown after its pair is found).
func test_every_motive_has_a_fact() -> void:
	var l := MemoryLogic.new()
	l.load_data()
	for m in l.motives:
		for loc in ["de", "en", "es"]:
			var t: String = l.fact(str(m.id), loc)
			assert_true(t != "", "%s: fact in %s" % [m.id, loc])
			assert_true(t.length() <= 140, "%s/%s fact too long for the bar: %d" % [m.id, loc, t.length()])
	for id in l.facts:
		assert_true(l.motives.any(func(m): return m.id == id), "fact for unknown motive %s" % id)


## Names are hidden on pro only, and a matched cell still knows its motive.
func test_names_hidden_and_motive_after_match() -> void:
	for diff in ["explorer", "researcher", "pro"]:
		assert_eq(_logic(diff).names_hidden(), diff == "pro", diff)
	var l := _logic("explorer")
	var partner := -1
	for i in range(1, l.card_count()):
		if l.card(i).id == l.card(0).id:
			partner = i
	var id: String = l.card(0).id
	assert_true(l.try_pair(0, partner))
	assert_eq(l.card(0), null)
	assert_eq(l.card_motive(0).id, id)
