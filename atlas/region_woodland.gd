extends RefCounted
## Species mixes for regional districts. Indices 0–1 are deciduous
## broadleaves, 2–3 pines, 4–5 willows, 6 camphor and 7 spreading banyan.
const MIX := {
	"辽东": [0, 1, 0, 1, 2, 2, 3, 3, 3, 4],
	"会稽": [0, 1, 2, 4, 4, 5, 5, 6, 6, 6],
	"南海": [0, 4, 6, 6, 6, 7, 7, 7, 7, 7],
	"交趾": [4, 6, 6, 7, 7, 7, 7, 7, 7, 7]
}
const GATE := {
	"辽东": [0, 2, 1, 3, 0, 2],
	"会稽": [4, 6, 5, 4, 0, 6],
	"南海": [7, 6, 7, 6, 0, 7],
	"交趾": [7, 7, 6, 7, 4, 7]
}

static func grove(town: String, rng: RandomNumberGenerator) -> int:
	if not MIX.has(town):
		return rng.randi_range(0, 5)
	var choices: Array = MIX[town]
	return choices[rng.randi_range(0, choices.size() - 1)]

static func gate(town: String, index: int) -> int:
	if GATE.has(town):
		return GATE[town][index]
	return 4 if index % 2 else 0
