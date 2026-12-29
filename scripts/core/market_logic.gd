class_name MarketLogic
extends RefCounted

const Catalog = preload("res://scripts/core/furniture_catalog.gd")
const KNOCK_TEST_COST := 10


static func generate_listings(day: int, rng: RandomNumberGenerator, discount_rate: float = 0.0) -> Array[Dictionary]:
	var all_pieces := Catalog.get_all_pieces()
	# Always guarantee 1 affordable starter antique (nightstand or chair) + 2 varied higher-tier antiques from the 5-piece pool
	var chosen: Array[Dictionary] = []
	chosen.append(all_pieces[0] if (day == 1 or rng.randf() < 0.65) else all_pieces[1])
	var remaining: Array[Dictionary] = []
	for p in all_pieces:
		if p["id"] != chosen[0]["id"]:
			remaining.append(p)
	while chosen.size() < 3 and not remaining.is_empty():
		var pick_i := rng.randi() % remaining.size()
		chosen.append(remaining[pick_i])
		remaining.remove_at(pick_i)

	var disc_mult := clampf(1.0 - discount_rate, 0.65, 1.0)
	var listings: Array[Dictionary] = []
	for i in range(chosen.size()):
		var p: Dictionary = chosen[i]
		var price_jitter := rng.randf_range(0.88, 1.14)
		var buy_price := maxi(38, int(round(float(p["base_buy_price"]) * price_jitter * disc_mult)))
		if i == 0:
			buy_price = mini(buy_price, 62 if day == 1 else 74)
		var has_hidden_loot := rng.randf() < float(p["loot_chance"])
		var condition_labels := ["厚尘发霉", "斑驳剥漆", "老旧受潮", "烟熏发黄"]
		listings.append({
			"listing_id": "lot_d%d_%d" % [day, i],
			"piece_id": p["id"],
			"name": p["name"],
			"era": p["era"],
			"condition": condition_labels[rng.randi() % condition_labels.size()],
			"buy_price": buy_price,
			"est_min": int(round(float(p["base_sell_value"]) * 0.9)),
			"est_max": int(round(float(p["base_sell_value"]) * 1.72)),
			"has_hidden_loot": has_hidden_loot,
			"inspected": false,
			"clue": "",
			"purchased": false,
			"seed": rng.randi(),
		})
	return listings


static func generate_vip_order(day: int, listings: Array, rng: RandomNumberGenerator, sprayer_level: int = 1) -> Dictionary:
	if listings.is_empty():
		return {}
	var target_lot: Dictionary = listings[rng.randi() % listings.size()]
	var piece := Catalog.get_piece(String(target_lot["piece_id"]))
	var available_paints: Array[Dictionary] = []
	for p in Catalog.get_paints():
		if int(p["min_sprayer_level"]) <= sprayer_level:
			available_paints.append(p)
	if available_paints.is_empty():
		available_paints.append(Catalog.get_paint("walnut_oil"))
	var chosen_paint: Dictionary = available_paints[rng.randi() % available_paints.size()]
	var clients := ["古董剧院经理", "私人庄园管家", "复古咖啡馆主理人", "知名室内设计师"]
	var min_grade := "A" if day <= 2 else "S"
	var bonus := 95 + mini(day * 15, 75)
	return {
		"day": day,
		"client_name": clients[rng.randi() % clients.size()],
		"piece_id": String(piece["id"]),
		"piece_name": String(piece["name"]),
		"required_paint": String(chosen_paint["id"]),
		"required_paint_name": String(chosen_paint["name"]),
		"min_grade": min_grade,
		"bonus_cash": bonus,
		"brief": "悬赏【%s】使用「%s」达到 %s 级以上，额外奖 $%d！" % [
			String(piece["name"]),
			String(chosen_paint["name"]),
			min_grade,
			bonus,
		],
	}


static func check_vip_fulfilled(vip: Dictionary, piece_id: String, paint_id: String, grade: String) -> bool:
	if vip.is_empty():
		return false
	if String(vip.get("piece_id", "")) != piece_id:
		return false
	if String(vip.get("required_paint", "")) != paint_id:
		return false
	var rank_order := {"C": 0, "B": 1, "A": 2, "S": 3, "S+": 4}
	return int(rank_order.get(grade, 0)) >= int(rank_order.get(String(vip.get("min_grade", "A")), 2))


