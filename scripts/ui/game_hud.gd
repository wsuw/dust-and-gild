class_name GameHud
extends Control

const Catalog = preload("res://scripts/core/furniture_catalog.gd")
const ThemeHelper = preload("res://scripts/ui/ui_theme.gd")
const MarketPanelScript = preload("res://scripts/ui/market_panel.gd")
const AuctionPanelScript = preload("res://scripts/ui/auction_panel.gd")
const UpgradePanelScript = preload("res://scripts/ui/upgrade_panel.gd")

@export var game_state_path: NodePath = NodePath("../../GameState")
@export var workbench_path: NodePath = NodePath("../../Workbench")
@export var sfx_path: NodePath = NodePath("../../SfxSynth")

var game_state: Node = null
var workbench: Node = null
var sfx: Node = null

var _cash_lbl: Label = null
var _day_lbl: Label = null
var _rank_lbl: Label = null
var _vip_pill: PanelContainer = null
var _vip_lbl: Label = null
var _progress_box: PanelContainer = null
var _score_lbl: Label = null
var _steps_lbl: Label = null
var _auction_btn: Button = null
var _mute_btn: Button = null
var _dock_wrap: VBoxContainer = null
var _hover_lbl: Label = null
var _pry_bar: ProgressBar = null
var _pry_box: PanelContainer = null
var _tool_buttons: Dictionary = {}
var _paint_bar: PanelContainer = null
var _paint_row: HBoxContainer = null
var _toast_panel: PanelContainer = null
var _toast_lbl: Label = null
var _toast_timer := 0.0

var _market_panel: MarketPanel = null
var _auction_panel: AuctionPanel = null
var _upgrade_panel: UpgradePanel = null
var _loot_modal: Control = null
var _loot_title_lbl: Label = null
var _loot_desc_lbl: Label = null
var _loot_keep_btn: Button = null
var _loot_bundle_btn: Button = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	game_state = get_node_or_null(game_state_path)
	workbench = get_node_or_null(workbench_path)
	sfx = get_node_or_null(sfx_path)

	_build_top_bar()
	_build_bottom_dock()
	_build_pry_indicator()
	_build_modals()

	if game_state != null:
		game_state.profile_changed.connect(_on_profile_changed)
		game_state.listings_changed.connect(_on_listings_changed)
		game_state.vip_order_changed.connect(_on_vip_order_changed)
		game_state.job_started.connect(_on_job_started)
		game_state.job_updated.connect(_on_job_updated)
		game_state.loot_revealed.connect(_on_loot_revealed)
		game_state.loot_choice_needed.connect(_open_loot_choice)
		game_state.auction_started.connect(_on_auction_started)
		game_state.auction_updated.connect(_on_auction_updated)
		game_state.auction_finished.connect(_on_auction_finished)
		game_state.toast_message.connect(_show_toast)
		game_state.emit_initial_state()

	if workbench != null:
		workbench.tool_changed.connect(func(_tid: String) -> void: _rebuild_paint_swatches())
		workbench.pry_progress_changed.connect(_on_pry_progress)
		workbench.floating_callout.connect(_spawn_callout)
		workbench.hover_hint_changed.connect(_on_hover_hint)

	# Open antique market right away on fresh session so player can pick their first piece in 1 click
	_open_market()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false
	_sync_tool_highlight()


