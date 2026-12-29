class_name AuctionPanel
extends Control

const ThemeHelper = preload("res://scripts/ui/ui_theme.gd")

signal hype_requested()
signal accept_requested()
signal next_day_requested()
signal before_preview_toggled(enabled: bool)

var _stage_panel: PanelContainer = null
var _receipt_panel: PanelContainer = null
var _bid_lbl: Label = null
var _event_lbl: Label = null
var _buyers_box: VBoxContainer = null
var _compare_btn: Button = null
var _hype_btn: Button = null
var _accept_btn: Button = null
var _receipt_body: Label = null
var _showing_before := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Right-side auction stage panel (leaves center 3D spotlight turntable unobstructed!)
	_stage_panel = PanelContainer.new()
	_stage_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_stage_panel.offset_left = -410
	_stage_panel.offset_top = 74
	_stage_panel.offset_right = -20
	_stage_panel.offset_bottom = -20
	_stage_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_BG_DARK, ThemeHelper.COL_GOLD, 16, 18))
	add_child(_stage_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_stage_panel.add_child(col)

	var title := Label.new()
	title.text = "✦ 聚光灯拍卖台"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	col.add_child(title)

	_bid_lbl = Label.new()
	_bid_lbl.text = "当前最高出价：$0"
	_bid_lbl.add_theme_font_size_override("font_size", 26)
	_bid_lbl.add_theme_color_override("font_color", ThemeHelper.COL_EMERALD)
	col.add_child(_bid_lbl)

	_event_lbl = Label.new()
	_event_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_event_lbl.add_theme_font_size_override("font_size", 13)
	_event_lbl.add_theme_color_override("font_color", ThemeHelper.COL_CREAM)
	col.add_child(_event_lbl)

	_buyers_box = VBoxContainer.new()
	_buyers_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_buyers_box.add_theme_constant_override("separation", 8)
	col.add_child(_buyers_box)

	_compare_btn = Button.new()
	_compare_btn.text = "◆ 查看翻新前旧貌（Before / After）"
	ThemeHelper.style_button(_compare_btn, ThemeHelper.COL_GOLD_DIM, false)
	_compare_btn.pressed.connect(func() -> void:
		_showing_before = not _showing_before
		_compare_btn.text = "✦ 切回翻新后镜面神品" if _showing_before else "◆ 查看翻新前旧貌（Before / After）"
		before_preview_toggled.emit(_showing_before)
	)
	col.add_child(_compare_btn)

	_hype_btn = Button.new()
	_hype_btn.text = "▲ 鼓动抬价（剩 3 次）"
	ThemeHelper.style_button(_hype_btn, Color(0.95, 0.56, 0.22), true)
	_hype_btn.pressed.connect(func() -> void: hype_requested.emit())
	col.add_child(_hype_btn)

	_accept_btn = Button.new()
	_accept_btn.text = "◆ 落锤成交"
	ThemeHelper.style_button(_accept_btn, ThemeHelper.COL_EMERALD, true)
	_accept_btn.pressed.connect(func() -> void: accept_requested.emit())
	col.add_child(_accept_btn)

	# Final Receipt Overlay
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_receipt_panel = PanelContainer.new()
	_receipt_panel.visible = false
	_receipt_panel.custom_minimum_size = Vector2(480, 340)
	_receipt_panel.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_BG_DARK, ThemeHelper.COL_GOLD, 16, 24))
	center.add_child(_receipt_panel)

	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 14)
	_receipt_panel.add_child(rcol)

	var rtitle := Label.new()
	rtitle.text = "✦ 落锤成交 · 结算单"
	rtitle.add_theme_font_size_override("font_size", 24)
	rtitle.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	rcol.add_child(rtitle)

	_receipt_body = Label.new()
	_receipt_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_receipt_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_receipt_body.add_theme_font_size_override("font_size", 15)
	_receipt_body.add_theme_color_override("font_color", ThemeHelper.COL_CREAM)
	rcol.add_child(_receipt_body)

	var next_btn := Button.new()
	next_btn.text = "收款入账 · 前往下一天旧货市场 →"
	ThemeHelper.style_button(next_btn, ThemeHelper.COL_GOLD, true)
	next_btn.pressed.connect(func() -> void: next_day_requested.emit())
	rcol.add_child(next_btn)


