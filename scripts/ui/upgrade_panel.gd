class_name UpgradePanel
extends Control

const Catalog = preload("res://scripts/core/furniture_catalog.gd")
const ThemeHelper = preload("res://scripts/ui/ui_theme.gd")

signal upgrade_requested(tool_id: String)
signal close_requested()

var _cash_lbl: Label = null
var _rows_box: VBoxContainer = null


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
	frame.custom_minimum_size = Vector2(680, 420)
	frame.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_BG_DARK, ThemeHelper.COL_GOLD, 16, 22))
	center.add_child(frame)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	frame.add_child(root)

	var hdr := HBoxContainer.new()
	root.add_child(hdr)

	var title := Label.new()
	title.text = "◆ 工坊工具升级"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", ThemeHelper.COL_GOLD)
	hdr.add_child(title)

	_cash_lbl = Label.new()
	_cash_lbl.add_theme_font_size_override("font_size", 18)
	_cash_lbl.add_theme_color_override("font_color", ThemeHelper.COL_EMERALD)
	hdr.add_child(_cash_lbl)

	var close_btn := Button.new()
	close_btn.text = "关闭"
	ThemeHelper.style_button(close_btn, ThemeHelper.COL_GOLD_DIM, false)
	close_btn.pressed.connect(func() -> void: close_requested.emit())
	hdr.add_child(close_btn)

	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 10)
	root.add_child(_rows_box)


func refresh(profile: Dictionary) -> void:
	if _rows_box == null:
		return
	var cash := int(profile.get("cash", 0))
	_cash_lbl.text = "资金 $%d   " % cash

	for c in _rows_box.get_children():
		c.queue_free()

	for tool_id in ["prybar", "sander", "sprayer"]:
		var meta: Dictionary = Catalog.TOOL_UPGRADES[tool_id]
		var cur_lvl := int(profile["tools"].get(tool_id, 1))
		var cur_stats := Catalog.get_tool_stats(tool_id, cur_lvl)
		var next_def := Catalog.get_upgrade_def(tool_id, cur_lvl + 1)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ThemeHelper.make_panel(ThemeHelper.COL_CARD, ThemeHelper.COL_GOLD_DIM, 10, 14))
		_rows_box.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var tname := Label.new()
		tname.text = "%s  [Lv.%d / 3] — %s" % [String(meta["name"]), cur_lvl, String(cur_stats["label"])]
		tname.add_theme_font_size_override("font_size", 16)
		tname.add_theme_color_override("font_color", ThemeHelper.COL_CREAM)
		info.add_child(tname)

		var desc := Label.new()
		desc.text = String(meta["desc"])
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", ThemeHelper.COL_MUTED)
		info.add_child(desc)

		var tid: String = String(tool_id)
		var btn := Button.new()
		if next_def.is_empty():
			btn.text = "已满级"
			btn.disabled = true
			ThemeHelper.style_button(btn, ThemeHelper.COL_GOLD_DIM, false)
		else:
			var cost := int(next_def["cost"])
			btn.text = "升级至 Lv.%d ($%d)" % [cur_lvl + 1, cost]
			btn.disabled = cash < cost
			ThemeHelper.style_button(btn, ThemeHelper.COL_GOLD, true)
			btn.pressed.connect(func() -> void: upgrade_requested.emit(tid))
		row.add_child(btn)
