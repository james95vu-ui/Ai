extends RefCounted
## Pure, local construction rules. Server jobs must not trust these results.
const VERSION := 1
const MAX_FLOORS := 8
const MIN_AREA := 24
const MAX_AREA := 300
const STAGES := [
	["Подготовка участка", ["Геодезист", "Расчистчик участка", "Машинист землеройной техники", "Специалист по грунту"]],
	["Фундамент", ["Фундаментщик", "Опалубщик основания", "Гидроизоляционщик", "Бетонщик"]],
	["Монолит и каркас", ["Арматурщик", "Монолитчик", "Монтажник металлического каркаса", "Такелажник"]],
	["Стены и перегородки", ["Каменщик", "Мастер блочной кладки", "Монтажник перегородок", "Установщик перемычек и проёмов"]],
	["Кровля", ["Плотник кровли", "Кровельщик", "Монтажник мембран", "Мастер водостоков"]],
	["Окна и двери", ["Установщик окон", "Стекольщик", "Монтажник дверей", "Мастер замков и фурнитуры"]],
	["Коммуникации", ["Электрик", "Сантехник", "Монтажник отопления и вентиляции", "Специалист по сетям и сигнализации"]],
	["Фасад и утепление", ["Утеплитель фасада", "Штукатур фасада", "Монтажник облицовки", "Маляр фасадных работ"]],
	["Внутренняя отделка", ["Штукатур", "Плиточник", "Укладчик полов", "Маляр-декоратор"]],
	["Проверка и ввод в эксплуатацию", ["Наладчик электрики", "Испытатель водоснабжения", "Наладчик вентиляции", "Инспектор-приёмщик"]]
]
const UNITS_PER_STEP := [36, 32, 34, 30, 30, 28, 32, 30, 24, 70]
const SECONDS_PER_UNIT := [22, 38, 42, 33, 38, 30, 38, 29, 42, 18]
const ECONOMY = preload("res://economy.gd")
const RANKS = preload("res://ui/player_ranks.gd")

static func empty_state() -> Dictionary:
	return {"version": VERSION, "homes": [], "specialists": {}, "next_home_id": 1}

static func plan(floors: int, area: int) -> Array:
	if floors < 1 or floors > MAX_FLOORS or area < MIN_AREA or area > MAX_AREA:
		return []
	var gross := floors * area
	# Rectangular footprint estimate, only used for perimeter-dependent work.
	var perimeter := ceili(4.0 * sqrt(float(area)))
	var volume := [area, area, gross, gross, area, perimeter * floors, gross, perimeter * floors, gross, gross + perimeter]
	var result: Array = []
	for index in range(STAGES.size()):
		var amount: int = volume[index]
		var step_size: int = UNITS_PER_STEP[index]
		var stage_steps: Array = []
		while amount > 0:
			var units := mini(amount, step_size)
			stage_steps.append(units * SECONDS_PER_UNIT[index])
			amount -= units
		result.append(stage_steps)
	return result

static func create_home(state: Dictionary, name: String, floors: int, area: int) -> Dictionary:
	var cleaned := name.strip_edges()
	if cleaned.is_empty() or cleaned.length() > 48:
		return {}
	var phases := plan(floors, area)
	if phases.is_empty() or (state.homes.is_empty() and (floors != 1 or area > 60)):
		return {}
	var home := {"id": int(state.next_home_id), "name": cleaned, "floors": floors, "area": area, "plan": phases, "stage": 0, "step": 0, "assignment": {}, "completed_at": 0}
	state.next_home_id = int(state.next_home_id) + 1
	state.homes.append(home)
	return home

static func manager_stage(id: int) -> int:
	@warning_ignore("integer_division")
	return id / 4 if id >= 0 and id < 40 else -1

static func specialist_name(id: int) -> String:
	var phase := manager_stage(id)
	return "" if phase < 0 else str(STAGES[phase][1][id % 4])

static func rank_cap(balance: int) -> int:
	return RANKS.index_for(balance) + 1

static func level(state: Dictionary, id: int) -> int:
	return int(state.specialists.get(str(id), 0))

static func hire_price(purchased_count: int) -> int:
	return 0 if purchased_count == 0 else ECONOMY.price(3600 * ECONOMY.manager_rate(1), purchased_count - 1)

static func next_upgrade_price(id: int, current: int) -> int:
	if manager_stage(id) < 0 or current < 1 or current >= RANKS.NAMES.size():
		return -1
	var delta := ECONOMY.manager_rate(current + 1) - ECONOMY.manager_rate(current)
	# Four deterministic early/late curves in each group. A stage rotation
	# lets different roles be the best fit at different parts of progression.
	var curve := posmod(id + manager_stage(id), 4)
	var weight: float = [0.83 + current * 0.029, 0.93 + current * 0.010, 1.16 - minf(current, 22) * 0.014, 1.04 + current * 0.005][curve]
	return maxi(1, roundi(float(ECONOMY.price(3600 * delta, current - 1)) * weight))

