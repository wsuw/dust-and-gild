extends SceneTree

const FurnitureCatalog = preload("res://scripts/core/furniture_catalog.gd")
const MarketLogic = preload("res://scripts/core/market_logic.gd")
const RestorationScorer = preload("res://scripts/core/restoration_scorer.gd")
const AuctionEngine = preload("res://scripts/core/auction_engine.gd")
const SaveManager = preload("res://scripts/core/save_manager.gd")
const SfxSynth = preload("res://scripts/audio/sfx_synth.gd")
const RestorationSurface = preload("res://scripts/workbench/restoration_surface.gd")
const FurniturePiece = preload("res://scripts/workbench/furniture_piece.gd")

var _passed := 0
var _failed := 0
var _current_test := ""


func _init() -> void:
	_run_all()
	print("")
	print("=== Dust & Gild Headless Test Suite ===")
	print("Passed: %d | Failed: %d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _run_test(test_name: String, fn: Callable) -> void:
	_current_test = test_name
	var before_fail := _failed
	var before_pass := _passed
	fn.call()
	if _passed == before_pass and _failed == before_fail:
		_failed += 1
		printerr("  [FAIL] %s: aborted or ran 0 assertions" % test_name)
	elif _failed == before_fail:
		print("  [PASS] %s" % test_name)


func assert_true(cond: bool, msg: String = "") -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("  [FAIL] %s: %s" % [_current_test, msg if msg != "" else "expected true"])


func assert_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		printerr("  [FAIL] %s: expected %s, got %s (%s)" % [_current_test, str(expected), str(actual), msg])


func assert_approx(actual: float, expected: float, eps: float = 0.001, msg: String = "") -> void:
	if absf(actual - expected) <= eps:
		_passed += 1
	else:
		_failed += 1
		printerr("  [FAIL] %s: expected ~%f, got %f (%s)" % [_current_test, expected, actual, msg])


func _run_all() -> void:
	_run_test("catalog_has_three_pieces_and_four_paints", _test_catalog)
	_run_test("review_focus_1_market_buy_and_inspect_guards", _test_market_guards)
	_run_test("review_focus_2_restoration_scorer_thresholds_and_zero_samples", _test_scorer)
	_run_test("review_focus_3_hidden_loot_single_claim", _test_hidden_loot_guard)
	_run_test("review_focus_4_auction_hype_push_and_walkout_floor", _test_auction_engine)
	_run_test("review_focus_5_save_manager_roundtrip_and_corrupt_recovery", _test_save_manager)
	_run_test("task4_sfx_synth_builds_all_12_clips", _test_sfx_synth)
	_run_test("task5_restoration_surface_brush_and_88_snap", _test_restoration_surface)
	_run_test("task7_all_3_koicad_glbs_bind_interactive_parts", _test_glb_bindings)


func _test_catalog() -> void:
	var pieces: Array = FurnitureCatalog.get_all_pieces()
	assert_eq(pieces.size(), 3, "should have 3 antique pieces")
	var paints: Array = FurnitureCatalog.get_paints()
	assert_eq(paints.size(), 4, "should have 4 paint finishes")
	var ns: Dictionary = FurnitureCatalog.get_piece("vintage_nightstand")
	assert_eq(ns.get("pry_part"), "drawer_top", "nightstand pry part")
	assert_eq(ns.get("loot_part"), "hidden_pocket_watch", "nightstand loot part")


func _test_market_guards() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var listings: Array = MarketLogic.generate_listings(1, rng)
	assert_eq(listings.size(), 3, "3 market listings")

	# Insufficient funds for knock-test ($10)
	var poor_inspect: Dictionary = MarketLogic.inspect_listing(listings, 0, 5)
	assert_eq(poor_inspect.get("ok"), false, "knock-test rejects < $10")

	# Valid knock-test deducts $10 and reveals clue; second inspect is free/rejected without charging again
	var ok_inspect: Dictionary = MarketLogic.inspect_listing(listings, 0, 180)
	assert_eq(ok_inspect.get("ok"), true, "knock-test succeeds")
	assert_eq(ok_inspect.get("cash"), 170, "deducts $10")
	assert_true(String(ok_inspect["listings"][0].get("clue", "")) != "", "clue revealed")
	var dup_inspect: Dictionary = MarketLogic.inspect_listing(ok_inspect["listings"], 0, 170)
	assert_eq(dup_inspect.get("ok"), false, "cannot charge twice for same knock-test")

	# Insufficient funds to buy rejects cleanly without changing cash
	var price: int = int(listings[0]["buy_price"])
	var poor_buy: Dictionary = MarketLogic.buy_listing(listings, 0, price - 1)
	assert_eq(poor_buy.get("ok"), false, "rejects buy with insufficient funds")
	assert_eq(poor_buy.get("cash"), price - 1, "cash unchanged on reject")

	# Valid buy succeeds, duplicate buy fails
	var ok_buy: Dictionary = MarketLogic.buy_listing(listings, 0, 180)
	assert_eq(ok_buy.get("ok"), true, "buy succeeds")
	assert_eq(ok_buy.get("cash"), 180 - price, "cash deducted")
	var dup_buy: Dictionary = MarketLogic.buy_listing(ok_buy["listings"], 0, ok_buy["cash"])
	assert_eq(dup_buy.get("ok"), false, "cannot buy same listing twice")


func _test_scorer() -> void:
	# Zero-sample / empty input never divides by zero
	var empty_res: Dictionary = RestorationScorer.compute_score({
		"piece_id": "vintage_nightstand",
		"pry_done": false,
		"sanded_ratio": 0.0,
		"painted_ratio": 0.0,
		"hardware_installed": 0,
		"hardware_total": 0,
		"paint_id": "clear_oak",
	})
	assert_approx(float(empty_res["percent"]), 10.0, 0.01, "0/0 hardware defaults full 10% without div0")
	assert_eq(empty_res["can_auction"], false, "<70% cannot auction")

	# 88% sand & paint snap cleanly to 100%
	assert_approx(RestorationScorer.snap_coverage(0.87), 0.87, 0.001, "below 88% not snapped")
	assert_approx(RestorationScorer.snap_coverage(0.88), 1.0, 0.001, "88% snaps to 100%")

	# Masterwork (>=95%) + preferred paint (+15%)
	var ns: Dictionary = FurnitureCatalog.get_piece("vintage_nightstand")
	var pref_paint: String = String(ns["preferred_paint"])
	var master: Dictionary = RestorationScorer.compute_score({
		"piece_id": "vintage_nightstand",
		"pry_done": true,
		"sanded_ratio": 0.90,
		"painted_ratio": 0.90,
		"hardware_installed": 2,
		"hardware_total": 2,
		"paint_id": pref_paint,
	})
	assert_approx(float(master["percent"]), 100.0, 0.01, "full restoration = 100%")
	assert_eq(master["masterwork"], true, "masterwork triggered")
	assert_eq(master["style_match"], true, "style match triggered")
	assert_eq(master["can_auction"], true, "can auction")
	assert_eq(master["grade"], "S+", "100% + style match = S+")


func _test_hidden_loot_guard() -> void:
	var job: Dictionary = MarketLogic.create_job_state("vintage_nightstand", true, 1, 777)
	var r1: Dictionary = MarketLogic.claim_pry_loot(job, "drawer_top")
	assert_eq(r1.get("ok"), true, "first pry succeeds")
	assert_true(int(r1["loot"].get("value", 0)) > 0, "hidden loot grants value")

	var r2: Dictionary = MarketLogic.claim_pry_loot(r1["job"], "drawer_top")
	assert_eq(r2.get("ok"), false, "second pry on same part rejected")
	assert_eq(r2.get("already_opened"), true, "marked already_opened")
	assert_eq(int(r2["loot"].get("value", 0)), 0, "zero duplicate loot")


func _test_auction_engine() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var score_info: Dictionary = {
		"percent": 96.0,
		"grade": "S",
		"base_estimate": 220,
		"style_match": true,
		"masterwork": true,
		"can_auction": true,
	}
	var session: Dictionary = AuctionEngine.create_session("vintage_nightstand", score_info, "walnut_oil", 60, rng)
	assert_true(int(session["current_bid"]) > 0, "positive opening bid")
	assert_eq(int(session["pushes_left"]), 3, "starts with 3 hype pushes")

	# Push up to 4 times: 4th must be rejected or session already closed by walkout
	var cur: Dictionary = session
	for i in range(3):
		if cur["closed"]:
			break
		var step: Dictionary = AuctionEngine.push_hype(cur, rng)
		assert_eq(step.get("ok"), true, "push %d valid" % (i + 1))
		cur = step["session"]
		assert_true(int(cur["current_bid"]) > 0, "bid remains strictly positive")

	# Any push after exhaustion/close MUST fail safely
	var extra: Dictionary = AuctionEngine.push_hype(cur, rng)
	assert_eq(extra.get("ok"), false, "cannot push past 3 or after close")

	# Final payout must be positive and include loot value
	var settled: Dictionary = AuctionEngine.accept_current_bid(cur)
	assert_true(int(settled["final_payout"]) > 0, "final payout > 0")
	assert_eq(settled["session"]["closed"], true, "session closed on accept")


func _test_save_manager() -> void:
	var test_path := "user://test_dust_and_gild_save.json"
	var corrupt_path := "user://test_dust_and_gild_corrupt.json"
	var missing_path := "user://test_dust_and_gild_missing_999.json"

	# Missing file -> default profile ($180, Day 1, all Lv.1)
	if FileAccess.file_exists(missing_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(missing_path))
	var def_p: Dictionary = SaveManager.load_profile(missing_path)
	assert_eq(int(def_p["cash"]), 180, "default cash $180")
	assert_eq(int(def_p["day"]), 1, "default day 1")
	assert_eq(int(def_p["tools"]["sander"]), 1, "default sander lv1")

	# Corrupt JSON -> graceful default recovery
	var f := FileAccess.open(corrupt_path, FileAccess.WRITE)
	f.store_string("{not valid json!!!")
	f.close()
	var rec_p: Dictionary = SaveManager.load_profile(corrupt_path)
	assert_eq(int(rec_p["cash"]), 180, "corrupt JSON recovers to $180")

	# Valid roundtrip
	def_p["cash"] = 425
	def_p["day"] = 4
	def_p["tools"]["sprayer"] = 2
	assert_eq(SaveManager.save_profile(def_p, test_path), true, "save succeeds")
	var loaded: Dictionary = SaveManager.load_profile(test_path)
	assert_eq(int(loaded["cash"]), 425, "roundtrip cash")
	assert_eq(int(loaded["day"]), 4, "roundtrip day")
	assert_eq(int(loaded["tools"]["sprayer"]), 2, "roundtrip sprayer lv2")

	# Cleanup temp files
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(corrupt_path))


