extends SceneTree

var _out_dir := "/home/wsuw/dust-and-gild/.superpowers/playtest_shots"
var _main: Node = null
var _gs: Node = null
var _wb: Node = null
var _hud: Node = null
var _step := 0
var _wait_frames := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var packed: PackedScene = ResourceLoader.load("res://scenes/main.tscn")
	_main = packed.instantiate()
	root.add_child(_main)
	_gs = _main.get_node("GameState")
	_wb = _main.get_node("Workbench")
	_hud = _main.get_node("UI/GameHud")
	_wait_frames = 12


func _process(_delta: float) -> bool:
	if _wait_frames > 0:
		_wait_frames -= 1
		return false

	match _step:
		0:
			# Shot 1: Centered Antique Market Modal with VIP Commission Banner
			_save_shot("01_market_centered.png")
			# Force a gramophone into listing 0 so we showcase our brand-new KOICAD gramophone!
			_gs.profile["cash"] = 320
			_gs.listings[0]["piece_id"] = "gramophone_cabinet"
			_gs.listings[0]["name"] = "黄铜喇叭留声机柜"
			_gs.listings[0]["era"] = "1920s 爵士黄金时代"
			_gs.listings[0]["buy_price"] = 95
			_gs.listings[0]["has_hidden_loot"] = true
			_gs.listings[0]["purchased"] = false
			_gs.purchase_listing(0)
			_hud._close_all_modals()
			_step = 1
			_wait_frames = 22
		1:
			# Shot 2: Freshly bought weathered Gramophone on warm-lit workbench + props
			_save_shot("02_workbench_gramophone_dirty.png")
			# Pry open the gramophone lid to pop the hidden master disc & open Treasure Choice modal!
			_wb.active_piece.complete_pry("turntable_lid")
			_gs.record_pry_opened("turntable_lid")
			_step = 2
			_wait_frames = 28
		2:
			# Shot 3: Treasure Choice Modal + lifted horn & glowing golden master disc
			_save_shot("03_pried_treasure_choice.png")
			# Choose "Keep as Workshop Relic" -> closes lid smoothly & spawns golden relic on the burgundy velvet tray!
			_gs.decide_loot_choice("keep_relic")
			_wb.close_piece_compartment(true)
			_hud._close_loot_choice()
			# Now sand the whole piece and spray rich Emerald Lacquer on the front half + install crank handle!
			_wb.set_active_tool("sprayer")
			_wb.set_active_paint("emerald_lacquer")
			var fp: Node = _wb.active_piece
			var aabb: AABB = fp.surface.get_aabb()
			for ix in range(4):
				for iy in range(4):
					for iz in range(4):
						var pt := Vector3(
							lerpf(aabb.position.x, aabb.end.x, float(ix) / 3.0),
							lerpf(aabb.position.y, aabb.end.y, float(iy) / 3.0),
							lerpf(aabb.position.z, aabb.end.z, float(iz) / 3.0)
						)
						fp.surface.apply_brush(pt, 0.28, 0, 1.0)
						if ix >= 1:
							fp.surface.apply_brush(pt, 0.26, 1, 1.0)
			fp.install_hardware("crank_handle")
			_gs.record_hardware_installed("crank_handle")
			_gs.update_surface_progress(fp.surface.get_sanded_ratio(), fp.surface.get_painted_ratio(), "emerald_lacquer")
			_step = 3
			_wait_frames = 18
		3:
			# Shot 4: Restored Gramophone (shiny brass crank, emerald gloss, golden relic on right velvet tray!)
			_save_shot("04_restored_workbench_with_relic.png")
			# Push to Spotlight Auction Stage and hype once!
			_gs.start_auction()
			_gs.hype_auction()
			_step = 4
			_wait_frames = 35
		4:
			# Shot 5: Spotlight Auction Stage with live buyers & Before/After toggle
			_save_shot("05_spotlight_auction.png")
			print("Visual auto-playtest complete! Saved 5 screenshots to ", _out_dir)
			return true
	return false


func _save_shot(filename: String) -> void:
	var tex := root.get_texture()
	if tex == null:
		printerr("Viewport texture null for ", filename)
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		printerr("Empty image for ", filename)
		return
	var path := _out_dir.path_join(filename)
	img.save_png(path)
	print("Saved screenshot: ", path, " (", img.get_width(), "x", img.get_height(), ")")