func _build_top_bar() -> void:
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 18
	top.offset_top = 14
	top.offset_right = -18
	top.offset_bottom = 66
	top.add_theme_constant_override("separation", 12)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)

	# Left status pill
	var left_pill := PanelContainer.new()
	left_pill.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_BG_DARK, ThemeHelper.COL_GOLD_DIM, 12, 10))
	top.add_child(left_pill)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 16)
	left_pill.add_child(lrow)

	var brand := Label.new()
	brand.text = "✦ 尘与金"
	brand.add_theme_font_size_override("font_size", 17)
	brand.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	lrow.add_child(brand)

	_cash_lbl = Label.new()
	_cash_lbl.text = "$180"
	_cash_lbl.add_theme_font_size_override("font_size", 17)
	_cash_lbl.add_theme_color_override("font_color", ThemeHelper.COL_EMERALD)
	lrow.add_child(_cash_lbl)

	_day_lbl = Label.new()
	_day_lbl.text = "Day 1"
	_day_lbl.add_theme_font_size_override("font_size", 14)
	_day_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CREAM)
	lrow.add_child(_day_lbl)

	_rank_lbl = Label.new()
	_rank_lbl.text = "见习修补匠 · 藏宝 0"
	_rank_lbl.add_theme_font_size_override("font_size", 13)
	_rank_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	lrow.add_child(_rank_lbl)

	# Center live restoration progress pill
	_progress_box = PanelContainer.new()
	_progress_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_box.visible = false
	_progress_box.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_BG_DARK, ThemeHelper.COL_GOLD_DIM, 12, 8))
	top.add_child(_progress_box)

	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 14)
	_progress_box.add_child(prow)

	_score_lbl = Label.new()
	_score_lbl.add_theme_font_size_override("font_size", 16)
	_score_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	prow.add_child(_score_lbl)

	_steps_lbl = Label.new()
	_steps_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steps_lbl.add_theme_font_size_override("font_size", 13)
	_steps_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CREAM)
	prow.add_child(_steps_lbl)

	_auction_btn = Button.new()
	_auction_btn.text = "✦ 推上拍卖台"
	_auction_btn.disabled = true
	ThemeHelper.style_button(_auction_btn, ThemeHelper.COL_GOLD, true)
	_auction_btn.pressed.connect(func() -> void:
		if game_state != null:
			game_state.start_auction()
	)
	prow.add_child(_auction_btn)

	# Right action buttons
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(spacer)

	var mkt_btn := Button.new()
	mkt_btn.text = "旧货市场"
	ThemeHelper.style_button(mkt_btn, ThemeHelper.COL_GOLD_DIM, false)
	mkt_btn.pressed.connect(_open_market)
	top.add_child(mkt_btn)

	var upg_btn := Button.new()
	upg_btn.text = "升级工具"
	ThemeHelper.style_button(upg_btn, ThemeHelper.COL_GOLD_DIM, false)
	upg_btn.pressed.connect(_open_upgrades)
	top.add_child(upg_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "音效:开"
	ThemeHelper.style_button(_mute_btn, ThemeHelper.COL_GOLD_DIM, false)
	_mute_btn.pressed.connect(func() -> void:
		if sfx != null:
			var next_m: bool = not sfx.is_muted()
			sfx.set_muted(next_m)
			_mute_btn.text = "音效:关" if next_m else "音效:开"
	)
	top.add_child(_mute_btn)

	# Floating Toast & VIP Commission Pill
	_vip_pill = PanelContainer.new()
	_vip_pill.visible = false
	_vip_pill.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_vip_pill.offset_left = 18
	_vip_pill.offset_top = 74
	_vip_pill.offset_right = 460
	_vip_pill.offset_bottom = 112
	_vip_pill.add_theme_stylebox_override("panel", ThemeHelper.make_panel(Color(0.18, 0.13, 0.08, 0.90), ThemeHelper.COL_GOLD_DIM, 10, 8))
	add_child(_vip_pill)
	_vip_lbl = Label.new()
	_vip_lbl.add_theme_font_size_override("font_size", 12)
	_vip_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	_vip_pill.add_child(_vip_lbl)

	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_left = -320
	_toast_panel.offset_right = 320
	_toast_panel.offset_top = 122
	_toast_panel.offset_bottom = 160
	_toast_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel(Color(0.11, 0.085, 0.065, 0.94), ThemeHelper.COL_GOLD, 10, 8))
	add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 14)
	_toast_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	_toast_panel.add_child(_toast_lbl)