func _test_sfx_synth() -> void:
	var bank: Dictionary = SfxSynth.build_wav_bank()
	var required := [
		"wood_thud", "pry_creak", "pry_snap", "sand_loop", "spray_loop",
		"loot_chime", "hardware_click", "stage_complete", "bid_paddle",
		"gavel_slam", "coin_burst", "ui_click",
	]
	for clip_name in required:
		assert_true(bank.has(clip_name), "bank contains %s" % clip_name)
		var stream: AudioStreamWAV = bank[clip_name]
		assert_true(stream != null and stream.data.size() > 1000, "%s has valid PCM data" % clip_name)
	assert_eq(bank["sand_loop"].loop_mode, AudioStreamWAV.LOOP_FORWARD, "sand_loop loops")
	assert_eq(bank["spray_loop"].loop_mode, AudioStreamWAV.LOOP_FORWARD, "spray_loop loops")


func _test_restoration_surface() -> void:
	var surf := RestorationSurface.new()
	var aabb := AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))
	var pts := PackedVector3Array()
	for ix in range(4):
		for iy in range(4):
			for iz in range(4):
				pts.append(Vector3(-0.375 + ix * 0.25, 0.125 + iy * 0.25, -0.375 + iz * 0.25))
	surf.setup(aabb, pts, 16)
	assert_approx(surf.get_sanded_ratio(), 0.0, 0.001, "starts 0% sanded")
	assert_approx(surf.get_painted_ratio(), 0.0, 0.001, "starts 0% painted")

	# Painting unsanded wood should have minimal/blocked effect until sanded
	var paint_early := surf.apply_brush(Vector3(0.0, 0.5, 0.0), 0.35, 1, 1.0)
	assert_approx(float(paint_early["painted_ratio"]), 0.0, 0.001, "cannot paint unsanded surface")

	# Sanding across the piece triggers 88% snap exactly ONCE
	var snapped_count := 0
	for p in pts:
		var r := surf.apply_brush(p, 0.28, 0, 1.0)
		if bool(r["just_snapped_sand"]):
			snapped_count += 1
	assert_eq(snapped_count, 1, "88% sand snap fires exactly once")
	assert_approx(surf.get_sanded_ratio(), 1.0, 0.001, "snapped sand ratio is 1.0")

	# Now spraying across sanded piece works and snaps paint exactly ONCE
	var paint_snaps := 0
	for p in pts:
		var r := surf.apply_brush(p, 0.28, 1, 1.0)
		if bool(r["just_snapped_paint"]):
			paint_snaps += 1
	assert_eq(paint_snaps, 1, "88% paint snap fires exactly once")
	assert_approx(surf.get_painted_ratio(), 1.0, 0.001, "snapped paint ratio is 1.0")

	# Zero-sample setup must not divide by zero
	var empty_surf := RestorationSurface.new()
	empty_surf.setup(aabb, PackedVector3Array(), 8)
	assert_approx(empty_surf.get_sanded_ratio(), 0.0, 0.001, "zero samples safe")


func _test_glb_bindings() -> void:
	for piece_def in FurnitureCatalog.get_all_pieces():
		var pid: String = String(piece_def["id"])
		var fp := FurniturePiece.new()
		root.add_child(fp)
		fp.load_from_catalog(pid, true)
		assert_true(fp.surface != null, "%s initialized RestorationSurface" % pid)
		assert_true(fp._part_nodes.has(String(piece_def["pry_part"])), "%s binds pry_part" % pid)
		assert_true(fp._part_nodes.has(String(piece_def["loot_part"])), "%s binds loot_part" % pid)
		for hw in piece_def["hardware_parts"]:
			assert_true(fp._part_nodes.has(String(hw)), "%s binds hardware %s" % [pid, String(hw)])
		assert_eq(fp.complete_pry(String(piece_def["pry_part"])), true, "%s pry succeeds once" % pid)
		assert_eq(fp.complete_pry(String(piece_def["pry_part"])), false, "%s pry rejects duplicate" % pid)
		fp.queue_free()
