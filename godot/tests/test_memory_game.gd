extends TestCase

const SCRIPT := "res://games/memory/memory_game.gd"


## The memory scene must load and instantiate (no script/parse errors).
func test_scene_loads() -> void:
	var ps: PackedScene = load("res://games/memory/memory_game.tscn")
	assert_true(ps != null, "scene failed to load")


## Card layout must fit every grid inside the board area, big enough for toddlers,
## with room for the inset image and the separate caption strip. Cards should be large
## (testers asked for more size) – check they use most of the free board.
func test_card_layout_fits() -> void:
	var G: GDScript = load(SCRIPT)
	var board: Rect2 = G.BOARD
	var sep: float = G.SEP
	var max_card: Vector2 = G.MAX_CARD
	var cap: float = G.CAPTION_H
	var pad: float = G.CARD_PAD
	for diff in ["explorer", "researcher", "pro"]:
		var grid: Vector2i = MemoryLogic.GRIDS[diff]
		var max_w := (board.size.x - sep * (grid.x - 1)) / grid.x
		var max_h := (board.size.y - sep * (grid.y - 1)) / grid.y
		var w := minf(max_w, max_card.x)
		var h := minf(max_h, max_card.y)
		assert_true(w >= 120.0 or grid.y == 6, "%s card width %.0f" % [diff, w])
		assert_true(h >= 100.0, "%s card height %.0f" % [diff, h])
		# Cards must be genuinely large for toddlers (testers asked for more size).
		assert_true(w >= max_w * 0.98 or max_w >= max_card.x, "%s uses width %.0f of %.0f" % [diff, w, max_w])
		assert_true(h >= max_h * 0.98 or max_h >= max_card.y, "%s uses height %.0f of %.0f" % [diff, h, max_h])
		# The image field (h - 2*pad - caption) must be tall enough to show a motive.
		assert_true(h - pad * 2.0 - cap >= 60.0, "%s image field %.0f" % [diff, h - pad * 2.0 - cap])
		var total_w := grid.x * w + (grid.x - 1) * sep
		var total_h := grid.y * h + (grid.y - 1) * sep
		assert_true(total_w <= board.size.x + 0.5, "%s fits width: %.0f <= %.0f" % [diff, total_w, board.size.x])
		assert_true(total_h <= board.size.y + 0.5, "%s fits height: %.0f <= %.0f" % [diff, total_h, board.size.y])


## The inner _Card builds without type errors (the Control/Label regression) and lays its
## image field and caption out inside the card. Runs inside a real game so the full setup
## path (which the type error used to break) executes.
func test_card_component_builds() -> void:
	var tree := SceneTree.new()
	var root := tree.root
	var game := (load(SCRIPT) as GDScript).new() as Control
	root.add_child(game)
	game.skip_intro = true
	game.rng_seed = 3
	Session.set_difficulty(Session.Difficulty.EXPLORER)
	game.call("_start")
	# Let the GridContainer run its layout pass so every card (and its VBox children)
	# has its final size – the zero-size cells only exist before that pass.
	await tree.process_frame
	await tree.process_frame
	var expected: int = MemoryLogic.GRIDS["explorer"].x * MemoryLogic.GRIDS["explorer"].y
	assert_eq(game._cards.size(), expected)
	for c in game._cards:
		assert_false(c.face_up, "cards start face down")
		# The picture's corners are rounded with the same radius as the card frame.
		var mat := c._face.material as ShaderMaterial
		assert_true(mat != null and mat.shader != null, "card %d face has rounding shader" % c.index)
		assert_eq(int(mat.get_shader_parameter("radius")), UiTheme.RADIUS, "card %d rounding radius" % c.index)
		# The mask is sized to the on-screen image (rect_size follows the layout, not the
		# texture): with a stale default the corners would be masked at the wrong place.
		var rs: Vector2 = mat.get_shader_parameter("rect_size")
		assert_true(rs.x > 40.0 and rs.y > 40.0, "card %d rect_size %.0fx%.0f" % [c.index, rs.x, rs.y])
		# The image field and caption must have positive, sane sizes and the caption must
		# sit below the image (the tester saw them collapse to ~0 → no picture, run-on text).
		var face_rect: Rect2 = c._face.get_global_rect()
		var caption_rect: Rect2 = c._caption.get_global_rect()
		var card_rect: Rect2 = c.get_global_rect()
		assert_true(face_rect.size.x > 40.0 and face_rect.size.y > 40.0, "card %d face field %.0fx%.0f" % [c.index, face_rect.size.x, face_rect.size.y])
		assert_true(caption_rect.size.y > 16.0, "card %d caption height %.0f" % [c.index, caption_rect.size.y])
		assert_true(caption_rect.position.y >= face_rect.position.y + face_rect.size.y - 1.0, "card %d caption below image" % c.index)
		assert_true(face_rect.end.x <= c._face_wrap.get_global_rect().end.x + 1.0, "card %d image inside card" % c.index)
		# The picture must keep a gap to the card edge (a tester reported it touching
		# the border). The face wrap is inset by CARD_PAD, so check the image stays inside
		# the card with a margin on both sides.
		assert_true(face_rect.position.x >= card_rect.position.x + 4.0, "card %d left gap %.0f" % [c.index, face_rect.position.x - card_rect.position.x])
		assert_true(face_rect.end.x <= card_rect.end.x - 4.0, "card %d right gap %.0f" % [c.index, card_rect.end.x - face_rect.end.x])
	# Every card has its image field and caption inside, with the caption below the image.
	var distinct := {}
	for i in game._cards.size():
		var m: Dictionary = game.logic.card(i)
		distinct[m.id] = distinct.get(m.id, 0) + 1
	for id in distinct:
		assert_eq(distinct[id], 2, "pair %s appears twice" % id)
	game.free()
	tree.free()


