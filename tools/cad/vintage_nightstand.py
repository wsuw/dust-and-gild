import build123d as bd
import koicad_sdk as kc

WIDTH = kc.param("width", 520.0, min=440.0, max=640.0, unit="mm", desc="Nightstand body width")
DEPTH = kc.param("depth", 420.0, min=360.0, max=500.0, unit="mm", desc="Nightstand body depth")
HEIGHT = kc.param("height", 620.0, min=540.0, max=700.0, unit="mm", desc="Nightstand total height")


def _make_drawer(w: float, d: float, h: float, wall: float = 14.0, floor_t: float = 12.0) -> bd.Shape:
    outer = bd.Pos(0, 0, h / 2.0) * bd.Box(w, d, h)
    cavity = bd.Pos(0, 0, floor_t + (h - floor_t) / 2.0 + 1.0) * bd.Box(
        w - wall * 2.0, d - wall * 2.0, h - floor_t + 2.0
    )
    box = outer - cavity
    front_plate = bd.Pos(0, -d / 2.0 - 9.0, h / 2.0) * bd.Box(w + 16.0, 18.0, h)
    return box + front_plate


def _make_brass_pull(span: float = 110.0) -> bd.Shape:
    bar = bd.Pos(0, -22.0, 0) * bd.Box(span, 10.0, 12.0)
    post_l = bd.Pos(-span / 2.0 + 10.0, -11.0, 0) * bd.Box(12.0, 22.0, 12.0)
    post_r = bd.Pos(span / 2.0 - 10.0, -11.0, 0) * bd.Box(12.0, 22.0, 12.0)
    return bar + post_l + post_r


@kc.model(name="vintage_nightstand", domain="furniture")
def build():
    asm = kc.Assembly("vintage_nightstand")

    leg_h = 160.0
    body_h = HEIGHT - leg_h
    side_t = 28.0
    back_t = 24.0
    plinth_t = 24.0
    divider_t = 22.0
    top_t = 28.0

    # Four tapered mid-century legs resting at Z = 0
    leg_positions = [
        ("leg_fl", -WIDTH / 2.0 + 48.0, -DEPTH / 2.0 + 48.0),
        ("leg_fr", WIDTH / 2.0 - 48.0, -DEPTH / 2.0 + 48.0),
        ("leg_bl", -WIDTH / 2.0 + 48.0, DEPTH / 2.0 - 48.0),
        ("leg_br", WIDTH / 2.0 - 48.0, DEPTH / 2.0 - 48.0),
    ]
    for lname, lx, ly in leg_positions:
        leg = bd.Pos(lx, ly, leg_h / 2.0) * bd.Cone(13.0, 20.0, leg_h)
        asm.add_part(leg, name=lname, material="walnut_wood")

    # Hollow carcass + overhanging bevelled top slab
    carcass_outer = bd.Pos(0, 0, leg_h + (body_h - top_t) / 2.0) * bd.Box(
        WIDTH, DEPTH, body_h - top_t
    )
    top_slab = bd.Pos(0, 0, HEIGHT - top_t / 2.0) * bd.Box(WIDTH + 28.0, DEPTH + 28.0, top_t)
    carcass = carcass_outer + top_slab

    bay_w = WIDTH - side_t * 2.0
    bay_d = DEPTH - back_t + 4.0
    bay_y = -back_t / 2.0 - 2.0
    bay_h = (body_h - top_t - plinth_t - divider_t - 18.0) / 2.0
    z_bot_bay = leg_h + plinth_t
    z_top_bay = z_bot_bay + bay_h + divider_t

    cut_bot = bd.Pos(0, bay_y, z_bot_bay + bay_h / 2.0) * bd.Box(bay_w, bay_d, bay_h)
    cut_top = bd.Pos(0, bay_y, z_top_bay + bay_h / 2.0) * bd.Box(bay_w, bay_d, bay_h)
    frame_body = carcass - cut_bot - cut_top
    asm.add_part(frame_body, name="frame_body", material="oak_wood")

    # Two drawers resting cleanly on each bay floor with 2mm side/top clearance
    drw_w = bay_w - 4.0
    drw_d = DEPTH - back_t - 10.0
    drw_h = bay_h - 4.0
    drw_y = -DEPTH / 2.0 + drw_d / 2.0
    front_face_y = drw_y - drw_d / 2.0 - 18.0

    drawer_bottom = bd.Pos(0, drw_y, z_bot_bay) * _make_drawer(drw_w, drw_d, drw_h)
    asm.add_part(drawer_bottom, name="drawer_bottom", material="oak_wood")

    drawer_top = bd.Pos(0, drw_y, z_top_bay) * _make_drawer(drw_w, drw_d, drw_h)
    asm.add_part(drawer_top, name="drawer_top", material="oak_wood")

    # Two vintage brass handles touching front plate cleanly (zero penetration)
    handle_bottom = bd.Pos(0, front_face_y, z_bot_bay + drw_h / 2.0) * _make_brass_pull(116.0)
    asm.add_part(handle_bottom, name="handle_bottom", material="brass_brushed")

    handle_top = bd.Pos(0, front_face_y, z_top_bay + drw_h / 2.0) * _make_brass_pull(116.0)
    asm.add_part(handle_top, name="handle_top", material="brass_brushed")

    # Hidden antique pocket watch resting inside the upper drawer cavity (Z = z_top_bay + 12.0)
    watch_z = z_top_bay + 12.0
    watch_case = bd.Pos(45.0, drw_y + 20.0, watch_z + 8.0) * bd.Cylinder(28.0, 16.0)
    watch_crown = bd.Pos(45.0, drw_y - 12.0, watch_z + 8.0) * bd.Box(12.0, 10.0, 10.0)
    hidden_watch = watch_case + watch_crown
    asm.add_part(hidden_watch, name="hidden_pocket_watch", material="brass_brushed")

    return asm
