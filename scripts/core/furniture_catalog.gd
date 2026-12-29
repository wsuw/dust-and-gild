class_name FurnitureCatalog
extends RefCounted

const PIECES: Array[Dictionary] = [
	{
		"id": "vintage_nightstand",
		"name": "双抽复古床头柜",
		"era": "1960s 北欧胡桃木",
		"model_path": "res://assets/models/vintage_nightstand.glb",
		"base_buy_price": 62,
		"base_sell_value": 165,
		"preferred_paint": "walnut_oil",
		"pry_part": "drawer_top",
		"pry_hint": "上层抽屉卡死，似乎有异物顶住",
		"pry_motion": "slide_front",
		"loot_part": "hidden_pocket_watch",
		"hardware_parts": ["handle_top", "handle_bottom"],
		"hardware_kind": "brass_handle",
		"loot_chance": 0.85,
		"loot_pool": [
			{"id": "brass_watch", "name": "百年黄铜怀表", "value": 85, "rarity": "稀有", "note": "表盖内刻着 1964 年日期", "buff_type": "bid_bonus", "buff_val": 0.10, "buff_desc": "拍卖出价永久 +10%"},
			{"id": "gold_ring", "name": "红宝石徽章戒", "value": 135, "rarity": "珍品", "note": "卡在抽屉滑轨夹层深处", "buff_type": "bid_bonus", "buff_val": 0.14, "buff_desc": "拍卖出价永久 +14%"},
			{"id": "silver_cuff", "name": "纯银袖扣一对", "value": 60, "rarity": "精良", "note": "擦亮后成色惊人", "buff_type": "market_discount", "buff_val": 0.08, "buff_desc": "旧货采购价永久 -8%"},
		],
	},
	{
		"id": "carved_wooden_chair",
		"name": "残腿实木靠背椅",
		"era": "1950s 学院派橡木",
		"model_path": "res://assets/models/carved_wooden_chair.glb",
		"base_buy_price": 78,
		"base_sell_value": 215,
		"preferred_paint": "emerald_lacquer",
		"pry_part": "underseat_panel",
		"pry_hint": "抬头看座板下方！钉着一块可疑松动薄板",
		"pry_motion": "pop_down",
		"loot_part": "hidden_bond_roll",
		"hardware_parts": ["leg_br_broken"],
		"hardware_kind": "chair_leg",
		"loot_chance": 0.82,
		"loot_pool": [
			{"id": "vintage_bond", "name": "绝版铁路债券卷", "value": 115, "rarity": "稀有", "note": "藏在座底暗板里的蜡封纸卷", "buff_type": "market_discount", "buff_val": 0.12, "buff_desc": "旧货采购价永久 -12%"},
			{"id": "rare_stamps", "name": "错版航空邮票册", "value": 165, "rarity": "珍品", "note": "保存完好，收藏家必抢", "buff_type": "bid_bonus", "buff_val": 0.15, "buff_desc": "拍卖出价永久 +15%"},
			{"id": "old_letter", "name": "建筑师签名手稿", "value": 75, "rarity": "精良", "note": "附带原厂设计图签名", "buff_type": "work_speed", "buff_val": 0.18, "buff_desc": "打磨喷漆效率永久 +18%"},
		],
	},
	{
		"id": "antique_chest",
		"name": "老式四斗古董柜",
		"era": "1930s 庄园厚重立柜",
		"model_path": "res://assets/models/antique_chest.glb",
		"base_buy_price": 122,
		"base_sell_value": 330,
		"preferred_paint": "gilded_obsidian",
		"pry_part": "back_panel_loose",
		"pry_hint": "右键转到背面！背板上端有一条松动暗缝",
		"pry_motion": "pop_back",
		"loot_part": "hidden_gold_bar",
		"hardware_parts": ["handle_1", "handle_2", "handle_3", "handle_4"],
		"hardware_kind": "brass_handle",
		"loot_chance": 0.90,
		"loot_pool": [
			{"id": "gold_ingot", "name": "旧银行刻印金条", "value": 220, "rarity": "传说", "note": "沉甸甸的暗格压箱宝！", "buff_type": "loot_luck", "buff_val": 0.25, "buff_desc": "暗格极品爆率永久 +25%"},
			{"id": "guild_seal", "name": "鎏金公爵印章", "value": 160, "rarity": "珍品", "note": "底部刻有家族纹章", "buff_type": "bid_bonus", "buff_val": 0.16, "buff_desc": "拍卖出价永久 +16%"},
			{"id": "silver_bar", "name": "老式纯银铸锭", "value": 110, "rarity": "稀有", "note": "包在发黄绒布里", "buff_type": "market_discount", "buff_val": 0.10, "buff_desc": "旧货采购价永久 -10%"},
		],
	},
	{
		"id": "gramophone_cabinet",
		"name": "黄铜喇叭留声机柜",
		"era": "1920s 爵士黄金时代",
		"model_path": "res://assets/models/gramophone_cabinet.glb",
		"base_buy_price": 110,
		"base_sell_value": 300,
		"preferred_paint": "walnut_oil",
		"pry_part": "turntable_lid",
		"pry_hint": "顶部唱盘木盖卡紧，撬开看看机箱内部！",
		"pry_motion": "pop_up",
		"pry_companion": "brass_horn",
		"loot_part": "hidden_master_disc",
		"hardware_parts": ["crank_handle"],
		"hardware_kind": "brass_handle",
		"loot_chance": 0.88,
		"loot_pool": [
			{"id": "master_disc", "name": "镀金黑胶母盘", "value": 185, "rarity": "传说", "note": "未公开发行的爵士传奇孤本", "buff_type": "bid_bonus", "buff_val": 0.18, "buff_desc": "拍卖出价永久 +18%"},
			{"id": "diamond_stylus", "name": "钻石唱针礼盒", "value": 130, "rarity": "珍品", "note": "丝绒盒内闪耀夺目", "buff_type": "work_speed", "buff_val": 0.25, "buff_desc": "打磨喷漆效率永久 +25%"},
			{"id": "opera_ticket", "name": "大剧院包厢金卡", "value": 85, "rarity": "稀有", "note": "烫金编号 007", "buff_type": "loot_luck", "buff_val": 0.18, "buff_desc": "暗格极品爆率永久 +18%"},
		],
	},
	{
		"id": "apothecary_desk",
		"name": "维多利亚药剂师写字台",
		"era": "1890s 皇家药房书桌",
		"model_path": "res://assets/models/apothecary_desk.glb",
		"base_buy_price": 138,
		"base_sell_value": 370,
		"preferred_paint": "emerald_lacquer",
		"pry_part": "writing_lid",
		"pry_hint": "前侧写字翻盖已锈死，用撬棍掀开暗格！",
		"pry_motion": "pop_up",
		"loot_part": "hidden_emerald_vial",
		"hardware_parts": ["clasp_left", "clasp_right"],
		"hardware_kind": "brass_handle",
		"loot_chance": 0.92,
		"loot_pool": [
			{"id": "emerald_vial", "name": "炼金翡翠试剂瓶", "value": 240, "rarity": "传说", "note": "琥珀光泽下流转着秘制木蜡配方", "buff_type": "work_speed", "buff_val": 0.30, "buff_desc": "打磨喷漆效率永久 +30%"},
			{"id": "apothecary_coins", "name": "古旧金镑钱袋", "value": 175, "rarity": "珍品", "note": "装满 1898 年铸造金镑", "buff_type": "market_discount", "buff_val": 0.14, "buff_desc": "旧货采购价永久 -14%"},
			{"id": "herb_codex", "name": "手绘本草金边手札", "value": 120, "rarity": "稀有", "note": "收藏家梦寐以求的孤本", "buff_type": "loot_luck", "buff_val": 0.20, "buff_desc": "暗格极品爆率永久 +20%"},
		],
	},
]