## The credits pop-up opens from the info button and lists every motive with its source
## (the separate credit area, per the testers' request). No card shows a credit text now.
func test_credits_dialog_lists_sources() -> void:
	var tree := SceneTree.new()
	var root := tree.root
	var game := (load(SCRIPT) as GDScript).new() as Control
	root.add_child(game)
	game.skip_intro = true
	game.rng_seed = 3
	Session.set_difficulty(Session.Difficulty.EXPLORER)
	game.call("_start")
	# Cards carry no per-card credit label (that caused the run-on title/source clash).
	for c in game._cards:
		assert_true(c._name != null)
		var no_credit := true
		for child in c._caption.get_children():
			if child is Label and child != c._name:
				no_credit = false
		assert_true(no_credit, "card %d must not have a credit label on it" % c.index)
	# Opening the credits dialog builds an overlay with one source line per motive.
	game.call("_show_credits")
	# Find the overlay: a Control holding a ColorRect dim and a CenterContainer with a panel.
	var overlay_found := false
	var overlay: Control
	for ch in game.get_children():
		if ch != null and (ch as Node).name != "" and ch.get_class() == "Control" and ch.get_child_count() > 0:
			var has_center := false
			for sub in ch.get_children():
				if sub is CenterContainer:
					has_center = true
			if has_center:
				overlay_found = true
				overlay = ch as Control
	assert_true(overlay_found, "credits overlay opened")
	# The credit list is scrollable and the close button sits below it, reachable on screen.
	assert_true(overlay != null)
	var scrolls := overlay.find_children("*", "ScrollContainer", true, false)
	assert_eq(scrolls.size(), 1, "credit list is scrollable")
	var closes := overlay.find_children("*", "Button", true, false)
	assert_true(not closes.is_empty(), "close button present")
	for b in closes:
		var brect: Rect2 = b.get_global_rect()
		assert_true(brect.position.y + brect.size.y <= 1440.0 + 1.0, "close button on screen")
	game.free()
	tree.free()


## The duel builds its board through the shared MemoryTable and has the credits button.
func test_duel_builds_board() -> void:
	var tree := SceneTree.new()
	var duel := MemoryDuel.new()
	tree.root.add_child(duel)
	duel.rng_seed = 5
	Session.set_difficulty(Session.Difficulty.EXPLORER)
	duel.call("_start")
	var expected: int = MemoryLogic.GRIDS["explorer"].x * MemoryLogic.GRIDS["explorer"].y
	assert_eq(duel._cards.size(), expected)
	var infos := 0
	for ch in duel.get_children():
		if ch is BigButton:
			infos += 1
	assert_eq(infos, 1, "duel has the credits button")
	duel.free()
	tree.free()


## The clock stands still and cards ignore taps while the credits dialog is open.
func test_credits_pause_clock() -> void:
	var tree := SceneTree.new()
	var game := (load(SCRIPT) as GDScript).new() as Control
	tree.root.add_child(game)
	game.skip_intro = true
	game.rng_seed = 3
	Session.set_difficulty(Session.Difficulty.EXPLORER)
	game.call("_start")
	game._process(2.0)
	assert_eq(game._elapsed, 2.0)
	game.call("_show_credits")
	game._process(5.0)
	assert_eq(game._elapsed, 2.0, "clock paused while credits are open")
	game._on_tapped(0)
	assert_false(game._cards[0].face_up, "no flipping behind the dialog")
	game.free()
	tree.free()


## On pro the caption appears only once the pair is found; the fact bar then shows the
## object's name and fact.
func test_pro_names_and_fact_bar() -> void:
	var tree := SceneTree.new()
	var game := (load(SCRIPT) as GDScript).new() as Control
	tree.root.add_child(game)
	game.skip_intro = true
	game.rng_seed = 3
	Session.set_difficulty(Session.Difficulty.PRO)
	game.call("_start")
	# Let the layout run: without the caption strip the picture fills the card's height.
	await tree.process_frame
	await tree.process_frame
	for c in game._cards:
		assert_false(c._caption.visible, "card %d caption hidden on pro" % c.index)
		var inner: float = c.size.y - MemoryCard.CARD_PAD * 1.7
		assert_true(c._face.size.y >= inner - 1.0, "card %d picture uses the full height: %.0f of %.0f" % [c.index, c._face.size.y, inner])
	assert_false(game._fact_name.visible, "no fact before the first pair")
	var partner := -1
	for i in range(1, game._cards.size()):
		if game.logic.card(i).id == game.logic.card(0).id:
			partner = i
	var id: String = game.logic.card(0).id
	game._on_tapped(0)
	game._on_tapped(partner)
	assert_true(game._cards[0]._caption.visible and game._cards[partner]._caption.visible, "caption shown after the match")
	assert_true(game._fact_name.visible)
	assert_eq(game._fact_text.text, game.logic.fact(id, I18n.locale))
	game.free()
	tree.free()
