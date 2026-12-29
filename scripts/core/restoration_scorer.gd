class_name RestorationScorer
extends RefCounted

const Catalog = preload("res://scripts/core/furniture_catalog.gd")

const SNAP_THRESHOLD := 0.88
const AUCTION_MIN_PERCENT := 70.0
const MASTERWORK_PERCENT := 95.0
const MASTERWORK_MULT := 1.25
const STYLE_MATCH_MULT := 1.15


static func snap_coverage(raw_ratio: float) -> float:
	var clamped := clampf(raw_ratio, 0.0, 1.0)
	if clamped >= SNAP_THRESHOLD:
		return 1.0
	return clamped


static func compute_score(state: Dictionary) -> Dictionary:
	var piece_id := String(state.get("piece_id", "vintage_nightstand"))
	var piece := Catalog.get_piece(piece_id)

	var pry_score := 20.0 if bool(state.get("pry_done", false)) else 0.0
	var sanded := snap_coverage(float(state.get("sanded_ratio", 0.0)))
	var painted := snap_coverage(float(state.get("painted_ratio", 0.0)))
	var sand_score := sanded * 35.0
	var paint_score := painted * 35.0

	var hw_total := int(state.get("hardware_total", 0))
	var hw_done := int(state.get("hardware_installed", 0))
	var hw_ratio := 1.0 if hw_total <= 0 else clampf(float(hw_done) / float(hw_total), 0.0, 1.0)
	var hw_score := hw_ratio * 10.0

	var percent := clampf(pry_score + sand_score + paint_score + hw_score, 0.0, 100.0)
	var paint_id := String(state.get("paint_id", "clear_oak"))
	var style_match := painted >= 0.5 and paint_id == String(piece.get("preferred_paint", ""))
	var masterwork := percent >= MASTERWORK_PERCENT
	var can_auction := percent >= AUCTION_MIN_PERCENT

	var grade := "C"
	if percent >= 95.0 and style_match:
		grade = "S+"
	elif percent >= 95.0:
		grade = "S"
	elif percent >= 85.0:
		grade = "A"
	elif percent >= 70.0:
		grade = "B"

	var base_sell := float(piece.get("base_sell_value", 160))
	var quality_factor := 0.45 + (percent / 100.0) * 0.75
	var estimate := base_sell * quality_factor
	if masterwork:
		estimate *= MASTERWORK_MULT
	if style_match:
		estimate *= STYLE_MATCH_MULT

	return {
		"percent": percent,
		"sanded_effective": sanded,
		"painted_effective": painted,
		"hardware_ratio": hw_ratio,
		"grade": grade,
		"base_estimate": maxi(20, int(round(estimate))),
		"style_match": style_match,
		"masterwork": masterwork,
		"can_auction": can_auction,
	}
