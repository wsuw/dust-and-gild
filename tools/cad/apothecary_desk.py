import build123d as bd
import koicad_sdk as kc

WIDTH = kc.param("width", 720.0, min=620.0, max=860.0, unit="mm", desc="Desk width")
DEPTH = kc.param("depth", 480.0, min=420.0, max=560.0, unit="mm", desc="Desk depth")
LEG_H = kc.param("leg_h", 620.0, min=560.0, max=680.0, unit="mm", desc="Desk leg height")


@kc.model(name="apothecary_desk", domain="furniture")
def build():
    asm = kc.Assembly("apothecary_desk")

    box_h = 160.0
    z_box0 = LEG_H
    z_box_top = z_box0 + box_h

    # Four tall turned Victorian legs grounded at Z = 0
    lx = WIDTH / 2.0 - 52.0
    ly = DEPTH / 2.0 - 48.0
    for lname, x, y in [
        ("leg_fl", -lx, -ly),
        ("leg_fr", lx, -ly),
        ("leg_bl", -lx, ly),
        ("leg_br", lx, ly),
    ]:
        leg = bd.Pos(x, y, LEG_H / 2.0) * bd.Cone(16.0, 25.0, LEG_H)
        asm.add_part(leg, name=lname, material="walnut_wood")

    # Main writing box + raised rear apothecary cubby shelf (all one solid body)
    main_box = bd.Pos(0, 0, z_box0 + box_h / 2.0) * bd.Box(WIDTH, DEPTH, box_h)
    shelf_d = 112.0
    shelf_h = 148.0
    shelf_y = DEPTH / 2.0 - shelf_d / 2.0
    rear_shelf = bd.Pos(0, shelf_y, z_box_top + shelf_h / 2.0) * bd.Box(WIDTH, shelf_d, shelf_h)
    # Carve 3 apothecary pigeonhole alcoves into rear_shelf
    for cx in (-210.0, 0.0, 210.0):
        alcove = bd.Pos(cx, shelf_y - 12.0, z_box_top + shelf_h / 2.0) * bd.Box(166.0, shelf_d - 16.0, shelf_h - 32.0)
        rear_shelf = rear_shelf - alcove

    # Carve deep secret writing well inside front section of main_box
    well_w = WIDTH - 80.0
    well_d = DEPTH - shelf_d - 44.0
    well_y = -DEPTH / 2.0 + 24.0 + well_d / 2.0
    well_z0 = z_box0 + 26.0
    well_cut = bd.Pos(0, well_y, well_z0 + (z_box_top - well_z0) / 2.0 + 2.0) * bd.Box(
        well_w, well_d, (z_box_top - well_z0) + 4.0
    )
    desk_body = (main_box - well_cut) + rear_shelf
    asm.add_part(desk_body, name="desk_body", material="oak_wood")

    # Pryable writing desktop lid resting flush on Z = z_box_top in front of rear_shelf
    lid_d = DEPTH - shelf_d - 4.0
    lid_y = -DEPTH / 2.0 + lid_d / 2.0
    lid_t = 20.0
    writing_lid = bd.Pos(0, lid_y, z_box_top + lid_t / 2.0) * bd.Box(WIDTH - 12.0, lid_d, lid_t)
    asm.add_part(writing_lid, name="writing_lid", material="walnut_wood")

    # Two replaceable antique brass lock clasps on the front apron (-Y = -DEPTH / 2)
    clasp_y = -DEPTH / 2.0
    for cname, cx in [("clasp_left", -180.0), ("clasp_right", 180.0)]:
        plate = bd.Pos(cx, clasp_y - 6.0, z_box_top - 26.0) * bd.Box(52.0, 12.0, 44.0)
        knob = bd.Pos(cx, clasp_y - 18.0, z_box_top - 26.0) * bd.Box(16.0, 12.0, 16.0)
        asm.add_part(plate + knob, name=cname, material="brass_brushed")

    # Hidden emerald apothecary vial standing cleanly on writing well floor (Z = well_z0)
    vial_body = bd.Pos(60.0, well_y, well_z0 + 38.0) * bd.Cylinder(26.0, 76.0)
    vial_neck = bd.Pos(60.0, well_y, well_z0 + 88.0) * bd.Cylinder(11.0, 24.0)
    vial_cap = bd.Pos(60.0, well_y, well_z0 + 104.0) * bd.Sphere(13.0)
    hidden_emerald_vial = vial_body + vial_neck + vial_cap
    asm.add_part(hidden_emerald_vial, name="hidden_emerald_vial", material="brass_brushed")

    return asm
