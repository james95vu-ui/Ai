# Weekly arcade leaderboard (retired)

The three winter puzzles and all their ranking views are no longer in the game. Migration `20270219001000_retire_winter_arcade.sql` closes their four RPCs without deleting existing scores. It does not change the classic mini-game rankings or the separate city/tap player ranking.

The remaining notes describe the historical API as it existed before retirement.

These three authenticated RPCs use the current Google actor. They never write wallets, spend balances, trigger rewards, change rank progression, or read/write game saves.

- `game_arcade_start_v1(p_game)` accepts `snow_pairs`, `mountain_route`, or `ice_lights`, and returns `{ run_id, game, board }`. New starts are spaced by at least two seconds per player. Starting the same game replaces its unfinished run, but does not affect the other games. A run can be finished for ten minutes. The server issues the board and keeps authoritative validation state.
- `game_arcade_finish_v1(p_run, p_moves)` accepts a one-dimensional array of at most 200 zero-based board indices; it returns `{ score, best, improved }`. An invalid or incomplete sequence does not consume the run. Only the owner may submit. Repeating the exact accepted sequence returns its prior receipt rather than changing the board or the weekly result. Submitting different moves for a completed run is rejected. Finished receipts less than one hour old are retained on new starts; older receipts are pruned on the player's next start.
- `game_arcade_ranking_v1(p_game, p_limit)` accepts any puzzle game or `all`; the limit defaults to 20 and is clamped to 1–50. The returned shape is `{ rows, me, my_bests, week_ends_at }`; each row and `me` (when present) is `{ rank, nickname, score }`. Only public nicknames are returned, never UUIDs, actions, or private profile data. Ties share a rank; the earliest achieved score appears first within the tie. `me` is returned even if the player is not in the top rows. `my_bests` contains only the caller's weekly best per puzzle, keyed by game ID (0 when unplayed), even when viewing only one ranking. Weeks begin on Monday at 00:00 UTC, determined using successful finish time. Each game keeps one highest mark per player per week; `all` adds those three marks (maximum 300; no classic games included).

## Game validation and scores

- **Snow pairs:** 12 face values 0–5, each repeated twice and shuffled. Moves are interpreted as successive pairs of indices; a failed match leaves both cards available. Same-card attempts, repeated matched cards, extra moves after completing all six pairs and incomplete games are rejected. Score: 100 minus 8 per failed comparison, floored at 1.
- **Mountain route:** solvable 5×5, row-major board; tile values are 0 open, 1 wall, 2 start, 3 finish, 4 beacon. Repeated visits are legal, and a beacon counts once. Moves list each column/row-adjacent destination without including the starting position. Walls, diagonals, jumps or early steps onto finish are rejected. The last move must enter finish after collecting all three beacons. Score: 100 minus 4 per step above that layout's shortest valid route, floored at 1. Random rotations/reflections preserve the certified minimum length.

- **Ice lights:** solvable 4x4 row-major board; 0 thawed, 1 frozen. A tap toggles that cell and each in-bounds cardinal neighbor. The last tap must clear the board. The score is 100 minus 4 per move over the minimum, floored at 1. Four curated templates have verified minima of 4, 5, 6, or 7 moves; rotations and reflections preserve the minimum.

This verifies game rules server-side, not whether a human or an automated solver made legal moves. No currency incentives depend on these scores.

Isolated test: `node supabase/tests/arcade_weekly_leaderboard.cjs --ice-lights` (requires the existing `@electric-sql/pglite` test dependency).
