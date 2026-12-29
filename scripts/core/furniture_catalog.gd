class_name FurnitureCatalog
extends RefCounted

const PIECES: Array[Dictionary] = [
	{
		"id": "vintage_nightstand",
		"name": "双抽复古床头柜",
		"era": "1960s 北欧胡桃木",
		"model_path": "res://assets/models/vintage_nightstand.glb",
		"base_buy_price": 65,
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
			{"id": "brass_watch", "name": "百年黄铜怀表", "value": 85, "rarity": "稀有", "note": "表盖内刻着 1964 年的日期"},
			{"id": "gold_ring", "name": "旧时代红宝石戒", "value": 135, "rarity": "珍品", "note": "卡在抽屉滑轨夹层深处"},
			{"id": "silver_cuff", "name": "纯银袖扣一对", "value": 55, "rarity": "精良", "note": "擦亮后成色惊人"},
		],
	},
	{
		"id": "carved_wooden_chair",
		"name": "残腿实木靠背椅",
		"era": "1950s 学院派橡木",
		"model_path": "res://assets/models/carved_wooden_chair.glb",
		"base_buy_price": 80,
		"base_sell_value": 210,
		"preferred_paint": "emerald_lacquer",
		"pry_part": "underseat_panel",
		"pry_hint": "座板下方钉着一块可疑的松动薄板",
		"pry_motion": "pop_down",
		"loot_part": "hidden_bond_roll",
		"hardware_parts": ["leg_br_broken"],
		"hardware_kind": "chair_leg",
		"loot_chance": 0.80,
		"loot_pool": [
			{"id": "vintage_bond", "name": "绝版铁路债券卷", "value": 110, "rarity": "稀有", "note": "藏在座底暗板里的蜡封纸卷"},
			{"id": "rare_stamps", "name": "错版航空邮票册", "value": 160, "rarity": "珍品", "note": "保存完好，收藏家必抢"},
			{"id": "old_letter", "name": "手写建筑师手稿", "value": 70, "rarity": "精良", "note": "附带原厂设计图签名"},
		],
	},
	{
		"id": "antique_chest",
		"name": "老式四斗古董柜",
		"era": "1930s 庄园厚重立柜",
		"model_path": "res://assets/models/antique_chest.glb",
		"base_buy_price": 125,
		"base_sell_value": 320,
		"preferred_paint": "gilded_obsidian",
		"pry_part": "back_panel_loose",
		"pry_hint": "转到背面！背板上端明显有一条松动暗缝",
		"pry_motion": "pop_back",
		"loot_part": "hidden_gold_bar",
		"hardware_parts": ["handle_1", "handle_2", "handle_3", "handle_4"],
		"hardware_kind": "brass_handle",
		"loot_chance": 0.90,
		"loot_pool": [
			{"id": "gold_ingot", "name": "旧银行刻印金条", "value": 210, "rarity": "传说", "note": "沉甸甸的暗格压箱宝！"},
			{"id": "guild_seal", "name": "鎏金公爵印章", "value": 155, "rarity": "珍品", "note": "底部刻有家族纹章"},
			{"id": "silver_bar", "name": "老式纯银铸锭", "value": 105, "rarity": "稀有", "note": "包在发黄绒布里"},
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
			{"level": 1, "cost": 0, "charge_sec": 0.90, "luck_bonus": 0.0, "label": "生锈撬棍 (0.9s)"},
			{"level": 2, "cost": 140, "charge_sec": 0.60, "luck_bonus": 0.25, "label": "铬钒撬棍 (0.6s · 幸运+)"},
			{"level": 3, "cost": 280, "charge_sec": 0.38, "luck_bonus": 0.55, "label": "液压起钉器 (0.38s · 幸运++)"},
		],
	},
	"sander": {
		"name": "电动砂光机",
		"desc": "增大打磨范围与去污效率，极速清灰褪旧漆",
		"levels": [
			{"level": 1, "cost": 0, "radius": 0.11, "strength": 1.0, "label": "手掌砂纸块 (R=0.11m)"},
			{"level": 2, "cost": 120, "radius": 0.16, "strength": 1.45, "label": "偏心电动砂光机 (R=0.16m)"},
			{"level": 3, "cost": 260, "radius": 0.22, "strength": 2.0, "label": "激光除垢抛光仪 (R=0.22m)"},
		],
	},
	"sprayer": {
		"name": "高压喷漆枪",
		"desc": "增大喷涂幅宽，Lv.2 解锁高溢价「鎏金黑檀漆」",
		"levels": [
			{"level": 1, "cost": 0, "radius": 0.13, "strength": 1.0, "label": "手动气罐喷漆 (R=0.13m)"},
			{"level": 2, "cost": 160, "radius": 0.19, "strength": 1.5, "label": "无气高压喷枪 (解锁鎏金漆)"},
			{"level": 3, "cost": 320, "radius": 0.26, "strength": 2.1, "label": "静电镜面烤漆枪 (极速镜面)"},
		],
	},
}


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


static func roll_hidden_loot(piece_id: String, prybar_level: int, rng: RandomNumberGenerator) -> Dictionary:
	var piece := get_piece(piece_id)
	var pool: Array = piece.get("loot_pool", [])
	if pool.is_empty():
		return {"id": "old_coin", "name": "旧铜币", "value": 25, "rarity": "普通", "note": "缝隙里的零钱"}
	var stats := get_tool_stats("prybar", prybar_level)
	var luck: float = float(stats.get("luck_bonus", 0.0))
	var roll := rng.randf() + luck * 0.35
	if roll >= 0.85 and pool.size() >= 2:
		return pool[1].duplicate(true)
	if roll >= 0.35:
		return pool[0].duplicate(true)
	return pool[pool.size() - 1].duplicate(true)