func _build_bottom_dock() -> void:
	_dock_wrap = VBoxContainer.new()
	_dock_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dock_wrap.offset_left = -360
	_dock_wrap.offset_right = 360
	_dock_wrap.offset_top = -175
	_dock_wrap.offset_bottom = -16
	_dock_wrap.alignment = BoxContainer.ALIGNMENT_END
	_dock_wrap.add_theme_constant_override("separation", 8)
	_dock_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dock_wrap)

	_hover_lbl = Label.new()
	_hover_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hover_lbl.add_theme_font_size_override("font_size", 13)
	_hover_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CREAM)
	_hover_lbl.text = "右键拖动旋转工作台 · 滚轮缩放 · 按 1–4 切换修复工具"
	_dock_wrap.add_child(_hover_lbl)

	# Paint Swatch Strip (shown when sprayer selected)
	_paint_bar = PanelContainer.new()
	_paint_bar.visible = false
	_paint_bar.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_BG_DARK, ThemeHelper.COL_GOLD_DIM, 10, 8))
	_dock_wrap.add_child(_paint_bar)

	_paint_row = HBoxContainer.new()
	_paint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_paint_row.add_theme_constant_override("separation", 8)
	_paint_bar.add_child(_paint_row)

	# 4-Tool Hotbar
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_BG_DARK, ThemeHelper.COL_GOLD, 14, 10))
	_dock_wrap.add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 10)
	bar.add_child(hbox)

	var tools := [
		["prybar", "[1] 撬棍 · 开暗格"],
		["sander", "[2] 砂光机 · 去污磨漆"],
		["sprayer", "[3] 喷漆枪 · 上釉烤漆"],
		["hardware", "[4] 配件箱 · 换铜件/腿"],
	]
	for t in tools:
		var tid := String(t[0])
		var btn := Button.new()
		btn.text = String(t[1])
		btn.custom_minimum_size = Vector2(158, 46)
		ThemeHelper.style_button(btn, ThemeHelper.COL_GOLD_DIM, false)
		btn.pressed.connect(func() -> void:
			if workbench != null:
				workbench.set_active_tool(tid)
			_rebuild_paint_swatches()
		)
		hbox.add_child(btn)
		_tool_buttons[tid] = btn


func _build_pry_indicator() -> void:
	_pry_box = PanelContainer.new()
	_pry_box.visible = false
	_pry_box.set_anchors_preset(Control.PRESET_CENTER)
	_pry_box.offset_left = -130
	_pry_box.offset_right = 130
	_pry_box.offset_top = 80
	_pry_box.offset_bottom = 128
	_pry_box.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_BG_DARK, ThemeHelper.COL_GOLD, 10, 8))
	add_child(_pry_box)

	var v := VBoxContainer.new()
	_pry_box.add_child(v)
	var l := Label.new()
	l.text = "按住撬动暗格..."
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	v.add_child(l)
	_pry_bar = ProgressBar.new()
	_pry_bar.min_value = 0.0
	_pry_bar.max_value = 100.0
	_pry_bar.show_percentage = false
	v.add_child(_pry_bar)