static func busy(state: Dictionary, id: int) -> bool:
	for home in state.homes:
		var job: Dictionary = home.assignment
		if not job.is_empty() and int(job.specialist) == id:
			return true
	return false

static func team_rate(state: Dictionary) -> int:
	var total := 0
	for key in state.specialists:
		if not busy(state, int(key)):
			total += ECONOMY.manager_rate(int(state.specialists[key]))
	return total

static func step_duration(home: Dictionary, specialist_id: int, specialist_level: int) -> int:
	var phase := int(home.stage)
	if phase >= STAGES.size() or specialist_level < 1 or manager_stage(specialist_id) < 0:
		return 0
	var base: int = home.plan[phase][int(home.step)]
	if manager_stage(specialist_id) != phase:
		return 3 * base
	return maxi(1, ceili(float(base) / (1.0 + 0.10 * (specialist_level - 1))))

static func assign_own(state: Dictionary, home: Dictionary, id: int, now: int) -> bool:
	if not home.assignment.is_empty() or busy(state, id):
		return false
	var duration := step_duration(home, id, level(state, id))
	if duration <= 0:
		return false
	home.assignment = {"specialist": id, "started_at": now, "finish_at": now + duration}
	return true

static func advance_owned(state: Dictionary, now: int) -> bool:
	var changed := false
	for home in state.homes:
		if home.assignment.is_empty() or now < int(home.assignment.finish_at):
			continue
		var finished_at := int(home.assignment.finish_at)
		home.assignment = {}
		home.step = int(home.step) + 1
		if int(home.step) >= home.plan[int(home.stage)].size():
			home.step = 0
			home.stage = int(home.stage) + 1
			if int(home.stage) == STAGES.size():
				home.completed_at = finished_at
		changed = true
	return changed

static func totals(home: Dictionary) -> Vector2i:
	var result := Vector2i(int(home.step), 0)
	for index in range(STAGES.size()):
		var count: int = home.plan[index].size()
		result.y += count
		if index < int(home.stage):
			result.x += count
	return result

static func estimated_seconds(phases: Array) -> int:
	var seconds := 0
	for phase in phases:
		for step in phase:
			seconds += int(step)
	return seconds

static func pack(state: Dictionary) -> Dictionary:
	var saved := state.duplicate(true)
	for home in saved.homes:
		home.erase("plan")
	return saved

static func unpack(value: Variant) -> Dictionary:
	var state := empty_state()
	if not value is Dictionary or int(value.get("version", 0)) != VERSION:
		return state
	var stored_specialists: Variant = value.get("specialists")
	if stored_specialists is Dictionary:
		for id in range(40):
			var key := str(id)
			var recorded: Variant = stored_specialists.get(key)
			if recorded is int or recorded is float:
				if int(recorded) >= 1 and int(recorded) <= RANKS.NAMES.size():
					state.specialists[key] = int(recorded)
	var stored_homes: Variant = value.get("homes")
	if not stored_homes is Array:
		return state
	var used := {}
	for item in stored_homes:
		if not item is Dictionary:
			continue
		var id := int(item.get("id", 0))
		var home_city := str(item.get("city", ""))
		var home_name := str(item.get("name", "")).strip_edges().left(48)
		var floors := int(item.get("floors", 0))
		var area := int(item.get("area", 0))
		var phases := plan(floors, area)
		if id < 1 or id >= 2147483647 or used.has(id) or home_city.is_empty() or home_name.is_empty() or phases.is_empty():
			continue
		var phase := clampi(int(item.get("stage", 0)), 0, STAGES.size())
		var step := 0 if phase == STAGES.size() else clampi(int(item.get("step", 0)), 0, phases[phase].size() - 1)
		var home := {"id": id, "city": home_city, "name": home_name, "floors": floors, "area": area, "plan": phases, "stage": phase, "step": step, "completed_at": maxi(0, int(item.get("completed_at", 0))) if phase == STAGES.size() else 0, "assignment": {}}
		var job: Variant = item.get("assignment")
		if phase < STAGES.size() and job is Dictionary and not job.is_empty():
			var specialist := int(job.get("specialist", -1))
			var started := int(job.get("started_at", 0))
			var finish := int(job.get("finish_at", 0))
			if level(state, specialist) > 0 and not busy(state, specialist) and started > 0 and finish > started and finish - started <= 86400:
				home.assignment = {"specialist": specialist, "started_at": started, "finish_at": finish}
		used[id] = true
		state.homes.append(home)
		state.next_home_id = maxi(int(state.next_home_id), id + 1)
	return state

static func completed_during_absence_income(state: Dictionary, start: int, elapsed: int) -> int:
	# The current passive rate excludes assigned specialists; recover only the
	# interval after their assigned step ended, before advancing job state.
	var income := 0
	for home in state.homes:
		var job: Dictionary = home.assignment
		if not job.is_empty():
			var after_finish := clampi(start + elapsed - int(job.finish_at), 0, elapsed)
			income += after_finish * ECONOMY.manager_rate(level(state, int(job.specialist)))
	return income
