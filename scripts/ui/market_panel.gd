class_name MarketPanel
extends Control

const ThemeHelper = preload("res://scripts/ui/ui_theme.gd")

signal inspect_requested(idx: int)
signal buy_requested(idx: int)
signal refresh_requested()
signal close_requested()

var _title_lbl: Label = null
var _cash_lbl: Label = null
var _vip_banner: Label = null
var _cards_box: HBoxContainer = null
var _refresh_btn: Button = null
var _close_btn: Button = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.03, 0.025, 0.72)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(960, 540)
	frame.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_BG_DARK, ThemeHelper.COL_GOLD, 16, 24))
	center.add_child(frame)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	frame.add_child(root)

	# Header
	var hdr := HBoxContainer.new()
	root.add_child(hdr)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_col)

	_title_lbl = Label.new()
	_title_lbl.text = "旧货市场 · 第 1 天古董盲挑"
	_title_lbl.add_theme_font_size_override("font_size", 24)
	_title_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	title_col.add_child(_title_lbl)

	var sub := Label.new()
	sub.text = "花 $10 敲击木板听空心回音，提前识破藏有暗格宝藏的漏网珍品！"
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
	title_col.add_child(sub)

	_cash_lbl = Label.new()
	_cash_lbl.text = "资金 $180"
	_cash_lbl.add_theme_font_size_override("font_size", 20)
	_cash_lbl.add_theme_color_override("font_color", ThemeHelper.COL_EMERALD)
	hdr.add_child(_cash_lbl)

	_refresh_btn = Button.new()
	_refresh_btn.text = "↻ 免费换一批"
	ThemeHelper.style_button(_refresh_btn, ThemeHelper.COL_GOLD_DIM, false)
	_refresh_btn.pressed.connect(func() -> void: refresh_requested.emit())
	hdr.add_child(_refresh_btn)

	_close_btn = Button.new()
	_close_btn.text = "返回工作台"
	ThemeHelper.style_button(_close_btn, ThemeHelper.COL_GOLD_DIM, false)
	_close_btn.pressed.connect(func() -> void: close_requested.emit())
	hdr.add_child(_close_btn)

	# Daily VIP Commission Banner
	var vip_panel := PanelContainer.new()
	vip_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel(Color(0.20, 0.14, 0.08, 0.95), ThemeHelper.COL_GOLD, 10, 10))
	root.add_child(vip_panel)
	_vip_banner = Label.new()
	_vip_banner.add_theme_font_size_override("font_size", 14)
	_vip_banner.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	vip_panel.add_child(_vip_banner)

	# Cards container
	_cards_box = HBoxContainer.new()
	_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 16)
	root.add_child(_cards_box)


func refresh(listings: Array, profile: Dictionary, has_active_job: bool, vip_order: Dictionary = {}) -> void:
	if _title_lbl == null:
		return
	_title_lbl.text = "旧货市场 · 第 %d 天古董盲挑" % int(profile.get("day", 1))
	_cash_lbl.text = "可用资金 $%d   " % int(profile.get("cash", 0))
	_refresh_btn.visible = not has_active_job
	_close_btn.visible = has_active_job
	if _vip_banner != null:
		if vip_order.is_empty():
			_vip_banner.text = "★ 今日暂无 VIP 悬赏"
		else:
			_vip_banner.text = "★ 今日 VIP 定制悬赏（%s）：%s" % [String(vip_order.get("client_name", "")), String(vip_order.get("brief", ""))]

	for c in _cards_box.get_children():
		c.queue_free()

	var cash := int(profile.get("cash", 0))
	var vip_pid := String(vip_order.get("piece_id", ""))
	for i in range(listings.size()):
		var lot: Dictionary = listings[i]
		var is_vip := (String(lot["piece_id"]) == vip_pid)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_CARD, ThemeHelper.COL_GOLD if is_vip else ThemeHelper.COL_GOLD_DIM, 12, 16))
		_cards_box.add_child(card)

		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		card.add_child(col)

		var era := Label.new()
		era.text = "%s%s · %s" % ["★ VIP目标 | " if is_vip else "", String(lot["era"]), String(lot["condition"])]
		era.add_theme_font_size_override("font_size", 12)
		era.add_theme_color_override("font_color", ThemeHelper.COL_GOLD if is_vip else ThemeHelper.COL_MUTED)
		col.add_child(era)

		var name_lbl := Label.new()
		name_lbl.text = String(lot["name"])
		name_lbl.add_theme_font_size_override("font_size", 20)
		name_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CREAM)
		col.add_child(name_lbl)

		var est_lbl := Label.new()
		est_lbl.text = "翻新后估价：$%d ~ $%d" % [int(lot["est_min"]), int(lot["est_max"])]
		est_lbl.add_theme_font_size_override("font_size", 14)
		est_lbl.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
		col.add_child(est_lbl)

		var clue_panel := PanelContainer.new()
		clue_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		clue_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel(Color(0.09, 0.08, 0.07, 0.9), Color(0.32, 0.27, 0.21, 0.7), 8, 10))
		col.add_child(clue_panel)

		var clue_lbl := Label.new()
		clue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		clue_lbl.add_theme_font_size_override("font_size", 13)
		if bool(lot.get("inspected", false)):
			clue_lbl.text = "◆ 听诊线索：\n%s" % String(lot.get("clue", ""))
			clue_lbl.add_theme_color_override("font_color", ThemeHelper.COL_EMERALD if bool(lot.get("has_hidden_loot", false)) else ThemeHelper.COL_MUTED)
		else:
			clue_lbl.text = "尚未听诊。\n可花 $10 敲击木板探测内部是否藏有暗格！"
			clue_lbl.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
		clue_panel.add_child(clue_lbl)

		var idx := i
		var inspect_btn := Button.new()
		inspect_btn.text = "已听诊" if bool(lot.get("inspected", false)) else "◆ 敲击听诊 ($10)"
		inspect_btn.disabled = bool(lot.get("inspected", false)) or bool(lot.get("purchased", false)) or cash < 10
		ThemeHelper.style_button(inspect_btn, ThemeHelper.COL_GOLD_DIM, false)
		inspect_btn.pressed.connect(func() -> void: inspect_requested.emit(idx))
		col.add_child(inspect_btn)

		var buy_btn := Button.new()
		var price := int(lot["buy_price"])
		buy_btn.text = "已购入" if bool(lot.get("purchased", false)) else "搬上工作台 ($%d)" % price
		buy_btn.disabled = bool(lot.get("purchased", false)) or cash < price or has_active_job
		ThemeHelper.style_button(buy_btn, ThemeHelper.COL_GOLD, true)
		buy_btn.pressed.connect(func() -> void: buy_requested.emit(idx))
		col.add_child(buy_btn)
