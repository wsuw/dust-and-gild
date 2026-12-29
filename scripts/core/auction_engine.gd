class_name AuctionEngine
extends RefCounted

const MAX_HYPE_PUSHES := 3


static func create_session(
	piece_id: String,
	score_info: Dictionary,
	paint_id: String,
	loot_value: int,
	rng: RandomNumberGenerator,
	bid_multiplier: float = 1.0,
	vip_bonus: int = 0
) -> Dictionary:
	var est := maxi(30, int(round(float(score_info.get("base_estimate", 150)) * maxf(0.5, bid_multiplier))))
	var grade := String(score_info.get("grade", "B"))
	var is_top_grade := grade == "S" or grade == "S+"

	var arthur_pref := 1.16 if (paint_id == "clear_oak" or paint_id == "walnut_oil") else 0.96
	var vera_pref := 1.24 if (paint_id == "emerald_lacquer" or paint_id == "gilded_obsidian") else 1.02
	if is_top_grade:
		vera_pref += 0.14
	var kevin_pref := rng.randf_range(0.95, 1.32)

	var buyers: Array[Dictionary] = [
		{
			"id": "arthur",
			"name": "老派古董商 · 亚瑟",
			"trait": "偏爱原木/胡桃漆，出价稳重",
			"max_bid": maxi(25, int(round(float(est) * arthur_pref * rng.randf_range(0.98, 1.10)))),
			"current_bid": maxi(20, int(round(float(est) * 0.78))),
			"active": true,
			"line": "木工榫卯扎实，我先出个公道价。",
		},
		{
			"id": "vera",
			"name": "画廊主 · 薇拉",
			"trait": "偏爱墨绿/鎏金与 S 级品相",
			"max_bid": maxi(25, int(round(float(est) * vera_pref * rng.randf_range(1.00, 1.16)))),
			"current_bid": maxi(22, int(round(float(est) * 0.84))),
			"active": true,
			"line": "这漆面光泽绝了，我要放进主展厅！",
		},
		{
			"id": "kevin",
			"name": "爆款博主 · 凯文",
			"trait": "冲动高抬价，但极易被吓跑",
			"max_bid": maxi(25, int(round(float(est) * kevin_pref * rng.randf_range(1.02, 1.22)))),
			"current_bid": maxi(24, int(round(float(est) * 0.88))),
			"active": true,
			"line": "老铁们看这成色！我直接举牌加码！",
		},
	]

	var leader_idx := 0
	var top_bid := 0
	for i in range(buyers.size()):
		if int(buyers[i]["current_bid"]) > top_bid:
			top_bid = int(buyers[i]["current_bid"])
			leader_idx = i

	return {
		"piece_id": piece_id,
		"grade": grade,
		"base_estimate": est,
		"loot_value": maxi(0, loot_value),
		"vip_bonus": maxi(0, vip_bonus),
		"buyers": buyers,
		"leader_idx": leader_idx,
		"current_bid": top_bid,
		"pushes_left": MAX_HYPE_PUSHES,
		"pushes_used": 0,
		"walkout": false,
		"closed": false,
		"last_event": "聚光灯亮起！%s 率先举牌 $%d！" % [buyers[leader_idx]["name"], top_bid],
	}


static func push_hype(session: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if session.get("closed", false):
		return {"ok": false, "reason": "拍卖已落锤结束", "session": session}
	var left := int(session.get("pushes_left", 0))
	if left <= 0:
		return {"ok": false, "reason": "已达最大抬价轮次，请落锤成交", "session": session}

	var next: Dictionary = session.duplicate(true)
	next["pushes_left"] = left - 1
	next["pushes_used"] = int(next.get("pushes_used", 0)) + 1

	var cur_bid := int(next["current_bid"])
	var bump_rate := rng.randf_range(0.13, 0.22)
	var ask_price := cur_bid + maxi(10, int(round(float(cur_bid) * bump_rate)))
	var buyers: Array = next["buyers"]

	var willing: Array[int] = []
	for i in range(buyers.size()):
		if buyers[i]["active"] and int(buyers[i]["max_bid"]) >= ask_price:
			willing.append(i)

	if willing.size() > 0:
		# Prefer someone other than current leader to create exciting bidding war
		var winner_idx := willing[0]
		for w in willing:
			if w != int(next["leader_idx"]):
				winner_idx = w
				break
		buyers[winner_idx]["current_bid"] = ask_price
		buyers[winner_idx]["line"] = "好东西不等人，我出 $%d！" % ask_price
		next["leader_idx"] = winner_idx
		next["current_bid"] = ask_price
		next["last_event"] = "抬价成功！%s 猛然举牌追至 $%d！" % [buyers[winner_idx]["name"], ask_price]
		return {"ok": true, "walkout": false, "session": next}

	# Nobody willing -> top bidder scared off! Fall back to second-highest safe offer (> 0) and close
	var old_leader := int(next["leader_idx"])
	buyers[old_leader]["active"] = false
	buyers[old_leader]["line"] = "太离谱了，我不奉陪！"

	var fallback_idx := -1
	var fallback_bid := 0
	for i in range(buyers.size()):
		if buyers[i]["active"] and int(buyers[i]["current_bid"]) > fallback_bid:
			fallback_bid = int(buyers[i]["current_bid"])
			fallback_idx = i

	if fallback_idx == -1:
		fallback_idx = old_leader
		fallback_bid = maxi(20, int(round(float(cur_bid) * 0.80)))

	next["leader_idx"] = fallback_idx
	next["current_bid"] = maxi(20, fallback_bid)
	next["walkout"] = true
	next["closed"] = true
	next["last_event"] = "喊价过头吓跑了 %s！由 %s 以 $%d 抄底接盘！" % [
		buyers[old_leader]["name"],
		buyers[fallback_idx]["name"],
		int(next["current_bid"]),
	]
	return {"ok": true, "walkout": true, "session": next}


static func accept_current_bid(session: Dictionary) -> Dictionary:
	var next: Dictionary = session.duplicate(true)
	next["closed"] = true
	var bid := maxi(20, int(next.get("current_bid", 20)))
	var loot := maxi(0, int(next.get("loot_value", 0)))
	var vip := maxi(0, int(next.get("vip_bonus", 0)))
	var buyer_name := String(next["buyers"][int(next["leader_idx"])]["name"])
	if not bool(next.get("walkout", false)):
		next["last_event"] = "咚！落锤成交！%s 以 $%d 拍下，总计入账 $%d！" % [
			buyer_name,
			bid,
			bid + loot + vip,
		]
	return {
		"ok": true,
		"sale_price": bid,
		"loot_value": loot,
		"vip_bonus": vip,
		"final_payout": bid + loot + vip,
		"buyer_name": buyer_name,
		"session": next,
	}
