class_name GameState
extends Node

const Catalog = preload("res://scripts/core/furniture_catalog.gd")
const Market = preload("res://scripts/core/market_logic.gd")
const Scorer = preload("res://scripts/core/restoration_scorer.gd")
const Auction = preload("res://scripts/core/auction_engine.gd")
const Saver = preload("res://scripts/core/save_manager.gd")

signal profile_changed(profile: Dictionary)
signal listings_changed(listings: Array)
signal vip_order_changed(vip_order: Dictionary)
signal job_started(job: Dictionary)
signal job_updated(job: Dictionary, score_info: Dictionary)
signal loot_revealed(loot: Dictionary)
signal loot_choice_needed(loot: Dictionary)
signal auction_started(session: Dictionary)
signal auction_updated(session: Dictionary)
signal auction_finished(receipt: Dictionary)
signal toast_message(text: String)

var rng := RandomNumberGenerator.new()
var profile: Dictionary = {}
var listings: Array = []
var vip_order: Dictionary = {}
var active_job: Dictionary = {}
var current_score: Dictionary = {}
var auction_session: Dictionary = {}
var _auction_settled := false
var selected_tool: String = "prybar"
var selected_paint_id: String = "walnut_oil"


func _ready() -> void:
	rng.randomize()
	profile = Saver.load_profile()
	if int(profile["cash"]) < 80:
		profile["cash"] = 80
	_generate_daily_market()


func _generate_daily_market() -> void:
	var passives := Catalog.get_relic_passives(profile.get("kept_relics", []))
	listings = Market.generate_listings(int(profile["day"]), rng, float(passives["market_discount"]))
	vip_order = Market.generate_vip_order(
		int(profile["day"]),
		listings,
		rng,
		int(profile["tools"].get("sprayer", 1))
	)


func emit_initial_state() -> void:
	profile_changed.emit(profile)
	listings_changed.emit(listings)
	vip_order_changed.emit(vip_order)


func refresh_market_if_needed(force: bool = false) -> void:
	var all_bought := true
	for l in listings:
		if not l.get("purchased", false):
			all_bought = false
			break
	if force or all_bought or listings.is_empty():
		_generate_daily_market()
		listings_changed.emit(listings)
		vip_order_changed.emit(vip_order)


func _get_min_unbought_price() -> int:
	var min_p := 999999
	for l in listings:
		if not l.get("purchased", false):
			min_p = mini(min_p, int(l.get("buy_price", 65)))
	return 74 if min_p == 999999 else min_p


func knock_test_listing(idx: int) -> bool:
	if active_job.is_empty():
		var reserve := _get_min_unbought_price()
		if int(profile["cash"]) - Market.KNOCK_TEST_COST < reserve:
			toast_message.emit("需至少保留 $%d 采购旧家具，暂不建议听诊" % reserve)
			return false
	var res := Market.inspect_listing(listings, idx, int(profile["cash"]))
	if not res.get("ok", false):
		toast_message.emit(String(res.get("reason", "无法听诊")))
		return false
	profile["cash"] = int(res["cash"])
	listings = res["listings"]
	Saver.save_profile(profile)
	profile_changed.emit(profile)
	listings_changed.emit(listings)
	toast_message.emit("听诊结果：%s" % String(res["clue"]))
	return true


func purchase_listing(idx: int) -> bool:
	var res := Market.buy_listing(listings, idx, int(profile["cash"]))
	if not res.get("ok", false):
		toast_message.emit(String(res.get("reason", "无法购买")))
		return false
	profile["cash"] = int(res["cash"])
	listings = res["listings"]
	var bought: Dictionary = res["bought_item"]
	active_job = Market.create_job_state(
		String(bought["piece_id"]),
		bool(bought["has_hidden_loot"]),
		int(profile["tools"]["prybar"]),
		int(bought["seed"])
	)
	active_job["buy_price"] = int(bought["buy_price"])
	active_job["paint_id"] = selected_paint_id
	_recompute_score()
	# Note: Do not persist reduced cash until auction settlement so quitting mid-job never loses purchase gold
	profile_changed.emit(profile)
	listings_changed.emit(listings)
	job_started.emit(active_job)
	job_updated.emit(active_job, current_score)
	return true


