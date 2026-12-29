import build123d as bd
import koicad_sdk as kc

SEAT_W = kc.param("seat_w", 460.0, min=400.0, max=540.0, unit="mm", desc="Chair seat width")
SEAT_D = kc.param("seat_d", 450.0, min=400.0, max=520.0, unit="mm", desc="Chair seat depth")
SEAT_H = kc.param("seat_h", 450.0, min=420.0, max=500.0, unit="mm", desc="Seat height from floor")
TOTAL_H = kc.param("total_h", 890.0, min=820.0, max=980.0, unit="mm", desc="Chair total height")


@kc.model(name="carved_wooden_chair", domain="furniture")
def build():
    asm = kc.Assembly("carved_wooden_chair")

    seat_t = 32.0
    apron_h = 46.0
    apron_z0 = SEAT_H - seat_t - apron_h
    seat_z0 = SEAT_H - seat_t

    # Seat slab + hollow under-seat apron frame (creates real hidden compartment, clear of legs)
    seat_top = bd.Pos(0, 0, seat_z0 + seat_t / 2.0) * bd.Box(SEAT_W, SEAT_D, seat_t)
    apron_outer = bd.Pos(0, 0, apron_z0 + apron_h / 2.0) * bd.Box(SEAT_W - 140.0, SEAT_D - 140.0, apron_h)
    apron_hole = bd.Pos(0, 0, apron_z0 + apron_h / 2.0) * bd.Box(SEAT_W - 196.0, SEAT_D - 196.0, apron_h + 4.0)
    seat_panel = seat_top + (apron_outer - apron_hole)
    asm.add_part(seat_panel, name="seat_panel", material="oak_wood")

    # Three intact tapered legs grounded at Z = 0, touching seat_z0
    lx = SEAT_W / 2.0 - 44.0
    ly = SEAT_D / 2.0 - 44.0
    intact_legs = [
        ("leg_fl", -lx, -ly),
        ("leg_fr", lx, -ly),
        ("leg_bl", -lx, ly),
    ]
    for lname, x, y in intact_legs:
        leg = bd.Pos(x, y, seat_z0 / 2.0) * bd.Cone(14.0, 21.0, seat_z0)
        asm.add_part(leg, name=lname, material="walnut_wood")

    # Broken back-right leg stub (snapped cleanly above ground, grounded via seat_panel contact)
    broken_h = 210.0
    leg_br_broken = bd.Pos(lx, ly, seat_z0 - broken_h / 2.0) * bd.Cone(17.0, 21.0, broken_h)
    asm.add_part(leg_br_broken, name="leg_br_broken", material="walnut_wood")

    # Vintage slatted backrest rising from top of seat_panel (Z = SEAT_H)
    back_h = TOTAL_H - SEAT_H
    back_y = SEAT_D / 2.0 - 24.0
    stile_l = bd.Pos(-SEAT_W / 2.0 + 36.0, back_y, SEAT_H + back_h / 2.0) * bd.Box(34.0, 34.0, back_h)
    stile_r = bd.Pos(SEAT_W / 2.0 - 36.0, back_y, SEAT_H + back_h / 2.0) * bd.Box(34.0, 34.0, back_h)
    top_rail = bd.Pos(0, back_y, TOTAL_H - 36.0) * bd.Box(SEAT_W - 60.0, 32.0, 72.0)
    mid_rail = bd.Pos(0, back_y, SEAT_H + 90.0) * bd.Box(SEAT_W - 80.0, 24.0, 34.0)
    slat_c = bd.Pos(0, back_y, SEAT_H + back_h / 2.0) * bd.Box(26.0, 18.0, back_h - 60.0)
    slat_l = bd.Pos(-92.0, back_y, SEAT_H + back_h / 2.0) * bd.Box(22.0, 18.0, back_h - 60.0)
    slat_r = bd.Pos(92.0, back_y, SEAT_H + back_h / 2.0) * bd.Box(22.0, 18.0, back_h - 60.0)
    backrest_frame = stile_l + stile_r + top_rail + mid_rail + slat_c + slat_l + slat_r
    asm.add_part(backrest_frame, name="backrest_frame", material="oak_wood")

    # Pryable under-seat hidden false bottom touching apron bottom rim (Z = apron_z0 - 10..apron_z0)
    panel_t = 10.0
    underseat_panel = bd.Pos(0, 0, apron_z0 - panel_t / 2.0) * bd.Box(
        SEAT_W - 156.0, SEAT_D - 156.0, panel_t
    )
    asm.add_part(underseat_panel, name="underseat_panel", material="walnut_wood")

    # Hidden vintage bond scroll resting cleanly on top of underseat_panel inside the apron cavity
    bond_r = 16.0
    bond_len = 190.0
    hidden_bond = (
        bd.Pos(0, 0, apron_z0 + bond_r)
        * bd.Rot(0, 90, 0)
        * bd.Cylinder(bond_r, bond_len)
    )
    asm.add_part(hidden_bond, name="hidden_bond_roll", material="linen_beige")

    return asm