func show_session(session: Dictionary) -> void:
	visible = true
	_stage_panel.visible = true
	_receipt_panel.visible = false

	var bid := int(session.get("current_bid", 0))
	var loot := int(session.get("loot_value", 0))
	var vip := int(session.get("vip_bonus", 0))
	var extras := ""
	if loot > 0:
		extras += " +暗格$%d" % loot
	if vip > 0:
		extras += " +VIP$%d" % vip
	_bid_lbl.text = "$%d%s" % [bid, extras]
	_event_lbl.text = String(session.get("last_event", ""))

	for c in _buyers_box.get_children():
		c.queue_free()

	var buyers: Array = session.get("buyers", [])
	var leader := int(session.get("leader_idx", 0))
	for i in range(buyers.size()):
		var b: Dictionary = buyers[i]
		var is_lead := (i == leader)
		var active := bool(b.get("active", true))
		var border := ThemeHelper.COL_GOLD if is_lead else (ThemeHelper.COL_ROSE if not active else Color(0.35, 0.30, 0.25))
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_CARD, border, 10, 10))
		_buyers_box.add_child(card)

		var bc := VBoxContainer.new()
		bc.add_theme_constant_override("separation", 3)
		card.add_child(bc)

		var top_row := HBoxContainer.new()
		bc.add_child(top_row)
		var bname := Label.new()
		bname.text = "%s%s" % ["★ " if is_lead else "", String(b["name"])]
		bname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bname.add_theme_font_size_override("font_size", 14)
		bname.add_theme_color_override("font_color", ThemeHelper.COL_GOLD if is_lead else ThemeHelper.COL_CREAM)
		top_row.add_child(bname)

		var bprice := Label.new()
		bprice.text = "已离场" if not active else "$%d" % int(b["current_bid"])
		bprice.add_theme_font_size_override("font_size", 14)
		bprice.add_theme_color_override("font_color", ThemeHelper.COL_ROSE if not active else ThemeHelper.COL_EMERALD)
		top_row.add_child(bprice)

		var line := Label.new()
		line.text = "「%s」" % String(b.get("line", ""))
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_theme_font_size_override("font_size", 12)
		line.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
		bc.add_child(line)

	var left := int(session.get("pushes_left", 0))
	var closed := bool(session.get("closed", false))
	var walkout := bool(session.get("walkout", false))
	_hype_btn.text = "已触发惊退流拍！" if walkout else "▲ 鼓动抬价（剩余 %d 次 · 高风险）" % left
	_hype_btn.disabled = closed or left <= 0
	_accept_btn.text = "◆ 接受抄底价落锤 ($%d)" % (bid + loot + vip) if walkout else "◆ 立刻落锤成交 ($%d)" % (bid + loot + vip)
	_accept_btn.disabled = false


func show_receipt(receipt: Dictionary) -> void:
	_showing_before = false
	before_preview_toggled.emit(false)
	visible = true
	_stage_panel.visible = false
	_receipt_panel.visible = true
	var loot_line := ""
	if int(receipt.get("loot_value", 0)) > 0:
		loot_line = "暗格战利品：%s  +$%d\n" % [String(receipt["loot_name"]), int(receipt["loot_value"])]
	var vip_line := ""
	if int(receipt.get("vip_bonus", 0)) > 0:
		vip_line = "VIP 定制悬赏奖金：+$%d\n" % int(receipt["vip_bonus"])
	var profit := int(receipt.get("net_profit", 0))
	_receipt_body.text = (
		"%s\n\n"
		+ "拍品：%s（%s 级 · 修复度 %.0f%%）\n"
		+ "得标买家：%s\n\n"
		+ "拍卖成交价：+$%d\n"
		+ "%s%s"
		+ "收购成本：-$%d\n"
		+ "────────────────────\n"
		+ "本单净收益：%s$%d"
	) % [
		String(receipt.get("summary", "")),
		String(receipt["piece_name"]),
		String(receipt["grade"]),
		float(receipt["percent"]),
		String(receipt["buyer_name"]),
		int(receipt["sale_price"]),
		loot_line,
		vip_line,
		int(receipt["buy_price"]),
		"+" if profit >= 0 else "",
		profit,
	]
