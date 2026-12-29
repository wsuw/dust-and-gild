import build123d as bd
import koicad_sdk as kc

WIDTH = kc.param("width", 440.0, min=380.0, max=520.0, unit="mm", desc="Cabinet width")
DEPTH = kc.param("depth", 440.0, min=380.0, max=520.0, unit="mm", desc="Cabinet depth")
BODY_H = kc.param("body_h", 390.0, min=320.0, max=460.0, unit="mm", desc="Cabinet body height")


@kc.model(name="gramophone_cabinet", domain="furniture")
def build():
    asm = kc.Assembly("gramophone_cabinet")

    foot_h = 90.0
    z_body0 = foot_h
    z_body_top = z_body0 + BODY_H

    # 4 turned feet grounded at Z = 0
    fx = WIDTH / 2.0 - 50.0
    fy = DEPTH / 2.0 - 50.0
    for fname, x, y in [
        ("foot_fl", -fx, -fy),
        ("foot_fr", fx, -fy),
        ("foot_bl", -fx, fy),
        ("foot_br", fx, fy),
    ]:
        foot = bd.Pos(x, y, foot_h / 2.0) * bd.Cone(15.0, 23.0, foot_h)
        asm.add_part(foot, name=fname, material="walnut_wood")

    # Hollow gramophone cabinet body with recessed top secret compartment & front horn speaker molding
    outer = bd.Pos(0, 0, z_body0 + BODY_H / 2.0) * bd.Box(WIDTH, DEPTH, BODY_H)
    base_trim = bd.Pos(0, 0, z_body0 + 18.0) * bd.Box(WIDTH + 24.0, DEPTH + 24.0, 36.0)
    top_trim = bd.Pos(0, 0, z_body_top - 16.0) * bd.Box(WIDTH + 22.0, DEPTH + 22.0, 32.0)
    cav_z0 = z_body_top - 140.0
    cavity = bd.Pos(0, 0, cav_z0 + 72.0) * bd.Box(WIDTH - 68.0, DEPTH - 68.0, 144.0)
    grille_cut = bd.Pos(0, -DEPTH / 2.0 + 10.0, z_body0 + 145.0) * bd.Box(WIDTH - 130.0, 24.0, 170.0)
    cabinet_body = (outer + base_trim + top_trim) - cavity - grille_cut
    asm.add_part(cabinet_body, name="cabinet_body", material="walnut_wood")

    # Pryable turntable lid resting flush at Z = z_body_top with vintage vinyl platter on top
    lid_t = 22.0
    lid_plate = bd.Pos(0, 0, z_body_top + lid_t / 2.0) * bd.Box(WIDTH + 16.0, DEPTH + 16.0, lid_t)
    platter = bd.Pos(0, -18.0, z_body_top + lid_t + 8.0) * bd.Cylinder(128.0, 16.0)
    spindle = bd.Pos(0, -18.0, z_body_top + lid_t + 24.0) * bd.Cylinder(6.0, 16.0)
    turntable_lid = lid_plate + platter + spindle
    asm.add_part(turntable_lid, name="turntable_lid", material="oak_wood")

    # Iconic antique flared brass acoustic horn anchored on rear of turntable_lid (Z = z_body_top + lid_t)
    horn_base_z = z_body_top + lid_t
    pedestal = bd.Pos(0, 138.0, horn_base_z + 24.0) * bd.Cylinder(26.0, 48.0)
    neck = bd.Pos(0, 138.0, horn_base_z + 82.0) * bd.Cylinder(18.0, 76.0)
    elbow = bd.Pos(0, 138.0, horn_base_z + 122.0) * bd.Sphere(24.0)
    bell = (
        bd.Pos(0, 46.0, horn_base_z + 178.0)
        * bd.Rot(62, 0, 0)
        * bd.Cone(22.0, 122.0, 195.0)
    )
    brass_horn = pedestal + neck + elbow + bell
    asm.add_part(brass_horn, name="brass_horn", material="brass_brushed")

    # Replaceable side brass winding crank touching right wall (+X = WIDTH / 2)
    crank_x0 = WIDTH / 2.0
    crank_z = z_body0 + 210.0
    shaft = bd.Pos(crank_x0 + 26.0, 0, crank_z) * bd.Rot(0, 90, 0) * bd.Cylinder(8.0, 52.0)
    arm = bd.Pos(crank_x0 + 52.0, 0, crank_z - 36.0) * bd.Box(12.0, 14.0, 84.0)
    grip = bd.Pos(crank_x0 + 74.0, 0, crank_z - 72.0) * bd.Rot(0, 90, 0) * bd.Cylinder(10.0, 38.0)
    crank_handle = shaft + arm + grip
    asm.add_part(crank_handle, name="crank_handle", material="brass_brushed")

    # Hidden golden vinyl master disc resting cleanly on cavity floor (Z = cav_z0)
    disc = bd.Pos(0, 0, cav_z0 + 6.0) * bd.Cylinder(105.0, 12.0)
    label = bd.Pos(0, 0, cav_z0 + 13.0) * bd.Cylinder(34.0, 4.0)
    hidden_master_disc = disc + label
    asm.add_part(hidden_master_disc, name="hidden_master_disc", material="brass_brushed")

    return asm
