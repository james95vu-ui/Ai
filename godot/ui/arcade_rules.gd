extends RefCounted

const GAMES := {
	"snow_pairs":{"title":"Снежные пары","rule":"Найди шесть пар. Чем меньше попыток, тем выше результат.","hint":"Память · 12 карточек","accent":Color("#9bd6ef"),"art":"res://ui/arcade_snow_card.svg"},
	"mountain_route":{"title":"Горный маршрут","rule":"Собери все маяки и доберись до финиша. Важен короткий путь.","hint":"Логика · поле 5 × 5","accent":Color("#eac477"),"art":"res://ui/arcade_route_card.svg"},
	"ice_lights":{"title":"Ледяные узоры","rule":"Растопи весь лёд. Нажатие меняет клетку и её соседей по сторонам.","hint":"Комбинации · поле 4 × 4","accent":Color("#aadded"),"art":"res://ui/arcade_ice_card.svg"}
}

static func valid_board(game: String, data: Variant) -> bool:
	var lengths := {"snow_pairs":12,"mountain_route":25,"ice_lights":16}
	if not lengths.has(game) or not data is Array or data.size() != int(lengths.get(game,0)):
		return false
	var counts := [0,0,0,0,0,0]
	for tile in data:
		if not (tile is int or tile is float) or float(tile) != floorf(float(tile)) or tile < 0 or tile > (5 if game == "snow_pairs" else (1 if game == "ice_lights" else 4)):
			return false
		counts[int(tile)] += 1
	if game == "ice_lights":
		return counts[1] > 0
	return counts == [2,2,2,2,2,2] if game == "snow_pairs" else counts[2] == 1 and counts[3] == 1 and counts[4] > 0

static func practice_board(game: String) -> Array:
	if game == "snow_pairs":
		var deck := [0,1,2,3,4,5,0,1,2,3,4,5]
		deck.shuffle()
		return deck
	if game == "ice_lights":
		var ice: Array[int] = []
		ice.resize(16)
		ice.fill(0)
		var pattern: Array = [[0,3,7,10,12],[2,4,8,11,15],[0,2,5,11,14]].pick_random()
		for value in pattern:
			var cell := int(value)
			var affected: Array[int] = [cell]
			if cell % 4 > 0:
				affected.append(cell-1)
			if cell % 4 < 3:
				affected.append(cell+1)
			if cell >= 4:
				affected.append(cell-4)
			if cell < 12:
				affected.append(cell+4)
			for index in affected:
				ice[index] = 1 - ice[index]
		if randi() % 2:
			ice.reverse()
		return ice
	# All variants reflect the same connected trails and reachable beacons.
	var routes := [
		[2,0,4,0,0, 0,1,1,1,0, 4,0,0,0,4, 0,1,0,1,0, 0,0,0,0,3],
		[2,0,1,0,4, 1,0,1,0,0, 4,0,0,0,1, 0,1,1,0,0, 0,0,4,1,3]
	]
	var board: Array = routes.pick_random().duplicate()
	if randi() % 2:
		board.reverse()
	return board

static func utc_week_label(value: Variant) -> String:
	var iso := str(value)
	if iso.length() < 10 or iso.substr(4,1) != "-" or iso.substr(7,1) != "-":
		return ""
	return "До %s.%s, 00:00 UTC" % [iso.substr(8,2),iso.substr(5,2)]
