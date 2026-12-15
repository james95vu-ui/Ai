extends SceneTree

const Build = preload("res://construction_rules.gd")

func _init() -> void:
	var state := Build.empty_state()
	assert(Build.STAGES.size() == 10)
	for id in range(40):
		assert(not Build.specialist_name(id).is_empty())
	assert(Build.create_home(state, "Большой", 2, 80).is_empty())
	var home := Build.create_home(state, "Первый дом", 1, 42)
	var large := Build.create_home(state, "Большой", 4, 150)
	assert(Build.totals(home).y < Build.totals(large).y)
	state.specialists = {"0": 1, "1": 1, "4": 2}
	assert(Build.step_duration(home, 0, 1) == Build.step_duration(home, 1, 1))
	assert(Build.step_duration(home, 4, 2) == Build.step_duration(home, 0, 1) * 3)
	assert(Build.step_duration(home, 0, 2) < Build.step_duration(home, 0, 1))
	var original_rate := Build.team_rate(state)
	assert(Build.assign_own(state, home, 0, 10))
	assert(not Build.assign_own(state, large, 0, 10))
	assert(Build.team_rate(state) < original_rate)
	assert(not Build.advance_owned(state, 11))
	assert(Build.advance_owned(state, 100000))
	assert(home.assignment.is_empty())
	assert(Build.totals(home).x == 1)
	assert(Build.team_rate(state) == original_rate)
	assert(not Build.advance_owned(state, 200000))
	assert(home.completed_at == 0)
	for id in range(40):
		assert(Build.next_upgrade_price(id, 1) > 0)
	assert(Build.rank_cap(0) == 1)
	home.city = "Грозный"
	large.city = "Грозный"
	var roundtrip := Build.unpack(JSON.parse_string(JSON.stringify(Build.pack(state))))
	assert(roundtrip.homes.size() == 2)
	assert(Build.totals(roundtrip.homes[0]) == Build.totals(home))
	assert(Build.team_rate(roundtrip) == original_rate)
	assert(Build.unpack({}).homes.is_empty())
	var last_finish := 200001
	while int(home.stage) < 10:
		assert(Build.assign_own(state, home, 0, last_finish))
		last_finish = int(home.assignment.finish_at)
		assert(Build.completed_during_absence_income(state, last_finish - 5, 12) == 7 * 5)
		assert(Build.advance_owned(state, last_finish))
	assert(int(home.completed_at) == last_finish)
	assert(Build.totals(home).x == Build.totals(home).y)

	print("Construction rules checks passed")
	quit()
