## Memory game rules without UI (unit tested): grid size and motive pool per difficulty,
## a playable board (pairs shuffled), turn/attempt tracking, points and stars.
## Motives: planets, moons, nebulae, galaxies – the OST's own images plus solar textures.
class_name MemoryLogic
extends RefCounted

const DATA := "res://assets/data/memory/motives.json"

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
var motives: Array = []           # motives the current board uses (playable order)
var diff := "explorer"
var _board := []                  # board[i] = motive dict (or null once matched)

var pairs := 0
var attempts := 0
var misses := 0
var matches := 0


func load_data() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	motives = parsed.motives


## Starts a fresh board for the difficulty: shuffles pool (level-filtered, capped by grid),
## spreads the pairs over the cells, shuffles the pairs.
func new_round(difficulty: String, rng: RandomNumberGenerator) -> void:
	diff = difficulty
	grid = GRIDS.get(difficulty, GRIDS.researcher)
	pairs = (grid.x * grid.y) / 2

	# Motive pool: the difficulty's own level first, then easier ones, so an explorer
	# never sees hard lookalikes and a pro gets enough variety.
	if motives.is_empty():
		load_data()
	var pool: Array = []
	for lvl in [level_of(difficulty), level_of("researcher"), level_of("explorer")]:
		for m in motives:
			if int(m.level) == lvl and not pool.has(m):
				pool.append(m)

	var used: Array = []
	while used.size() < pairs and not pool.is_empty():
		var idx := rng.randi_range(0, pool.size() - 1)
		var m = pool[idx]
		if not used.has(m.id):
			used.append(m)
		pool.remove_at(idx)
	var picked: Array = []
	for m in used:
		picked.append(m)
		picked.append(m)   # x2 as pair
	_shuffle(picked, rng)

	_board.clear()
	for m in picked:
		_board.append(m)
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


func level_of(difficulty: String) -> int:
	return {"explorer": 0, "researcher": 1, "pro": 2}.get(difficulty, 1)


## The motive at a cell ("null" once that pair is matched away).
func card(index: int) -> Variant:
	return _board[index] if _board[index] != null else null


func cards_left() -> int:
	return _board.size() - matches * 2


func is_matched(index: int) -> bool:
	return _board[index] == null


## True if every pair is found.
func is_finished() -> bool:
	return matches == pairs


## Checks the two face-up cards `a` and `b`, records the attempt and, if they match,
## removes the pair from the board (it stays face-up). True if they matched.
func try_pair(a: int, b: int) -> bool:
	if is_matched(a) or is_matched(b):
		return false
	attempts += 1
	if _board[a].id == _board[b].id:
		_board[a] = null
		_board[b] = null
		matches += 1
		return true
	misses += 1
	return false


## Points: perfect pairs are rewarded, wasted moves and time are penalised.
func points(seconds: float) -> int:
	var base := pairs * 100
	var loss := int(misses * 20.0 + maxf(seconds - pairs * 3.0, 0.0) * 4.0)
	return maxi(20, base - loss)


## Stars from how cleanly and quickly the board was solved.
func stars(seconds: float) -> int:
	var err := float(misses) / maxf(pairs, 1)
	var pace := seconds / maxf(pairs, 1)
	if err <= 0.25 and pace <= 5.0:
		return 3
	if err <= 0.6 and pace <= 9.0:
		return 2
	return 1