func update_surface_progress(sanded_ratio: float, painted_ratio: float, paint_id: String) -> void:
	if active_job.is_empty():
		return
	active_job["sanded_ratio"] = sanded_ratio
	active_job["painted_ratio"] = painted_ratio
	active_job["paint_id"] = paint_id
	_recompute_score()
	job_updated.emit(active_job, current_score)


func record_pry_opened(part_name: String) -> Dictionary:
	if active_job.is_empty():
		return {}
	active_job["prybar_level"] = int(profile["tools"].get("prybar", 1))
	var passives := Catalog.get_relic_passives(profile.get("kept_relics", []))
	var res := Market.claim_pry_loot(active_job, part_name, float(passives["loot_luck"]))
	if not res.get("ok", false):
		return {}
	active_job = res["job"]
	var loot: Dictionary = res["loot"]
	if not loot.is_empty():
		var lid := String(loot.get("id", ""))
		if lid != "" and not profile["loot_discovered"].has(lid):
			profile["loot_discovered"].append(lid)
		loot_revealed.emit(loot)
		loot_choice_needed.emit(loot)
	_recompute_score()
	job_updated.emit(active_job, current_score)
	return loot


func decide_loot_choice(choice: String) -> bool:
	if active_job.is_empty():
		return false
	var loot: Dictionary = active_job.get("loot_found", {})
	if loot.is_empty():
		return false
	if String(active_job.get("loot_decision", "")) != "pending":
		return false
	if choice == "keep_relic":
		active_job["loot_decision"] = "keep_relic"
		var kept: Array = profile.get("kept_relics", [])
		var lid := String(loot.get("id", ""))
		var already := false
		for r in kept:
			if String(r.get("id", "")) == lid:
				already = true
				break
		if not already:
			kept.append(loot.duplicate(true))
			profile["kept_relics"] = kept
		Saver.save_profile(profile)
		profile_changed.emit(profile)
		toast_message.emit("★ 已摆上桌面藏宝盘：【%s】（%s）！" % [String(loot["name"]), String(loot.get("buff_desc", ""))])
		return true
	elif choice == "bundle_story":
		active_job["loot_decision"] = "bundle_story"
		toast_message.emit("◆ 已随家具打包拍卖：拍卖估值 +20%% 故事溢价 + $%d！" % int(loot.get("value", 0)))
		return true
	return false


func record_hardware_installed(part_name: String) -> void:
	if active_job.is_empty():
		return
	var hw: Dictionary = active_job["hardware_installed"]
	if hw.has(part_name):
		return
	hw[part_name] = true
	_recompute_score()
	job_updated.emit(active_job, current_score)


func start_auction() -> bool:
	if active_job.is_empty():
		return false
	_recompute_score()
	if not bool(current_score.get("can_auction", false)):
		toast_message.emit("修复度需达到 70% 以上才能推上聚光灯拍卖台！")
		return false
	_auction_settled = false
	var decision := String(active_job.get("loot_decision", "bundle_story"))
	var loot_dict: Dictionary = active_job.get("loot_found", {})
	var bundle_loot: bool = (decision != "keep_relic") and not loot_dict.is_empty()
	var loot_val := int(loot_dict.get("value", 0)) if bundle_loot else 0

	var passives := Catalog.get_relic_passives(profile.get("kept_relics", []))
	var rank := Catalog.get_reputation_rank(int(profile.get("pieces_restored", 0)), profile.get("kept_relics", []).size())
	var total_bid_mult := float(rank["bid_mult"]) * (1.0 + float(passives["bid_bonus"]))
	if bundle_loot:
		total_bid_mult *= 1.20 # Provenance story multiplier!

	var vip_bonus := 0
	if Market.check_vip_fulfilled(
		vip_order,
		String(active_job["piece_id"]),
		String(active_job["paint_id"]),
		String(current_score.get("grade", "C"))
	):
		vip_bonus = int(vip_order.get("bonus_cash", 0))

	auction_session = Auction.create_session(
		String(active_job["piece_id"]),
		current_score,
		String(active_job["paint_id"]),
		loot_val,
		rng,
		total_bid_mult,
		vip_bonus
	)
	auction_started.emit(auction_session)
	return true


