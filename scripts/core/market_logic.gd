class_name MarketLogic
extends RefCounted

const Catalog = preload("res://scripts/core/furniture_catalog.gd")
const KNOCK_TEST_COST := 10


static func generate_listings(day: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var pieces := Catalog.get_all_pieces()
	var listings: Array[Dictionary] = []
	for i in range(pieces.size()):
		var p: Dictionary = pieces[i]
		var price_jitter := rng.randf_range(0.88, 1.14)
		var buy_price := maxi(40, int(round(float(p["base_buy_price"]) * price_jitter)))
		if i == 0:
			# Always keep cheapest antique lot affordable under the $80 bankruptcy safety floor
			buy_price = mini(buy_price, 65 if day == 1 else 74)
		var has_hidden_loot := rng.randf() < float(p["loot_chance"])
		var condition_labels := ["厚尘发霉", "斑驳剥漆", "老旧受潮"]
		listings.append({
			"listing_id": "lot_d%d_%d" % [day, i],
			"piece_id": p["id"],
			"name": p["name"],
			"era": p["era"],
			"condition": condition_labels[rng.randi() % condition_labels.size()],
			"buy_price": buy_price,
			"est_min": int(round(float(p["base_sell_value"]) * 0.9)),
			"est_max": int(round(float(p["base_sell_value"]) * 1.55)),
			"has_hidden_loot": has_hidden_loot,
			"inspected": false,
			"clue": "",
			"purchased": false,
			"seed": rng.randi(),
		})
	return listings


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


static func claim_pry_loot(job: Dictionary, part_name: String) -> Dictionary:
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
			rng
		)
		next_job["loot_found"] = loot
	return {
		"ok": true,
		"already_opened": false,
		"job": next_job,
		"loot": loot,
	}