const PAINTS: Array[Dictionary] = [
	{
		"id": "clear_oak",
		"name": "原木清漆",
		"color": Color(0.76, 0.56, 0.34),
		"roughness": 0.24,
		"metallic": 0.0,
		"min_sprayer_level": 1,
		"style_tag": "自然原木",
	},
	{
		"id": "walnut_oil",
		"name": "胡桃木蜡油",
		"color": Color(0.36, 0.21, 0.12),
		"roughness": 0.20,
		"metallic": 0.04,
		"min_sprayer_level": 1,
		"style_tag": "复古经典",
	},
	{
		"id": "emerald_lacquer",
		"name": "复古墨绿烤漆",
		"color": Color(0.11, 0.34, 0.26),
		"roughness": 0.12,
		"metallic": 0.08,
		"min_sprayer_level": 1,
		"style_tag": "画廊轻奢",
	},
	{
		"id": "gilded_obsidian",
		"name": "鎏金黑檀漆",
		"color": Color(0.78, 0.60, 0.24),
		"roughness": 0.16,
		"metallic": 0.68,
		"min_sprayer_level": 2,
		"style_tag": "典藏鎏金",
	},
]

const TOOL_UPGRADES: Dictionary = {
	"prybar": {
		"name": "精钢撬棍",
		"desc": "缩短撬动蓄力时间，提高暗格极品爆率",
		"levels": [
			{"level": 1, "cost": 0, "charge_sec": 0.85, "luck_bonus": 0.0, "label": "生锈撬棍 (0.85s)"},
			{"level": 2, "cost": 140, "charge_sec": 0.55, "luck_bonus": 0.25, "label": "铬钒撬棍 (0.55s · 幸运+)"},
			{"level": 3, "cost": 280, "charge_sec": 0.35, "luck_bonus": 0.55, "label": "液压起钉器 (0.35s · 幸运++)"},
		],
	},
	"sander": {
		"name": "电动砂光机",
		"desc": "增大打磨范围与去污效率，极速清灰褪旧漆",
		"levels": [
			{"level": 1, "cost": 0, "radius": 0.12, "strength": 1.05, "label": "手掌砂纸块 (R=0.12m)"},
			{"level": 2, "cost": 120, "radius": 0.17, "strength": 1.50, "label": "偏心电动砂光机 (R=0.17m)"},
			{"level": 3, "cost": 260, "radius": 0.23, "strength": 2.10, "label": "激光除垢抛光仪 (R=0.23m)"},
		],
	},
	"sprayer": {
		"name": "高压喷漆枪",
		"desc": "增大喷涂幅宽，Lv.2 解锁高溢价「鎏金黑檀漆」",
		"levels": [
			{"level": 1, "cost": 0, "radius": 0.14, "strength": 1.05, "label": "手动气罐喷漆 (R=0.14m)"},
			{"level": 2, "cost": 160, "radius": 0.20, "strength": 1.55, "label": "无气高压喷枪 (解锁鎏金漆)"},
			{"level": 3, "cost": 320, "radius": 0.27, "strength": 2.20, "label": "静电镜面烤漆枪 (极速镜面)"},
		],
	},
}