func hype_auction() -> Dictionary:
	if _auction_settled or auction_session.is_empty():
		return {"ok": false}
	var res := Auction.push_hype(auction_session, rng)
	if not res.get("ok", false):
		toast_message.emit(String(res.get("reason", "无法继续抬价")))
		return res
	auction_session = res["session"]
	# Keep walkout stage visible so player sees the scared-off buyer before clicking gavel settle
	auction_updated.emit(auction_session)
	return res


func accept_auction() -> void:
	if _auction_settled or active_job.is_empty() or auction_session.is_empty():
		return
	_finalize_auction()


func _finalize_auction() -> void:
	if _auction_settled or active_job.is_empty() or auction_session.is_empty():
		return
	_auction_settled = true
	var settled := Auction.accept_current_bid(auction_session)
	auction_session = settled["session"]
	var payout := int(settled["final_payout"])
	var buy_price := int(active_job.get("buy_price", 0))
	profile["cash"] = int(profile["cash"]) + payout
	profile["day"] = int(profile["day"]) + 1
	profile["pieces_restored"] = int(profile["pieces_restored"]) + 1
	profile["best_sale"] = maxi(int(profile["best_sale"]), payout)

	# Bankruptcy safety floor ($80 > max $74 Day 2+ nightstand lot)
	if int(profile["cash"]) < 80:
		profile["cash"] = 80

	Saver.save_profile(profile)
	var receipt := {
		"piece_name": Catalog.get_piece(String(active_job["piece_id"]))["name"],
		"grade": String(current_score.get("grade", "B")),
		"percent": float(current_score.get("percent", 0.0)),
		"buy_price": buy_price,
		"sale_price": int(settled["sale_price"]),
		"loot_name": String(active_job.get("loot_found", {}).get("name", "")) if int(settled["loot_value"]) > 0 else "",
		"loot_value": int(settled["loot_value"]),
		"vip_bonus": int(settled.get("vip_bonus", 0)),
		"final_payout": payout,
		"net_profit": payout - buy_price,
		"buyer_name": String(settled["buyer_name"]),
		"summary": String(auction_session["last_event"]),
	}
	active_job = {}
	current_score = {}
	auction_session = {}
	_generate_daily_market()
	profile_changed.emit(profile)
	listings_changed.emit(listings)
	vip_order_changed.emit(vip_order)
	auction_finished.emit(receipt)


func upgrade_tool(tool_id: String) -> bool:
	var cur_lvl := int(profile["tools"].get(tool_id, 1))
	var next_def := Catalog.get_upgrade_def(tool_id, cur_lvl + 1)
	if next_def.is_empty():
		toast_message.emit("该工具已升至满级")
		return false
	var cost := int(next_def["cost"])
	if int(profile["cash"]) < cost:
		toast_message.emit("资金不足（升级需 $%d）" % cost)
		return false
	if active_job.is_empty():
		var reserve := _get_min_unbought_price()
		if int(profile["cash"]) - cost < reserve:
			toast_message.emit("需至少保留 $%d 采购下一件旧家具" % reserve)
			return false
	profile["cash"] = int(profile["cash"]) - cost
	profile["tools"][tool_id] = cur_lvl + 1
	Saver.save_profile(profile)
	profile_changed.emit(profile)
	toast_message.emit("升级成功：%s！" % String(next_def["label"]))
	return true


func reset_profile() -> void:
	profile = Saver.default_profile()
	active_job = {}
	current_score = {}
	auction_session = {}
	listings = Market.generate_listings(1, rng)
	Saver.save_profile(profile)
	profile_changed.emit(profile)
	listings_changed.emit(listings)


func _recompute_score() -> void:
	var hw: Dictionary = active_job.get("hardware_installed", {})
	current_score = Scorer.compute_score({
		"piece_id": active_job["piece_id"],
		"pry_done": active_job["pry_done"],
		"sanded_ratio": active_job["sanded_ratio"],
		"painted_ratio": active_job["painted_ratio"],
		"hardware_installed": hw.size(),
		"hardware_total": active_job["hardware_total"],
		"paint_id": active_job["paint_id"],
	})