func _build_modals() -> void:
	_market_panel = MarketPanelScript.new()
	_market_panel.visible = false
	_market_panel.inspect_requested.connect(func(idx: int) -> void:
		if game_state != null and game_state.knock_test_listing(idx):
			if sfx != null:
				sfx.play_sfx("wood_thud", 0.08, -3.0)
	)
	_market_panel.buy_requested.connect(func(idx: int) -> void:
		if game_state != null and game_state.purchase_listing(idx):
			_close_all_modals()
	)
	_market_panel.refresh_requested.connect(func() -> void:
		if game_state != null:
			game_state.refresh_market_if_needed(true)
			if sfx != null:
				sfx.play_sfx("ui_click", 0.06, -5.0)
	)
	_market_panel.close_requested.connect(_close_all_modals)
	add_child(_market_panel)

	_auction_panel = AuctionPanelScript.new()
	_auction_panel.visible = false
	_auction_panel.hype_requested.connect(func() -> void:
		if game_state != null:
			var res: Dictionary = game_state.hype_auction()
			if sfx != null and res.get("ok", false):
				if bool(res.get("walkout", false)):
					sfx.play_sfx("pry_snap", 0.04, -2.0)
				else:
					sfx.play_sfx("bid_paddle", 0.08, -2.0)
	)
	_auction_panel.accept_requested.connect(func() -> void:
		if game_state != null:
			game_state.accept_auction()
	)
	_auction_panel.next_day_requested.connect(func() -> void:
		_auction_panel.visible = false
		if workbench != null:
			workbench.set_before_preview(false)
			workbench.set_auction_mode(false)
		_open_market()
	)
	_auction_panel.before_preview_toggled.connect(func(enabled: bool) -> void:
		if workbench != null:
			workbench.set_before_preview(enabled)
	)
	add_child(_auction_panel)

	# Treasure Decision Modal (Keep as Desk Relic vs Bundle for +20% Story Auction)
	_loot_modal = Control.new()
	_loot_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loot_modal.visible = false
	_loot_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_loot_modal)

	var ldim := ColorRect.new()
	ldim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ldim.color = Color(0.03, 0.025, 0.02, 0.68)
	_loot_modal.add_child(ldim)

	var lcenter := CenterContainer.new()
	lcenter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loot_modal.add_child(lcenter)

	var lframe := PanelContainer.new()
	lframe.custom_minimum_size = Vector2(580, 320)
	lframe.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_BG_DARK, ThemeHelper.COL_GOLD, 16, 24))
	lcenter.add_child(lframe)

	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 14)
	lframe.add_child(lcol)

	_loot_title_lbl = Label.new()
	_loot_title_lbl.add_theme_font_size_override("font_size", 22)
	_loot_title_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	lcol.add_child(_loot_title_lbl)

	_loot_desc_lbl = Label.new()
	_loot_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_loot_desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_loot_desc_lbl.add_theme_font_size_override("font_size", 14)
	_loot_desc_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CREAM)
	lcol.add_child(_loot_desc_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	lcol.add_child(btn_row)

	_loot_keep_btn = Button.new()
	_loot_keep_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeHelper.style_button(_loot_keep_btn, ThemeHelper.COL_GOLD, true)
	_loot_keep_btn.pressed.connect(func() -> void:
		if game_state != null:
			game_state.decide_loot_choice("keep_relic")
		if workbench != null:
			workbench.close_piece_compartment(true)
		_close_loot_choice()
	)
	btn_row.add_child(_loot_keep_btn)

	_loot_bundle_btn = Button.new()
	_loot_bundle_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeHelper.style_button(_loot_bundle_btn, ThemeHelper.COL_EMERALD, true)
	_loot_bundle_btn.pressed.connect(func() -> void:
		if game_state != null:
			game_state.decide_loot_choice("bundle_story")
		if workbench != null:
			workbench.close_piece_compartment(true)
		_close_loot_choice()
	)
	btn_row.add_child(_loot_bundle_btn)

	_upgrade_panel = UpgradePanelScript.new()
	_upgrade_panel.visible = false
	_upgrade_panel.upgrade_requested.connect(func(tid: String) -> void:
		if game_state != null and game_state.upgrade_tool(tid):
			if sfx != null:
				sfx.play_sfx("coin_burst", 0.04, -3.0)
			_upgrade_panel.refresh(game_state.profile)
			_rebuild_paint_swatches()
	)
	_upgrade_panel.close_requested.connect(_close_all_modals)
	add_child(_upgrade_panel)


func _open_market() -> void:
	if game_state == null:
		return
	game_state.refresh_market_if_needed()
	_upgrade_panel.visible = false
	_market_panel.refresh(game_state.listings, game_state.profile, not game_state.active_job.is_empty(), game_state.vip_order)
	_market_panel.visible = true
	if workbench != null:
		workbench.set_ui_blocking(true)


func _open_loot_choice(loot: Dictionary) -> void:
	if _loot_modal == null:
		return
	_loot_title_lbl.text = "★ 暗格爆出【%s】%s！" % [String(loot.get("rarity", "稀有")), String(loot.get("name", ""))]
	_loot_desc_lbl.text = "「%s」\n\n这件藏品可以永久陈列在你工坊右侧的天鹅绒托盘上提供肉鸽被动增益，也可以随家具一同推上拍卖台触发历史故事溢价！" % String(loot.get("note", ""))
	_loot_keep_btn.text = "★ 留作镇店之宝\n(%s)" % String(loot.get("buff_desc", "永久增益"))
	_loot_bundle_btn.text = "◆ 随家具打包拍卖\n(+$%d 且整场估值 +20%%)" % int(loot.get("value", 0))
	_loot_modal.visible = true
	if workbench != null:
		workbench.set_ui_blocking(true)


func _close_loot_choice() -> void:
	if _loot_modal != null:
		_loot_modal.visible = false
	if workbench != null:
		workbench.set_ui_blocking(_market_panel.visible or _upgrade_panel.visible or _auction_panel.visible)


func _open_upgrades() -> void:
	if game_state == null:
		return
	_market_panel.visible = false
	_upgrade_panel.refresh(game_state.profile)
	_upgrade_panel.visible = true
	if workbench != null:
		workbench.set_ui_blocking(true)


func _close_all_modals() -> void:
	_market_panel.visible = false
	_upgrade_panel.visible = false
	if workbench != null:
		workbench.set_ui_blocking(_auction_panel.visible)


func _rebuild_paint_swatches() -> void:
	if _paint_row == null or game_state == null:
		return
	var is_spray: bool = String(game_state.selected_tool) == "sprayer"
	_paint_bar.visible = is_spray
	if not is_spray:
		return
	for c in _paint_row.get_children():
		c.queue_free()

	var spray_lvl := int(game_state.profile["tools"].get("sprayer", 1))
	var pref_paint := ""
	if not game_state.active_job.is_empty():
		pref_paint = String(Catalog.get_piece(String(game_state.active_job["piece_id"]))["preferred_paint"])

	for p in Catalog.get_paints():
		var pid := String(p["id"])
		var locked := spray_lvl < int(p["min_sprayer_level"])
		var selected := (pid == String(game_state.selected_paint_id))
		var star := " ★" if pid == pref_paint else ""
		var btn := Button.new()
		btn.text = "%s%s%s" % [String(p["name"]), star, " (需Lv.2)" if locked else ""]
		btn.disabled = locked
		# Always keep readable cream text with glowing gold border when selected
		ThemeHelper.style_button(btn, ThemeHelper.COL_GOLD if selected else ThemeHelper.COL_GOLD_DIM, false)
		if selected:
			btn.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
		btn.pressed.connect(func() -> void:
			if workbench != null:
				workbench.set_active_paint(pid)
			_rebuild_paint_swatches()
		)
		_paint_row.add_child(btn)


func _sync_tool_highlight() -> void:
	if game_state == null:
		return
	var active := String(game_state.selected_tool)
	for tid in _tool_buttons.keys():
		var btn: Button = _tool_buttons[tid]
		var is_sel: bool = (String(tid) == active)
		btn.modulate = Color(1.0, 0.96, 0.80) if is_sel else Color(0.75, 0.72, 0.68)
	var modal_open := _market_panel.visible or _auction_panel.visible or _upgrade_panel.visible or (_loot_modal != null and _loot_modal.visible)
	if _dock_wrap != null:
		_dock_wrap.visible = not modal_open and not game_state.active_job.is_empty()
	_paint_bar.visible = (active == "sprayer") and not modal_open


func _on_profile_changed(profile: Dictionary) -> void:
	if _cash_lbl != null:
		_cash_lbl.text = "$%d" % int(profile.get("cash", 0))
	if _day_lbl != null:
		_day_lbl.text = "第 %d 天 · 翻新 %d 件" % [int(profile.get("day", 1)), int(profile.get("pieces_restored", 0))]
	if _rank_lbl != null:
		var relics: Array = profile.get("kept_relics", [])
		var rank := Catalog.get_reputation_rank(int(profile.get("pieces_restored", 0)), relics.size())
		_rank_lbl.text = "✦ %s · 镇店宝 %d" % [String(rank["title"]), relics.size()]
	if _market_panel != null and _market_panel.visible:
		_market_panel.refresh(game_state.listings, profile, not game_state.active_job.is_empty(), game_state.vip_order)


func _on_listings_changed(listings: Array) -> void:
	if _market_panel != null and _market_panel.visible and game_state != null:
		_market_panel.refresh(listings, game_state.profile, not game_state.active_job.is_empty(), game_state.vip_order)


func _on_vip_order_changed(vip: Dictionary) -> void:
	if _vip_pill != null and _vip_lbl != null:
		_vip_pill.visible = not vip.is_empty()
		if not vip.is_empty():
			_vip_lbl.text = "★ VIP悬赏：%s" % String(vip.get("brief", ""))


func _on_job_started(_job: Dictionary) -> void:
	_progress_box.visible = true
	_rebuild_paint_swatches()


func _on_job_updated(job: Dictionary, score: Dictionary) -> void:
	_progress_box.visible = true
	var pct := float(score.get("percent", 0.0))
	var grade := String(score.get("grade", "C"))
	var est := int(score.get("base_estimate", 0))
	_score_lbl.text = "修复 %.0f%% [%s] · 估价 ~$%d" % [pct, grade, est]

	var pry_ok := "✓" if bool(job.get("pry_done", false)) else "○"
	var sand_pct := int(round(float(score.get("sanded_effective", 0.0)) * 100.0))
	var paint_pct := int(round(float(score.get("painted_effective", 0.0)) * 100.0))
	var hw: Dictionary = job.get("hardware_installed", {})
	var hw_tot := int(job.get("hardware_total", 0))
	_steps_lbl.text = "暗格 %s  |  打磨 %d%%  |  喷漆 %d%%  |  配件 %d/%d" % [pry_ok, sand_pct, paint_pct, hw.size(), hw_tot]

	var can_auc := bool(score.get("can_auction", false))
	_auction_btn.disabled = not can_auc
	_auction_btn.text = "✦ 推上聚光灯拍卖台" if can_auc else "满 70% 可拍卖"


func _on_loot_revealed(loot: Dictionary) -> void:
	_show_toast("★ 暗格爆出【%s】%s（额外估值 +$%d）— %s" % [
		String(loot.get("rarity", "稀有")),
		String(loot.get("name", "")),
		int(loot.get("value", 0)),
		String(loot.get("note", "")),
	])


func _on_auction_started(session: Dictionary) -> void:
	_progress_box.visible = false
	_market_panel.visible = false
	_upgrade_panel.visible = false
	_auction_panel.show_session(session)
	if workbench != null:
		workbench.set_ui_blocking(true)


func _on_auction_updated(session: Dictionary) -> void:
	_auction_panel.show_session(session)


func _on_auction_finished(receipt: Dictionary) -> void:
	_auction_panel.show_receipt(receipt)


func _on_pry_progress(ratio: float, vis: bool, _hint: String) -> void:
	_pry_box.visible = vis
	_pry_bar.value = ratio * 100.0


func _on_hover_hint(text: String) -> void:
	if text == "":
		_hover_lbl.text = "右键拖动旋转工作台（或 A/D 键）· 滚轮缩放 · 按 1–4 切换修复工具"
	else:
		_hover_lbl.text = text


func _show_toast(text: String) -> void:
	_toast_lbl.text = text
	_toast_panel.visible = true
	_toast_timer = 4.2


func _spawn_callout(text: String, screen_pos: Vector2, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.position = screen_pos + Vector2(-90, -28)
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03))
	lbl.add_theme_constant_override("outline_size", 4)
	add_child(lbl)
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(lbl, "position:y", lbl.position.y - 64.0, 1.35)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 1.35)
	tw.finished.connect(lbl.queue_free)