const RANKS: Array[Dictionary] = [
	{"tier": 1, "title": "见习修补匠", "min_pts": 0, "bid_mult": 1.00},
	{"tier": 2, "title": "复古修复师", "min_pts": 2, "bid_mult": 1.08},
	{"tier": 3, "title": "名流古董匠", "min_pts": 5, "bid_mult": 1.16},
	{"tier": 4, "title": "传奇鉴宝大师", "min_pts": 9, "bid_mult": 1.25},
]


static func get_all_pieces() -> Array[Dictionary]:
	return PIECES


static func get_piece(piece_id: String) -> Dictionary:
	for p in PIECES:
		if p["id"] == piece_id:
			return p
	return PIECES[0]


static func get_paints() -> Array[Dictionary]:
	return PAINTS


static func get_paint(paint_id: String) -> Dictionary:
	for p in PAINTS:
		if p["id"] == paint_id:
			return p
	return PAINTS[0]


static func get_tool_stats(tool_id: String, level: int) -> Dictionary:
	if not TOOL_UPGRADES.has(tool_id):
		return {}
	var levels: Array = TOOL_UPGRADES[tool_id]["levels"]
	var idx := clampi(level - 1, 0, levels.size() - 1)
	return levels[idx]


static func get_upgrade_def(tool_id: String, next_level: int) -> Dictionary:
	if not TOOL_UPGRADES.has(tool_id):
		return {}
	var levels: Array = TOOL_UPGRADES[tool_id]["levels"]
	if next_level < 2 or next_level > levels.size():
		return {}
	return levels[next_level - 1]


static func get_relic_passives(kept_relics: Array) -> Dictionary:
	var bid_bonus := 0.0
	var market_discount := 0.0
	var loot_luck := 0.0
	var work_speed := 0.0
	for item in kept_relics:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var bt := String(item.get("buff_type", ""))
		var bv := float(item.get("buff_val", 0.0))
		match bt:
			"bid_bonus":
				bid_bonus += bv
			"market_discount":
				market_discount += bv
			"loot_luck":
				loot_luck += bv
			"work_speed":
				work_speed += bv
	return {
		"bid_bonus": minf(0.65, bid_bonus),
		"market_discount": minf(0.35, market_discount),
		"loot_luck": minf(0.80, loot_luck),
		"work_speed": minf(1.00, work_speed),
	}


static func get_reputation_rank(pieces_restored: int, relics_count: int) -> Dictionary:
	var pts := maxi(0, pieces_restored) + maxi(0, relics_count)
	var chosen := RANKS[0]
	for r in RANKS:
		if pts >= int(r["min_pts"]):
			chosen = r
	return chosen


static func roll_hidden_loot(
	piece_id: String,
	prybar_level: int,
	rng: RandomNumberGenerator,
	extra_luck: float = 0.0
) -> Dictionary:
	var piece := get_piece(piece_id)
	var pool: Array = piece.get("loot_pool", [])
	if pool.is_empty():
		return {"id": "old_coin", "name": "旧铜币", "value": 25, "rarity": "普通", "note": "缝隙里的零钱", "buff_type": "bid_bonus", "buff_val": 0.05, "buff_desc": "拍卖出价永久 +5%"}
	var stats := get_tool_stats("prybar", prybar_level)
	var luck: float = float(stats.get("luck_bonus", 0.0)) + extra_luck
	var roll := rng.randf() + luck * 0.35
	if roll >= 0.85 and pool.size() >= 2:
		return pool[1].duplicate(true)
	if roll >= 0.35:
		return pool[0].duplicate(true)
	return pool[pool.size() - 1].duplicate(true)
