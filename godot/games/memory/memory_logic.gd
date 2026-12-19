## Memory game rules without UI (unit tested): grid size and motive pool per difficulty,
## a playable board (pairs shuffled), turn/attempt tracking, points and stars.
## Motives: planets, moons, nebulae, galaxies – mostly the OST's own images (gallery motives
## are built by tools/memory/build_memory.py), plus a few NASA/ESA planet photos.
class_name MemoryLogic
extends RefCounted

const DATA := "res://assets/data/memory/motives.json"
const FACTS := "res://assets/data/memory/facts.json"   # one short fact per motive id

## Grid per difficulty (rows x cols) and how many (different) motives the board uses.
## Explorer: 4x3 (12, "4 fewer" after 4x4/16) with big, easy cards. Researcher: 5x4
## (20, "4 more") – both keep cards as large as the free screen allows. Pro is 6x5 (30)
## so its cells are wider than tall like the screen, not squeezed into thin strips.
const GRIDS := {
	"explorer": Vector2i(4, 3),   # 12 cards, 6 pairs
	"researcher": Vector2i(5, 4), # 20 cards, 10 pairs
	"pro": Vector2i(6, 5),        # 30 cards, 15 pairs
}

var grid := Vector2i(4, 4)
var motives: Array = []           # every motive from DATA
var facts := {}                   # motive id -> {locale: text}
var diff := "explorer"
var _board := []                  # board[i] = motive dict (or null once matched)
var _layout := []                 # layout[i] = motive dict of cell i, kept after matches

var pairs := 0
var attempts := 0
var misses := 0
var matches := 0


func load_data() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	motives = parsed.motives
	var f: Variant = JSON.parse_string(FileAccess.get_file_as_string(FACTS))
	facts = f.facts if f is Dictionary else {}


## The short fact about motive `id` in `locale` (English as fallback, "" if none).
func fact(id: String, locale: String) -> String:
	var t: Dictionary = facts.get(id, {})
	return str(t.get(locale, t.get("en", "")))


## Starts a fresh board for the difficulty: shuffles pool (level-filtered, capped by grid),
## spreads the pairs over the cells, shuffles the pairs.
func new_round(difficulty: String, rng: RandomNumberGenerator) -> void:
	diff = difficulty
	grid = GRIDS.get(difficulty, GRIDS.researcher)
	pairs = (grid.x * grid.y) / 2

	# Motive pool: the difficulty's own level first, then easier levels, and harder ones
	# only as a last resort – so an explorer never sees hard lookalikes and a pro gets
	# the pro motives first. Each level is shuffled on its own, so the priority holds
	# (one random draw over the merged pool would ignore it).
	if motives.is_empty():
		load_data()
	var own := level_of(difficulty)
	var levels: Array[int] = []
	for lvl in range(own, -1, -1):
		levels.append(lvl)
	for lvl in range(own + 1, level_of("pro") + 1):
		levels.append(lvl)
	var used: Array = []
	for lvl in levels:
		var tier: Array = motives.filter(func(m): return int(m.level) == lvl)
		_shuffle(tier, rng)
		for m in tier:
			if used.size() >= pairs:
				break
			used.append(m)
	if used.size() < pairs:
		push_error("MemoryLogic: only %d motives for %d pairs" % [used.size(), pairs])
		pairs = used.size()
	var picked: Array = []
	for m in used:
		picked.append(m)
		picked.append(m)   # x2 as pair
	_shuffle(picked, rng)

	_board.clear()
	for m in picked:
		_board.append(m)
	_layout = picked.duplicate()
	matches = 0
	attempts = 0
	misses = 0



## Deterministic Fisher–Yates with an external rng (Array.shuffle() is not seedable).
func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


## On "pro" the card captions stay hidden until a pair is found, so the lookalike
## motives must be told apart by the picture, not by reading the name.
func names_hidden() -> bool:
	return diff == "pro"


func level_of(difficulty: String) -> int:
	return {"explorer": 0, "researcher": 1, "pro": 2}.get(difficulty, 1)


## The motive at a cell ("null" once that pair is matched away).
func card(index: int) -> Variant:
	return _board[index]


## The motive of cell `index`, also after its pair was found.
func card_motive(index: int) -> Dictionary:
	return _layout[index]


## Number of cards on the board (normally grid.x * grid.y).
func card_count() -> int:
	return _board.size()


func cards_left() -> int:
	return _board.size() - matches * 2


func is_matched(index: int) -> bool:
	return _board[index] == null


## True if every pair is found.
func is_finished() -> bool:
	return matches == pairs


## Checks the two face-up cards `a` and `b`, records the attempt and, if they match,
## removes the pair from the board (it stays face-up). True if they matched.
## Invalid pairs (the same card twice, or an already matched card) change nothing.
func try_pair(a: int, b: int) -> bool:
	if not is_valid_pair(a, b):
		return false
	attempts += 1
	if _board[a].id == _board[b].id:
		_board[a] = null
		_board[b] = null
		matches += 1
		return true
	misses += 1
	return false


## True if `a` and `b` are two different cards that are still on the board.
func is_valid_pair(a: int, b: int) -> bool:
	return a != b and not is_matched(a) and not is_matched(b)


## Scoring balance. Even a player with perfect recall needs ~1.6 turns per pair on
## average (unknown cards must be uncovered first), i.e. ~0.6 unavoidable misses per pair,
## and every turn costs a few seconds of flipping. Thresholds sit above that floor so
## good play earns 3 stars without luck.
const MISS_COST := 20         # points per miss
const GRACE_PER_PAIR := 6.0   # s per pair without time penalty
const COST_PER_SECOND := 3.0  # points per second beyond the grace time
const STARS_3 := Vector2(0.8, 6.0)    # max misses per pair, max seconds per pair
const STARS_2 := Vector2(1.5, 12.0)


## Points: perfect pairs are rewarded, wasted moves and time are penalised.
func points(seconds: float) -> int:
	var base := pairs * 100
	var overtime := maxf(seconds - pairs * GRACE_PER_PAIR, 0.0)
	var loss := int(misses * MISS_COST + overtime * COST_PER_SECOND)
	return maxi(20, base - loss)


## Stars from how cleanly and quickly the board was solved.
func stars(seconds: float) -> int:
	var err := float(misses) / maxf(pairs, 1)
	var pace := seconds / maxf(pairs, 1)
	if err <= STARS_3.x and pace <= STARS_3.y:
		return 3
	if err <= STARS_2.x and pace <= STARS_2.y:
		return 2
	return 1
