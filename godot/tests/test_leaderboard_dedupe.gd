extends TestCase


## The memory leaderboard keeps only each player's best entry, so a child playing
## several times does not show "the first place twice" (bug report 2026-12-11_07-57-36).
func test_dedupe_keeps_best_per_player() -> void:
	var all := [
		{"name": "Leo", "score": 300},
		{"name": "Anna", "score": 500},
		{"name": "Leo", "score": 300},   # same player, same score (the duplicate)
		{"name": "Leo", "score": 200},   # worse attempt of the same player
		{"name": "Anna", "score": 400},  # worse attempt of the same player
	]
	var out := LeaderboardTable.dedupe_by_player(all)
	assert_eq(out.size(), 2, "one entry per player")
	assert_eq(out[0].name, "Anna", "top by score")
	assert_eq(out[0].score, 500, "keeps the best score of the player")
	assert_eq(out[1].name, "Leo")
	assert_eq(out[1].score, 300, "keeps the best score of the player")


func test_dedupe_empty_passthrough() -> void:
	assert_eq(LeaderboardTable.dedupe_by_player([]).size(), 0)
