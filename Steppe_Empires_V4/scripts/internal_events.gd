extends RefCounted
class_name SteppeInternalEvents
## Court/world random events every ~90s (Phase 3 design). No ruler aging deaths.

const INTERVAL := 90.0

const POOL := [
	{"id": "drought", "title": "Засуха в оазисе", "choices": ["spend_food", "lose_food"]},
	{"id": "locust", "title": "Саранча", "choices": ["burn_fields", "lose_half_food"]},
	{"id": "dervish", "title": "Дар дервиша", "choices": ["accept_sufism", "refuse"]},
	{"id": "tribute_demand", "title": "Требование дани", "choices": ["pay", "war"]},
	{"id": "tribe_protect", "title": "Просьба племени о защите", "choices": ["accept_quest", "refuse_relation"]},
	{"id": "heir_cavalry", "title": "Наследник требует конницу", "choices": ["give_riders", "military_anger"]}
]


static func should_roll(timer: float, phase3_enabled: bool) -> bool:
	return phase3_enabled and timer >= INTERVAL


static func pick(rng_index: int) -> Dictionary:
	var i: int = abs(rng_index) % POOL.size()
	return POOL[i].duplicate(true)


static func resolve(event_id: String, choice: String, state: Dictionary) -> Dictionary:
	## state keys: food, gold, sufism, relation_delta, war, quest, military_influence, riders_lent
	var s := state.duplicate(true)
	s["message"] = ""
	s["accepted"] = true
	match event_id:
		"drought":
			if choice == "spend_food":
				if int(s.get("food", 0)) < 150:
					s["accepted"] = false
					s["message"] = "Недостаточно еды."
				else:
					s["food"] = int(s["food"]) - 150
					s["message"] = "Оазис поддержан (−150 еды)."
			else:
				s["message"] = "Оазис потерял урожай на сезон."
				s["oasis_disabled"] = true
		"locust":
			if choice == "burn_fields":
				if int(s.get("wood", 0)) < 50:
					s["accepted"] = false
					s["message"] = "Нужно 50 дерева."
				else:
					s["wood"] = int(s["wood"]) - 50
					s["message"] = "Поля выжжены, саранча остановлена."
			else:
				s["food"] = int(int(s.get("food", 0)) * 0.5)
				s["message"] = "Саранча уничтожила половину запасов еды."
		"dervish":
			if choice == "accept_sufism":
				s["sufism"] = minf(100.0, float(s.get("sufism", 0.0)) + 10.0)
				s["message"] = "Суфизм +10."
			else:
				s["message"] = "Дар отвергнут."
		"tribute_demand":
			if choice == "pay":
				if int(s.get("gold", 0)) < 200:
					s["accepted"] = false
					s["message"] = "Нужно 200 золота."
				else:
					s["gold"] = int(s["gold"]) - 200
					s["message"] = "Дань уплачена."
			else:
				s["war"] = true
				s["message"] = "Отказ — война с соседом."
		"tribe_protect":
			if choice == "accept_quest":
				s["quest"] = true
				s["message"] = "Квест защиты принят."
			else:
				s["relation_delta"] = int(s.get("relation_delta", 0)) - 20
				s["message"] = "Племя оскорблено (−20 отношения)."
		"heir_cavalry":
			if choice == "give_riders":
				s["riders_lent"] = 4
				s["message"] = "4 всадника переданы наследнику на 60 с."
			else:
				s["military_influence"] = maxf(0.0, float(s.get("military_influence", 50.0)) - 15.0)
				s["message"] = "Военные недовольны (−15 влияния)."
		_:
			s["accepted"] = false
			s["message"] = "Неизвестное событие."
	return s