static func inspect_listing(listings: Array, idx: int, cash: int) -> Dictionary:
	if idx < 0 or idx >= listings.size():
		return {"ok": false, "reason": "无效货品编号", "cash": cash, "listings": listings}
	var item: Dictionary = listings[idx]
	if item.get("purchased", false):
		return {"ok": false, "reason": "该货品已购入", "cash": cash, "listings": listings}
	if item.get("inspected", false):
		return {"ok": false, "reason": "已听诊过该货品，无需重复付费", "cash": cash, "listings": listings}
	if cash < KNOCK_TEST_COST:
		return {"ok": false, "reason": "资金不足（听诊需 $%d）" % KNOCK_TEST_COST, "cash": cash, "listings": listings}

	var next_listings: Array = []
	for i in range(listings.size()):
		var copy: Dictionary = listings[i].duplicate(true)
		if i == idx:
			copy["inspected"] = true
			if copy.get("has_hidden_loot", false):
				copy["clue"] = "敲击传出清脆金属回音！极可能藏有暗格珍品"
			else:
				copy["clue"] = "木板回声沉闷厚实，夹层大概率是空的"
		next_listings.append(copy)

	return {
		"ok": true,
		"cash": cash - KNOCK_TEST_COST,
		"listings": next_listings,
		"clue": next_listings[idx]["clue"],
	}


static func buy_listing(listings: Array, idx: int, cash: int) -> Dictionary:
	if idx < 0 or idx >= listings.size():
		return {"ok": false, "reason": "无效货品编号", "cash": cash, "listings": listings}
	var item: Dictionary = listings[idx]
	if item.get("purchased", false):
		return {"ok": false, "reason": "该旧家具已被购入", "cash": cash, "listings": listings}
	var price := int(item.get("buy_price", 0))
	if cash < price:
		return {"ok": false, "reason": "资金不足（需要 $%d）" % price, "cash": cash, "listings": listings}

	var next_listings: Array = []
	for i in range(listings.size()):
		var copy: Dictionary = listings[i].duplicate(true)
		if i == idx:
			copy["purchased"] = true
		next_listings.append(copy)

	return {
		"ok": true,
		"cash": cash - price,
		"listings": next_listings,
		"bought_item": next_listings[idx],
	}


static func create_job_state(piece_id: String, has_hidden_loot: bool, prybar_level: int, loot_seed: int) -> Dictionary:
	var piece := Catalog.get_piece(piece_id)
	var hw_parts: Array = piece.get("hardware_parts", [])
	return {
		"piece_id": piece_id,
		"pry_part": String(piece.get("pry_part", "")),
		"pry_done": false,
		"has_hidden_loot": has_hidden_loot,
		"prybar_level": prybar_level,
		"loot_seed": loot_seed,
		"loot_claimed": false,
		"loot_found": {},
		"sanded_ratio": 0.0,
		"painted_ratio": 0.0,
		"paint_id": "clear_oak",
		"hardware_installed": {},
		"hardware_total": hw_parts.size(),
	}


static func claim_pry_loot(job: Dictionary, part_name: String, extra_luck: float = 0.0) -> Dictionary:
	var expected_part := String(job.get("pry_part", ""))
	if part_name != expected_part:
		return {"ok": false, "already_opened": false, "reason": "该部件不是可撬暗格", "job": job, "loot": {}}
	if job.get("pry_done", false) or job.get("loot_claimed", false):
		return {"ok": false, "already_opened": true, "reason": "该暗格已经撬开过", "job": job, "loot": {}}

	var next_job: Dictionary = job.duplicate(true)
	next_job["pry_done"] = true
	next_job["loot_claimed"] = true

	var loot: Dictionary = {}
	if next_job.get("has_hidden_loot", false):
		var rng := RandomNumberGenerator.new()
		rng.seed = int(next_job.get("loot_seed", 1))
		loot = Catalog.roll_hidden_loot(
			String(next_job["piece_id"]),
			int(next_job.get("prybar_level", 1)),
			rng,
			extra_luck
		)
		next_job["loot_found"] = loot
		next_job["loot_decision"] = "pending"
	return {
		"ok": true,
		"already_opened": false,
		"job": next_job,
		"loot": loot,
	}
