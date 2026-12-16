## Memory duel rules (two players, one shared board, taking turns): both find pairs on the
## same MemoryLogic board. A correct pair scores points for the current player, who goes
## again; a miss passes the turn. Once the board is cleared, the higher score wins;
## equal scores are a draw. Pure rules, no UI (unit tested).
class_name MemoryDuelLogic
extends RefCounted

const POINTS_PER_PAIR := 100

var logic := MemoryLogic.new()
var diff := "explorer"
var current_player := 0
var scores := [0, 0]
var pairs_found := [0, 0]
## Misses of both players together (the shared board counts them).
var misses: int:
	get:
		return logic.misses
var _pair_owner := {}   # card index -> player who found its pair (for colour coding the UI)


func new_round(difficulty: String, rng: RandomNumberGenerator) -> void:
	diff = difficulty
	logic.new_round(diff, rng)
	current_player = 0
	scores = [0, 0]
	pairs_found = [0, 0]
	_pair_owner.clear()


func card(index: int) -> Variant:
	return logic.card(index)


func is_matched(index: int) -> bool:
	return logic.is_matched(index)


func is_finished() -> bool:
	return logic.is_finished()


func pairs() -> int:
	return logic.pairs


## The two face-up cards `a` and `b`, tapped by the current player. Returns true if they
## match: the player scores and keeps the turn. On a miss the other player is up next.
## An invalid pair (same card twice, already matched card) changes nothing – not even
## the turn.
func try_pair(a: int, b: int) -> bool:
	if not logic.is_valid_pair(a, b):
		return false
	var matched := logic.try_pair(a, b)
	if matched:
		scores[current_player] += POINTS_PER_PAIR
		pairs_found[current_player] += 1
		_pair_owner[a] = current_player
		_pair_owner[b] = current_player
	else:
		current_player = 1 - current_player
	return matched


## Which player (0/1) found the pair the card `index` belongs to. -1 if unmatched.
func owner_of(index: int) -> int:
	return int(_pair_owner.get(index, -1))


## 0 or 1, or -1 for a draw.
func winner() -> int:
	if scores[0] == scores[1]:
		return -1
	return 0 if scores[0] > scores[1] else 1
