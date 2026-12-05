extends RefCounted

const BASE_PRICES := {"power":600, "income":3600, "energy":1200, "regen":900, "critical":2000}
const DEVELOPMENT_COSTS := [320000, 500000, 420000, 250000]
const DEVELOPMENT_RATES := [8000, 12000, 10000, 6000]

# The first increase is 12%. The increment itself grows by 1.6% of the base per purchase.
static func price(base: int, paid_steps: int) -> int:
	var n := maxi(0, paid_steps)
	return roundi(base * (1.0 + 0.12 * n + 0.008 * n * (n - 1)))

# Whole-coin rewards grow by one per level at first, then two per level, etc.
static func stepped_reward(levels: int, band: int) -> int:
	@warning_ignore("integer_division")
	var full_bands := levels / band
	@warning_ignore("integer_division")
	return band * full_bands * (full_bands + 1) / 2 + (levels % band) * (full_bands + 1)

static func tap_value(level: int) -> int:
	return 1 + stepped_reward(level - 1, 10)

static func reserve(level: int) -> int:
	var n := level - 1
	return 400 + 50 * n + n * (n - 1)

static func regeneration(level: int) -> float:
	var n := level - 1
	return 1.5 + 0.25 * n + 0.005 * n * (n - 1)

static func manager_rate(training: int) -> int:
	return 5 * training + stepped_reward(training - 1, 10) - (training - 1)

static func development_rate(index: int, level: int) -> int:
	return roundi(DEVELOPMENT_RATES[index] * (level + 0.02 * level * (level - 1)))
